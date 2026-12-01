function r = platform_root()
%PLATFORM_ROOT Root folder of the repository (the folder that holds setup_platform.m).
%   The functions in src/ resolve every relative data path against this folder, so the repository can be
%   placed anywhere and MATLAB can be started from any current folder.
r = fileparts(fileparts(mfilename('fullpath')));
end
