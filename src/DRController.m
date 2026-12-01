classdef DRController < matlab.System
%DRCONTROLLER Meter-level demand-response (DR) controller of the AI data-centre platform.
%   Each sample (Ts = 60 s) the block records the facility meter P_DC into 30-min settlement slots of the run
%   (slot 0 starts at the simulation origin's midnight, JST). For every event of the events file (JSON with
%   simOrigin and events with start_s, end_s, ramp_min, commitment_kW; see data/README.md) the settlement baseline
%   "High 4 of 5 + same-day adjustment" is computed once, at the first sample of the ramp-down, from meter data
%   available at that time only (history days; adjustment slots end 2 h before the start).
%     target   : BL - C x ramp share (15-min ramps before / after the 3-h event); R3 post-event (6 h): BL
%     budget   : B_IT = target - P_nonIT(nonITavgMin-min mean) - m - k_E E_err, m = 0.02 C, k_E = 1,
%                E_err = max(0, sum over the current slot of (P_m - target) dt) / time left in the slot (>= dt)
%     floor    : the budget passed to the scheduler is max(B_IT, PitIdle), PitIdle = IT power of the idle fleet, a
%                fixed floor. Any budget below the reachable minimum makes the scheduler cap every running deferrable
%                job to its floor, so the scheduler acts as without a floor whenever the commitment is out of reach.
%     feasible : reachable IT power P_IT,min = P_IT (scheduler step value) - P_def_headroom (IT power that capping every
%                running deferrable GPU job to its floor could still shed, delivered state); used for the outputs only.
%                shortfall = max(P_IT,min - (target - P_nonIT - m), 0): the power shortfall without the energy-error
%                term; infeasible = shortfall > infeasTol (1 kW); E_exc_kWh = net excess energy accumulated in the
%                current settlement slot (the E_exc of the energy-error term, kWh). R0 records them only (no budget).
%     strategy : R0 no budget (baseline, target, B_IT and feasibility only logged); R1 budget, capping allowed; R2 R1 +
%                cooling reset during ramp-down and event (T_fws_set 30 -> 32, T_chws_set +1 K), restored linearly over
%                30 min after the event; safety: T_fws > 32 + fwsTol for fwsDelay (5 min) or T_chip_hot > 83 -> normal
%                setpoints for the rest of the event;
%                R3 = R2 + after the event end (a) uniform release of the event backlog over relH (6 h): output
%                rel_frac = (t - end_s) / relH on [end_s, end_s + relH), the scheduler lets the deferrable jobs queued
%                at end_s start only while their released GPU*h <= B_end x rel_frac, and (b) node reservation: output
%                k_res = kRes, applied by the scheduler while the window is open or event-backlog jobs remain. No
%                budget and no capping after the ramp-up. R1/R2: rel_frac = -1, k_res = 0.
%                colangelo (colBasis = 'gpu_board'): controlled variable = GPU-board power P_gpu_board_kW (input 5);
%                target = frac x mean P_gpu_board of the hour before the start, measured online in this run
%                (ramp-down: mean of the pre-ramp part of that hour); budget = target on the GPU-board basis (output
%                budget_basis = 1). The scheduler caps running deferrable GPU jobs at most to its hardware floor
%                cap_min and never below; the budget is not wound below the target (no margin, no energy-error term).
%                Infeasibility: predicted shortfall = (P_gpu_board - P_gpu_def_headroom) - target (power left with
%                every running deferrable job at the floor; the scheduler reports the headroom from its delivered,
%                post-cap state, so the difference is the floor power); > 0 -> infeasible = 1, logged as
%                shortfall_kW. colBasis = 'IT' keeps an IT-level target (events file target_IT_kW_from_R0); its
%                budget, shortfall and infeasible flag follow the IT-basis rules above.
%   Input : [P_DC_kW; P_IT_kW; T_fws; T_chip_hot; P_gpu_board_kW; P_gpu_def_headroom_kW; P_IT_step_kW; P_def_headroom_kW]
%           P_IT_kW is the ramped IT power seen by the plant (P_DC_kW contains it; at a sample hit it equals the previous
%           scheduler step), P_IT_step_kW and P_def_headroom_kW are the scheduler outputs of the current step.
%   Output: [P_IT_budget_kW; T_chws_set; T_fws_set; BL_kW; target_kW; phase; B_IT_kW; shortfall_kW; cap_ok;
%            budget_basis; rel_frac; k_res; infeasible; E_exc_kWh]   (14; the scheduler input is [1; 9; 10; 11; 12])
%           B_IT_kW is the unfloored budget; cap_ok is 1 in every strategy (kept for the scheduler interface).
%   Phase codes: 0 none, 1 ramp-down, 2 event, 3 ramp-up, 4 R3 release window after the ramp-up.
%   No direct feedthrough: the decision of sample k acts from sample k+1 (control step 60 s).
%   eventsFile and holidaysFile may be given relative to the repository root; platform_path resolves them.

    properties (Nontunable)
        eventsFile = ''; holidaysFile = ''; strategy = 'R1';
        Ts = 60; Tchws0 = 14; Tfws0 = 30; dTchws = 1.0; TfwsEvent = 32; restoreMin = 30;
        TfwsMax = 32; TchipMax = 83; fwsTol = 0.2; fwsDelay = 300;
        mFrac = 0.02; kE = 1; lookbackDays = 30; lowFrac = 0.25
        nonITavgMin = 5;          % window of the non-IT moving average (min)
        infeasTol = 1;            % infeasible when the shortfall exceeds this (kW)
        PitIdle = 0;              % fixed floor of the budget sent to the scheduler (kW): IT power of the idle fleet
        relH = 6;                 % R3: backlog release window after the event end (h)
        kRes = -1;                % R3: node reservation k (must be set for R3)
        colBasis = 'gpu_board';   % Colangelo basis: 'gpu_board' or 'IT'
        colFrac = 0.75;           % Colangelo target fraction (used with colBasis = 'gpu_board')
    end

    properties (Access = private)
        ev; nEv; day0; hol; slotSum; slotCnt; BL; BLok; nonIT; excess; excSlot; safeTrip; fwsT; tLast; y; tEnd
        gbT; gbV; refPre; ref1h        % Colangelo: recent GPU-board samples (ring, 2 h) and per-event references
    end

    methods (Access = protected)
        function setupImpl(obj)
            E = jsondecode(fileread(platform_path(obj.eventsFile)));
            ev = E.events; if ~iscell(ev), ev = num2cell(ev); end
            obj.nEv = numel(ev); obj.ev = ev;
            o = datetime(E.simOrigin(1:19), 'InputFormat', 'yyyy-MM-dd''T''HH:mm:ss');
            obj.day0 = datenum(dateshift(o, 'start', 'day'));
            assert(abs(datenum(o) - obj.day0) < 1e-9, 'DRController: the simulation origin must be a midnight');
            obj.hol = DRController.readHolidays(platform_path(obj.holidaysFile));
            nSlots = 48 * 400;
            obj.slotSum = zeros(nSlots, 1); obj.slotCnt = zeros(nSlots, 1);
            obj.BL = cell(obj.nEv, 1); obj.BLok = false(obj.nEv, 1);
            nAvg = round(60 * obj.nonITavgMin / obj.Ts);
            assert(nAvg >= 1, 'DRController: nonITavgMin must cover at least one sample');
            obj.nonIT = nan(nAvg, 1); obj.excess = 0; obj.excSlot = -1;
            obj.safeTrip = false(obj.nEv, 1); obj.fwsT = 0; obj.tLast = -inf; obj.tEnd = zeros(obj.nEv, 1);
            obj.gbT = nan(120, 1); obj.gbV = nan(120, 1); obj.refPre = nan(obj.nEv, 1); obj.ref1h = nan(obj.nEv, 1);
            if strcmp(obj.strategy, 'R3')
                assert(obj.kRes >= 0, 'DRController: kRes must be set for R3');
            end
            obj.y = [1e9; obj.Tchws0; obj.Tfws0; NaN; NaN; 0; NaN; 0; 1; 0; -1; 0; 0; 0];
        end

        function y = outputImpl(obj, ~)
            y = obj.y;
        end

        function updateImpl(obj, u)
            t = obj.getCurrentTime;
            if t > obj.tLast + 1e-6
                obj.y = obj.stepAt(t, double(u));
                obj.tLast = t;
            end
        end

        function flag = isInputDirectFeedthroughImpl(~, ~), flag = false; end
        function sts = getSampleTimeImpl(obj)
            sts = createSampleTime(obj, 'Type', 'Discrete', 'SampleTime', obj.Ts);
        end
        function sz = getOutputSizeImpl(~),     sz = [14 1]; end
        function dt = getOutputDataTypeImpl(~), dt = 'double'; end
        function c = isOutputComplexImpl(~),    c = false; end
        function f = isOutputFixedSizeImpl(~),  f = true; end
    end

    methods
        function obj = DRController(varargin)
            setProperties(obj, nargin, varargin{:});
        end

        function Y = runOffline(obj, tv, U)
            %RUNOFFLINE Same stepping as in Simulink, outside Simulink (unit tests). tv: sample times (s), U: one input
            % row per sample (8 columns, see Input). Row k of Y is the output decided at tv(k) (it acts on [tv(k) + Ts, tv(k) + 2 Ts)).
            obj.setupImpl();
            Y = zeros(numel(tv), 14);
            for k = 1:numel(tv)
                obj.y = obj.stepAt(tv(k), double(U(k, :)'));    % keep obj.y as updateImpl does (the energy
                Y(k, :) = obj.y.';                              % error uses the previous target); before, E_err = 0 offline
            end
        end
    end

    methods (Access = private)
        function y = stepAt(obj, t, u)
            assert(numel(u) == 8, 'DRController: 8 inputs expected');
            Pm = u(1); Pit = u(2); Tfws = u(3); Tch = u(4); Pgb = u(5); Pgh = u(6); PitS = u(7); Hd = u(8);
            pMin = PitS - Hd;                                    % reachable IT power (every deferrable job at the floor)
            gpuCol = strcmp(obj.strategy, 'colangelo') && strcmp(obj.colBasis, 'gpu_board');
            if gpuCol
                obj.gbT = [obj.gbT(2:end); t]; obj.gbV = [obj.gbV(2:end); Pgb];
            end
            % ---- meter record (the sample at t represents [t, t + Ts))
            g = floor(t / 1800) + 1;
            if g >= 1 && g <= numel(obj.slotSum)
                obj.slotSum(g) = obj.slotSum(g) + Pm; obj.slotCnt(g) = obj.slotCnt(g) + 1;
            end
            obj.nonIT = [obj.nonIT(2:end); Pm - Pit];
            nonITm = mean(obj.nonIT(isfinite(obj.nonIT)));
            % ---- active event and phase (next control step acts from t + Ts)
            tn = t + obj.Ts;
            ph = 0; k = 0; f = 0;
            relFrac = -1; kOut = 0; basis = 0; infeas = 0; short = 0;
            isR3 = strcmp(obj.strategy, 'R3');
            if isR3, kOut = obj.kRes; end
            for i = 1:obj.nEv
                e = obj.ev{i}; r = 60 * e.ramp_min;
                if isR3 && tn >= e.end_s && tn < e.end_s + 3600 * obj.relH
                    relFrac = (tn - e.end_s) / (3600 * obj.relH);        % R3 uniform backlog release
                end
            end
            for i = 1:obj.nEv
                e = obj.ev{i}; r = 60 * e.ramp_min;
                if tn >= e.start_s - r && tn < e.start_s,           ph = 1; f = (tn - (e.start_s - r)) / r;
                elseif tn >= e.start_s && tn < e.end_s,            ph = 2; f = 1;
                elseif tn >= e.end_s && tn < e.end_s + r,          ph = 3; f = 1 - (tn - e.end_s) / r;
                end
                if ph > 0, k = i; break; end
            end
            if ph == 0 && relFrac >= 0, ph = 4; end                   % R3 release window (no budget, no capping)
            budget = 1e9; target = NaN; bl = NaN; bit = NaN; capOk = 1; bitP = NaN; eExc = 0;
            Tchws = obj.Tchws0; Tfws_set = obj.Tfws0;
            if k > 0
                e = obj.ev{k};
                if ~obj.BLok(k) && ~strcmp(obj.strategy, 'colangelo')
                    obj.BL{k} = obj.baseline(k); obj.BLok(k) = true;
                end
                if gpuCol
                    % GPU-board target from the hour before the start, measured online in this run
                    r = 60 * e.ramp_min;
                    if ~isfinite(obj.refPre(k))
                        m = obj.gbT >= e.start_s - 3600 - 1e-6 & obj.gbT < e.start_s - r - 1e-6 & isfinite(obj.gbV);
                        obj.refPre(k) = mean(obj.gbV(m));
                    end
                    if ph >= 2 && ~isfinite(obj.ref1h(k))
                        m = obj.gbT >= e.start_s - 3600 - 1e-6 & obj.gbT < e.start_s - 1e-6 & isfinite(obj.gbV);
                        obj.ref1h(k) = mean(obj.gbV(m));
                    end
                    if ph == 1, ref = obj.refPre(k); else, ref = obj.ref1h(k); end
                    target = ref * (1 - (1 - obj.colFrac) * f);
                    budget = target; bit = target; basis = 1;
                    % predicted shortfall: GPU-board power left with every running deferrable job at the floor
                    short = max(0, (Pgb - Pgh) - target);
                    infeas = double(short > 1e-9);
                elseif strcmp(obj.strategy, 'colangelo')
                    if ph <= 3
                        target = e.target_IT_kW_from_R0 / e.target_rule.fraction * (1 - (1 - e.target_rule.fraction) * f);
                        bit = target; bitP = target; budget = max(bit, obj.PitIdle);
                    end
                else
                    sd = floor(e.start_s / 86400);                % DR day index (start of the event)
                    s = floor((tn - 86400 * sd) / 1800); s = min(max(s, 0), 47);
                    bl = obj.BL{k}(s + 1);
                    target = bl - e.commitment_kW * f;
                    % energy error inside the current settlement slot (net, never negative)
                    gs = floor(t / 1800);
                    if gs ~= obj.excSlot, obj.excess = 0; obj.excSlot = gs; end
                    if isfinite(obj.y(5)), obj.excess = obj.excess + (Pm - obj.y(5)) * obj.Ts; end
                    left = max((gs + 1) * 1800 - tn, obj.Ts);
                    eErr = max(obj.excess, 0) / left;
                    bitP = target - nonITm - obj.mFrac * e.commitment_kW;          % without the energy-error term
                    bit = bitP - obj.kE * eErr;
                    eExc = obj.excess / 3600;
                    if ~strcmp(obj.strategy, 'R0'), budget = max(bit, obj.PitIdle); end   % fixed floor (idle fleet)
                end
            else
                obj.excess = 0; obj.excSlot = -1;
            end
            % ---- cooling-side reset (R2, R3): ramp-down + event, linear restore over restoreMin after the event
            if any(strcmp(obj.strategy, {'R2', 'R3'}))
                w = 0; kk = 0;
                for i = 1:obj.nEv
                    e = obj.ev{i}; r = 60 * e.ramp_min;
                    if tn >= e.start_s - r && tn < e.end_s, w = 1; kk = i;
                    elseif tn >= e.end_s && tn < e.end_s + 60 * obj.restoreMin, w = 1 - (tn - e.end_s) / (60 * obj.restoreMin); kk = i;
                    end
                    if kk > 0, break; end
                end
                if kk > 0
                    % tolerance and delay (the event setpoint equals the limit)
                    if Tfws > obj.TfwsMax + obj.fwsTol, obj.fwsT = obj.fwsT + obj.Ts; else, obj.fwsT = 0; end
                    if obj.fwsT >= obj.fwsDelay || Tch > obj.TchipMax, obj.safeTrip(kk) = true; end
                    if obj.safeTrip(kk), w = 0; end
                    Tchws = obj.Tchws0 + w * obj.dTchws;
                    Tfws_set = obj.Tfws0 + w * (obj.TfwsEvent - obj.Tfws0);
                end
            end
            if ~gpuCol && isfinite(bitP)                         % power shortfall on the IT basis (R0-R3, colangelo IT)
                short = max(pMin - bitP, 0); infeas = double(short > obj.infeasTol);
            end
            y = [budget; Tchws; Tfws_set; bl; target; ph; bit; short; capOk; basis; relFrac; kOut; infeas; eExc];
        end

        function b = baseline(obj, k)
            % High 4 of 5 + same-day adjustment (mirror of baseline.high4of5 / baseline_at_event_start)
            e = obj.ev{k};
            d0 = floor(e.start_s / 86400);                       % DR day index from the origin day
            s0 = floor((e.start_s - 86400 * d0) / 1800); n = round((e.end_s - e.start_s) / 1800);
            assert(s0 - 10 >= 0, 'DRController: event before 05:00');
            past = [];
            for i = 1:obj.nEv
                di = floor(obj.ev{i}.start_s / 86400);
                if obj.ev{i}.start_s < e.start_s && di ~= d0, past(end+1) = di; end %#ok<AGROW>
            end
            row = @(d) obj.dayRow(d, e.start_s);
            % 1. calendar-eligible days, most recent first
            cal = []; wm = [];
            for kk = 1:obj.lookbackDays
                d = d0 - kk;
                if d < 0, break; end
                dn = obj.day0 + d; wd = weekday(dn);              % 1 Sunday .. 7 Saturday
                if wd == 1 || wd == 7, continue; end
                if any(obj.hol == dn), continue; end
                if any(past == d), continue; end
                r = row(d);
                if any(~isfinite(r)), continue; end
                cal(end+1) = d; wm(end+1) = mean(r(s0+1:s0+n)); %#ok<AGROW>
            end
            % 1b. 25 % rule, iterated
            low = false(size(cal)); win = [];
            while true
                win = [];
                for i = 1:numel(cal)
                    if ~low(i) && numel(win) < 5, win(end+1) = i; end %#ok<AGROW>
                end
                if isempty(win), break; end
                m5 = mean(wm(win));
                nw = win(wm(win) < obj.lowFrac * m5);
                if isempty(nw), break; end
                low(nw) = true;
            end
            % 2. High 4 of 5 (ties: drop the farthest day)
            if numel(win) >= 5
                imin = 1;
                for i = 2:numel(win)
                    if wm(win(i)) <= wm(win(imin)), imin = i; end
                end
                sel = cal(win([1:imin-1, imin+1:end]));
            else
                sel = cal(win);
            end
            % 5. fill with past DR days within 30 days (largest window mean first, ties closest), then 25 % days
            if numel(sel) < 4
                pool = []; pm = [];
                for i = 1:numel(past)
                    age = d0 - past(i); r = row(past(i));
                    if age >= 1 && age <= 30 && all(isfinite(r)) && ~any(pool == past(i))
                        pool(end+1) = past(i); pm(end+1) = mean(r(s0+1:s0+n)); %#ok<AGROW>
                    end
                end
                [~, o] = sortrows([-pm(:), (d0 - pool(:))]); pool = pool(o);
                for i = 1:numel(pool)
                    if numel(sel) >= 4, break; end
                    sel(end+1) = pool(i); %#ok<AGROW>
                end
            end
            if numel(sel) < 4
                li = find(low); [~, o] = sortrows([-wm(li)', (d0 - cal(li))']); li = li(o);
                for i = 1:numel(li)
                    if numel(sel) >= 4, break; end
                    sel(end+1) = cal(li(i)); %#ok<AGROW>
                end
            end
            assert(~isempty(sel), 'DRController: no day available for the baseline');
            prov = zeros(1, 48);
            for i = 1:numel(sel), prov = prov + row(sel(i)); end
            prov = prov / numel(sel);
            today = row(d0);
            adjS = (s0 - 10):(s0 - 5);
            adj = mean(today(adjS + 1) - prov(adjS + 1));
            assert(isfinite(adj), 'DRController: adjustment slots incomplete');
            b = max(prov + adj, 0);
        end

        function r = dayRow(obj, d, tCut)
            % slot means of day d (index from the origin day) from samples before tCut; NaN if < 90 % filled
            g = d * 48 + (1:48);                                 % 1-based global slot numbers (row)
            cnt = reshape(obj.slotCnt(g), 1, []); sm = reshape(obj.slotSum(g), 1, []);
            r = nan(1, 48);
            ok = cnt >= 0.9 * 30 & (g - 1) * 1800 + 1800 <= tCut + 1e-9;   % complete slots that end before tCut
            r(ok) = sm(ok) ./ cnt(ok);
        end
    end

    methods (Static)
        function h = readHolidays(f)
            % Cabinet Office syukujitsu.csv (Shift_JIS; first column yyyy/m/d) -> datenums
            h = [];
            if isempty(f) || ~isfile(f), return; end
            txt = fileread(f);                                   % dates are ASCII; names are not needed
            tok = regexp(txt, '(\d{4})/(\d{1,2})/(\d{1,2})', 'tokens');
            h = cellfun(@(c) datenum(str2double(c{1}), str2double(c{2}), str2double(c{3})), tok);
        end
    end
end
