%EXAMPLE_COLDSNAP_2018 Demand response during the January 2018 Tokyo cold snap.
%   Evening events (17:00-20:00) on 22-26 January 2018 with a commitment of 393 kW, strategy R1, on the
%   example job table. The run starts on 1 January 2018 (the origin of the events file) and ends on 27 January
%   (26 days); the two February events of the same file lie after the end of the run. The example job table
%   covers 32 days, so runs on it should not be longer than that.
%   Run time: about half an hour to an hour on a desktop PC (see README.md).

root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
r1 = run_platform('Name', 'coldsnap2018_R1_393kW', 'Strategy', 'R1', ...
    'StartDate', '2018-01-01', 'StopTime', 26 * 86400, ...
    'WeatherFile', 'data/weather/tokyo_2018-01-01_2018-02-10.csv', ...
    'EventsFile', 'data/events/tokyo2018_cold_wave_c25.json');
plot_run(r1.files.plantlog);
