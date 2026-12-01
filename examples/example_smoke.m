%EXAMPLE_SMOKE Ten-minute check that the model runs and reproduces the reference log.
%   Runs the default scenario of run_platform (Tokyo, 6 June 2022, 600 s, strategy R1) and compares the
%   minute log with tests/reference/smoke_600s_plantlog.csv. Takes about one minute plus model loading.
%   Results are identical to the written precision with MATLAB R2026a on Windows; other releases or
%   platforms may differ at round-off level, which the tolerance below allows.

root = fileparts(fileparts(mfilename('fullpath')));
addpath(root);
out = run_platform('Name', 'smoke');

ref = readtable(fullfile(root, 'tests', 'reference', 'smoke_600s_plantlog.csv'));
A = out.log{:, :};
R = ref{:, :};
assert(isequal(size(A), size(R)), 'example_smoke: %d x %d log, reference %d x %d', size(A), size(R));
both = ~isnan(A) & ~isnan(R);
assert(isequal(isnan(A), isnan(R)), 'example_smoke: NaN pattern differs from the reference');
rel = abs(A(both) - R(both)) ./ max(abs(R(both)), 1);
fprintf('example_smoke: max relative difference to the reference %.2e\n', max(rel));
if max(rel) < 1e-6
    disp('example_smoke: PASS');
else
    warning('example_smoke: results differ from the reference by more than 1e-6 (relative)');
end
