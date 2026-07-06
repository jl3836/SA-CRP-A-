function [metricsTable, figurePaths] = run_semireal_case(makeFigures, mapChoice, config)
%RUN_SEMIREAL_CASE Run the semireal external-validity UAV case study.
%
% This is a single case study, not a rerun of the low/medium/high statistical
% benchmark. It writes only under 03_semireal_city_cases/workspace/results and
% 03_semireal_city_cases/workspace/figures.

% -------------------------------------------------------------------------
% Scene switch for manual runs. Change only this line when opening this file
% and pressing Run in MATLAB.
%
%   'lujiazui'            Shanghai Lujiazui, 148 buildings
%   'shenzhen_oct'        Shenzhen OCT, 233 buildings
%   'suzhou_jinji_west'   Suzhou Jinji Lake West, 267 buildings
%
sceneSwitch = 'suzhou_jinji_west';
makeFiguresSwitch = true;
% -------------------------------------------------------------------------

if nargin < 1
    makeFigures = makeFiguresSwitch;
    mapChoice = sceneSwitch;
elseif nargin < 2
    mapChoice = sceneSwitch;
    if (ischar(makeFigures) || isstring(makeFigures)) || ...
            (isnumeric(makeFigures) && isscalar(makeFigures) && ~ismember(double(makeFigures), [0 1]))
        mapChoice = makeFigures;
        makeFigures = makeFiguresSwitch;
    end
end

if isempty(makeFigures)
    makeFigures = makeFiguresSwitch;
end
if isempty(mapChoice)
    mapChoice = sceneSwitch;
end
figurePaths = {};

projectRoot = semireal_project_root();
addpath(fullfile(projectRoot, '03_semireal_city_cases'));
addpath(fullfile(projectRoot, '02_cross_family_comparison'));
addpath(fileparts(mfilename('fullpath')));
if nargin < 3 || isempty(config)
    config = get_semireal_experiment_config();
end

[selectedMapId, selectedMapFile, listedOnly] = activate_semireal_map(projectRoot, mapChoice, config);
if listedOnly
    metricsTable = table();
    return;
end

dataDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'data');
caseFile = fullfile(dataDir, 'semireal_urban_case.mat');
if ~exist(caseFile, 'file') || semireal_case_needs_rebuild(caseFile)
    build_semireal_urban_case();
end

S = load(caseFile, 'occGrid', 'buildingFootprints', 'buildingHeights', ...
    'start', 'goal', 'mapMeta');
occ = S.occGrid;
buildingFootprints = S.buildingFootprints;
buildingHeights = S.buildingHeights;
startPt = S.start;
goalPt = S.goal;
mapMeta = S.mapMeta;

outDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'results');
if ~exist(outDir, 'dir'), mkdir(outDir); end
resultsFile = fullfile(outDir, 'semireal_case_metrics.csv');
pathsFile = fullfile(outDir, 'semireal_case_paths.mat');

params = get_compare_params_cross_family('high', 'quick', 'normal');
params.caseName = ['semireal_urban_case_' selectedMapId];
params.semirealMapId = selectedMapId;
params.semirealMapFile = selectedMapFile;
params.densityLevel = 'semireal';
params.mapSize = size(occ);
params.mapSizeMeters = mapMeta.mapSizeMeters;
params.resolution = mapMeta.resolution;
params.startPt = startPt;
params.goalPt = goalPt;
params.startPtMeters = params.resolution .* startPt;
params.goalPtMeters = params.resolution .* goalPt;
params.riskSearchRadiusMeters = 35.0;
params.riskSearchRadius = max(2, round(params.riskSearchRadiusMeters / params.resolution));
params.maxSenseDist = 45.0;
params.useHardMinObstacleDistance = false;
params.hardMinObstacleDistanceMeters = 0;
params.clearanceField = precompute_clearance_field_cmp(occ, params);

% Match the shared semireal protocol. Stochastic methods get their run counts
% from get_semireal_experiment_config().
params.stochasticRandomRuns = max(config.methodRunCounts);
params.stochasticPopulationSize = max(params.stochasticPopulationSize, 26);
params.stochasticMaxIterations = max(params.stochasticMaxIterations, 34);
params.stochasticNumWaypoints = max(params.stochasticNumWaypoints, 6);
params.maxIterations = max(params.maxIterations, 900000);

% Dense real footprints need a slightly richer ACO roadmap than the quick preset.
params.acoRoadmapSampleCount = max(params.acoRoadmapSampleCount, 760);
params.acoRoadmapK = max(params.acoRoadmapK, 18);
params.acoRoadmapMaxEdgeLenMeters = min(params.acoRoadmapMaxEdgeLenMeters, 165);
params.acoRoadmapLinePadMeters = max(params.acoRoadmapLinePadMeters, 190);
params.acoRoadmapZPadMeters = max(params.acoRoadmapZPadMeters, 130);

semirealSeed = 731003;
rng(semirealSeed, 'twister');

methodList = cellstr(config.sourceMethodIds);
pathStore = struct();
rawPathStore = struct();
statsStore = struct();
metricStore = struct();
pathRunStore = struct();
rawPathRunStore = struct();
statsRunStore = struct();
metricRunStore = struct();
representativeRows = false(0, 1);

rows = cell(0, 17);
rowIdx = 0;
fprintf('\n=== Semireal Urban Case Study ===\n');
fprintf('Case file: %s\n', caseFile);
fprintf('Methods: %s\n', strjoin(cellstr(config.methodNames), ', '));
fprintf('Runs per scene:\n');
for iRunCfg = 1:numel(config.methodNames)
    fprintf('  %s x%d\n', config.methodNames(iRunCfg), config.methodRunCounts(iRunCfg));
end

for m = 1:numel(methodList)
    methodName = methodList{m};
    safeName = sanitize_method_name(methodName);
    nRandomRuns = get_semireal_random_run_count(methodName, config);
    bestPenalizedCost = Inf;
    bestRowIdx = NaN;
    bestPathRaw = [];
    bestPathPost = [];
    bestStats = struct();
    bestMetrics = struct();

    for randomRunId = 1:nRandomRuns
        if nRandomRuns > 1
            runSeed = semirealSeed + 100000 * randomRunId + 997 * m;
            fprintf('  -> %-18s run=%02d', methodName, randomRunId);
        else
            runSeed = semirealSeed + 1000 * m;
            fprintf('  -> %-18s', methodName);
        end
        rng(runSeed, 'twister');
        drawnow;

        params.randomRunId = randomRunId;
        params.randomRunSeed = runSeed;
        paramsRun = params;
        paramsRun.randomRunId = randomRunId;
        paramsRun.randomRunSeed = runSeed;
        [paramsRun, methodPreprocessTime] = prepare_semireal_method_preprocess(methodName, occ, startPt, goalPt, paramsRun);

        tSearch = tic;
        [pathRaw, okSearch, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, paramsRun);
        searchElapsed = toc(tSearch);
        stats = finalize_semireal_search_timing(stats, methodPreprocessTime, searchElapsed);
        stats.randomRunId = randomRunId;
        stats.randomRunSeed = runSeed;

        [metrics, pathPost, success, stats] = collect_semireal_metrics(occ, pathRaw, okSearch, stats, paramsRun, methodName);
        metrics.randomRunId = randomRunId;
        metrics.randomRunSeed = runSeed;

        rowIdx = rowIdx + 1;
        rows(rowIdx,:) = make_metric_row(methodName, randomRunId, nRandomRuns, success, metrics, stats, paramsRun);
        representativeRows(rowIdx, 1) = false;

        runSafeName = make_run_field_name(safeName, randomRunId, nRandomRuns);
        rawPathRunStore.(runSafeName) = pathRaw;
        pathRunStore.(runSafeName) = pathPost;
        statsRunStore.(runSafeName) = stats;
        metricRunStore.(runSafeName) = metrics;

        penalizedCost = get_penalized_cost(success, metrics, params);
        if penalizedCost < bestPenalizedCost
            bestPenalizedCost = penalizedCost;
            bestRowIdx = rowIdx;
            bestPathRaw = pathRaw;
            bestPathPost = pathPost;
            bestStats = stats;
            bestMetrics = metrics;
        end

        fprintf(' success=%d length=%.2f cost=%.2f runtime=%.3fs\n', ...
            success, getf(metrics, 'pathLength', NaN), getf(metrics, 'totalEvalCost', NaN), ...
            getf(metrics, 'officialRuntime', getf(stats, 'runtime', NaN)));
    end

    if ~isnan(bestRowIdx)
        representativeRows(bestRowIdx) = true;
    end
    rawPathStore.(safeName) = bestPathRaw;
    pathStore.(safeName) = bestPathPost;
    statsStore.(safeName) = bestStats;
    metricStore.(safeName) = bestMetrics;
end

metricsTable = cell2table(rows, 'VariableNames', {'method', 'randomRunId', 'nRandomRuns', 'success', ...
    'pathLength', 'avgClearance', 'minClearance', ...
    'totalCost', 'penalizedTotalCost', 'runtime', 'preprocessTime', 'searchTime', ...
    'postprocessTime', 'runtimeQueryOnly', 'runtimeTotal', 'officialRuntime', 'searchSwitch'});
metricsTable.representativeForPlot = representativeRows;
metricsTable.scene = repmat(string(selectedMapId), height(metricsTable), 1);
metricsTable.sceneName = repmat(get_semireal_scene_display_name(selectedMapId, config), height(metricsTable), 1);
metricsTable.methodName = semireal_method_display_names(metricsTable.method, config);
metricsTable.runId = metricsTable.randomRunId;
metricsTable.totalEvalCost = metricsTable.totalCost;
metricsTable = reorder_table_columns(metricsTable, {'scene', 'sceneName', 'method', 'methodName', ...
    'randomRunId', 'runId', 'nRandomRuns', 'success', 'pathLength', 'avgClearance', ...
    'totalCost', 'totalEvalCost', 'penalizedTotalCost', 'officialRuntime'});
writetable(metricsTable, resultsFile);

save(pathsFile, 'occ', 'buildingFootprints', 'buildingHeights', 'startPt', ...
    'goalPt', 'mapMeta', 'params', 'methodList', 'pathStore', 'rawPathStore', ...
    'statsStore', 'metricStore', 'pathRunStore', 'rawPathRunStore', ...
    'statsRunStore', 'metricRunStore', 'metricsTable', 'caseFile', 'resultsFile', ...
    'semirealSeed', 'selectedMapId', 'selectedMapFile', '-v7.3');

if makeFigures
    figurePaths = plot_semireal_case_figures();
    save(pathsFile, 'figurePaths', '-append');
end

print_semireal_summary(occ, buildingFootprints, buildingHeights, startPt, goalPt, ...
    params, metricsTable, resultsFile, figurePaths, selectedMapId, selectedMapFile);
end

function [selectedMapId, selectedMapFile, listedOnly] = activate_semireal_map(projectRoot, mapChoice, config)
listedOnly = false;
dataDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'data');
casesDir = fullfile(projectRoot, '03_semireal_city_cases', 'cases');
if ~exist(dataDir, 'dir'), mkdir(dataDir); end
targetFile = fullfile(dataDir, 'buildings.geojson');
activeMapFile = fullfile(dataDir, 'active_map_id.txt');
mapCatalog = semireal_map_catalog(config);

if ischar(mapChoice) || isstring(mapChoice)
    mapChoice = char(mapChoice);
    if strcmpi(mapChoice, 'list')
        print_semireal_map_catalog(casesDir, mapCatalog);
        selectedMapId = '';
        selectedMapFile = '';
        listedOnly = true;
        return;
    end
end

[selectedMapId, selectedMapFile] = resolve_semireal_map_choice(casesDir, mapCatalog, mapChoice);
copyNeeded = true;
if exist(activeMapFile, 'file') && exist(targetFile, 'file')
    activeMapId = strtrim(fileread(activeMapFile));
    srcInfo = dir(selectedMapFile);
    dstInfo = dir(targetFile);
    copyNeeded = ~strcmp(activeMapId, selectedMapId) || isempty(srcInfo) || ...
        isempty(dstInfo) || srcInfo.bytes ~= dstInfo.bytes;
end

if copyNeeded
    copyfile(selectedMapFile, targetFile, 'f');
    refresh_semireal_source_timestamp(targetFile);
    fid = fopen(activeMapFile, 'w');
    if fid < 0
        error('Could not write active map marker: %s', activeMapFile);
    end
    cleanup = onCleanup(@() fclose(fid));
    fprintf(fid, '%s\n', selectedMapId);
    clear cleanup;
    fprintf('Selected semireal map: %s\n', selectedMapId);
    fprintf('Copied source GeoJSON to: %s\n', targetFile);
else
    fprintf('Selected semireal map unchanged: %s\n', selectedMapId);
end
fprintf('Source candidate: %s\n', selectedMapFile);
end

function mapCatalog = semireal_map_catalog(config)
mapCatalog = cellstr(config.sceneIds(:));
end

function print_semireal_map_catalog(casesDir, mapCatalog)
fprintf('Available semireal maps:\n');
for i = 1:numel(mapCatalog)
    candidateFile = fullfile(casesDir, mapCatalog{i}, 'data', 'buildings.geojson');
    if exist(candidateFile, 'file')
        nBuildings = count_geojson_features(candidateFile);
        status = sprintf('%d buildings', nBuildings);
    else
        status = 'missing';
    end
    fprintf('  %d: %-34s %s\n', i, mapCatalog{i}, status);
end
end

function [selectedMapId, selectedMapFile] = resolve_semireal_map_choice(casesDir, mapCatalog, mapChoice)
if isnumeric(mapChoice)
    idx = double(mapChoice);
    if ~isscalar(idx) || idx ~= round(idx) || idx < 1 || idx > numel(mapCatalog)
        error('Semireal map index must be an integer from 1 to %d.', numel(mapCatalog));
    end
elseif ischar(mapChoice) || isstring(mapChoice)
    mapChoice = char(mapChoice);
    idx = find(strcmpi(mapCatalog, mapChoice), 1);
    if isempty(idx)
        error('Unknown semireal map: %s. Run run_semireal_case(''list'') to see options.', mapChoice);
    end
else
    error('mapChoice must be a map name or an index from 1 to %d.', numel(mapCatalog));
end

selectedMapId = mapCatalog{idx};
selectedMapFile = fullfile(casesDir, selectedMapId, 'data', 'buildings.geojson');
if ~exist(selectedMapFile, 'file')
    error('Semireal map file does not exist: %s', selectedMapFile);
end
end

function refresh_semireal_source_timestamp(targetFile)
txt = fileread(targetFile);
fid = fopen(targetFile, 'w');
if fid < 0
    error('Could not refresh timestamp for %s', targetFile);
end
cleanup = onCleanup(@() fclose(fid));
fwrite(fid, txt, 'char');
end

function nFeatures = count_geojson_features(geojsonFile)
txt = fileread(geojsonFile);
nFeatures = numel(regexp(txt, '"type"\s*:\s*"Feature"', 'match'));
end

function nRuns = get_semireal_random_run_count(methodName, config)
methodName = lower(string(methodName));
idx = find(strcmpi(string(config.sourceMethodIds), methodName) | ...
    strcmpi(string(config.methodIds), methodName) | ...
    strcmpi(string(config.methodNames), methodName), 1);
if isempty(idx)
    error('Unknown semireal method in shared protocol: %s', methodName);
end
nRuns = max(1, round(double(config.methodRunCounts(idx))));
end

function fieldName = make_run_field_name(safeName, randomRunId, nRandomRuns)
if nRandomRuns > 1
    fieldName = sprintf('%s_run%02d', safeName, randomRunId);
else
    fieldName = safeName;
end
end

function [paramsRun, preprocessTime] = prepare_semireal_method_preprocess(methodName, occ, startPt, goalPt, paramsRun)
preprocessTime = 0;
switch lower(methodName)
    case 'aco'
        tPre = tic;
        paramsRun.crossRoadmapAco = build_sample_roadmap_cmp(occ, startPt, goalPt, paramsRun, 'aco');
        preprocessTime = toc(tPre);
end
end

function stats = finalize_semireal_search_timing(stats, externalPreprocessTime, elapsedSearch)
internalPreprocessTime = getf(stats, 'preprocessTime', 0);
if ~isfinite(internalPreprocessTime)
    internalPreprocessTime = 0;
end
if isfield(stats, 'searchTime') && isfinite(stats.searchTime)
    searchTime = stats.searchTime;
else
    searchTime = elapsedSearch;
end
stats.preprocessTime = externalPreprocessTime + internalPreprocessTime;
stats.searchTime = searchTime;
stats.searchRuntime = searchTime;
stats.runtime = searchTime;
stats.runtimeQueryOnly = searchTime;
stats.runtimeTotal = stats.preprocessTime + searchTime;
stats.officialRuntime = stats.runtimeTotal;
end

function metrics = attach_semireal_runtime_fields(metrics, preprocessTime, searchRuntime, postTime)
runtimeQueryOnly = searchRuntime + postTime;
runtimeTotal = preprocessTime + runtimeQueryOnly;
metrics.preprocessTime = preprocessTime;
metrics.searchTime = searchRuntime;
metrics.searchRuntime = searchRuntime;
metrics.postprocessTime = postTime;
metrics.postProcessTime = postTime;
metrics.runtimeQueryOnly = runtimeQueryOnly;
metrics.runtimeTotal = runtimeTotal;
metrics.officialRuntime = runtimeTotal;
metrics.runtime = runtimeTotal;
end

function penalizedCost = get_penalized_cost(success, metrics, params)
if success == 1
    penalizedCost = getf(metrics, 'totalEvalCost', params.failurePenaltyCost);
    if ~isfinite(penalizedCost)
        penalizedCost = params.failurePenaltyCost;
    end
else
    penalizedCost = params.failurePenaltyCost;
end
end

function [metrics, pathPost, success, stats] = collect_semireal_metrics(occ, pathRaw, okSearch, stats, params, methodName)
preprocessTime = getf(stats, 'preprocessTime', 0);
searchRuntime = getf(stats, 'searchTime', getf(stats, 'searchRuntime', getf(stats, 'runtime', NaN)));
pathPost = [];
success = 0;

if ~okSearch || isempty(pathRaw)
    metrics = failure_metrics(stats, params);
    metrics = attach_semireal_runtime_fields(metrics, preprocessTime, searchRuntime, 0);
    stats = sync_semireal_stats_runtime(stats, metrics);
    return;
end

tPost = tic;
pathPost = smooth_and_validate_path_cmp(pathRaw, occ, params);
if ~isempty(pathPost) && validate_path_constraints_cmp(pathPost, occ, params)
    success = 1;
    metrics = compute_path_metrics_sec63(occ, pathPost, params, methodName);
else
    pathPost = [];
    metrics = failure_metrics(stats, params);
end
postTime = toc(tPost);

searchSwitch = getf(stats, 'searchRelaxationWeightSwitchCount', ...
    getf(stats, 'searchWeightSwitchCount', NaN));
searchModeSwitch = getf(stats, 'enhancedStatePathModeSwitchCount', ...
    getf(stats, 'pathModeSwitchCount', NaN));

metrics = attach_semireal_runtime_fields(metrics, preprocessTime, searchRuntime, postTime);
metrics.searchRelaxationWeightSwitchCount = searchSwitch;
metrics.searchWeightSwitchCount = searchSwitch;
metrics.searchSwitchRelaxationCount = searchSwitch;
metrics.enhancedStatePathModeSwitchCount = searchModeSwitch;
metrics.searchPathModeSwitchCount = searchModeSwitch;
metrics.expandedNodes = getf(stats, 'expandedNodes', NaN);
metrics.iterations = getf(stats, 'iterations', NaN);
stats = sync_semireal_stats_runtime(stats, metrics);
end

function stats = sync_semireal_stats_runtime(stats, metrics)
stats.preprocessTime = getf(metrics, 'preprocessTime', getf(stats, 'preprocessTime', 0));
stats.searchTime = getf(metrics, 'searchTime', getf(stats, 'searchTime', getf(stats, 'searchRuntime', NaN)));
stats.searchRuntime = stats.searchTime;
stats.postprocessTime = getf(metrics, 'postprocessTime', getf(metrics, 'postProcessTime', 0));
stats.postProcessTime = stats.postprocessTime;
stats.runtimeQueryOnly = getf(metrics, 'runtimeQueryOnly', stats.searchTime + stats.postprocessTime);
stats.runtimeTotal = getf(metrics, 'runtimeTotal', stats.preprocessTime + stats.searchTime + stats.postprocessTime);
stats.officialRuntime = getf(metrics, 'officialRuntime', stats.runtimeTotal);
stats.runtime = stats.runtimeTotal;
end

function row = make_metric_row(methodName, randomRunId, nRandomRuns, success, metrics, stats, params)
totalCost = getf(metrics, 'totalEvalCost', NaN);
if success == 1
    penalized = totalCost;
else
    penalized = params.failurePenaltyCost;
end
searchSwitch = getf(metrics, 'searchRelaxationWeightSwitchCount', ...
    getf(stats, 'searchRelaxationWeightSwitchCount', getf(stats, 'searchWeightSwitchCount', NaN)));
row = {methodName, double(randomRunId), double(nRandomRuns), double(success), ...
    getf(metrics, 'pathLength', NaN), ...
    getf(metrics, 'avgClearance', NaN), ...
    getf(metrics, 'minClearance', NaN), ...
    totalCost, penalized, ...
    getf(metrics, 'runtimeTotal', getf(metrics, 'officialRuntime', getf(stats, 'runtime', NaN))), ...
    getf(metrics, 'preprocessTime', NaN), ...
    getf(metrics, 'searchTime', getf(metrics, 'searchRuntime', NaN)), ...
    getf(metrics, 'postprocessTime', getf(metrics, 'postProcessTime', NaN)), ...
    getf(metrics, 'runtimeQueryOnly', NaN), ...
    getf(metrics, 'runtimeTotal', getf(metrics, 'officialRuntime', getf(stats, 'runtime', NaN))), ...
    getf(metrics, 'officialRuntime', getf(metrics, 'runtimeTotal', getf(stats, 'runtime', NaN))), ...
    searchSwitch};
end

function metrics = failure_metrics(stats, params)
metrics = struct();
preprocessTime = getf(stats, 'preprocessTime', 0);
searchRuntime = getf(stats, 'searchTime', getf(stats, 'searchRuntime', getf(stats, 'runtime', NaN)));
metrics.pathLength = NaN;
metrics.avgClearance = NaN;
metrics.minClearance = NaN;
metrics.totalEvalCost = NaN;
metrics.penalizedTotalCost = params.failurePenaltyCost;
metrics = attach_semireal_runtime_fields(metrics, preprocessTime, searchRuntime, 0);
metrics.searchRelaxationWeightSwitchCount = getf(stats, 'searchRelaxationWeightSwitchCount', ...
    getf(stats, 'searchWeightSwitchCount', NaN));
metrics.searchWeightSwitchCount = metrics.searchRelaxationWeightSwitchCount;
metrics.searchSwitchRelaxationCount = metrics.searchRelaxationWeightSwitchCount;
metrics.enhancedStatePathModeSwitchCount = getf(stats, 'enhancedStatePathModeSwitchCount', ...
    getf(stats, 'pathModeSwitchCount', NaN));
metrics.expandedNodes = getf(stats, 'expandedNodes', NaN);
metrics.iterations = getf(stats, 'iterations', NaN);
end

function print_semireal_summary(occ, buildingFootprints, buildingHeights, startPt, goalPt, ...
    params, metricsTable, resultsFile, figurePaths, selectedMapId, selectedMapFile)
fprintf('\n--- Semireal Case Summary ---\n');
fprintf('semireal map id: %s\n', selectedMapId);
fprintf('semireal map source: %s\n', selectedMapFile);
fprintf('semireal map size: [%d %d %d] voxels (%.0f m x %.0f m x %.0f m, %.1f m/voxel)\n', ...
    size(occ,1), size(occ,2), size(occ,3), params.mapSizeMeters, params.resolution);
fprintf('number of buildings: %d\n', numel(buildingFootprints));
fprintf('building height range: %.1f-%.1f m\n', min(buildingHeights), max(buildingHeights));
fprintf('start: voxel [%d %d %d], meters [%.1f %.1f %.1f]\n', ...
    startPt(1), startPt(2), startPt(3), params.startPtMeters);
fprintf('goal:  voxel [%d %d %d], meters [%.1f %.1f %.1f]\n', ...
    goalPt(1), goalPt(2), goalPt(3), params.goalPtMeters);
fprintf('metrics CSV: %s\n', resultsFile);
fprintf('\neach run metrics (* = representative path used in figures):\n');
for i = 1:height(metricsTable)
    repMark = ' ';
    if ismember('representativeForPlot', metricsTable.Properties.VariableNames) && metricsTable.representativeForPlot(i)
        repMark = '*';
    end
    fprintf(' %s %-18s run=%02.0f/%02.0f success=%d pathLength=%.2f avgClearance=%.2f minClearance=%.2f totalCost=%.2f penalizedTotalCost=%.2f runtime=%.3f searchSwitch=%.0f\n', ...
        repMark, char(metricsTable.method{i}), metricsTable.randomRunId(i), metricsTable.nRandomRuns(i), metricsTable.success(i), ...
        metricsTable.pathLength(i), metricsTable.avgClearance(i), ...
        metricsTable.minClearance(i), ...
        metricsTable.totalCost(i), metricsTable.penalizedTotalCost(i), ...
        metricsTable.runtime(i), metricsTable.searchSwitch(i));
end
if ~isempty(figurePaths)
    fprintf('\ngenerated figure paths:\n');
    for i = 1:numel(figurePaths)
        fprintf('  %s\n', figurePaths{i});
    end
end
fprintf('--- End Semireal Case Summary ---\n');
end

function projectRoot = semireal_project_root()
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
end

function tf = semireal_case_needs_rebuild(caseFile)
tf = false;
dataDir = fileparts(caseFile);
geojsonFile = fullfile(dataDir, 'buildings.geojson');

caseInfo = dir(caseFile);
geoInfo = dir(geojsonFile);
if ~isempty(caseInfo) && ~isempty(geoInfo) && geoInfo.datenum > caseInfo.datenum
    tf = true;
    return;
end

try
    S = load(caseFile, 'start', 'goal', 'mapMeta');
catch
    tf = true;
    return;
end

fixedStartMeters = [80 100 10];
fixedGoalMeters = [920 900 180];
resolution = 5.0;
if isfield(S, 'mapMeta') && isfield(S.mapMeta, 'resolution')
    resolution = S.mapMeta.resolution;
end
expectedStart = round(fixedStartMeters ./ resolution);
expectedGoal = round(fixedGoalMeters ./ resolution);

if ~isfield(S, 'start') || ~isfield(S, 'goal')
    tf = true;
    return;
end
if ~isequal(double(S.start(:))', expectedStart) || ~isequal(double(S.goal(:))', expectedGoal)
    tf = true;
    return;
end
if ~isfield(S, 'mapMeta') || ~isfield(S.mapMeta, 'useFixedBenchmarkEndpoints') || ...
        ~logical(S.mapMeta.useFixedBenchmarkEndpoints)
    tf = true;
end
end

function name = sanitize_method_name(methodName)
name = regexprep(char(methodName), '[^a-zA-Z0-9_]', '_');
end

function sceneName = get_semireal_scene_display_name(sceneId, config)
idx = find(strcmpi(string(config.sceneIds), string(sceneId)), 1);
if isempty(idx)
    sceneName = string(sceneId);
else
    sceneName = config.sceneNames(idx);
end
end

function names = semireal_method_display_names(methodIds, config)
methodIds = string(methodIds);
names = strings(size(methodIds));
for i = 1:numel(methodIds)
    idx = find(strcmpi(string(config.sourceMethodIds), methodIds(i)) | ...
        strcmpi(string(config.methodIds), methodIds(i)) | ...
        strcmpi(string(config.methodNames), methodIds(i)), 1);
    if isempty(idx)
        names(i) = methodIds(i);
    else
        names(i) = config.methodNames(idx);
    end
end
names = names(:);
end

function T = reorder_table_columns(T, preferred)
vars = T.Properties.VariableNames;
preferred = preferred(ismember(preferred, vars));
rest = setdiff(vars, preferred, 'stable');
T = T(:, [preferred rest]);
end

function v = getf(s, name, defaultVal)
if isstruct(s) && isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
