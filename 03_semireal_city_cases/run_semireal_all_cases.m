clear; clc;

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    scriptDir = pwd;
end
cd(scriptDir);

addpath(scriptDir);
addpath(fullfile(scriptDir, 'scripts'));

config = get_semireal_experiment_config();
sceneIds = cellstr(config.sceneIds);
makeFigures = true;

fprintf('=== Full semireal rerun ===\n');
fprintf('Scenes: %s\n', strjoin(sceneIds, ', '));
fprintf('Per scene run counts:\n');
for m = 1:numel(config.methodNames)
    fprintf('  %s x%d\n', config.methodNames(m), config.methodRunCounts(m));
end
fprintf('Expected final run-level rows: %d\n', config.expectedRunLevelRows);

for i = 1:numel(sceneIds)
    fprintf('\n--- Running scene %d/%d: %s ---\n', i, numel(sceneIds), sceneIds{i});
    % run_semireal_case expands methods and runId values from the shared config.
    run_semireal_candidate_trial(sceneIds{i}, makeFigures, config);
end

fprintf('\nAll semireal scenes completed. Run run_finalize_semireal_results.m next.\n');
