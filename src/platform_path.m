function f = platform_path(f)
%PLATFORM_PATH Resolve a file path given relative to the repository root.
%   f = platform_path('data/jobs/p2_dr/jobs.csv') returns the full path inside the repository.
%   Empty values and absolute paths (drive letter, leading slash or UNC path) are returned unchanged.
if isstring(f), f = char(f); end
if isempty(f) || ~isempty(regexp(f, '^([A-Za-z]:[\\/]|[\\/])', 'once'))
    return;
end
f = fullfile(platform_root(), f);
end
