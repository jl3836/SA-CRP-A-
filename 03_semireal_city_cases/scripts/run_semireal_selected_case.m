%RUN_SEMIREAL_SELECTED_CASE Manual runner for one semireal urban scene.
%
% Change sceneSwitch to choose the scene, then press Run in MATLAB.
%
%   'lujiazui'            Shanghai Lujiazui, 148 buildings
%   'shenzhen_oct'        Shenzhen OCT, 233 buildings
%   'suzhou_jinji_west'   Suzhou Jinji Lake West, 267 buildings

sceneSwitch = 'suzhou_jinji_west';
makeFigures = true;
archiveToCaseFolder = true;

projectRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
addpath(fullfile(projectRoot, '03_semireal_city_cases'));
addpath(fullfile(projectRoot, '03_semireal_city_cases', 'scripts'));

config = get_semireal_experiment_config();
validScenes = cellstr(config.sceneIds);
if ~any(strcmp(sceneSwitch, validScenes))
    error('Unknown sceneSwitch: %s. Valid scenes: %s', ...
        sceneSwitch, strjoin(validScenes, ', '));
end

if archiveToCaseFolder
    run_semireal_candidate_trial(sceneSwitch, makeFigures, config);
else
    run_semireal_case(makeFigures, sceneSwitch, config);
end
