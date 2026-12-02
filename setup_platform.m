function setup_platform()
%SETUP_PLATFORM Prepare MATLAB for the AI data-centre platform model.
%   Run once per MATLAB session (run_platform calls it as well). It
%     * adds src/ (MATLAB System classes and helpers) and model/ to the MATLAB path,
%     * checks that Simulink, Simscape and Simscape Fluids are installed,
%     * unpacks the example job table data/jobs/example/jobs.csv.gz on first use.
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'), fullfile(root, 'model'));

v = ver;
need = {'Simulink', 'Simscape', 'Simscape Fluids'};
miss = need(~ismember(need, {v.Name}));
if ~isempty(miss)
    error('setup_platform: required product(s) not installed: %s', strjoin(miss, ', '));
end
if isMATLABReleaseOlderThan('R2026a')
    warning('setup_platform: the model was saved in MATLAB R2026a and may not open in older releases.');
end

gz = dir(fullfile(root, 'data', 'jobs', '**', '*.csv.gz'));
for i = 1:numel(gz)
    csv = fullfile(gz(i).folder, erase(gz(i).name, '.gz'));
    if ~isfile(csv)
        fprintf('setup_platform: unpacking %s\n', erase(csv, [root filesep]));
        gunzip(fullfile(gz(i).folder, gz(i).name), gz(i).folder);
    end
end
end
