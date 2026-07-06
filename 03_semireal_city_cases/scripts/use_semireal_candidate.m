function [candidateFile, candidateId] = use_semireal_candidate(candidate, config)
%USE_SEMIREAL_CANDIDATE Select one downloaded semireal candidate GeoJSON.
%
% Usage:
%   use_semireal_candidate(1)
%   use_semireal_candidate('lujiazui')
%   use_semireal_candidate('shenzhen_oct')
%   use_semireal_candidate('suzhou_jinji_west')
%   use_semireal_candidate('list')
%
% The selected file is copied to 03_semireal_city_cases/workspace/data/buildings.geojson. The next
% run_semireal_case call will rebuild semireal_urban_case.mat if needed.

projectRoot = semireal_project_root();
addpath(fullfile(projectRoot, '03_semireal_city_cases'));
dataDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'data');
casesDir = fullfile(projectRoot, '03_semireal_city_cases', 'cases');
if ~exist(dataDir, 'dir'), mkdir(dataDir); end

if nargin < 2 || isempty(config)
    config = get_semireal_experiment_config();
end
candidateIds = cellstr(config.sceneIds(:));

if nargin < 1 || isempty(candidate)
    candidate = 'list';
end

if ischar(candidate) || isstring(candidate)
    candidate = char(candidate);
    if strcmpi(candidate, 'list')
        fprintf('Available semireal candidates:\n');
        for i = 1:numel(candidateIds)
            fprintf('  %d: %s\n', i, candidateIds{i});
        end
        candidateFile = '';
        candidateId = '';
        return;
    end
    idx = find(strcmp(candidateIds, candidate), 1);
    if isempty(idx)
        error('Unknown semireal candidate: %s. Run use_semireal_candidate(''list'') to see options.', candidate);
    end
else
    idx = double(candidate);
    if ~isscalar(idx) || idx < 1 || idx > numel(candidateIds) || idx ~= round(idx)
        error('Candidate index must be an integer from 1 to %d.', numel(candidateIds));
    end
end

candidateId = candidateIds{idx};
candidateFile = fullfile(casesDir, candidateId, 'data', 'buildings.geojson');
if ~exist(candidateFile, 'file')
    error('Candidate file does not exist: %s', candidateFile);
end

targetFile = fullfile(dataDir, 'buildings.geojson');
copyfile(candidateFile, targetFile, 'f');

% Refresh the timestamp so run_semireal_case notices that the map source
% changed even if the copied file preserved its original timestamp.
txt = fileread(targetFile);
fid = fopen(targetFile, 'w');
if fid < 0
    error('Could not refresh timestamp for %s', targetFile);
end
cleanup = onCleanup(@() fclose(fid));
fwrite(fid, txt, 'char');
clear cleanup;

activeMapFile = fullfile(dataDir, 'active_map_id.txt');
fid = fopen(activeMapFile, 'w');
if fid < 0
    error('Could not write active map marker: %s', activeMapFile);
end
cleanup = onCleanup(@() fclose(fid));
fprintf(fid, '%s\n', candidateId);

fprintf('Selected semireal candidate %d/%d: %s\n', idx, numel(candidateIds), candidateId);
fprintf('Copied to: %s\n', targetFile);
fprintf('Next run will rebuild the semireal map from this GeoJSON.\n');
end

function projectRoot = semireal_project_root()
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
end
