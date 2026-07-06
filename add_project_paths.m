function addedPaths = add_project_paths(moduleName)
%ADD_PROJECT_PATHS Add project paths without cross-module shadowing.
%   add_project_paths() adds only the project root and shared/common folders.
%   add_project_paths(moduleName) additionally adds the specified module
%   folder recursively and removes other known module folders from the path.

rootDir = fileparts(mfilename('fullpath'));

knownModules = { ...
    '01_main_astar_family', ...
    '02_cross_family_comparison', ...
    '03_semireal_city_cases', ...
    '04_ablation_study', ...
    '05_state_augmentation_diagnostic', ...
    '06_parameter_sensitivity', ...
    '07_continuous_reference_interface'};

if nargin < 1
    moduleName = '';
end
if isstring(moduleName)
    moduleName = char(moduleName);
end

% Remove all known module folders first to avoid cross-module shadowing.
for i = 1:numel(knownModules)
    moduleDir = fullfile(rootDir, knownModules{i});
    if isfolder(moduleDir)
        safe_remove_genpath(moduleDir);
    end
end

addedPaths = {};
addedPaths = add_path_if_needed(rootDir, addedPaths);

sharedCandidates = {'shared', 'common', 'utils'};
for i = 1:numel(sharedCandidates)
    sharedDir = fullfile(rootDir, sharedCandidates{i});
    if isfolder(sharedDir)
        addedPaths = add_genpath_if_needed(sharedDir, addedPaths);
    end
end

if isempty(moduleName)
    warning(['Only the project root and shared/common folders were added. ', ...
        'For experiment reruns, call add_project_paths(''module_name'') ', ...
        'or run the entry script from its own module directory.']);
    return;
end

if ~ischar(moduleName)
    error('Module name must be a character vector or string scalar.');
end

if ~any(strcmp(moduleName, knownModules))
    error('Unknown module folder: %s', moduleName);
end

moduleDir = fullfile(rootDir, moduleName);
if ~isfolder(moduleDir)
    error('Unknown module folder: %s', moduleName);
end

addedPaths = add_genpath_if_needed(moduleDir, addedPaths);
fprintf('Added project paths for module: %s\n', moduleName);
end

function addedPaths = add_genpath_if_needed(folderPath, addedPaths)
pathsToAdd = strsplit(genpath(folderPath), pathsep);
for k = 1:numel(pathsToAdd)
    p = pathsToAdd{k};
    if ~isempty(p)
        addedPaths = add_path_if_needed(p, addedPaths);
    end
end
end

function addedPaths = add_path_if_needed(folderPath, addedPaths)
if ~is_path_on_matlab_path(folderPath)
    addpath(folderPath);
    addedPaths{end+1, 1} = folderPath; %#ok<AGROW>
end
end

function safe_remove_genpath(folderPath)
pathsToRemove = strsplit(genpath(folderPath), pathsep);
for k = 1:numel(pathsToRemove)
    p = pathsToRemove{k};
    if ~isempty(p) && is_path_on_matlab_path(p)
        rmpath(p);
    end
end
end

function tf = is_path_on_matlab_path(folderPath)
currentPaths = strsplit(path, pathsep);
if ispc
    tf = any(strcmpi(currentPaths, folderPath));
else
    tf = any(strcmp(currentPaths, folderPath));
end
end
