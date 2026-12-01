classdef WSEEnable < matlab.System
% Chilled-water WSE enable on the PREDICTED cooling-water temperature ; disable on the
% ACTUAL temperature difference only.
%
% Inputs (one vector): u = [T_hot_in; T_wb; T_cws]
%   T_hot_in : hot-side inlet of the WSE (air: chilled-water return; liquid: chilled-water WSE inlet), degC
%   T_wb     : outdoor wet bulb, degC
%   T_cws    : actual tower leaving water, degC
% Output: y = [cmd; dT_pred; dT_act]   cmd in {0, 1}; the valve ramp (300 s) is applied downstream.
%
%   on  : dT_pred = T_hot_in - (T_wb + approach_tower + approach_hx) >= dT_on, sustained persist_s
%   off : dT_act = T_hot_in - T_cws < dT_off (i.e. T_cws > T_hot_in - dT_off), sustained persist_s. An earlier second
%         condition (prediction no longer holds, dT_pred < dT_on) is not used - while the WSE still
%         removes heat it stays open, and the chillers cover what is left (load-based staging, ChillerStaging)
%   minimum on / off times min_on_s / min_off_s.
% Enabling on the ACTUAL tower water fails while the tower is held at the 22 degC condenser floor:
% the WSE could never open. The enable rule on the predicted temperature follows
% Taylor (2012).

    properties (Nontunable)
        Ts = 60; dTon = 1.0; dToff = 0.3; apprTower = 4; apprHx = 4;
        persist = 600; minOn = 1200; minOff = 1200; init = 0;
    end

    properties (Access = private)
        on; tSwitch; tOnCond; tOffCond; tLast; y
    end

    methods
        function obj = WSEEnable(varargin)
            setProperties(obj, nargin, varargin{:});
        end
    end

    methods (Access = protected)
        function setupImpl(obj)
            obj.on = obj.init > 0.5; obj.tSwitch = -1e9; obj.tOnCond = 0; obj.tOffCond = 0; obj.tLast = -1;
            obj.y = [double(obj.on); 0; 0];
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
        function sz = getOutputSizeImpl(~),     sz = [3, 1]; end
        function dt = getOutputDataTypeImpl(~), dt = 'double'; end
        function c = isOutputComplexImpl(~),    c = false; end
        function f = isOutputFixedSizeImpl(~),  f = true; end
    end

    methods
        function y = stepAt(obj, t, u)
            Th = u(1); Twb = u(2); Tcw = u(3);
            dTp = Th - (Twb + obj.apprTower + obj.apprHx);
            dTa = Th - Tcw;
            if ~obj.on
                if dTp >= obj.dTon, obj.tOnCond = obj.tOnCond + obj.Ts; else, obj.tOnCond = 0; end
                if obj.tOnCond >= obj.persist && t - obj.tSwitch >= obj.minOff
                    obj.on = true; obj.tSwitch = t; obj.tOnCond = 0; obj.tOffCond = 0;
                end
            else
                if dTa < obj.dToff, obj.tOffCond = obj.tOffCond + obj.Ts; else, obj.tOffCond = 0; end
                if obj.tOffCond >= obj.persist && t - obj.tSwitch >= obj.minOn
                    obj.on = false; obj.tSwitch = t; obj.tOnCond = 0; obj.tOffCond = 0;
                end
            end
            y = [double(obj.on); dTp; dTa];
        end

        function reset0(obj)
            obj.setupImpl();
        end
    end
end
