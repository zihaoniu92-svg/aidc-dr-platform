function WX = load_weather(file, startDate, stopTime)
%LOAD_WEATHER Minute weather table for the model workspace variable WX.
%   WX = load_weather(file, startDate, stopTime)
%     file      minute weather CSV with columns t_year_s (s from 1 January 00:00 local standard time of the
%               year of startDate), T_db_C, T_wb_C, RH_pct, p_Pa and optionally T_ground_C (see data/README.md)
%     startDate simulation origin 'yyyy-mm-dd'; t = 0 of the model is 00:00 local time of this day
%     stopTime  simulation length (s)
%   WX has row vectors t (s from the origin), T_db, T_wb, RH_pct, p_out_Pa and T_ground; the five 1-D lookup
%   tables of the Weather group read them with linear interpolation. The table covers the run with a one-hour
%   margin on both sides. Without a T_ground_C column the ground temperature is 15 degC.
Wt = readtable(platform_path(file));
ws = datetime(startDate, 'InputFormat', 'yyyy-MM-dd');
t0 = seconds(ws - datetime(year(ws), 1, 1));
sel = Wt.t_year_s >= t0 - 3600 & Wt.t_year_s <= t0 + stopTime + 3600;
assert(nnz(sel) > 2 && min(Wt.t_year_s(sel)) <= t0 && max(Wt.t_year_s(sel)) >= t0 + stopTime, ...
    'load_weather: %s does not cover %s plus %g s', file, startDate, stopTime);
WX = struct('t', (Wt.t_year_s(sel) - t0)', 'T_db', Wt.T_db_C(sel)', 'T_wb', Wt.T_wb_C(sel)', ...
    'RH_pct', Wt.RH_pct(sel)', 'p_out_Pa', Wt.p_Pa(sel)');
if ismember('T_ground_C', Wt.Properties.VariableNames)
    WX.T_ground = Wt.T_ground_C(sel)';
else
    WX.T_ground = 0 * WX.t + 15;
end
end
