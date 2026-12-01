%EXAMPLE_HEATWAVE_2022 Demand response during the June 2022 Tokyo supply-tightness advisory.
%   Four 3-h events (15:00-18:00, 27-30 June 2022) with a commitment of 393 kW, run without response (R0) and
%   with the IT power budget (R1) on the example job table. The run starts on 6 June so that the settlement
%   baseline has three weeks of meter history, and ends on 2 July (26 days).
%   Run time: about half an hour to an hour per case on a desktop PC (see README.md); the two cases are
%   independent and can be run in parallel MATLAB sessions.

root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
common = {'StartDate', '2022-06-06', 'StopTime', 26 * 86400, ...
    'WeatherFile', 'data/weather/tokyo_2022-06-01_2022-07-10.csv', ...
    'EventsFile', 'data/events/tokyo2022_consecutive_c25.json'};
r0 = run_platform('Name', 'heatwave2022_R0', 'Strategy', 'R0', common{:});
r1 = run_platform('Name', 'heatwave2022_R1_393kW', 'Strategy', 'R1', common{:});

% physical reduction: event-mean meter power of R0 minus R1 for each event
E = jsondecode(fileread(fullfile(root, 'data', 'events', 'tokyo2022_consecutive_c25.json')));
for k = 1:numel(E.events)
    e = E.events(k);
    in = r0.log.t_s >= e.start_s & r0.log.t_s < e.end_s;
    fprintf('%s: R0 %.0f kW, R1 %.0f kW, physical reduction %.0f kW (commitment %.0f kW)\n', ...
        e.start_t(1:16), mean(r0.log.P_DC_kW(in)), mean(r1.log.P_DC_kW(in)), ...
        mean(r0.log.P_DC_kW(in)) - mean(r1.log.P_DC_kW(in)), e.commitment_kW);
end
plot_run(r1.files.plantlog);
