%RUN_FINALIZE_SEMIREAL_RESULTS Build final semi-real result CSV files.
%
% This script reads the three retained case-level run CSV files and writes
% the active final package files under semireal_final/results. It does not
% fabricate or manually edit numerical values.

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    scriptDir = pwd;
end
cd(scriptDir);

if exist('get_semireal_experiment_config', 'file') ~= 2
    addpath(scriptDir);
end

config = get_semireal_experiment_config();
outDir = fullfile(scriptDir, 'semireal_final', 'results');
if ~isfolder(outDir)
    mkdir(outDir);
end

sceneIds = cellstr(config.sceneIds);
expectedRowsPerScene = sum(config.methodRunCounts);
caseTables = cell(numel(sceneIds), 1);

for i = 1:numel(sceneIds)
    sceneId = sceneIds{i};
    csvPath = fullfile(scriptDir, 'cases', sceneId, 'results', [sceneId '_metrics.csv']);
    if ~isfile(csvPath)
        error('Missing required case-level metrics CSV: %s', csvPath);
    end

    T = readtable(csvPath, 'VariableNamingRule', 'preserve');
    if height(T) ~= expectedRowsPerScene
        error('Unexpected row count in %s: expected %d, found %d.', ...
            csvPath, expectedRowsPerScene, height(T));
    end
    validateRequiredColumns(T, csvPath);
    caseTables{i} = T;
end

runTable = vertcat(caseTables{:});
if height(runTable) ~= config.expectedRunLevelRows
    error('Unexpected merged row count: expected %d, found %d.', ...
        config.expectedRunLevelRows, height(runTable));
end

sceneMethodSummary = summarizeSemireal(runTable, config, true);
acrossSceneSummary = summarizeSemireal(runTable, config, false);

if height(sceneMethodSummary) ~= config.expectedSceneMethodRows
    error('Unexpected scene-method summary row count: expected %d, found %d.', ...
        config.expectedSceneMethodRows, height(sceneMethodSummary));
end
if height(acrossSceneSummary) ~= config.expectedAcrossSceneRows
    error('Unexpected across-scene summary row count: expected %d, found %d.', ...
        config.expectedAcrossSceneRows, height(acrossSceneSummary));
end

writetable(runTable, fullfile(outDir, 'semireal_case_metrics.csv'));
writetable(sceneMethodSummary, fullfile(outDir, 'semireal_summary_by_scene_method.csv'));
writetable(acrossSceneSummary, fullfile(outDir, 'semireal_summary_across_scenes.csv'));

fprintf('Saved %d run-level rows: %s\n', height(runTable), ...
    fullfile(outDir, 'semireal_case_metrics.csv'));
fprintf('Saved %d scene-method summary rows: %s\n', height(sceneMethodSummary), ...
    fullfile(outDir, 'semireal_summary_by_scene_method.csv'));
fprintf('Saved %d across-scene summary rows: %s\n', height(acrossSceneSummary), ...
    fullfile(outDir, 'semireal_summary_across_scenes.csv'));

function validateRequiredColumns(T, csvPath)
requiredColumns = {'scene', 'sceneName', 'method', 'methodName', 'success', ...
    'pathLength', 'avgClearance', 'totalCost', 'totalEvalCost', ...
    'penalizedTotalCost', 'officialRuntime', 'minClearance', 'runtime', ...
    'preprocessTime', 'searchTime', 'postprocessTime', 'runtimeQueryOnly', ...
    'runtimeTotal', 'searchSwitch'};

missing = setdiff(requiredColumns, T.Properties.VariableNames);
if ~isempty(missing)
    error('Missing required column(s) in %s: %s', csvPath, strjoin(missing, ', '));
end
end

function S = summarizeSemireal(T, config, byScene)
methodIds = cellstr(config.methodIds);
sourceMethodIds = cellstr(config.sourceMethodIds);
methodNames = cellstr(config.methodNames);
sceneIds = cellstr(config.sceneIds);
sceneNames = cellstr(config.sceneNames);

if byScene
    variableNames = {'scene', 'sceneName', 'method', 'methodName', ...
        'nRuns', 'nSuccess', 'successRate', ...
        'pathLength_mean_success', 'avgClearance_mean_success', ...
        'minClearance_mean_success', 'totalCost_mean_success', ...
        'totalEvalCost_mean_success', 'searchSwitch_mean_success', ...
        'penalizedTotalCost_mean_all', 'officialRuntime_mean_all', ...
        'runtime_mean_all', 'runtimeTotal_mean_all', ...
        'runtimeQueryOnly_mean_all', 'preprocessTime_mean_all', ...
        'searchTime_mean_all', 'postprocessTime_mean_all'};
else
    variableNames = {'method', 'methodName', ...
        'nRuns', 'nSuccess', 'successRate', ...
        'pathLength_mean_success', 'avgClearance_mean_success', ...
        'minClearance_mean_success', 'totalCost_mean_success', ...
        'totalEvalCost_mean_success', 'searchSwitch_mean_success', ...
        'penalizedTotalCost_mean_all', 'officialRuntime_mean_all', ...
        'runtime_mean_all', 'runtimeTotal_mean_all', ...
        'runtimeQueryOnly_mean_all', 'preprocessTime_mean_all', ...
        'searchTime_mean_all', 'postprocessTime_mean_all'};
end

rows = {};
for m = 1:numel(methodIds)
    if byScene
        for s = 1:numel(sceneIds)
            idx = strcmp(string(T.scene), sceneIds{s}) & ...
                  strcmp(string(T.method), sourceMethodIds{m});
            rows(end + 1, :) = makeSummaryRow(T(idx, :), ...
                methodIds{m}, methodNames{m}, sceneIds{s}, sceneNames{s}, byScene); %#ok<AGROW>
        end
    else
        idx = strcmp(string(T.method), sourceMethodIds{m});
        rows(end + 1, :) = makeSummaryRow(T(idx, :), ...
            methodIds{m}, methodNames{m}, '', '', byScene); %#ok<AGROW>
    end
end

S = cell2table(rows, 'VariableNames', variableNames);
end

function row = makeSummaryRow(Tg, methodId, methodName, sceneId, sceneName, byScene)
if isempty(Tg) || height(Tg) == 0
    error('No rows found for scene="%s", method="%s".', sceneId, methodName);
end

successMask = normalizeSuccess(Tg.success);
nRuns = height(Tg);
nSuccess = sum(successMask);
successRate = nSuccess / nRuns;

metrics = { ...
    nRuns, nSuccess, successRate, ...
    meanColumn(Tg, 'pathLength', successMask), ...
    meanColumn(Tg, 'avgClearance', successMask), ...
    meanColumn(Tg, 'minClearance', successMask), ...
    meanColumn(Tg, 'totalCost', successMask), ...
    meanColumn(Tg, 'totalEvalCost', successMask), ...
    meanColumn(Tg, 'searchSwitch', successMask), ...
    meanColumn(Tg, 'penalizedTotalCost', true(nRuns, 1)), ...
    meanColumn(Tg, 'officialRuntime', true(nRuns, 1)), ...
    meanColumn(Tg, 'runtime', true(nRuns, 1)), ...
    meanColumn(Tg, 'runtimeTotal', true(nRuns, 1)), ...
    meanColumn(Tg, 'runtimeQueryOnly', true(nRuns, 1)), ...
    meanColumn(Tg, 'preprocessTime', true(nRuns, 1)), ...
    meanColumn(Tg, 'searchTime', true(nRuns, 1)), ...
    meanColumn(Tg, 'postprocessTime', true(nRuns, 1))};

if byScene
    row = [{sceneId, sceneName, methodId, methodName}, metrics];
else
    row = [{methodId, methodName}, metrics];
end
end

function mask = normalizeSuccess(values)
if isnumeric(values) || islogical(values)
    mask = values ~= 0;
elseif iscell(values)
    mask = strcmpi(strtrim(values), 'true') | strcmp(strtrim(values), '1') | ...
           strcmpi(strtrim(values), 'yes');
else
    textValues = strtrim(cellstr(string(values)));
    mask = strcmpi(textValues, 'true') | strcmp(textValues, '1') | ...
           strcmpi(textValues, 'yes');
end
mask = mask(:);
end

function m = meanColumn(T, columnName, mask)
values = T.(columnName);
if isnumeric(values) || islogical(values)
    numericValues = double(values);
else
    numericValues = str2double(cellstr(string(values)));
end

selected = numericValues(mask);
selected = selected(isfinite(selected));
if isempty(selected)
    m = NaN;
else
    m = mean(selected);
end
end
