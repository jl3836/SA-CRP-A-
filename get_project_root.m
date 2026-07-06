function rootDir = get_project_root()
%GET_PROJECT_ROOT Return the repository root for this MATLAB code package.
%
% This helper lives in the path/ project root, so its own file location is the
% root directory. Submodule scripts can call addpath(rootDir) first or use
% fileparts to reach this helper before calling it.

rootDir = fileparts(mfilename('fullpath'));
if isempty(rootDir)
    rootDir = pwd;
end
end
