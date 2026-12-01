classdef ChillerStaging < matlab.System
%CHILLERSTAGING Chiller staging of the platform plant by the residual load after the water-side economiser
%   (WSE).
%   All nUnits units are equal (nDuty duty + standby,
%   rotated by accumulated run time). Each sample (Ts = 60 s), per unit k: pump_on_k (chilled-water isolation valve
%   open, condenser pump on) and comp_on_k (compressor enabled after startDelay s; the unit block soft-loads it).
%     residual   dT_res = T_ev_in - T_chws_set (chiller inlet, i.e. after the WSE), Q_res = c_p m_ev max(dT_res, 0)
%                with m_ev the total flow through the evaporators (what the chillers would have to cool)
%     0 units    dT_res > dTstart for upDelay s -> start the first unit
%     >= 1 unit  n_need = min(nDuty, ceil(Q_res / (fracUp Qnom))); n_need > n_on for upDelay s -> start the
%                difference at once; n_keep = ceil(Q_res / (fracKeep Qnom)); n_on > max(n_keep, 1) for downDelay s ->
%                stop one unit; 1 unit and dT_res < dTstop for downDelay s -> stop it (full free cooling)
%     timing     minimum run minRun (stops only units that have run >= minRun), restart lockout lockout after a stop
%                (per unit), start delay startDelay
%     rotation   start the available, not locked-out unit with the least run time; stop the eligible running unit
%                with the largest run time
%     standby    at most nDuty units run for capacity; the standby unit only replaces a duty unit that becomes
%                unavailable: avail (share of nDuty units available) drops -> the running units with the lowest
%                index trip at once and replacements start immediately (lockout ignored)
%   Input : [S_1..S_n; T_chws; Q_evap_kW; avail; Q_evap_max_kW; T_chws_set; T_ev_in; m_ev_kg_s]   (n = nUnits;
%           S, T_chws, Q_evap, Q_evap_max are not used by the rule and kept for the interface)
%   Output: [pump_on_1..n; comp_on_1..n; n_running; n_starts]   (decision of sample k acts from sample k+1)

    properties (Nontunable)
        Ts = 60; nDuty = 3; nUnits = 4; nInit = 3;
        fracUp = 0.90; fracKeep = 0.75; dTstart = 0.3; dTstop = 0.1; upDelay = 120; downDelay = 900;
        minRun = 1800; lockout = 1200; startDelay = 120; Qnom = 580; cp = 4.18;
    end

    properties (Access = private)
        st; tSt; tStop; runT; tripped; t0; tUp; tDown; tOff; starts; tLast; y
    end

    methods (Access = protected)
        function setupImpl(obj)
            obj.reset0();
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
        function sz = getOutputSizeImpl(obj),   sz = [2*obj.nUnits + 2, 1]; end
        function dt = getOutputDataTypeImpl(~), dt = 'double'; end
        function c = isOutputComplexImpl(~),    c = false; end
        function f = isOutputFixedSizeImpl(~),  f = true; end
    end

    methods
        function obj = ChillerStaging(varargin)
            setProperties(obj, nargin, varargin{:});
        end

        function Y = runOffline(obj, U)
            %RUNOFFLINE Unit test helper: U has one row per sample [t, inputs...]; returns rows [t, outputs'].
            obj.reset0();
            Y = zeros(size(U, 1), 2*obj.nUnits + 3);
            for i = 1:size(U, 1)
                Y(i, :) = [U(i, 1), obj.y.'];          % output of the previous decision (no feedthrough)
                obj.y = obj.stepAt(U(i, 1), U(i, 2:end).');
            end
        end
    end

    methods (Access = private)
        function reset0(obj)
            n = obj.nUnits;
            obj.st = [2*ones(obj.nInit, 1); zeros(n - obj.nInit, 1)];
            obj.tSt = zeros(n, 1); obj.tStop = -inf(n, 1); obj.runT = zeros(n, 1); obj.tripped = false(n, 1);
            obj.t0 = 0; obj.tUp = 0; obj.tDown = 0; obj.tOff = 0; obj.starts = 0; obj.tLast = -inf;
            on = double(obj.st == 2);
            obj.y = [double(obj.st > 0); on; sum(on); 0];
        end

        function y = stepAt(obj, t, u)
            n = obj.nUnits; dt = obj.Ts;
            avail = u(n+3); Tset = u(n+5); Tev = u(n+6); mev = u(n+7);
            % ---- trips (availability of the duty capacity): the standby replaces at once
            nTrip = max(0, min(n, obj.nDuty - round(obj.nDuty * avail)));
            if nTrip > nnz(obj.tripped)
                cand = find(obj.st > 0 & ~obj.tripped);
                k = cand(1:min(numel(cand), nTrip - nnz(obj.tripped)));
                obj.st(k) = 0; obj.tStop(k) = t; obj.tripped(k) = true;
                for j = 1:numel(k)
                    obj.startOne(t, true);
                end
            elseif nTrip < nnz(obj.tripped)
                r = find(obj.tripped); obj.tripped(r(1:nnz(obj.tripped) - nTrip)) = false;   % unit back in service
            end
            % ---- run-time bookkeeping and start sequence
            obj.runT = obj.runT + dt * (obj.st == 2);
            starting = obj.st == 1 & t - obj.tSt >= obj.startDelay;
            obj.st(starting) = 2;
            nOn = nnz(obj.st > 0);
            % ---- residual load after the WSE
            dTres = Tev - Tset;
            Qres = obj.cp * mev * max(dTres, 0);
            nNeed = min(obj.nDuty, ceil(Qres / (obj.fracUp * obj.Qnom) - 1e-9));
            nKeep = ceil(Qres / (obj.fracKeep * obj.Qnom) - 1e-9);
            obj.t0 = (obj.t0 + dt) * (nOn == 0 && dTres > obj.dTstart);
            obj.tUp = (obj.tUp + dt) * (nOn >= 1 && nNeed > nOn);
            obj.tDown = (obj.tDown + dt) * (nOn >= 2 && nOn > max(nKeep, 1));
            obj.tOff = (obj.tOff + dt) * (nOn == 1 && dTres < obj.dTstop);
            % ---- decisions
            if nOn == 0 && obj.t0 >= obj.upDelay
                if obj.startOne(t, false), obj.t0 = 0; end
            elseif obj.tUp >= obj.upDelay
                for j = 1:(nNeed - nOn)
                    obj.startOne(t, false);
                end
                obj.tUp = 0;
            elseif obj.tDown >= obj.downDelay
                if obj.stopOne(t), obj.tDown = 0; end
            elseif obj.tOff >= obj.downDelay
                if obj.stopOne(t), obj.tOff = 0; end
            end
            comp = double(obj.st == 2);
            y = [double(obj.st > 0); comp; sum(comp); obj.starts];
        end

        function ok = startOne(obj, t, ignoreLock)
            % start the available unit with the least run time (lockout respected unless ignoreLock); at most nDuty
            % units on for capacity (a trip replacement runs in place of the tripped unit)
            free = find(obj.st == 0 & ~obj.tripped & (ignoreLock | t - obj.tStop >= obj.lockout));
            ok = ~isempty(free) && (ignoreLock || nnz(obj.st > 0) < obj.nDuty);
            if ok
                [~, i] = min(obj.runT(free) + 1e-9 * free); k = free(i);
                obj.st(k) = 1; obj.tSt(k) = t; obj.starts = obj.starts + 1;
            end
        end

        function ok = stopOne(obj, t)
            % stop the running unit with the largest run time among those that have run >= minRun
            run = find(obj.st == 2);
            el = run(t - obj.tSt(run) >= obj.minRun);
            ok = ~isempty(el);
            if ok
                [~, i] = max(obj.runT(el)); k = el(i);
                obj.st(k) = 0; obj.tStop(k) = t;
            end
        end
    end
end
