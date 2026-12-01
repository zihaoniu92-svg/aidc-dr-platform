classdef ITCluster < matlab.System
%ITCLUSTER Job scheduler, server power, heat split and service-level signals of the AI data centre.
%   Each sample (Ts = 60 s): completions -> arrivals -> starts -> power capping -> power and KPIs.
%     * non-deferrable queue: FIFO by arrival, first fit
%     * deferrable queue: EDF by deadline, first fit; a start is allowed only if the projected IT
%       power stays within the budget, unless waiting one more step would miss the deadline
%     * power capping: if the IT power still exceeds the budget, running deferrable GPU jobs
%       are capped to a common fraction c of their dynamic GPU power and progress at r(c)
%   Resources: GPU-node pool in GPUs (divisible pool, or whole GPUs on 8-GPU nodes when nodePacking
%   is true), CPU-server pool in cores. A job has an allocation (gpu_eq, cores) that occupies
%   capacity and activity factors (act_gpu, act_cpu) that set its power; job tables without activity
%   columns run at activity 1. Deadline violations are counted when a job ends.
%   Optional job columns prep_s, prep_frac, ramp_s give GPU jobs a start delay: the delivered GPU activity is
%   act_gpu x prepWeight(t - start) (prep_frac while t - start < prep_s, then linear to 1 over ramp_s). This
%   affects power only: starts, ends and the budget admission (steady activities) are unchanged; power capping
%   acts on GPU jobs past their preparation only.
%   Before t = 0 the scheduler fast-forwards through the warm-up period without the input budget.
%   File parameters (jobsFile, protoFile, activityFile, budgetFile, jobLogFile) may be given relative to the
%   repository root; platform_path resolves them.
%
%   Input : P_IT_budget_kW (scalar; use a large value for no budget), [budget; cap_ok] or
%           [budget; cap_ok; basis; rel_frac; k_res]. The effective budget is the smaller of the input and the
%           budgetFile schedule.
%     cap_ok   0 allows start gating only (no capping)
%     basis    0 = budget on P_IT, 1 = budget on the GPU-board power (Colangelo strategy); gating and capping use it
%     rel_frac uniform backlog release (strategy R3): < 0 no release window; 0..1 elapsed share of the window. When
%              the window opens, the queued deferrable GPU jobs form the event backlog (B_end GPU*h); one of them may
%              start only while the cumulative released GPU*h <= B_end x rel_frac. New arrivals are not gated.
%     k_res    node reservation (strategy R3): while the window is open or event-backlog jobs are queued, a
%              deferrable GPU job may start only if >= k_res fully free nodes remain after its placement (0 = off)
%     Jobs that would miss their deadline by waiting one more step bypass budget, release and reservation.
%   Output (46 x 1), see OUT_NAMES:
%     1-5   P_gpu_nodes_kW P_cpu_srv_kW P_IT_kW Q_cp_kW Q_air_direct_kW
%     6-8   u_gpu u_host u_cpu
%     9-17  n_run n_wait_nd n_wait_d wait_d_gpu_eq backlog_d_gpu_h late_cum started_cum
%           completed_cum arrived_cum
%     18-33 viol_nd_cum viol_d_cum tard_cum_h wait_nd_cum_h wait_d_cum_h started_nd_cum
%           started_d_cum min_slack_d_h n_at_risk_d oldest_wait_nd_h oldest_wait_d_h
%           E_IT_kWh_cum work_gpu_h_cum P_def_queued_kW P_fans_kW P_psu_loss_kW
%     34    a_gpu (allocated GPU share; u_gpu is the activity-weighted share that sets power)
%     35-39 cap_factor n_capped delay_gpu_h_cum free_nodes n_proj_late
%     40    P_def_headroom_kW (IT power that capping the running deferrable GPU jobs to cap_min could still shed from
%           the delivered, post-cap state; the DR controller's P_IT,min = P_IT - P_def_headroom is then the IT power
%           with every deferrable job at the floor)
%     41-46 P_gpu_board_kW (sum over GPUs of P_gpu_idle + (P_gpu_max - P_gpu_idle) u_gpu), P_gpu_def_headroom_kW
%           (GPU-board power that capping the running deferrable GPU jobs to cap_min could still shed from the
%           delivered, post-cap state), rel_released_gpu_h, rel_pending_gpu_h (R3 event backlog released / still
%           queued), res_active (R3 node reservation in force), P_over_budget_kW (controlled power minus budget after
%           capping; > 0 = budget not reachable this step)
%   Cumulative energy and allocated GPU-hours cover the time before the current sample.

    properties (Nontunable)
        jobsFile  = '';     % job table (CSV; columns in data/README.md)
        protoFile = '';     % prototype JSON (hardware parameters, section it)
        Ts        = 60;     % s
        warmup_s  = 86400;  % s simulated before t = 0
        jobLogFile = '';    % if set, per-job start and end times are written here when the simulation ends
        activityFile = '';  % optional activity_profile.csv (t_s, m): GPU activity multiplier per step
        budgetFile = '';    % optional dr_schedule.csv (t_s, budget_kW): piecewise-constant IT budget
        nodePacking = false % allocate whole GPUs on nodes (8 GPUs per node)
    end

    properties (Constant, Hidden)
        nOut = 46;
        OUT_NAMES = {'P_gpu_nodes_kW','P_cpu_srv_kW','P_IT_kW','Q_cp_kW','Q_air_direct_kW','u_gpu','u_host','u_cpu', ...
            'n_run','n_wait_nd','n_wait_d','wait_d_gpu_eq','backlog_d_gpu_h','late_cum','started_cum', ...
            'completed_cum','arrived_cum','viol_nd_cum','viol_d_cum','tard_cum_h','wait_nd_cum_h','wait_d_cum_h', ...
            'started_nd_cum','started_d_cum','min_slack_d_h','n_at_risk_d','oldest_wait_nd_h','oldest_wait_d_h', ...
            'E_IT_kWh_cum','work_gpu_h_cum','P_def_queued_kW','P_fans_kW','P_psu_loss_kW','a_gpu', ...
            'cap_factor','n_capped','delay_gpu_h_cum','free_nodes','n_proj_late','P_def_headroom_kW', ...
            'P_gpu_board_kW','P_gpu_def_headroom_kW','rel_released_gpu_h','rel_pending_gpu_h','res_active','P_over_budget_kW'};
        AT_RISK_S  = 3600;  % a waiting deferrable job is "at risk" when it must start within 1 h
        NO_SLACK_H = 999;   % min_slack_d_h when no deferrable job is waiting
        CAP_ITER   = 40;    % bisection steps for the power-cap factor
    end

    properties (Access = private)
        arr; dur; gq; co; pool; dfr; ddl; uid; ag; ac; pp; pf; pr
        ia; qnd; qd; run; endt; startT; endAct
        late; started; completed
        viol; startedC; waitC; tard; eIT; work; pPrev; gaPrev; dly
        hw; cap; mod; modT0; budT; budV; freeN; place
        tLast; y
        flag; relOn; relB; relDone       % R3 release state
    end

    methods (Access = protected)
        function setupImpl(obj)
            obj.init();
        end

        function y = outputImpl(obj, budget)
            t = obj.getCurrentTime;
            if t > obj.tLast + 1e-6
                obj.y = obj.stepAt(t, double(budget));
                obj.tLast = t;
            end
            y = obj.y;
        end

        function releaseImpl(obj)
            if ~isempty(obj.jobLogFile) && ~isempty(obj.startT)
                writetable(table(obj.uid, obj.startT, obj.endAct, 'VariableNames', {'uid', 'start_s', 'end_s'}), ITCluster.outFile(obj.jobLogFile));
            end
        end

        function flag = isInputDirectFeedthroughImpl(~, ~), flag = true; end
        function sts = getSampleTimeImpl(obj)
            sts = createSampleTime(obj, 'Type', 'Discrete', 'SampleTime', obj.Ts);
        end
        function sz = getOutputSizeImpl(obj),   sz = [obj.nOut 1]; end
        function dt = getOutputDataTypeImpl(~), dt = 'double'; end
        function c = isOutputComplexImpl(~),    c = false; end
        function f = isOutputFixedSizeImpl(~),  f = true; end
    end

    methods
        function obj = ITCluster(varargin)
            setProperties(obj, nargin, varargin{:});
        end

        function Y = runOffline(obj, t1, budget)
            %RUNOFFLINE Same stepping as in Simulink, outside Simulink (for tests). Rows = steps.
            % budget: scalar (kW), a vector with one value per step 0:Ts:t1, or a matrix with one row per step
            % holding the control input [budget, cap_ok, basis, rel_frac, k_res] (2 to 5 columns)
            if nargin < 3, budget = inf; end
            obj.init();
            tv = 0:obj.Ts:t1;
            if isscalar(budget), budget = repmat(budget, size(tv)); end
            if isvector(budget) && numel(budget) == numel(tv), budget = budget(:); end
            assert(size(budget, 1) == numel(tv), 'ITCluster.runOffline: one budget row per step required');
            Y = zeros(numel(tv), obj.nOut + 1);
            for k = 1:numel(tv)
                Y(k, :) = [tv(k), obj.stepAt(tv(k), budget(k, :)).'];
            end
        end
    end

    methods (Access = private)
        function init(obj)
            T = readtable(platform_path(obj.jobsFile));
            T = sortrows(T, {'arrival_s', 'uid'});
            obj.arr = T.arrival_s; obj.dur = T.duration_s; obj.gq = T.gpu_eq; obj.co = T.cores;
            obj.pool = T.pool; obj.dfr = T.deferrable; obj.ddl = T.deadline_s; obj.uid = T.uid;
            vn = T.Properties.VariableNames;
            if ismember('act_gpu', vn), obj.ag = T.act_gpu; else, obj.ag = ones(height(T), 1); end
            if ismember('act_cpu', vn), obj.ac = T.act_cpu; else, obj.ac = ones(height(T), 1); end
            z = zeros(height(T), 1);                                    % start delay (prepWeight)
            if ismember('prep_s', vn), obj.pp = T.prep_s; else, obj.pp = z; end
            if ismember('prep_frac', vn), obj.pf = T.prep_frac; else, obj.pf = z; end
            if ismember('ramp_s', vn), obj.pr = T.ramp_s; else, obj.pr = z; end
            obj.hw = ITCluster.hardware(jsondecode(fileread(platform_path(obj.protoFile))));
            obj.cap = [obj.hw.n_gpu, obj.hw.n_cpu_cores];
            if isempty(obj.activityFile)
                obj.mod = []; obj.modT0 = 0;
            else
                M = readtable(platform_path(obj.activityFile)); obj.mod = M.m; obj.modT0 = M.t_s(1);
            end
            if isempty(obj.budgetFile)
                obj.budT = zeros(0, 1); obj.budV = zeros(0, 1);
            else
                B = readtable(platform_path(obj.budgetFile)); obj.budT = B.t_s; obj.budV = B.budget_kW;
            end
            obj.freeN = repmat(obj.hw.g.gpus, obj.hw.n_nodes, 1); obj.place = cell(height(T), 1);
            obj.ia = 1; obj.qnd = zeros(0, 1); obj.qd = zeros(0, 1); obj.run = zeros(0, 1);
            obj.endt = nan(height(T), 1); obj.startT = nan(height(T), 1); obj.endAct = nan(height(T), 1);
            obj.late = 0; obj.started = 0; obj.completed = 0;
            obj.viol = [0 0]; obj.startedC = [0 0]; obj.waitC = [0 0]; obj.tard = 0;
            obj.eIT = 0; obj.work = 0; obj.pPrev = []; obj.gaPrev = 0; obj.dly = 0;
            obj.flag = false(height(T), 1); obj.relOn = false; obj.relB = 0; obj.relDone = 0;
            for t = -obj.warmup_s : obj.Ts : -obj.Ts
                obj.y = obj.stepAt(t, inf);
            end
            obj.tLast = -obj.Ts;
        end

        function y = stepAt(obj, t, u)
            tol = 1e-9;
            % control input [budget; cap_ok; basis; rel_frac; k_res] (trailing elements optional)
            budget = u(1);
            capOk = true; if numel(u) > 1, capOk = u(2) > 0.5; end
            basis = 0; if numel(u) > 2 && u(3) > 0.5, basis = 1; end
            relFrac = -1; if numel(u) > 3 && isfinite(u(4)), relFrac = u(4); end
            kRes = 0; if numel(u) > 4 && isfinite(u(5)), kRes = u(5); end
            bi = 3; if basis == 1, bi = 11; end   % index of the controlled quantity in itPower
            if isempty(obj.mod), am = 1; else, am = obj.mod(round((t - obj.modT0) / obj.Ts) + 1); end   % GPU activity multiplier
            k = find(obj.budT <= t + tol, 1, 'last');
            if ~isempty(k), budget = min(budget, obj.budV(k)); end
            if ~isempty(obj.pPrev)
                obj.eIT = obj.eIT + obj.pPrev * obj.Ts / 3600;
                obj.work = obj.work + obj.gaPrev * obj.Ts / 3600;
            end
            % 1) completions; a deadline violation is counted when the job ends
            keepR = true(size(obj.run));
            for m = 1:numel(obj.run)
                i = obj.run(m);
                if obj.endt(i) <= t + tol
                    obj.completed = obj.completed + 1; obj.endAct(i) = obj.endt(i);
                    if obj.endt(i) > obj.ddl(i) + tol
                        c = 1 + (obj.dfr(i) ~= 0);
                        obj.late = obj.late + 1; obj.viol(c) = obj.viol(c) + 1;
                        obj.tard = obj.tard + (obj.endt(i) - obj.ddl(i)) / 3600;
                    end
                    pl = obj.place{i};
                    for j = 1:size(pl, 2)
                        obj.freeN(pl(1, j)) = obj.freeN(pl(1, j)) + pl(2, j);
                    end
                    obj.place{i} = [];
                    keepR(m) = false;
                end
            end
            obj.run = obj.run(keepR);
            % 2) arrivals up to and including t
            n = numel(obj.arr);
            while obj.ia <= n && obj.arr(obj.ia) <= t + tol
                if obj.dfr(obj.ia), obj.qd(end+1, 1) = obj.ia; else, obj.qnd(end+1, 1) = obj.ia; end
                obj.ia = obj.ia + 1;
            end
            % R3 release window: when it opens, the queued deferrable GPU jobs form the event backlog
            if relFrac >= 0 && ~obj.relOn
                obj.relOn = true;
                obj.flag(:) = false;
                q = obj.qd(obj.pool(obj.qd) == 1);
                obj.flag(q) = true;
                obj.relB = ITCluster.seqsum(obj.gq(q) .* obj.dur(q)) / 3600; obj.relDone = 0;
            elseif relFrac < 0 && obj.relOn
                obj.relOn = false;
            end
            if obj.relOn, allow = obj.relB * relFrac; else, allow = inf; end
            resOn = kRes > 0 && (obj.relOn || any(obj.flag(obj.qd)));
            hasB = isfinite(budget);
            % 3) starts
            [ga, ca, xs, xg, xh, xc] = obj.used(t); %#ok<ASGLU>
            if ~isempty(obj.qnd)
                [~, o] = sortrows([obj.arr(obj.qnd), obj.uid(obj.qnd)]); obj.qnd = obj.qnd(o);
            end
            if ~isempty(obj.qd)
                [~, o] = sortrows([obj.ddl(obj.qd), obj.arr(obj.qd), obj.uid(obj.qd)]); obj.qd = obj.qd(o);
            end
            for isD = [false true]
                if isD, q = obj.qd; else, q = obj.qnd; end
                keep = true(size(q));
                c = 1 + isD;                          % class index: 1 non-deferrable, 2 deferrable
                for m = 1:numel(q)
                    i = q(m);
                    nodes = [];
                    if obj.pool(i) == 1 && obj.nodePacking
                        nodes = obj.fit(i);
                        ok = ~isempty(nodes);
                    else
                        if obj.pool(i) == 1, free = obj.cap(1) - ga; need = obj.gq(i);
                        else,                free = obj.cap(2) - ca; need = obj.co(i); end
                        ok = need <= free + tol;
                    end
                    if ok && isD && (hasB || obj.relOn || resOn)
                        must = t + obj.Ts + obj.dur(i) > obj.ddl(i) + tol;
                        if ~must
                            if hasB
                                if obj.pool(i) == 1
                                    p = ITCluster.itPower(obj.hw, (xs + obj.gq(i) * obj.ag(i)) * am, xh + obj.co(i) * obj.ac(i), xc);
                                else
                                    p = ITCluster.itPower(obj.hw, xs * am, xh, xc + obj.co(i) * obj.ac(i));
                                end
                                ok = p(bi) <= budget + tol;
                            end
                            if ok && obj.relOn && obj.flag(i)          % R3 uniform release of the event backlog
                                ok = obj.relDone + obj.gq(i) * obj.dur(i) / 3600 <= allow + tol;
                            end
                            if ok && resOn && obj.pool(i) == 1         % R3 node reservation
                                if obj.nodePacking
                                    fa = obj.freeN;
                                    for j = 1:size(nodes, 2), fa(nodes(1, j)) = fa(nodes(1, j)) - nodes(2, j); end
                                    nFree = nnz(fa >= obj.hw.g.gpus - tol);
                                else
                                    nFree = floor((obj.cap(1) - ga - obj.gq(i)) / obj.hw.g.gpus + tol);
                                end
                                ok = nFree >= kRes - tol;
                            end
                        end
                    end
                    if ok
                        obj.run(end+1, 1) = i; obj.endt(i) = t + obj.dur(i); obj.startT(i) = t;
                        if obj.flag(i)
                            obj.relDone = obj.relDone + obj.gq(i) * obj.dur(i) / 3600; obj.flag(i) = false;
                        end
                        obj.started = obj.started + 1;
                        obj.startedC(c) = obj.startedC(c) + 1;
                        obj.waitC(c) = obj.waitC(c) + (t - obj.arr(i)) / 3600;
                        if ~isempty(nodes)
                            obj.place{i} = nodes;
                            for j = 1:size(nodes, 2)
                                obj.freeN(nodes(1, j)) = obj.freeN(nodes(1, j)) - nodes(2, j);
                            end
                        end
                        if obj.pool(i) == 1
                            ga = ga + obj.gq(i); xs = xs + obj.gq(i) * obj.ag(i); xh = xh + obj.co(i) * obj.ac(i);
                        else
                            ca = ca + obj.co(i); xc = xc + obj.co(i) * obj.ac(i);
                        end
                        keep(m) = false;
                    end
                end
                if isD, obj.qd = q(keep); else, obj.qnd = q(keep); end
            end
            [ga, ~, ~, xg, xh, xc] = obj.used(t);
            % 4) power capping of running deferrable GPU jobs when the IT power exceeds the budget
            cf = 1; nCap = 0; head = 0; headG = 0; pFloorG = NaN; pFloor = NaN;
            if isfield(obj.hw, 'cap_x')
                % cappable deferrable GPU jobs (c_j = cap_floor_rel / a_j < 1); reduction at a common factor c:
                % sum_j gq_j a_j max(0, w_j - max(c, c_j)), summed in run order; only jobs
                % past their preparation, w_j = prepWeight (1 at steady state, < 1 during the ramp)
                r = obj.run; gd = r(obj.pool(r) == 1 & obj.dfr(r) ~= 0 & obj.ag(r) > 0);
                gd = gd(obj.hw.cap_floor_rel ./ obj.ag(gd) < 1);
                gd = gd(t - obj.startT(gd) >= obj.pp(gd));
                cmj = obj.hw.cap_floor_rel ./ obj.ag(gd);
                gqa = obj.gq(gd) .* obj.ag(gd);
                wj = obj.wt(gd, t);
                red = @(c) ITCluster.seqsum(gqa .* max(0, wj - max(c, cmj)));
                pb = ITCluster.itPower(obj.hw, (xg - red(0)) * am, xh, xc);
                pFloor = pb(3); pFloorG = pb(11);          % IT / GPU-board power with every deferrable job at the floor
            end
            if isfield(obj.hw, 'cap_x') && hasB && capOk
                p1 = ITCluster.itPower(obj.hw, xg * am, xh, xc);
                if ~isempty(gd) && p1(bi) > budget + tol
                    lo = min(cmj); hi = 1;
                    pm = ITCluster.itPower(obj.hw, (xg - red(lo)) * am, xh, xc);
                    if pm(bi) >= budget
                        cf = lo;
                    else
                        for it = 1:obj.CAP_ITER
                            mid = 0.5 * (lo + hi);
                            pm = ITCluster.itPower(obj.hw, (xg - red(mid)) * am, xh, xc);
                            if pm(bi) > budget, hi = mid; else, lo = mid; end
                        end
                        cf = lo;
                    end
                    for m = 1:numel(gd)
                        i = gd(m);
                        if wj(m) <= max(cf, cmj(m)), continue; end     % a ramping job below its limit is not slowed
                        rr = interp1(obj.hw.cap_x, obj.hw.cap_r, max(cf, cmj(m)));   % throughput at the job's own factor
                        obj.endt(i) = obj.endt(i) + (1 - rr) * obj.Ts;
                        obj.dly = obj.dly + obj.gq(i) * (1 - rr) * obj.Ts / 3600;
                        nCap = nCap + 1;
                    end
                    xg = xg - red(cf);
                end
            end
            % 5) power, queue state and KPIs
            p = ITCluster.itPower(obj.hw, xg * am, xh, xc);
            % GPU-board headroom from the delivered (post-cap) state, so that P_gpu_board - headroom is the
            % floor power (taken before capping, the DR controller would subtract the capping twice)
            if isfinite(pFloorG), headG = p(11) - pFloorG; end
            if isfinite(pFloor), head = p(3) - pFloor; end   % the IT headroom likewise
            g = obj.qd(obj.pool(obj.qd) == 1);
            waitEq = ITCluster.seqsum(obj.gq(g));
            backlog = ITCluster.seqsum(obj.gq(g) .* obj.dur(g)) / 3600;
            slack = (obj.ddl(obj.qd) - obj.dur(obj.qd)) - t;
            if isempty(slack), minSlack = obj.NO_SLACK_H; else, minSlack = min(slack) / 3600; end
            atRisk = nnz(slack < obj.AT_RISK_S);
            if isempty(obj.qnd), oldNd = 0; else, oldNd = max(t - obj.arr(obj.qnd)) / 3600; end
            if isempty(obj.qd),  oldD = 0;  else, oldD = max(t - obj.arr(obj.qd)) / 3600; end
            pDefQ = 0;
            for m = 1:numel(obj.qd)
                i = obj.qd(m);
                pDefQ = pDefQ + ITCluster.startPowerW(obj.hw, obj.pool(i), obj.gq(i), obj.co(i), obj.ag(i), obj.ac(i));
            end
            if obj.nodePacking, freeNodes = nnz(obj.freeN >= obj.hw.g.gpus - tol); else, freeNodes = 0; end
            projLate = nnz(obj.endt(obj.run) > obj.ddl(obj.run) + tol);
            qf = obj.qd(obj.flag(obj.qd));
            relPend = ITCluster.seqsum(obj.gq(qf) .* obj.dur(qf)) / 3600;
            if obj.relOn, relRel = obj.relDone; else, relRel = 0; end
            if hasB, over = max(0, p(bi) - budget); else, over = 0; end
            y = [p(1:8).'; numel(obj.run); numel(obj.qnd); numel(obj.qd); waitEq; backlog; ...
                 obj.late; obj.started; obj.completed; obj.ia - 1; ...
                 obj.viol(1); obj.viol(2); obj.tard; obj.waitC(1); obj.waitC(2); obj.startedC(1); obj.startedC(2); ...
                 minSlack; atRisk; oldNd; oldD; obj.eIT; obj.work; pDefQ / 1e3; p(9); p(10); ga / obj.hw.n_gpu; ...
                 cf; nCap; obj.dly; freeNodes; projLate; head; ...
                 p(11); headG; relRel; relPend; double(resOn); over];
            obj.pPrev = p(3); obj.gaPrev = ga;
        end

        function nodes = fit(obj, i)
            % [node; GPUs] columns for GPU job i under packing, or []: best fit for <= 1 node,
            % lowest-index fully free nodes otherwise
            gpn = obj.hw.g.gpus; need = obj.gq(i); nodes = [];
            if need <= gpn + 1e-9
                best = 0;
                for n = 1:obj.hw.n_nodes
                    if obj.freeN(n) >= need - 1e-9 && (best == 0 || obj.freeN(n) < obj.freeN(best) - 1e-9)
                        best = n;
                    end
                end
                if best > 0, nodes = [best; need]; end
                return
            end
            k = ceil(need / gpn - 1e-9);
            idx = find(obj.freeN >= gpn - 1e-9, k);
            if numel(idx) < k, return; end
            rest = need; nodes = zeros(2, k);
            for j = 1:k
                x = min(gpn, rest); nodes(:, j) = [idx(j); x]; rest = rest - x;
            end
        end

        function w = wt(obj, idx, t)
            % start-delay weights of jobs idx at time t
            w = ones(numel(idx), 1);
            for m = 1:numel(idx)
                i = idx(m);
                w(m) = ITCluster.prepWeight(t - obj.startT(i), obj.pp(i), obj.pf(i), obj.pr(i));
            end
        end

        function [ga, ca, xs, xg, xh, xc] = used(obj, t)
            % allocated GPUs and cores (capacity) and activity sums (power), in start order; xs = steady GPU activity
            % sum (budget admission), xg = delivered GPU activity sum with the start delay
            r = obj.run; g = r(obj.pool(r) == 1); c = r(obj.pool(r) == 2);
            ga = ITCluster.seqsum(obj.gq(g)); ca = ITCluster.seqsum(obj.co(c));
            xs = ITCluster.seqsum(obj.gq(g) .* obj.ag(g));
            xg = ITCluster.seqsum(obj.gq(g) .* obj.ag(g) .* obj.wt(g, t));
            xh = ITCluster.seqsum(obj.co(g) .* obj.ac(g));
            xc = ITCluster.seqsum(obj.co(c) .* obj.ac(c));
        end
    end

    methods (Static)
        function f = outFile(f)
            % resolve an output path relative to the repository root and create its folder
            f = platform_path(f);
            d = fileparts(f);
            if ~isempty(d) && ~isfolder(d), mkdir(d); end
        end

        function hw = hardware(p)
            g = p.it.gpu_node; c = p.it.cpu_server;
            V = @(s) s.value;
            hw.g = structfun(V, g, 'UniformOutput', false);
            hw.c = structfun(V, c, 'UniformOutput', false);
            nodeDc = hw.g.gpus*hw.g.P_gpu_max_W + hw.g.cpus*hw.g.P_cpu_max_W + hw.g.P_platform_W + hw.g.P_fans_W;
            hw.g.eta_max = ITCluster.nodeEta(hw, nodeDc);   % PSU efficiency at node full load
            hw.node_max_wall_W = nodeDc / hw.g.eta_max;
            if isfield(p.it, 'fleet')     % explicit node and server counts
                hw.n_nodes = p.it.fleet.n_gpu_nodes.value;
            else                             % otherwise: as many nodes as fit the liquid racks at full load
                hw.n_nodes = floor(p.it.P_liq_racks_kW.value * 1000 / hw.node_max_wall_W);
            end
            hw.n_gpu = hw.n_nodes * hw.g.gpus;
            hw.n_host_cores = hw.n_nodes * hw.g.cores;
            srvDc = hw.c.cpus*hw.c.P_cpu_max_W + hw.c.P_platform_W + hw.c.P_fans_W;
            hw.srv_max_wall_W = srvDc / hw.c.eta_psu;
            if isfield(p.it, 'fleet')
                hw.n_srv = p.it.fleet.n_cpu_servers.value;
            else
                hw.n_srv = floor(p.it.P_air_racks_kW.value * 1000 / hw.srv_max_wall_W);
            end
            hw.n_cpu_cores = hw.n_srv * hw.c.cores;
            if isfield(p.it, 'power_cap')
                pc = p.it.power_cap;
                dyn = hw.g.P_gpu_max_W - hw.g.P_gpu_idle_W;
                hw.cap_x = (pc.curve_limit_W.value - hw.g.P_gpu_idle_W) / dyn;    % relative dynamic power
                hw.cap_r = pc.curve_tokens_s.value / pc.curve_tokens_s.value(end); % relative throughput
                aRef = p.it.activity.act_gpu_single.value;
                if isfield(p.it, 'power_cap_ref') && isnumeric(p.it.power_cap_ref.value)
                    aRef = p.it.power_cap_ref.value;     % GPU-h weighted activity of deferrable types
                end
                hw.cap_min = (pc.P_min_limit_W.value - hw.g.P_gpu_idle_W) / (aRef * dyn);
                % per-job floor c_j = cap_floor_rel / a_j (GPU power >= P_min_limit_W); jobs with c_j >= 1 are
                % not capped; cap_min (reference activity) stays for reporting only
                hw.cap_floor_rel = (pc.P_min_limit_W.value - hw.g.P_gpu_idle_W) / dyn;
            end
        end

        function eta = nodeEta(hw, nodeDcW)
            % PSU efficiency of a GPU node at a DC load, from the per-PSU load (end points held constant)
            g = hw.g; x = g.psu_load_pts; e = g.psu_eff_pts;
            L = nodeDcW / (g.n_psu * g.P_psu_rated_W);
            eta = interp1(x, e, min(max(L, x(1)), x(end)));
        end

        function y = itPower(hw, gpuAct, hostAct, cpuAct)
            % [P_gpu_nodes P_cpu_srv P_IT Q_cp Q_air_direct] (kW; Q_cp = heat captured by cold plates),
            % [u_gpu u_host u_cpu], [P_fans P_psu_loss] (kW), P_gpu_board (kW); inputs are activity sums (GPU-eq, cores)
            g = hw.g; c = hw.c;
            ug = min(1, gpuAct / hw.n_gpu); uh = min(1, hostAct / hw.n_host_cores);
            uc = min(1, c.u_background + cpuAct / hw.n_cpu_cores);
            pGpu = hw.n_gpu * (g.P_gpu_idle_W + (g.P_gpu_max_W - g.P_gpu_idle_W) * ug);
            pHcpu = hw.n_nodes * g.cpus * (g.P_cpu_idle_W + (g.P_cpu_max_W - g.P_cpu_idle_W) * uh);
            nodeDc = pGpu + pHcpu + hw.n_nodes * (g.P_platform_W + g.P_fans_W);
            pNode = nodeDc / ITCluster.nodeEta(hw, nodeDc / hw.n_nodes);
            qCap = g.capture_gpu * pGpu + g.capture_cpu * pHcpu;
            srvDc = hw.n_srv * (c.cpus * (c.P_cpu_idle_W + (c.P_cpu_max_W - c.P_cpu_idle_W) * uc) ...
                    + c.P_platform_W + c.P_fans_W);
            pSrv = srvDc / c.eta_psu;
            pFans = hw.n_nodes * g.P_fans_W + hw.n_srv * c.P_fans_W;
            y = [[pNode, pSrv, pNode + pSrv, qCap, pNode - qCap + pSrv] / 1e3, ug, uh, uc, ...
                 pFans / 1e3, (pNode - nodeDc + pSrv - srvDc) / 1e3, pGpu / 1e3];
        end

        function w = startPowerW(hw, pool, gpuEq, cores, actGpu, actCpu)
            % incremental wall power (W) of starting one job, ignoring the utilisation caps (full-load PSU efficiency)
            g = hw.g; c = hw.c;
            if pool == 1
                w = (gpuEq * actGpu * (g.P_gpu_max_W - g.P_gpu_idle_W) ...
                     + cores * actCpu * g.cpus * (g.P_cpu_max_W - g.P_cpu_idle_W) / g.cores) / g.eta_max;
            else
                w = cores * actCpu * c.cpus * (c.P_cpu_max_W - c.P_cpu_idle_W) / c.cores / c.eta_psu;
            end
        end

        function w = prepWeight(tau, prep, frac, ramp)
            % share of the steady GPU activity after tau seconds of run time
            if tau >= prep + ramp
                w = 1;
            elseif tau < prep
                w = frac;
            else
                w = frac + (1 - frac) * (tau - prep) / ramp;
            end
        end

        function s = seqsum(x)
            % left-to-right sum, same accumulation order as Python's built-in sum()
            s = 0;
            for k = 1:numel(x), s = s + x(k); end
        end
    end
end
