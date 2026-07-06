function [T_raw, T_post, S_raw, S_post, P_raw, P_post, C_raw, C_post] = run_sensitivity_group_sec66(groupName, runMode, density)
%RUN_SENSITIVITY_GROUP_SEC66 Parameter sensitivity runner aligned with latest manuscript-facing conventions.
%
% Current conventions:
%   1) raw success alias = searchSuccess; post success alias = postSuccess.
%   2) Official no-suffix files point to post-smoothed final-path evaluation.
%   3) Summary / boxplot / curve quality metrics and officialRuntime use success-only statistics.
%   4) Paired deltas use common-success matched samples.
%   5) Switch counts are exported explicitly as:
%        searchRelaxationWeightSwitchCount
%        finalPathReevaluatedWeightSwitchCount
%        enhancedStatePathModeSwitchCount
%      while legacy aliases are retained for compatibility.
% Auxiliary/debug script. This script is not the manuscript-facing entry point
% for the archived tables. Manuscript-facing results are provided by the
% finalized result CSV files and the documented reproduction scripts.

if nargin < 1 || isempty(groupName)
    groupName = 'width';
end
if nargin < 2 || isempty(runMode)
    runMode = 'quick';
end
if nargin < 3 || isempty(density)
    density = 'medium';
end

groupName = lower(groupName);
runMode = lower(runMode);
density = lower(density);

thisDir = fileparts(mfilename('fullpath'));
addpath(thisDir);

outDir = fullfile(thisDir, 'results');
figDir = fullfile(thisDir, 'figs');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if ~exist(figDir, 'dir'), mkdir(figDir); end

spec = get_sensitivity_group_spec_sec66(groupName);
baseParams = get_compare_params_sec63(density, runMode);
methodList = spec.methodList;
nMaps = baseParams.nMapsPerDensity;
% Use the same medium-density map seeds as the main benchmark:
% seeds = 3001-3030 when nMaps = 30.
seedBase = 3000;
hardMinObstacleDistanceMeters = 0;
savePerMapPathFigure = false;
exportOnlyCoreTables = true;

fprintf('=== %s (%s density, %s mode) ===\n', spec.title, upper_first_local(density), runMode);
fprintf('Variants: %s\n', strjoin(methodList, ', '));
fprintf('Maps: %d\n', nMaps);
fprintf('Sensitivity seeds: %d-%d\n', seedBase + 1, seedBase + nMaps);
if hardMinObstacleDistanceMeters > 0
    fprintf('Hard minimum obstacle distance: %d m\n', hardMinObstacleDistanceMeters);
else
    fprintf('Hard minimum obstacle distance: OFF\n');
end

rowsRaw = {};
rowsPost = {};
rowIdx = 0;

for k = 1:nMaps
    seed = seedBase + k;
    paramsMap = get_compare_params_sec63(density, runMode);

    rng(seed, 'twister');
    [occ, buildings, startPt, goalPt] = create_city_map_compare(paramsMap);

    paramsMap.startPt = startPt;
    paramsMap.goalPt = goalPt;
    paramsMap.startPtMeters = paramsMap.resolution .* startPt;
    paramsMap.goalPtMeters = paramsMap.resolution .* goalPt;
    paramsMap.TL_default = paramsMap.TL;
    paramsMap.TH_default = paramsMap.TH;
    paramsMap.kLogistic_default = paramsMap.kLogistic;
    paramsMap.Cmid_default = paramsMap.Cmid;
    paramsMap.hardMinObstacleDistanceMeters = hardMinObstacleDistanceMeters;
    paramsMap.useHardMinObstacleDistance = hardMinObstacleDistanceMeters > 0;
    if paramsMap.useHardMinObstacleDistance
        paramsMap.clearanceField = precompute_clearance_field_cmp(occ, paramsMap);
    else
        paramsMap.clearanceField = [];
    end

    fprintf('\nMap %03d (seed=%d)\n', k, seed);
    pathStore = struct();
    successStore = struct();

    for m = 1:numel(methodList)
        methodName = methodList{m};
        fprintf('  -> %-18s', methodName);
        drawnow;

        paramsRun = apply_sensitivity_params_sec66(paramsMap, groupName, methodName);
        tSearch = tic;
        [pathRaw, ok, stats] = run_one_sensitivity_sec66(methodName, occ, startPt, goalPt, paramsRun);
        stats.searchRuntime = toc(tSearch);
        stats.runtime = stats.searchRuntime;

        [metricsRaw, metricsPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = ...
            collect_metrics_local(occ, pathRaw, ok, stats, paramsRun);

        rowIdx = rowIdx + 1;
        rowsRaw(rowIdx,:) = make_row_local(spec, density, k, seed, methodName, searchSuccessVal, searchSuccessVal, postSuccessVal, metricsRaw, stats, paramsRun); %#ok<SAGROW>
        rowsPost(rowIdx,:) = make_row_local(spec, density, k, seed, methodName, postSuccessVal, searchSuccessVal, postSuccessVal, metricsPost, stats, paramsRun); %#ok<SAGROW>

        safeName = sanitize_field_name_local(methodName);
        pathStore.(safeName) = pathPostEval;
        successStore.(safeName) = logical(postSuccessVal);

        runtimeShown = getf_local(metricsPost, 'officialRuntime', getf_local(metricsRaw, 'officialRuntime', getf_local(stats, 'searchRuntime', NaN)));
        fprintf(' search=%d post=%d runtime=%.3fs\n', searchSuccessVal, postSuccessVal, runtimeShown);
    end

    if savePerMapPathFigure
        fig = figure('Color', 'w', 'Position', [100 80 1360 820]);
        make_path_figure_local(fig, buildings, pathStore, successStore, startPt, goalPt, paramsMap, methodList, ...
            sprintf('%s | %s density | map %03d | seed %d', spec.title, upper_first_local(density), k, seed));
        saveas(fig, fullfile(figDir, sprintf('%s_paths_%s_map%03d_%s.png', spec.filePrefix, lower(density), k, lower(runMode))));
        close(fig);
    end
end

varNames = {'sensitivityGroup','density','map_id','seed','method','success','searchSuccess','postSuccess', ...
    'parameterName','parameterValue', ...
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
    'TL','TH','kLogistic','Cmid', ...
    'resolution','mapSizeX','mapSizeY','mapSizeZ', ...
    'startX_m','startY_m','startZ_m','goalX_m','goalY_m','goalZ_m', ...
    'clearanceTarget_m','riskGain','inverseRiskGain','riskSearchRadius_m','riskClamp'};

T_raw = cell2table(rowsRaw, 'VariableNames', varNames);
T_post = cell2table(rowsPost, 'VariableNames', varNames);

T_raw.pathStage = repmat({'raw_search_path'}, height(T_raw), 1);
T_post.pathStage = repmat({'post_smoothed_final_path'}, height(T_post), 1);
T_raw.officialFileRole = repmat({'raw_non_official'}, height(T_raw), 1);
T_post.officialFileRole = repmat({'official_post_smoothed'}, height(T_post), 1);

[S_raw, P_raw] = summarize_benchmark_sec63(T_raw, spec.referenceMethod);
[S_post, P_post] = summarize_benchmark_sec63(T_post, spec.referenceMethod);
C_raw = summarize_curve_local(T_raw, spec);
C_post = summarize_curve_local(T_post, spec);

summaryFileOfficial = fullfile(outDir, sprintf('%s_summary_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
curveFileOfficial = fullfile(outDir, sprintf('%s_curve_summary_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));

if exportOnlyCoreTables
    writetable(S_post, summaryFileOfficial);
    writetable(C_post, curveFileOfficial);

    fprintf('\nSaved official post-smoothed summary to:\n%s\n', summaryFileOfficial);
    fprintf('Saved official post-smoothed curve summary to:\n%s\n', curveFileOfficial);
    fprintf('Core table export mode: only summary + curve_summary are written.\n');
else
    resultsFileOfficial = fullfile(outDir, sprintf('%s_results_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    resultsFileRaw = fullfile(outDir, sprintf('%s_results_raw_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    resultsFilePost = fullfile(outDir, sprintf('%s_results_post_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    writetable(T_post, resultsFileOfficial);
    writetable(T_raw, resultsFileRaw);
    writetable(T_post, resultsFilePost);

    summaryFileRaw = fullfile(outDir, sprintf('%s_summary_raw_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    summaryFilePost = fullfile(outDir, sprintf('%s_summary_post_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    writetable(S_post, summaryFileOfficial);
    writetable(S_raw, summaryFileRaw);
    writetable(S_post, summaryFilePost);

    pairedFileOfficial = fullfile(outDir, sprintf('%s_vs_%s_%sonly_%s.csv', spec.filePrefix, spec.referenceTag, lower(density), lower(runMode)));
    pairedFileRaw = fullfile(outDir, sprintf('%s_vs_%s_raw_%sonly_%s.csv', spec.filePrefix, spec.referenceTag, lower(density), lower(runMode)));
    pairedFilePost = fullfile(outDir, sprintf('%s_vs_%s_post_%sonly_%s.csv', spec.filePrefix, spec.referenceTag, lower(density), lower(runMode)));
    writetable(P_post, pairedFileOfficial);
    writetable(P_raw, pairedFileRaw);
    writetable(P_post, pairedFilePost);

    curveFileRaw = fullfile(outDir, sprintf('%s_curve_summary_raw_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    curveFilePost = fullfile(outDir, sprintf('%s_curve_summary_post_%sonly_%s.csv', spec.filePrefix, lower(density), lower(runMode)));
    writetable(C_post, curveFileOfficial);
    writetable(C_raw, curveFileRaw);
    writetable(C_post, curveFilePost);

    fprintf('\nSaved official post-smoothed results to:\n%s\n', resultsFileOfficial);
    fprintf('Saved raw-path results to:\n%s\n', resultsFileRaw);
    fprintf('Saved post-smoothed results to:\n%s\n', resultsFilePost);
    fprintf('Saved official post-smoothed summary to:\n%s\n', summaryFileOfficial);
    fprintf('Saved raw-path summary to:\n%s\n', summaryFileRaw);
    fprintf('Saved post-smoothed summary to:\n%s\n', summaryFilePost);
    fprintf('Saved official post-smoothed paired deltas to:\n%s\n', pairedFileOfficial);
    fprintf('Saved raw-path paired deltas to:\n%s\n', pairedFileRaw);
    fprintf('Saved post-smoothed paired deltas to:\n%s\n', pairedFilePost);
    fprintf('Saved official post-smoothed curve summary to:\n%s\n', curveFileOfficial);
    fprintf('Saved raw-path curve summary to:\n%s\n', curveFileRaw);
    fprintf('Saved post-smoothed curve summary to:\n%s\n', curveFilePost);
end

for i = 1:numel(spec.boxplotMetrics)
    metricName = spec.boxplotMetrics{i};
    metricTitle = spec.boxplotMetricTitles{i};
    fig = figure('Color', 'w', 'Position', [100 100 620 460]);
    plot_metric_box_by_density_sec63(T_post, metricName, methodList, metricTitle, density);
    sgtitle(sprintf('%s - %s | official post-smoothed | success-only', spec.title, metricTitle));
    saveas(fig, fullfile(figDir, sprintf('%s_box_%sonly_%s_%s.png', spec.filePrefix, lower(density), metricName, lower(runMode))));
    close(fig);
end

for i = 1:numel(spec.curveMetrics)
    metricName = spec.curveMetrics{i};
    metricTitle = spec.curveMetricTitles{i};
    fig = figure('Color', 'w', 'Position', [100 100 620 420]);
    plot_sensitivity_curve_sec66(C_post, metricName, metricTitle, spec.referenceMethod, spec.xLabel);
    sgtitle(sprintf('%s - %s | official post-smoothed | success-only', spec.title, metricTitle));
    saveas(fig, fullfile(figDir, sprintf('%s_curve_%sonly_%s_%s.png', spec.filePrefix, lower(density), metricName, lower(runMode))));
    close(fig);
end

fprintf('\nAll done.\n');
end

function [mRaw, mPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = collect_metrics_local(occ, pathRaw, ok, stats, params)
searchSuccessVal = double(ok);
postSuccessVal = 0;
pathRawEval = [];
pathPostEval = [];

searchRuntime = getf_local(stats,'searchRuntime',getf_local(stats,'runtime',NaN));
postProcessTime = 0;
officialRuntime = searchRuntime;

if ~ok || isempty(pathRaw)
    mRaw = failure_metrics_local(stats);
    mPost = failure_metrics_local(stats);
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

mRaw = compute_path_metrics_sec63(occ, pathRawEval, params, 'SA_CRP_Astar');
if ~isempty(pathPostEval) && validate_path_constraints_cmp(pathPostEval, occ, params)
    postSuccessVal = 1;
    mPost = compute_path_metrics_sec63(occ, pathPostEval, params, 'SA_CRP_Astar');
else
    pathPostEval = [];
    mPost = failure_metrics_local(stats);
end

searchPathModeSwitchCount = getf_local(stats,'enhancedStatePathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN));
searchSwitchRelaxationCount = getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN));

mRaw.expandedNodes = getf_local(stats,'expandedNodes',NaN);
mRaw.iterations = getf_local(stats,'iterations',NaN);
mRaw.searchRuntime = searchRuntime;
mRaw.postProcessTime = postProcessTime;
mRaw.officialRuntime = officialRuntime;
mRaw.runtime = officialRuntime;
mRaw.searchRelaxationWeightSwitchCount = searchSwitchRelaxationCount;
mRaw.searchWeightSwitchCount = searchSwitchRelaxationCount;
mRaw.searchSwitchRelaxationCount = searchSwitchRelaxationCount;
mRaw.enhancedStatePathModeSwitchCount = searchPathModeSwitchCount;
mRaw.searchPathModeSwitchCount = searchPathModeSwitchCount;
mRaw.finalPathReevaluatedWeightSwitchCount = getf_local(mRaw,'finalPathReevaluatedWeightSwitchCount',getf_local(mRaw,'finalPathWeightSwitchCount',NaN));
mRaw.reevaluatedFinalPathSwitchCount = getf_local(mRaw,'finalPathReevaluatedWeightSwitchCount',NaN);

mPost.expandedNodes = getf_local(stats,'expandedNodes',NaN);
mPost.iterations = getf_local(stats,'iterations',NaN);
mPost.searchRuntime = searchRuntime;
mPost.postProcessTime = postProcessTime;
mPost.officialRuntime = officialRuntime;
mPost.runtime = officialRuntime;
mPost.searchRelaxationWeightSwitchCount = searchSwitchRelaxationCount;
mPost.searchWeightSwitchCount = searchSwitchRelaxationCount;
mPost.searchSwitchRelaxationCount = searchSwitchRelaxationCount;
mPost.enhancedStatePathModeSwitchCount = searchPathModeSwitchCount;
mPost.searchPathModeSwitchCount = searchPathModeSwitchCount;
mPost.finalPathReevaluatedWeightSwitchCount = getf_local(mPost,'finalPathReevaluatedWeightSwitchCount',getf_local(mPost,'finalPathWeightSwitchCount',NaN));
mPost.reevaluatedFinalPathSwitchCount = getf_local(mPost,'finalPathReevaluatedWeightSwitchCount',NaN);
end

function m = failure_metrics_local(stats)
m = struct( ...
    'pathLength', NaN, ...
    'minClearance', NaN, ...
    'avgClearance', NaN, ...
    'totalEvalCost', NaN, ...
    'totalEvalCost_37', NaN, ...
    'totalEvalCost_55', NaN, ...
    'totalEvalCost_73', NaN, ...
    'searchLikeCost', NaN, ...
    'finalPathReevaluatedWeightSwitchCount', NaN, ...
    'weightSwitchCount', NaN, ...
    'finalPathWeightSwitchCount', NaN, ...
    'reevaluatedFinalPathSwitchCount', NaN, ...
    'searchRelaxationWeightSwitchCount', getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN)), ...
    'searchWeightSwitchCount', getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN)), ...
    'searchSwitchRelaxationCount', getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN)), ...
    'enhancedStatePathModeSwitchCount', getf_local(stats,'enhancedStatePathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN)), ...
    'searchPathModeSwitchCount', getf_local(stats,'enhancedStatePathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN)), ...
    'expandedNodes', getf_local(stats,'expandedNodes',NaN), ...
    'iterations', getf_local(stats,'iterations',NaN), ...
    'runtime', getf_local(stats,'runtime',NaN), ...
    'searchRuntime', getf_local(stats,'searchRuntime',getf_local(stats,'runtime',NaN)), ...
    'postProcessTime', NaN, ...
    'officialRuntime', getf_local(stats,'searchRuntime',getf_local(stats,'runtime',NaN)), ...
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

function row = make_row_local(spec, density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, m, stats, params)
row = {spec.groupName, density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, ...
    spec.parameterName, getf_local(params,'sensitivityValue',NaN), ...
    m.pathLength, m.minClearance, m.avgClearance, ...
    m.totalEvalCost, m.totalEvalCost_37, m.totalEvalCost_55, m.totalEvalCost_73, m.searchLikeCost, ...
    getf_local(m,'finalPathReevaluatedWeightSwitchCount',getf_local(m,'finalPathWeightSwitchCount',NaN)), getf_local(m,'weightSwitchCount',NaN), getf_local(m,'finalPathWeightSwitchCount',NaN), getf_local(m,'reevaluatedFinalPathSwitchCount',getf_local(m,'finalPathReevaluatedWeightSwitchCount',getf_local(m,'finalPathWeightSwitchCount',NaN))), ...
    getf_local(m,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN))), getf_local(m,'searchWeightSwitchCount',getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN))), getf_local(m,'searchSwitchRelaxationCount',getf_local(stats,'searchRelaxationWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN))), ...
    getf_local(m,'enhancedStatePathModeSwitchCount',getf_local(stats,'enhancedStatePathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN))), getf_local(m,'searchPathModeSwitchCount',getf_local(stats,'enhancedStatePathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN))), ...
    getf_local(m,'expandedNodes',NaN), getf_local(m,'iterations',NaN), getf_local(m,'runtime',NaN), getf_local(m,'searchRuntime',NaN), getf_local(m,'postProcessTime',NaN), getf_local(m,'officialRuntime',getf_local(m,'runtime',NaN)), ...
    m.avgComplexity, m.minComplexity, m.maxComplexity, ...
    m.avgWr, m.minWr, m.maxWr, m.avgWe, m.minWe, m.maxWe, ...
    m.avgRiskSample, m.minRiskSample, m.maxRiskSample, ...
    getf_local(stats,'openPeak',NaN), getf_local(stats,'finalCost',NaN), ...
    params.TL, params.TH, params.kLogistic, params.Cmid, ...
    params.resolution, params.mapSize(1), params.mapSize(2), params.mapSize(3), ...
    params.startPtMeters(1), params.startPtMeters(2), params.startPtMeters(3), ...
    params.goalPtMeters(1), params.goalPtMeters(2), params.goalPtMeters(3), ...
    params.clearanceTargetMeters, params.riskGain, params.inverseRiskGain, params.riskSearchRadiusMeters, params.riskClamp};
end

function C = summarize_curve_local(T, spec)
if ~ismember('pathStage', T.Properties.VariableNames)
    T.pathStage = repmat({'unspecified'}, height(T), 1);
end
if ~ismember('officialFileRole', T.Properties.VariableNames)
    T.officialFileRole = repmat({'unspecified'}, height(T), 1);
end
if ~ismember('searchSuccess', T.Properties.VariableNames)
    T.searchSuccess = T.success;
end
if ~ismember('postSuccess', T.Properties.VariableNames)
    T.postSuccess = T.success;
end

rows = {};
for i = 1:numel(spec.methodList)
    m = spec.methodList{i};
    sub = T(strcmp(T.method, m), :);
    if isempty(sub), continue; end
    stageLabel = first_or_default_local(sub.pathStage, 'unspecified');
    roleLabel = first_or_default_local(sub.officialFileRole, 'unspecified');
    row = {spec.groupName, stageLabel, roleLabel, 'success_only_curve_summary', spec.parameterName, m, sub.parameterValue(1), ...
        height(sub), sum(sub.success == 1), mean(sub.success == 1), sum(sub.searchSuccess == 1), mean(sub.searchSuccess == 1), sum(sub.postSuccess == 1), mean(sub.postSuccess == 1)};
    for k = 1:numel(spec.curveMetrics)
        metricName = spec.curveMetrics{k};
        x = sub.(metricName);
        x = x(sub.success == 1 & isfinite(x));
        row{end+1} = mean_or_nan_local(x); %#ok<AGROW>
        row{end+1} = std_or_zero_local(x); %#ok<AGROW>
        row{end+1} = ci95_or_zero_local(x); %#ok<AGROW>
    end
    rows(end+1,:) = row; %#ok<AGROW>
end

varNames = {'groupName','pathStage','officialFileRole','qualityMetricScope','parameterName','method','parameterValue', ...
    'nCases','nSuccess','successRate','nSearchSuccess','searchSuccessRate','nPostSuccess','postSuccessRate'};
for k = 1:numel(spec.curveMetrics)
    metricName = spec.curveMetrics{k};
    varNames{end+1} = [metricName '_mean']; %#ok<AGROW>
    varNames{end+1} = [metricName '_std']; %#ok<AGROW>
    varNames{end+1} = [metricName '_ci95']; %#ok<AGROW>
end

if isempty(rows)
    C = cell2table(cell(0, numel(varNames)), 'VariableNames', varNames);
else
    C = cell2table(rows, 'VariableNames', varNames);
    C = sortrows(C, 'parameterValue');
end
end

function make_path_figure_local(fig, buildings, pathStore, successStore, startPt, goalPt, params, methodList, figTitle)
figure(fig); clf(fig); set(fig, 'Color', 'w');
ax = axes('Parent', fig);
hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on'); axis(ax, 'equal'); view(ax, 38, 28);
coordScale = params.resolution;
axisSize = params.mapSize .* coordScale;
xlim(ax, [1 axisSize(1)]); ylim(ax, [1 axisSize(2)]); zlim(ax, [1 axisSize(3)]);
xlabel(ax, 'X(m)'); ylabel(ax, 'Y(m)'); zlabel(ax, 'Z(m)');
title(ax, figTitle, 'FontWeight', 'bold');
for i = 1:size(buildings, 1)
    b = buildings(i,:) * coordScale;
    draw_cuboid_local(ax, b, [0.70 0.78 0.82], [0.40 0.46 0.52], 0.22);
end
colors = lines(numel(methodList));
legendHandles = []; legendLabels = {};
for i = 1:numel(methodList)
    fn = sanitize_field_name_local(methodList{i});
    if isfield(pathStore, fn) && isfield(successStore, fn) && successStore.(fn) && ~isempty(pathStore.(fn))
        p = pathStore.(fn) * coordScale;
        h = plot3(ax, p(:,1), p(:,2), p(:,3), '-', 'LineWidth', 2.0, 'Color', colors(i,:));
        legendHandles(end+1) = h; %#ok<AGROW>
        legendLabels{end+1} = pretty_variant_label_local(methodList{i}); %#ok<AGROW>
    end
end
s = startPt * coordScale;
g = goalPt * coordScale;
hStart = scatter3(ax, s(1), s(2), s(3), 120, 'filled', 'MarkerFaceColor', [0.10 0.90 0.10], 'MarkerEdgeColor', 'k');
hGoal = scatter3(ax, g(1), g(2), g(3), 120, 'filled', 'MarkerFaceColor', [0.90 0.10 0.90], 'MarkerEdgeColor', 'k');
legendHandles = [legendHandles, hStart, hGoal];
legendLabels = [legendLabels, {'Start', 'Goal'}];
legend(ax, legendHandles, legendLabels, 'Location', 'northeastoutside');
camproj(ax, 'perspective');
hold(ax, 'off');
end

function label = pretty_variant_label_local(methodName)
if startsWith(methodName, 'width_')
    label = ['W=' strrep(erase(methodName, 'width_'), '_', '.')];
elseif startsWith(methodName, 'k_')
    label = ['k=' strrep(erase(methodName, 'k_'), '_', '.')];
elseif startsWith(methodName, 'cmid_')
    label = ['Cmid=' strrep(erase(methodName, 'cmid_'), '_', '.')];
else
    label = methodName;
end
end

function draw_cuboid_local(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);
V = [x, y, z; x+dx, y, z; x+dx, y+dy, z; x, y+dy, z; x, y, z+dz; x+dx, y, z+dz; x+dx, y+dy, z+dz; x, y+dy, z+dz];
F = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];
patch(ax, 'Vertices', V, 'Faces', F, 'FaceColor', faceColor, 'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, 'LineWidth', 0.5, 'HandleVisibility', 'off');
end

function s = sanitize_field_name_local(methodName)
s = regexprep(lower(methodName), '[^a-zA-Z0-9_]', '_');
end

function v = getf_local(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function v = mean_or_nan_local(x)
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = std_or_zero_local(x)
if numel(x) <= 1, v = 0; else, v = std(x); end
end

function v = ci95_or_zero_local(x)
n = numel(x);
if n <= 1
    v = 0;
else
    v = 1.96 * std(x) / sqrt(n);
end
end

function v = first_or_default_local(x, defaultVal)
if isempty(x)
    v = defaultVal;
elseif iscell(x)
    v = x{1};
elseif isstring(x)
    v = char(x(1));
else
    v = x(1);
end
end

function s = upper_first_local(x)
if isempty(x)
    s = x;
else
    s = [upper(x(1)) x(2:end)];
end
end
