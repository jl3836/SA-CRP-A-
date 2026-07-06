clc; clear; close all;
% Main A-star-family manuscript comparison:
% fixed_astar / weighted_astar / dynamic_weight_astar / theta_astar / esdf_astar / ara_astar / SA_CRP_Astar
%
%        totalEvalCost_37 : 0.30 / 0.70
%        totalEvalCost_55 : 0.50 / 0.50
%        totalEvalCost_73 : 0.70 / 0.30
%
% Auxiliary/debug script. This script is not the manuscript-facing entry point
% for the archived tables. Manuscript-facing results are provided by the
% finalized result CSV files and the documented reproduction scripts.
runMode = 'debug3';   % 'debug3' | 'quick' | 'full'
densityList = {'low'};   % 'low','medium','high'
seedBase = 1000;

% ===== optional switches =====
showLastRound3DFigure = false;   % true/false: pop up the last benchmark round 3D figure after the run
savePerMapFigure = false;        % true/false: save one route-comparison PNG for each map
saveBoxplotFigures = false;      % true/false: save sec63_box_* boxplot PNG files
lastRound3DFigurePosition = [100 80 1360 820];

% Hard minimum obstacle distance switch (shared by all planners).
% Allowed values: 0 / 10 / 15 / 20 (meters).
%   0  -> off
%   10 -> require at least 10 m clearance
%   15 -> require at least 15 m clearance
%   20 -> require at least 20 m clearance
hardMinObstacleDistanceMeters = 0;

outDir = fullfile(pwd, 'results');
runDir = fullfile(outDir, 'runs');
figDir = fullfile(pwd, 'figs');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if ~exist(runDir, 'dir'), mkdir(runDir); end
if ~exist(figDir, 'dir'), mkdir(figDir); end

tmpParams = get_compare_params_sec63(densityList{1}, runMode);
methodList = tmpParams.methodList;
nMapsPerDensity = tmpParams.nMapsPerDensity;

densityTag = strjoin(densityList, '_');
fprintf('=== Main A-star-family comparison %s benchmark (%s mode) ===\n', upper(densityTag), runMode);
fprintf('Densities: %s\n', strjoin(densityList, ', '));
fprintf('Methods:   %s\n', strjoin(methodList, ', '));
fprintf('Maps / density: %d\n', nMapsPerDensity);
if hardMinObstacleDistanceMeters > 0
    fprintf('Hard minimum obstacle distance: %d m\n', hardMinObstacleDistanceMeters);
else
    fprintf('Hard minimum obstacle distance: OFF\n');
end

rowsRaw = {};
rowsPost = {};
rowIdx = 0;

lastSaRawPath = [];
lastSaPostPath = [];
lastSaOcc = [];
lastSaParams = [];
lastSaMapId = NaN;
lastSaSeed = NaN;

lastRoundBuildings = [];
lastRoundPathStore = struct();
lastRoundSuccessStore = struct();
lastRoundStartPt = [];
lastRoundGoalPt = [];
lastRoundParams = [];
lastRoundTitle = '';

for d = 1:numel(densityList)
    density = densityList{d};
    fprintf('\n--- Density: %s ---\n', density);

    for k = 1:nMapsPerDensity
        seed = seedBase + d*1000 + k;
        params = get_compare_params_sec63(density, runMode);

        rng(seed, 'twister');
        [occ, buildings, startPt, goalPt] = create_city_map_compare(params);

        params.startPt = startPt;
        params.goalPt = goalPt;
        params.startPtMeters = params.resolution .* startPt;
        params.goalPtMeters = params.resolution .* goalPt;
        params.hardMinObstacleDistanceMeters = hardMinObstacleDistanceMeters;
        params.useHardMinObstacleDistance = hardMinObstacleDistanceMeters > 0;
        if params.useHardMinObstacleDistance
            params.clearanceField = precompute_clearance_field_cmp(occ, params);
        else
            params.clearanceField = [];
        end

        fprintf('Map %s_%03d (seed=%d)\n', density, k, seed);

        pathStore = struct();
        successStore = struct();

        for m = 1:numel(methodList)
            methodName = methodList{m};
            fprintf('  -> %-18s', methodName);
            drawnow;

            tSearch = tic;
            [pathRaw, ok, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, params);
            stats.searchRuntime = toc(tSearch);
            stats.runtime = stats.searchRuntime; % backward-compatible placeholder before post timing

            [metricsRaw, metricsPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = collect_metrics_sec63(occ, pathRaw, ok, stats, params, methodName);
            rawFailureReason = get_failure_reason(searchSuccessVal, searchSuccessVal);
            postFailureReason = get_failure_reason(searchSuccessVal, postSuccessVal);
            randomRunId = 1;

            save_single_run_sec63(runDir, occ, startPt, goalPt, pathRaw, pathPostEval, ok, ...
                searchSuccessVal, postSuccessVal, stats, metricsRaw, metricsPost, params, ...
                density, k, seed, methodName, randomRunId, postFailureReason);

            rowIdx = rowIdx + 1;
            rowsRaw(rowIdx,:) = make_row_sec63(density, k, seed, methodName, searchSuccessVal, searchSuccessVal, postSuccessVal, metricsRaw, stats, params, randomRunId, rawFailureReason); %#ok<SAGROW>
            rowsPost(rowIdx,:) = make_row_sec63(density, k, seed, methodName, postSuccessVal, searchSuccessVal, postSuccessVal, metricsPost, stats, params, randomRunId, postFailureReason); %#ok<SAGROW>

            safeName = sanitize_field_name(methodName);
            pathStore.(safeName) = pathPostEval;
            successStore.(safeName) = logical(postSuccessVal);

            if strcmp(methodName, 'SA_CRP_Astar') && searchSuccessVal == 1 && postSuccessVal == 1 && ~isempty(pathPostEval)
                lastSaRawPath = pathRawEval;
                lastSaPostPath = pathPostEval;
                lastSaOcc = occ;
                lastSaParams = params;
                lastSaParams.lastSaSearchRelaxationWeightSwitchCount = getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN));
                lastSaParams.lastSaFinalPathReevaluatedWeightSwitchCountRaw = getf(metricsRaw,'finalPathReevaluatedWeightSwitchCount',getf(metricsRaw,'finalPathWeightSwitchCount',NaN));
                lastSaParams.lastSaFinalPathReevaluatedWeightSwitchCountPost = getf(metricsPost,'finalPathReevaluatedWeightSwitchCount',getf(metricsPost,'finalPathWeightSwitchCount',NaN));
                lastSaMapId = k;
                lastSaSeed = seed;
            end

            runtimeShown = getf(metricsPost, 'officialRuntime', getf(metricsRaw, 'officialRuntime', getf(stats, 'searchRuntime', NaN)));
            fprintf(' search=%d post=%d runtime=%.3fs\n', searchSuccessVal, postSuccessVal, runtimeShown);
        end

        % Cache the last benchmark round for optional on-screen display
        lastRoundBuildings = buildings;
        lastRoundPathStore = pathStore;
        lastRoundSuccessStore = successStore;
        lastRoundStartPt = startPt;
        lastRoundGoalPt = goalPt;
        lastRoundParams = params;
        lastRoundTitle = sprintf('%s density | map %03d | seed %d', upper_first(density), k, seed);

        % ===== Optional per-map route comparison figure =====
        if savePerMapFigure
            fig = figure('Color','w', 'Position', [100 80 1360 820]);
            make_path_figure_sec63(fig, buildings, pathStore, successStore, startPt, goalPt, params, ...
                lastRoundTitle);
            saveas(fig, fullfile(figDir, sprintf('sec63_paths_%s_map%03d_%s.png', lower(density), k, lower(runMode))));
            close(fig);
        end
    end
end

varNames = {'density','map_id','seed','method','success','searchSuccess','postSuccess', ...
    'pathLength','minClearance','avgClearance', ...
    'totalEvalCost','totalEvalCost_37','totalEvalCost_55','totalEvalCost_73','searchLikeCost', ...
    'finalPathReevaluatedWeightSwitchCount','weightSwitchCount','finalPathWeightSwitchCount','reevaluatedFinalPathSwitchCount', ...
    'searchRelaxationWeightSwitchCount','searchWeightSwitchCount','searchSwitchRelaxationCount', ...
    'enhancedStatePathModeSwitchCount','searchPathModeSwitchCount', ...
    'expandedNodes','iterations','runtime','searchRuntime','postProcessTime','officialRuntime', ...
    'avgComplexity','minComplexity','maxComplexity', ...
    'avgWr','minWr','maxWr','avgWe','minWe','maxWe', ...
    'avgRiskSample','minRiskSample','maxRiskSample', ...
    'openPeak','finalCost', ...
    'resolution','mapSizeX','mapSizeY','mapSizeZ', ...
    'startX_m','startY_m','startZ_m','goalX_m','goalY_m','goalZ_m', ...
    'clearanceTarget_m','riskGain','inverseRiskGain','riskSearchRadius_m','riskClamp', ...
    'clearanceSampleCount','penalizedTotalCost','functionEvaluations','randomRunId','failureReason'};

T_raw = cell2table(rowsRaw, 'VariableNames', varNames);
T_post = cell2table(rowsPost, 'VariableNames', varNames);

T_raw.pathStage = repmat({'raw_search_path'}, height(T_raw), 1);
T_post.pathStage = repmat({'post_smoothed_final_path'}, height(T_post), 1);
T_raw.officialFileRole = repmat({'raw_non_official'}, height(T_raw), 1);
T_post.officialFileRole = repmat({'official_post_smoothed'}, height(T_post), 1);

resultsFileOfficial = fullfile(outDir, ['sec63_results_' lower(densityTag) 'only_' lower(runMode) '.csv']);
resultsFileRaw = fullfile(outDir, ['sec63_results_raw_' lower(densityTag) 'only_' lower(runMode) '.csv']);
resultsFilePost = fullfile(outDir, ['sec63_results_post_' lower(densityTag) 'only_' lower(runMode) '.csv']);
writetable(T_post, resultsFileOfficial);
writetable(T_raw, resultsFileRaw);
writetable(T_post, resultsFilePost);

[S_raw, P_raw] = summarize_benchmark_sec63(T_raw, 'SA_CRP_Astar');
[S_post, P_post] = summarize_benchmark_sec63(T_post, 'SA_CRP_Astar');

summaryFileOfficial = fullfile(outDir, ['sec63_summary_' lower(densityTag) 'only_' lower(runMode) '.csv']);
summaryFileRaw = fullfile(outDir, ['sec63_summary_raw_' lower(densityTag) 'only_' lower(runMode) '.csv']);
summaryFilePost = fullfile(outDir, ['sec63_summary_post_' lower(densityTag) 'only_' lower(runMode) '.csv']);
writetable(S_post, summaryFileOfficial);
writetable(S_raw, summaryFileRaw);
writetable(S_post, summaryFilePost);

pairedFileOfficial = fullfile(outDir, ['sec63_vs_proposed_' lower(densityTag) 'only_' lower(runMode) '.csv']);
pairedFileRaw = fullfile(outDir, ['sec63_vs_proposed_raw_' lower(densityTag) 'only_' lower(runMode) '.csv']);
pairedFilePost = fullfile(outDir, ['sec63_vs_proposed_post_' lower(densityTag) 'only_' lower(runMode) '.csv']);
writetable(P_post, pairedFileOfficial);
writetable(P_raw, pairedFileRaw);
writetable(P_post, pairedFilePost);

fprintf('\nSaved official post-smoothed results to:\n%s\n', resultsFileOfficial);
fprintf('Saved raw-path results to:\n%s\n', resultsFileRaw);
fprintf('Saved post-smoothed results to:\n%s\n', resultsFilePost);
fprintf('Saved official summary to:\n%s\n', summaryFileOfficial);
fprintf('Saved raw summary to:\n%s\n', summaryFileRaw);
fprintf('Saved post summary to:\n%s\n', summaryFilePost);
fprintf('Saved official paired deltas to:\n%s\n', pairedFileOfficial);
fprintf('Saved raw paired deltas to:\n%s\n', pairedFileRaw);
fprintf('Saved post paired deltas to:\n%s\n', pairedFilePost);

if ~isempty(lastSaPostPath)
    xlsxFile = fullfile(outDir, sprintf('adaptive_path_parameter_details_map%03d_seed%d.xlsx', lastSaMapId, lastSaSeed));
    export_adaptive_detail_xlsx(lastSaRawPath, lastSaPostPath, lastSaOcc, lastSaParams, xlsxFile, struct( ...
        'searchRelaxationWeightSwitchCount', getf(lastSaParams, 'lastSaSearchRelaxationWeightSwitchCount', NaN), ...
        'searchWeightSwitchCount', getf(lastSaParams, 'lastSaSearchRelaxationWeightSwitchCount', NaN), ...
        'finalPathReevaluatedWeightSwitchCountRaw', getf(lastSaParams, 'lastSaFinalPathReevaluatedWeightSwitchCountRaw', NaN), ...
        'finalPathReevaluatedWeightSwitchCountPost', getf(lastSaParams, 'lastSaFinalPathReevaluatedWeightSwitchCountPost', NaN), ...
        'finalPathWeightSwitchCountRaw', getf(lastSaParams, 'lastSaFinalPathReevaluatedWeightSwitchCountRaw', NaN), ...
        'finalPathWeightSwitchCountPost', getf(lastSaParams, 'lastSaFinalPathReevaluatedWeightSwitchCountPost', NaN)));
    fprintf('Saved adaptive detail table to:\n%s\n', xlsxFile);
else
    warning('No successful SA-CRP-A* path found, adaptive detail table was not exported.');
end

if saveBoxplotFigures
    for dd = 1:numel(densityList)
        densityName = densityList{dd};
        for i = 1:numel(tmpParams.boxplotMetrics)
            metricName = tmpParams.boxplotMetrics{i};
            metricTitle = tmpParams.boxplotMetricTitles{i};
            fig = figure('Color','w', 'Position', [100 100 620 460]);
            plot_metric_box_by_density_sec63(T_post, metricName, methodList, metricTitle, densityName);
            sgtitle(['Main A-star-family comparison ' upper(densityName) '-ONLY - ' metricTitle ' | official post-smoothed | success-only']);
            saveas(fig, fullfile(figDir, ['sec63_box_' lower(densityName) 'only_' metricName '_' lower(runMode) '.png']));
            close(fig);
        end
    end
else
    fprintf('Skipped sec63_box_* boxplot PNG export (saveBoxplotFigures=false).\n');
end

if showLastRound3DFigure
    if ~isempty(lastRoundBuildings)
        figLast = figure('Color','w', 'Position', lastRound3DFigurePosition, ...
            'Name', 'Last benchmark round 3D routes');
        make_path_figure_sec63(figLast, lastRoundBuildings, lastRoundPathStore, lastRoundSuccessStore, ...
            lastRoundStartPt, lastRoundGoalPt, lastRoundParams, ...
            [lastRoundTitle ' | LAST ROUND']);
        fprintf('Displayed last benchmark round 3D figure.\n');
    else
        warning('showLastRound3DFigure is on, but no last-round map cache was found.');
    end
end

fprintf('\nAll done.\n');

%% =========================
% local helpers
%% =========================

function [mRaw, mPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = collect_metrics_sec63(occ, pathRaw, ok, stats, params, methodName)
searchSuccessVal = double(ok);
postSuccessVal = 0;
pathRawEval = [];
pathPostEval = [];

searchRuntime = getf(stats,'searchRuntime',getf(stats,'runtime',NaN));
postProcessTime = 0;
officialRuntime = searchRuntime;

if ~ok || isempty(pathRaw)
    mRaw = failure_metrics_sec63(stats);
    mPost = failure_metrics_sec63(stats);
    mRaw.searchRuntime = searchRuntime;
    mRaw.postProcessTime = postProcessTime;
    mRaw.officialRuntime = officialRuntime;
    mRaw.runtime = officialRuntime;
    mPost.searchRuntime = searchRuntime;
    mPost.postProcessTime = postProcessTime;
    mPost.officialRuntime = officialRuntime;
    mPost.runtime = officialRuntime;
    return;
end

pathRawEval = pathRaw;
tPost = tic;
pathPostEval = smooth_and_validate_path_cmp(pathRaw, occ, params);
postProcessTime = toc(tPost);
officialRuntime = searchRuntime + postProcessTime;

mRaw = compute_path_metrics_sec63(occ, pathRawEval, params, methodName);
if ~isempty(pathPostEval) && validate_path_constraints_cmp(pathPostEval, occ, params)
    postSuccessVal = 1;
    mPost = compute_path_metrics_sec63(occ, pathPostEval, params, methodName);
else
    pathPostEval = [];
    mPost = failure_metrics_sec63(stats);
end

searchPathModeSwitchCount = getf(stats,'enhancedStatePathModeSwitchCount',getf(stats,'pathModeSwitchCount',NaN));
searchSwitchRelaxationCount = getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN));

mRaw.expandedNodes = getf(stats,'expandedNodes',NaN);
mRaw.iterations = getf(stats,'iterations',NaN);
mRaw.searchRuntime = searchRuntime;
mRaw.postProcessTime = postProcessTime;
mRaw.officialRuntime = officialRuntime;
mRaw.runtime = officialRuntime;
mRaw.searchRelaxationWeightSwitchCount = searchSwitchRelaxationCount;
mRaw.searchWeightSwitchCount = searchSwitchRelaxationCount;
mRaw.searchSwitchRelaxationCount = searchSwitchRelaxationCount;
mRaw.enhancedStatePathModeSwitchCount = searchPathModeSwitchCount;
mRaw.searchPathModeSwitchCount = searchPathModeSwitchCount;
mRaw.finalPathReevaluatedWeightSwitchCount = getf(mRaw,'finalPathReevaluatedWeightSwitchCount',getf(mRaw,'finalPathWeightSwitchCount',NaN));
mRaw.reevaluatedFinalPathSwitchCount = getf(mRaw,'finalPathReevaluatedWeightSwitchCount',NaN);

mPost.expandedNodes = getf(stats,'expandedNodes',NaN);
mPost.iterations = getf(stats,'iterations',NaN);
mPost.searchRuntime = searchRuntime;
mPost.postProcessTime = postProcessTime;
mPost.officialRuntime = officialRuntime;
mPost.runtime = officialRuntime;
mPost.searchRelaxationWeightSwitchCount = searchSwitchRelaxationCount;
mPost.searchWeightSwitchCount = searchSwitchRelaxationCount;
mPost.searchSwitchRelaxationCount = searchSwitchRelaxationCount;
mPost.enhancedStatePathModeSwitchCount = searchPathModeSwitchCount;
mPost.searchPathModeSwitchCount = searchPathModeSwitchCount;
mPost.finalPathReevaluatedWeightSwitchCount = getf(mPost,'finalPathReevaluatedWeightSwitchCount',getf(mPost,'finalPathWeightSwitchCount',NaN));
mPost.reevaluatedFinalPathSwitchCount = getf(mPost,'finalPathReevaluatedWeightSwitchCount',NaN);
end

function m = failure_metrics_sec63(stats)
m = struct( ...
    'pathLength', NaN, ...
    'minClearance', NaN, ...
    'avgClearance', NaN, ...
    'clearanceSampleCount', 0, ...
    'totalEvalCost', NaN, ...
    'totalEvalCost_37', NaN, ...
    'totalEvalCost_55', NaN, ...
    'totalEvalCost_73', NaN, ...
    'searchLikeCost', NaN, ...
    'finalPathReevaluatedWeightSwitchCount', NaN, ...
    'weightSwitchCount', NaN, ...
    'finalPathWeightSwitchCount', NaN, ...
    'reevaluatedFinalPathSwitchCount', NaN, ...
    'searchRelaxationWeightSwitchCount', getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN)), ...
    'searchWeightSwitchCount', getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN)), ...
    'searchSwitchRelaxationCount', getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN)), ...
    'enhancedStatePathModeSwitchCount', getf(stats,'enhancedStatePathModeSwitchCount',getf(stats,'pathModeSwitchCount',NaN)), ...
    'searchPathModeSwitchCount', getf(stats,'enhancedStatePathModeSwitchCount',getf(stats,'pathModeSwitchCount',NaN)), ...
    'expandedNodes', getf(stats,'expandedNodes',NaN), ...
    'iterations', getf(stats,'iterations',NaN), ...
    'runtime', getf(stats,'runtime',NaN), ...
    'searchRuntime', getf(stats,'searchRuntime',getf(stats,'runtime',NaN)), ...
    'postProcessTime', NaN, ...
    'officialRuntime', getf(stats,'searchRuntime',getf(stats,'runtime',NaN)), ...
    'avgComplexity', NaN, ...
    'minComplexity', NaN, ...
    'maxComplexity', NaN, ...
    'avgWr', NaN, ...
    'minWr', NaN, ...
    'maxWr', NaN, ...
    'avgWe', NaN, ...
    'minWe', NaN, ...
    'maxWe', NaN, ...
    'avgRiskSample', NaN, ...
    'minRiskSample', NaN, ...
    'maxRiskSample', NaN);
end

function row = make_row_sec63(density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, m, stats, params, randomRunId, failureReason)
row = {density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, ...
    m.pathLength, m.minClearance, m.avgClearance, ...
    m.totalEvalCost, m.totalEvalCost_37, m.totalEvalCost_55, m.totalEvalCost_73, m.searchLikeCost, ...
    getf(m,'finalPathReevaluatedWeightSwitchCount',getf(m,'finalPathWeightSwitchCount',NaN)), getf(m,'weightSwitchCount',NaN), getf(m,'finalPathWeightSwitchCount',NaN), getf(m,'reevaluatedFinalPathSwitchCount',getf(m,'finalPathReevaluatedWeightSwitchCount',getf(m,'finalPathWeightSwitchCount',NaN))), ...
    getf(m,'searchRelaxationWeightSwitchCount',getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN))), getf(m,'searchWeightSwitchCount',getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN))), getf(m,'searchSwitchRelaxationCount',getf(stats,'searchRelaxationWeightSwitchCount',getf(stats,'searchWeightSwitchCount',NaN))), ...
    getf(m,'enhancedStatePathModeSwitchCount',getf(stats,'enhancedStatePathModeSwitchCount',getf(stats,'pathModeSwitchCount',NaN))), getf(m,'searchPathModeSwitchCount',getf(stats,'enhancedStatePathModeSwitchCount',getf(stats,'pathModeSwitchCount',NaN))), ...
    getf(m,'expandedNodes',NaN), getf(m,'iterations',NaN), getf(m,'runtime',NaN), getf(m,'searchRuntime',NaN), getf(m,'postProcessTime',NaN), getf(m,'officialRuntime',getf(m,'runtime',NaN)), ...
    m.avgComplexity, m.minComplexity, m.maxComplexity, ...
    m.avgWr, m.minWr, m.maxWr, m.avgWe, m.minWe, m.maxWe, ...
    m.avgRiskSample, m.minRiskSample, m.maxRiskSample, ...
    getf(stats,'openPeak',NaN), getf(stats,'finalCost',NaN), ...
    params.resolution, params.mapSize(1), params.mapSize(2), params.mapSize(3), ...
    params.startPtMeters(1), params.startPtMeters(2), params.startPtMeters(3), ...
    params.goalPtMeters(1), params.goalPtMeters(2), params.goalPtMeters(3), ...
    params.clearanceTargetMeters, params.riskGain, params.inverseRiskGain, ...
    params.riskSearchRadiusMeters, params.riskClamp, ...
    getf(m,'clearanceSampleCount',0), ...
    get_penalized_total_cost(successVal, m, params), get_function_evaluations(stats), ...
    randomRunId, failureReason};
end

function save_single_run_sec63(runDir, occ, startPt, goalPt, pathRaw, pathPostEval, ok, ...
    searchSuccessVal, postSuccessVal, stats, metricsRaw, metricsPost, params, ...
    density, mapId, seed, methodName, randomRunId, failureReason)
safeName = sanitize_field_name(methodName);
runFile = fullfile(runDir, sprintf('sec63_%s_map%03d_seed%d_run%02d_%s.mat', ...
    lower(density), mapId, seed, randomRunId, safeName));
save(runFile, 'occ', 'startPt', 'goalPt', 'pathRaw', 'pathPostEval', 'ok', ...
    'searchSuccessVal', 'postSuccessVal', 'stats', 'metricsRaw', 'metricsPost', ...
    'params', 'density', 'mapId', 'seed', 'methodName', 'randomRunId', ...
    'failureReason', '-v7.3');
end

function reason = get_failure_reason(searchSuccessVal, stageSuccessVal)
if searchSuccessVal ~= 1
    reason = 'search_failed';
elseif stageSuccessVal ~= 1
    reason = 'postprocess_failed';
else
    reason = '';
end
end

function v = get_penalized_total_cost(successVal, m, params)
if successVal == 1
    v = getf(m, 'totalEvalCost', NaN);
else
    v = params.failurePenaltyCost;
end
end

function v = get_function_evaluations(stats)
v = first_finite_scalar(getf(stats, 'functionEvaluations', NaN));
if ~isfinite(v)
    v = first_finite_scalar(getf(stats, 'expandedNodes', NaN));
end
if ~isfinite(v)
    v = first_finite_scalar(getf(stats, 'iterations', NaN));
end
end

function v = first_finite_scalar(x)
if isnumeric(x) && ~isempty(x)
    x = x(:);
    idx = find(isfinite(x), 1, 'first');
    if ~isempty(idx)
        v = x(idx);
        return;
    end
end
v = NaN;
end

function v = getf(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function name = sanitize_field_name(methodName)
name = regexprep(char(methodName), '[^a-zA-Z0-9_]', '_');
end

function make_path_figure_sec63(fig, buildings, pathStore, successStore, startPt, goalPt, params, figTitle)
figure(fig);
clf(fig);
set(fig, 'Color', 'w');

ax = axes('Parent', fig);
hold(ax, 'on');
grid(ax, 'on');
box(ax, 'on');
axis(ax, 'equal');
view(ax, 38, 28);

coordScale = params.resolution;
axisSize = params.mapSize .* coordScale;

xlim(ax, [1 axisSize(1)]);
ylim(ax, [1 axisSize(2)]);
zlim(ax, [1 axisSize(3)]);

xlabel(ax, 'X(m)');
ylabel(ax, 'Y(m)');
zlabel(ax, 'Z(m)');
title(ax, figTitle, 'FontWeight', 'bold');

for i = 1:size(buildings, 1)
    b = buildings(i,:) * coordScale;
    draw_cuboid_local(ax, b, [0.70 0.78 0.82], [0.40 0.46 0.52], 0.22);
end

styleMap = get_method_style_map();

legendHandles = [];
legendLabels = {};

methodOrder = fieldnames(styleMap);
for i = 1:numel(methodOrder)
    fn = methodOrder{i};
    if isfield(pathStore, fn) && isfield(successStore, fn) && successStore.(fn) && ~isempty(pathStore.(fn))
        p = pathStore.(fn) * coordScale;
        st = styleMap.(fn);
        h = plot3(ax, p(:,1), p(:,2), p(:,3), ...
            '-', 'LineWidth', st.lineWidth, 'Color', st.color);
        legendHandles(end+1) = h; %#ok<AGROW>
        legendLabels{end+1} = st.label; %#ok<AGROW>
    end
end

s = startPt * coordScale;
g = goalPt  * coordScale;
hStart = scatter3(ax, s(1), s(2), s(3), 120, 'filled', ...
    'MarkerFaceColor', [0.10 0.90 0.10], 'MarkerEdgeColor', 'k');
hGoal = scatter3(ax, g(1), g(2), g(3), 120, 'filled', ...
    'MarkerFaceColor', [0.90 0.10 0.90], 'MarkerEdgeColor', 'k');

legendHandles = [legendHandles, hStart, hGoal];
legendLabels = [legendLabels, {'Start', 'Goal'}];

legend(ax, legendHandles, legendLabels, 'Location', 'northeastoutside');
camproj(ax, 'perspective');
hold(ax, 'off');
end

function styleMap = get_method_style_map()
styleMap = struct();

styleMap.fixed_astar.label = 'Fixed A*';
styleMap.fixed_astar.color = [0.00 0.45 0.85];
styleMap.fixed_astar.lineWidth = 2.2;

styleMap.weighted_astar.label = 'Weighted A*';
styleMap.weighted_astar.color = [0.00 0.70 0.90];
styleMap.weighted_astar.lineWidth = 2.2;

styleMap.dynamic_weight_astar.label = 'Dynamic Weight A*';
styleMap.dynamic_weight_astar.color = [0.15 0.70 0.45];
styleMap.dynamic_weight_astar.lineWidth = 2.2;

styleMap.theta_astar.label = 'Theta*';
styleMap.theta_astar.color = [0.45 0.20 0.75];
styleMap.theta_astar.lineWidth = 2.2;

styleMap.esdf_astar.label = 'ESDF-A*';
styleMap.esdf_astar.color = [0.00 0.65 0.30];
styleMap.esdf_astar.lineWidth = 2.2;

styleMap.ara_astar.label = 'ARA*';
styleMap.ara_astar.color = [0.85 0.55 0.10];
styleMap.ara_astar.lineWidth = 2.2;

styleMap.SA_CRP_Astar.label = 'SA-CRP-A*';
styleMap.SA_CRP_Astar.color = [0.90 0.20 0.10];
styleMap.SA_CRP_Astar.lineWidth = 2.8;

end

function draw_cuboid_local(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);

V = [ ...
    x,     y,     z;
    x+dx,  y,     z;
    x+dx,  y+dy,  z;
    x,     y+dy,  z;
    x,     y,     z+dz;
    x+dx,  y,     z+dz;
    x+dx,  y+dy,  z+dz;
    x,     y+dy,  z+dz];

F = [ ...
    1 2 3 4;
    5 6 7 8;
    1 2 6 5;
    2 3 7 6;
    3 4 8 7;
    4 1 5 8];

patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, ...
    'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, ...
    'LineWidth', 0.5, ...
    'HandleVisibility', 'off');
end
function s = upper_first(s)
if isempty(s), return; end
s = char(s);
s(1) = upper(s(1));
end
