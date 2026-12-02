function out = run_platform(varargin)
%RUN_PLATFORM Run the AI data-centre platform model for one scenario and write its minute log.
%   out = run_platform('Name', value, ...)
%
%   Options (the defaults reproduce the 600 s smoke check of examples/example_smoke.m):
%     'Name'          case name; outputs go to results/<Name>/                         'smoke'
%     'StartDate'     simulation origin 'yyyy-mm-dd', t = 0 at 00:00 local time (JST)   '2022-06-06'
%     'StopTime'      simulation length (s)                                             600
%     'WeatherFile'   minute weather CSV (format in data/README.md)                     'data/weather/tokyo_2022-06-01_2022-07-10.csv'
%     'JobsFile'      job table CSV                                                     'data/jobs/example/jobs.csv'
%     'ActivityFile'  GPU activity multiplier per 60 s step ('' = none)                 'data/jobs/example/activity_profile.csv'
%     'WarmupDays'    scheduler warm-up simulated before t = 0 (days)                   1
%     'EventsFile'    demand-response events JSON ('' = no events)                      'data/events/smoke_2022-06-08.json'
%     'Strategy'      demand-response strategy 'R0' | 'R1' | 'R2' | 'R3'                'R1'
%     'RelTol'        solver relative tolerance                                         1e-3
%     'OutputDir'     output folder (relative paths are taken from the repository root) 'results/<Name>'
%
%   Relative file paths are resolved against the repository root, so MATLAB may be in any current folder.
%   The model file is not modified: weather and file parameters are passed through a Simulink.SimulationInput.
%
%   Outputs written to OutputDir:
%     plantlog.csv    one row per 60 s: t_s and the 227 logged signals (names and units in docs/plantlog_columns.csv)
%     job_starts.csv  start and end time of every job (uid, start_s, end_s)
%     meta.json       options, MATLAB release and run time
%   out.log is the same minute log as a table; out.files lists the written files.
%
%   Example: out = run_platform('Name', 'R1_c25', 'StartDate', '2022-06-06', 'StopTime', 26*86400, ...
%                'EventsFile', 'data/events/tokyo2022_consecutive_c25.json', 'Strategy', 'R1');

o = inputParser;
o.addParameter('Name', 'smoke', @(x) ischar(x) || isstring(x));
o.addParameter('StartDate', '2022-06-06', @(x) ischar(x) || isstring(x));
o.addParameter('StopTime', 600, @(x) isnumeric(x) && isscalar(x) && x > 0);
o.addParameter('WeatherFile', 'data/weather/tokyo_2022-06-01_2022-07-10.csv');
o.addParameter('JobsFile', 'data/jobs/example/jobs.csv');
o.addParameter('ActivityFile', 'data/jobs/example/activity_profile.csv');
o.addParameter('WarmupDays', 1, @(x) isnumeric(x) && isscalar(x) && x >= 0);
o.addParameter('EventsFile', 'data/events/smoke_2022-06-08.json');
o.addParameter('Strategy', 'R1', @(x) any(strcmp(x, {'R0', 'R1', 'R2', 'R3'})));
o.addParameter('RelTol', 1e-3, @(x) isnumeric(x) && isscalar(x) && x > 0);
o.addParameter('OutputDir', '');
o.parse(varargin{:});
S = o.Results;
S.Name = char(S.Name); S.StartDate = char(S.StartDate);
if isempty(S.OutputDir), S.OutputDir = fullfile('results', S.Name); end

setup_platform();
root = platform_root();
outDir = platform_path(char(S.OutputDir));
if ~isfolder(outDir), mkdir(outDir); end

% Build artefacts (slprj, .slxc) go to results/cache, not to the current folder.
cfg = Simulink.fileGenControl('getConfig');
restoreCfg = onCleanup(@() Simulink.fileGenControl('setConfig', 'config', cfg));
cache = fullfile(root, 'results', 'cache');
Simulink.fileGenControl('set', 'CacheFolder', cache, 'CodeGenFolder', cache, 'createDir', true);

% Demand-response events: the file's origin must be the simulation start date.
ev = platform_path(S.EventsFile);
if isempty(ev)
    ev = fullfile(outDir, 'events_none.json');
    E = struct('format', 'dr_events_v1', 'simOrigin', [S.StartDate 'T00:00:00+09:00'], 'events', {{}});
    fid = fopen(ev, 'w'); fwrite(fid, jsonencode(E)); fclose(fid);
end
E = jsondecode(fileread(ev));
assert(strncmp(E.simOrigin, S.StartDate, 10), ...
    'run_platform: the events file starts on %s, the simulation on %s', E.simOrigin(1:10), S.StartDate);

mdl = 'dc_platform_liquid';
load_system(fullfile(root, 'model', [mdl '.slx']));
closeModel = onCleanup(@() close_system(mdl, 0));
names = getVariable(get_param(mdl, 'ModelWorkspace'), 'logNames');
itBlk = sysblock(mdl, 'ITCluster');
drBlk = sysblock(mdl, 'DRController');

in = Simulink.SimulationInput(mdl);
in = in.setModelParameter('StopTime', num2str(S.StopTime), 'RelTol', num2str(S.RelTol));
in = in.setVariable('WX', load_weather(S.WeatherFile, S.StartDate, S.StopTime), 'Workspace', mdl);
in = in.setBlockParameter(itBlk, 'jobsFile', platform_path(S.JobsFile));
in = in.setBlockParameter(itBlk, 'activityFile', platform_path(S.ActivityFile));
in = in.setBlockParameter(itBlk, 'warmup_s', num2str(S.WarmupDays * 86400));
in = in.setBlockParameter(itBlk, 'jobLogFile', fullfile(outDir, 'job_starts.csv'));
in = in.setBlockParameter(drBlk, 'eventsFile', ev);
in = in.setBlockParameter(drBlk, 'strategy', S.Strategy);

fprintf('run_platform: %s, %s + %g s, strategy %s\n', S.Name, S.StartDate, S.StopTime, S.Strategy);
t0 = tic;
so = sim(in);
wall = toc(t0);

L = so.plantlog;
T = array2table([L.time, L.signals.values], 'VariableNames', [{'t_s'}, names(:)']);
files = struct('plantlog', fullfile(outDir, 'plantlog.csv'), 'job_starts', fullfile(outDir, 'job_starts.csv'), ...
    'meta', fullfile(outDir, 'meta.json'));
writetable(T, files.plantlog);
meta = S;
meta.EventsFile = strrep(erase(ev, [root filesep]), '\', '/');
meta.OutputDir = strrep(char(S.OutputDir), '\', '/');
meta.matlab = version;
meta.wall_s = wall;
meta.rows = height(T);
meta.created = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
fid = fopen(files.meta, 'w'); fwrite(fid, jsonencode(meta, 'PrettyPrint', true)); fclose(fid);
fprintf('run_platform: %d rows x %d signals in %.0f s -> %s\n', height(T), width(T) - 1, wall, outDir);
out = struct('log', T, 'files', files, 'options', S, 'wall_s', wall);
end

function b = sysblock(mdl, cls)
% the MATLAB System block of a given class (one per model)
b = find_system(mdl, 'LookUnderMasks', 'all', 'FollowLinks', 'on', 'BlockType', 'MATLABSystem', 'System', cls);
assert(numel(b) == 1, 'run_platform: expected one %s block in %s', cls, mdl);
b = b{1};
end
