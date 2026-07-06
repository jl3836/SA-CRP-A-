function [metricsTable, figurePaths] = run_semireal_candidate_trial(candidate, makeFigures, config)
%RUN_SEMIREAL_CANDIDATE_TRIAL Select, run, and archive one semireal candidate.
%
% Usage:
%   run_semireal_candidate_trial('lujiazui')
%   run_semireal_candidate_trial('shenzhen_oct')
%   run_semireal_candidate_trial('suzhou_jinji_west')
%
% The normal semireal outputs are refreshed under 03_semireal_city_cases/workspace.
% Copies are archived under cases/<id>/results and cases/<id>/figures.

if nargin < 1 || isempty(candidate)
    candidate = 1;
end
if nargin < 2 || isempty(makeFigures)
    makeFigures = true;
end

projectRoot = semireal_project_root();
addpath(fullfile(projectRoot, '03_semireal_city_cases'));
addpath(fullfile(projectRoot, '03_semireal_city_cases', 'scripts'));
if nargin < 3 || isempty(config)
    config = get_semireal_experiment_config();
end

[~, candidateId] = use_semireal_candidate(candidate, config);
[metricsTable, figurePaths] = run_semireal_case(makeFigures, candidateId, config);

workspaceRoot = fullfile(projectRoot, '03_semireal_city_cases', 'workspace');
resultsRoot = fullfile(workspaceRoot, 'results');
figRoot = fullfile(workspaceRoot, 'figures');
caseRoot = fullfile(projectRoot, '03_semireal_city_cases', 'cases', candidateId);
trialResultsDir = fullfile(caseRoot, 'results');
trialFigDir = fullfile(caseRoot, 'figures');
if ~exist(trialResultsDir, 'dir'), mkdir(trialResultsDir); end
if ~exist(trialFigDir, 'dir'), mkdir(trialFigDir); end

writetable(metricsTable, fullfile(trialResultsDir, [candidateId '_metrics.csv']));

pathsFile = fullfile(resultsRoot, 'semireal_case_paths.mat');
if exist(pathsFile, 'file')
    copyfile(pathsFile, fullfile(trialResultsDir, [candidateId '_paths.mat']), 'f');
end

caseFile = fullfile(workspaceRoot, 'data', 'semireal_urban_case.mat');
if exist(caseFile, 'file')
    copyfile(caseFile, fullfile(caseRoot, 'data', 'semireal_urban_case.mat'), 'f');
end

if makeFigures
    for i = 1:numel(figurePaths)
        if exist(figurePaths{i}, 'file')
            [~, name, ext] = fileparts(figurePaths{i});
            copyfile(figurePaths{i}, fullfile(trialFigDir, [name ext]), 'f');
        end
    end
end

fprintf('\nArchived candidate trial outputs:\n');
fprintf('  results: %s\n', trialResultsDir);
fprintf('  figures: %s\n', trialFigDir);
end

function projectRoot = semireal_project_root()
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
end
