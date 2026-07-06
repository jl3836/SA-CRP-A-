function main_ablation_structural_sec64(runMode, showFigures, saveFigures)
%MAIN_ABLATION_STRUCTURAL_SEC64 Structural ablation benchmark.
% Variants:
%   1) full
%   2) position_only_hysteresis
%   3) single_threshold
%   4) no_hysteresis
%   5) fixed_weight
%
% Official setting: medium density only.
%
% Default reproducibility-package behavior:
%   main_ablation_structural_sec64('full')
% runs without opening figures and without exporting PNG files.
% To show the last route preview only, pass showFigures=true.
% To export ablation PNG files explicitly, pass saveFigures=true.

if nargin < 1 || isempty(runMode)
    runMode = 'full';    % 'debug3' | 'quick' | 'full'
end
if nargin < 2 || isempty(showFigures)
    showFigures = false;
end
if nargin < 3 || isempty(saveFigures)
    saveFigures = false;
end
seedBase = 3000;
showLastRound3DFigure = logical(showFigures);
savePerMapFigures = logical(saveFigures);
lastRound3DFigurePosition = [100 80 1360 820];
hardMinObstacleDistanceMeters = 0;

outDir = fullfile(pwd, 'results_ablation');
figDir = fullfile(pwd, 'figs_ablation');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if savePerMapFigures && ~exist(figDir, 'dir'), mkdir(figDir); end

params0 = get_compare_params_ablation_sec64(runMode);
methodList = params0.methodList;
nMaps = params0.nMaps;

fprintf('=== Manuscript Table 8 structural ablation (%s mode) ===\n', runMode);
fprintf('Density: medium\n');
fprintf('Methods: %s\n', strjoin(methodList, ', '));
fprintf('Maps: %d\n', nMaps);
if savePerMapFigures
    fprintf('Figure export: ON\n');
else
    fprintf('Figure export: OFF\n');
end

rowsRaw = {};
rowsPost = {};
rowIdx = 0;

lastRoundBuildings = [];
lastRoundPathStore = struct();
lastRoundSuccessStore = struct();
lastRoundStartPt = [];
lastRoundGoalPt = [];
lastRoundParams = [];
lastRoundTitle = '';

for k = 1:nMaps
    seed = seedBase + k;
    params = get_compare_params_ablation_sec64(runMode);

    rng(seed, 'twister');
    [occ, buildings, startPt, goalPt] = create_city_map_compare(params);

    params.map_id = k;
    params.seed = seed;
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

    fprintf('Map medium_%03d (seed=%d)\n', k, seed);

    pathStore = struct();
    successStore = struct();
    for m = 1:numel(methodList)
        methodName = methodList{m};
        fprintf('  -> %-28s', methodName);
        drawnow;

        tSearch = tic;
        [pathRaw, ok, stats, paramsUsed] = run_one_method_ablation_sec64(methodName, occ, startPt, goalPt, params);
        stats.searchRuntime = toc(tSearch);
        stats.runtime = stats.searchRuntime;

        [metricsRaw, metricsPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = collect_metrics_local(occ, pathRaw, ok, stats, paramsUsed, methodName);

        rowIdx = rowIdx + 1;
        rowsRaw(rowIdx,:) = make_row_local('medium', k, seed, methodName, searchSuccessVal, searchSuccessVal, postSuccessVal, metricsRaw, stats, paramsUsed); %#ok<SAGROW>
        rowsPost(rowIdx,:) = make_row_local('medium', k, seed, methodName, postSuccessVal, searchSuccessVal, postSuccessVal, metricsPost, stats, paramsUsed); %#ok<SAGROW>

        safeName = sanitize_field_name_local(methodName);
        pathStore.(safeName) = pathPostEval;
        successStore.(safeName) = logical(postSuccessVal);

        runtimeShown = getf_local(metricsPost, 'officialRuntime', getf_local(metricsRaw, 'officialRuntime', getf_local(stats, 'searchRuntime', NaN)));
        fprintf(' search=%d post=%d runtime=%.3fs\n', searchSuccessVal, postSuccessVal, runtimeShown);
    end

    lastRoundBuildings = buildings;
    lastRoundPathStore = pathStore;
    lastRoundSuccessStore = successStore;
    lastRoundStartPt = startPt;
    lastRoundGoalPt = goalPt;
    lastRoundParams = params;
    lastRoundTitle = sprintf('Medium density | map %03d | seed %d', k, seed);

    if savePerMapFigures
        fig = figure('Color','w', 'Position', [100 80 1360 820]);
        make_path_figure_local(fig, buildings, pathStore, successStore, startPt, goalPt, params, lastRoundTitle);
        saveas(fig, fullfile(figDir, sprintf('sec64_ablation_paths_medium_map%03d_%s.png', k, lower(runMode))));
        close(fig);
    end
end

varNames = {'density','map_id','seed','method','success','searchSuccess','postSuccess', ...
    'pathLength','minClearance','avgClearance', ...
    'totalEvalCost','totalEvalCost_37','totalEvalCost_55','totalEvalCost_73','searchLikeCost', ...
    'weightSwitchCount','finalPathWeightSwitchCount','reevaluatedFinalPathSwitchCount', ...
    'searchWeightSwitchCount','searchSwitchRelaxationCount','searchPathModeSwitchCount', ...
    'modeConflictCount','modeConflictNodeCount','modeHistoryOverwriteCount','closedModeConflictSkipCount', ...
    'expandedNodes','iterations','runtime','searchRuntime','postProcessTime','officialRuntime', ...
    'avgComplexity','minComplexity','maxComplexity', ...
    'avgWr','minWr','maxWr','avgWe','minWe','maxWe', ...
    'avgRiskSample','minRiskSample','maxRiskSample', ...
    'openPeak','finalCost', ...
    'resolution','mapSizeX','mapSizeY','mapSizeZ', ...
    'startX_m','startY_m','startZ_m','goalX_m','goalY_m','goalZ_m', ...
    'clearanceTarget_m','riskGain','inverseRiskGain','riskSearchRadius_m','riskClamp'};

T_raw = cell2table(rowsRaw, 'VariableNames', varNames);
T_post = cell2table(rowsPost, 'VariableNames', varNames);

resultsFileOfficial = fullfile(outDir, ['sec64_ablation_results_medium_' lower(runMode) '.csv']);
resultsFileRaw = fullfile(outDir, ['sec64_ablation_results_raw_medium_' lower(runMode) '.csv']);
resultsFilePost = fullfile(outDir, ['sec64_ablation_results_post_medium_' lower(runMode) '.csv']);
writetable(T_post, resultsFileOfficial);
writetable(T_raw, resultsFileRaw);
writetable(T_post, resultsFilePost);

[S_raw, P_raw] = summarize_benchmark_sec63(T_raw, 'full');
[S_post, P_post] = summarize_benchmark_sec63(T_post, 'full');

summaryFileOfficial = fullfile(outDir, ['sec64_ablation_summary_medium_' lower(runMode) '.csv']);
summaryFileRaw = fullfile(outDir, ['sec64_ablation_summary_raw_medium_' lower(runMode) '.csv']);
summaryFilePost = fullfile(outDir, ['sec64_ablation_summary_post_medium_' lower(runMode) '.csv']);
writetable(S_post, summaryFileOfficial);
writetable(S_raw, summaryFileRaw);
writetable(S_post, summaryFilePost);

pairedFileOfficial = fullfile(outDir, ['sec64_ablation_vs_full_medium_' lower(runMode) '.csv']);
pairedFileRaw = fullfile(outDir, ['sec64_ablation_vs_full_raw_medium_' lower(runMode) '.csv']);
pairedFilePost = fullfile(outDir, ['sec64_ablation_vs_full_post_medium_' lower(runMode) '.csv']);
writetable(P_post, pairedFileOfficial);
writetable(P_raw, pairedFileRaw);
writetable(P_post, pairedFilePost);

paperFile = fullfile(outDir, ['sec64_ablation_paper_tables_medium_' lower(runMode) '.xlsx']);
T_paper = make_paper_table_local(S_post, methodList);
if exist(paperFile, 'file'), delete(paperFile); end
writetable(T_paper, paperFile, 'Sheet', 'paper_table');
writetable(S_post, paperFile, 'Sheet', 'summary_post');
writetable(P_post, paperFile, 'Sheet', 'paired_vs_full');
writetable(T_post, paperFile, 'Sheet', 'post_each_map');
writetable(T_raw, paperFile, 'Sheet', 'raw_each_map');

if savePerMapFigures
    for i = 1:numel(params0.boxplotMetrics)
        metricName = params0.boxplotMetrics{i};
        metricTitle = params0.boxplotMetricTitles{i};
        fig = figure('Color','w', 'Position', [100 100 620 460]);
        plot_metric_box_by_density_sec63(T_post, metricName, methodList, metricTitle, 'medium');
        sgtitle(['Manuscript Table 8 MEDIUM structural ablation - ' metricTitle]);
        saveas(fig, fullfile(figDir, ['sec64_ablation_box_medium_' metricName '_' lower(runMode) '.png']));
        close(fig);
    end
end

if showLastRound3DFigure && ~isempty(lastRoundBuildings)
    figLast = figure('Color','w', 'Position', lastRound3DFigurePosition, 'Name', 'Last ablation round 3D routes');
    make_path_figure_local(figLast, lastRoundBuildings, lastRoundPathStore, lastRoundSuccessStore, ...
        lastRoundStartPt, lastRoundGoalPt, lastRoundParams, [lastRoundTitle ' | LAST ROUND']);
end

fprintf('\nSaved official structural ablation results to:\n%s\n', resultsFileOfficial);
fprintf('Saved official structural ablation summary to:\n%s\n', summaryFileOfficial);
fprintf('Saved official structural ablation paired deltas to:\n%s\n', pairedFileOfficial);
fprintf('Saved paper-ready structural ablation workbook to:\n%s\n', paperFile);
fprintf('\nAll done.\n');
end

function [mRaw, mPost, searchSuccessVal, postSuccessVal, pathRawEval, pathPostEval] = collect_metrics_local(occ, pathRaw, ok, stats, params, methodName)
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
    mRaw.searchRuntime = searchRuntime; mRaw.postProcessTime = postProcessTime; mRaw.officialRuntime = officialRuntime; mRaw.runtime = officialRuntime;
    mPost.searchRuntime = searchRuntime; mPost.postProcessTime = postProcessTime; mPost.officialRuntime = officialRuntime; mPost.runtime = officialRuntime;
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
    mPost = failure_metrics_local(stats);
end
searchPathModeSwitchCount = getf_local(stats,'pathModeSwitchCount',NaN);
searchSwitchRelaxationCount = getf_local(stats,'searchWeightSwitchCount',NaN);
mRaw.expandedNodes = getf_local(stats,'expandedNodes',NaN); mRaw.iterations = getf_local(stats,'iterations',NaN); mRaw.modeConflictCount = getf_local(stats,'modeConflictCount',NaN); mRaw.modeConflictNodeCount = getf_local(stats,'modeConflictNodeCount',NaN); mRaw.modeHistoryOverwriteCount = getf_local(stats,'modeHistoryOverwriteCount',NaN); mRaw.closedModeConflictSkipCount = getf_local(stats,'closedModeConflictSkipCount',NaN); mRaw.searchRuntime = searchRuntime; mRaw.postProcessTime = postProcessTime; mRaw.officialRuntime = officialRuntime; mRaw.runtime = officialRuntime; mRaw.searchWeightSwitchCount = searchSwitchRelaxationCount; mRaw.searchSwitchRelaxationCount = searchSwitchRelaxationCount; mRaw.searchPathModeSwitchCount = searchPathModeSwitchCount; mRaw.reevaluatedFinalPathSwitchCount = getf_local(mRaw,'finalPathWeightSwitchCount',NaN);
mPost.expandedNodes = getf_local(stats,'expandedNodes',NaN); mPost.iterations = getf_local(stats,'iterations',NaN); mPost.modeConflictCount = getf_local(stats,'modeConflictCount',NaN); mPost.modeConflictNodeCount = getf_local(stats,'modeConflictNodeCount',NaN); mPost.modeHistoryOverwriteCount = getf_local(stats,'modeHistoryOverwriteCount',NaN); mPost.closedModeConflictSkipCount = getf_local(stats,'closedModeConflictSkipCount',NaN); mPost.searchRuntime = searchRuntime; mPost.postProcessTime = postProcessTime; mPost.officialRuntime = officialRuntime; mPost.runtime = officialRuntime; mPost.searchWeightSwitchCount = searchSwitchRelaxationCount; mPost.searchSwitchRelaxationCount = searchSwitchRelaxationCount; mPost.searchPathModeSwitchCount = searchPathModeSwitchCount; mPost.reevaluatedFinalPathSwitchCount = getf_local(mPost,'finalPathWeightSwitchCount',NaN);
end

function m = failure_metrics_local(stats)
m = struct('pathLength', NaN, 'minClearance', NaN, 'avgClearance', NaN, 'totalEvalCost', NaN, 'totalEvalCost_37', NaN, 'totalEvalCost_55', NaN, 'totalEvalCost_73', NaN, 'searchLikeCost', NaN, 'weightSwitchCount', NaN, 'finalPathWeightSwitchCount', NaN, 'reevaluatedFinalPathSwitchCount', NaN, 'searchWeightSwitchCount', getf_local(stats,'searchWeightSwitchCount',NaN), 'searchSwitchRelaxationCount', getf_local(stats,'searchWeightSwitchCount',NaN), 'searchPathModeSwitchCount', getf_local(stats,'pathModeSwitchCount',NaN), 'modeConflictCount', getf_local(stats,'modeConflictCount',NaN), 'modeConflictNodeCount', getf_local(stats,'modeConflictNodeCount',NaN), 'modeHistoryOverwriteCount', getf_local(stats,'modeHistoryOverwriteCount',NaN), 'closedModeConflictSkipCount', getf_local(stats,'closedModeConflictSkipCount',NaN), 'expandedNodes', getf_local(stats,'expandedNodes',NaN), 'iterations', getf_local(stats,'iterations',NaN), 'runtime', getf_local(stats,'runtime',NaN), 'searchRuntime', getf_local(stats,'searchRuntime',getf_local(stats,'runtime',NaN)), 'postProcessTime', NaN, 'officialRuntime', getf_local(stats,'searchRuntime',getf_local(stats,'runtime',NaN)), 'avgComplexity', NaN, 'minComplexity', NaN, 'maxComplexity', NaN, 'avgWr', NaN, 'minWr', NaN, 'maxWr', NaN, 'avgWe', NaN, 'minWe', NaN, 'maxWe', NaN, 'avgRiskSample', NaN, 'minRiskSample', NaN, 'maxRiskSample', NaN);
end

function row = make_row_local(density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, m, stats, params)
row = {density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, m.pathLength, m.minClearance, m.avgClearance, m.totalEvalCost, m.totalEvalCost_37, m.totalEvalCost_55, m.totalEvalCost_73, m.searchLikeCost, getf_local(m,'weightSwitchCount',NaN), getf_local(m,'finalPathWeightSwitchCount',NaN), getf_local(m,'reevaluatedFinalPathSwitchCount',getf_local(m,'finalPathWeightSwitchCount',NaN)), getf_local(m,'searchWeightSwitchCount',getf_local(stats,'searchWeightSwitchCount',NaN)), getf_local(m,'searchSwitchRelaxationCount',getf_local(stats,'searchWeightSwitchCount',NaN)), getf_local(m,'searchPathModeSwitchCount',getf_local(stats,'pathModeSwitchCount',NaN)), getf_local(m,'modeConflictCount',getf_local(stats,'modeConflictCount',NaN)), getf_local(m,'modeConflictNodeCount',getf_local(stats,'modeConflictNodeCount',NaN)), getf_local(m,'modeHistoryOverwriteCount',getf_local(stats,'modeHistoryOverwriteCount',NaN)), getf_local(m,'closedModeConflictSkipCount',getf_local(stats,'closedModeConflictSkipCount',NaN)), getf_local(m,'expandedNodes',NaN), getf_local(m,'iterations',NaN), getf_local(m,'runtime',NaN), getf_local(m,'searchRuntime',NaN), getf_local(m,'postProcessTime',NaN), getf_local(m,'officialRuntime',getf_local(m,'runtime',NaN)), m.avgComplexity, m.minComplexity, m.maxComplexity, m.avgWr, m.minWr, m.maxWr, m.avgWe, m.minWe, m.maxWe, m.avgRiskSample, m.minRiskSample, m.maxRiskSample, getf_local(stats,'openPeak',NaN), getf_local(stats,'finalCost',NaN), params.resolution, params.mapSize(1), params.mapSize(2), params.mapSize(3), params.startPtMeters(1), params.startPtMeters(2), params.startPtMeters(3), params.goalPtMeters(1), params.goalPtMeters(2), params.goalPtMeters(3), params.clearanceTargetMeters, params.riskGain, params.inverseRiskGain, params.riskSearchRadiusMeters, params.riskClamp};
end


function T_paper = make_paper_table_local(S, methodList)
%MAKE_PAPER_TABLE_LOCAL Compact table for manuscript reporting.
rows = cell(numel(methodList), 11);
for i = 1:numel(methodList)
    m = methodList{i};
    idx = strcmp(S.method, m);
    if ~any(idx)
        rows(i,:) = {m, NaN, '', '', '', '', '', '', '', '', ''};
        continue;
    end
    s = S(idx,:);
    rows(i,:) = {m, ...
        100 * get_optional_scalar(s, 'successRate', NaN), ...
        required_mean_std_local(s, 'pathLength_mean', 'pathLength_std'), ...
        required_mean_std_local(s, 'avgClearance_mean', 'avgClearance_std'), ...
        required_mean_std_local(s, 'totalEvalCost_55_mean', 'totalEvalCost_55_std'), ...
        required_mean_std_local(s, 'officialRuntime_mean', 'officialRuntime_std'), ...
        required_mean_std_local(s, 'searchSwitchRelaxationCount_mean', 'searchSwitchRelaxationCount_std'), ...
        optional_mean_std_local(s, 'searchPathModeSwitchCount_mean', 'searchPathModeSwitchCount_std'), ...
        optional_mean_std_local(s, 'modeConflictCount_mean', 'modeConflictCount_std'), ...
        optional_mean_std_local(s, 'modeConflictNodeCount_mean', 'modeConflictNodeCount_std'), ...
        optional_mean_std_local(s, 'closedModeConflictSkipCount_mean', 'closedModeConflictSkipCount_std')};
end
T_paper = cell2table(rows, 'VariableNames', {'method','successRate_percent','finalPathLength_mean_std', ...
    'finalAvgClearance_mean_std','finalTotalCost_55_mean_std','officialRuntime_mean_std', ...
    'searchSwitch_mean_std','searchPathModeSwitch_mean_std','modeConflict_mean_std', ...
    'modeConflictNode_mean_std','closedModeConflictSkip_mean_std'});
end

function txt = required_mean_std_local(row, meanField, stdField)
mu = get_optional_scalar(row, meanField, NaN);
sd = get_optional_scalar(row, stdField, NaN);
txt = mean_std_local(mu, sd);
end

function txt = optional_mean_std_local(row, meanField, stdField)
mu = get_optional_scalar(row, meanField, NaN);
sd = get_optional_scalar(row, stdField, NaN);
if isnumeric(mu) && isscalar(mu) && isnan(mu)
    txt = 'N/A';
else
    txt = mean_std_local(mu, sd);
end
end

function v = get_optional_scalar(row, fieldName, defaultValue)
if nargin < 3
    defaultValue = NaN;
end

if istable(row)
    if ismember(fieldName, row.Properties.VariableNames)
        v = row.(fieldName);
        if iscell(v)
            v = v{1};
        elseif numel(v) > 1
            v = v(1);
        end
        if isempty(v)
            v = defaultValue;
        end
    else
        v = defaultValue;
    end
elseif isstruct(row)
    if isfield(row, fieldName)
        v = row.(fieldName);
        if isempty(v)
            v = defaultValue;
        end
    else
        v = defaultValue;
    end
else
    v = defaultValue;
end
end

function txt = mean_std_local(mu, sd)
if ~isfinite(mu)
    txt = 'N/A';
else
    txt = sprintf('%.2f +/- %.2f', mu, sd);
end
end

function v = getf_local(s, name, defaultVal)
if isfield(s, name), v = s.(name); else, v = defaultVal; end
end

function name = sanitize_field_name_local(methodName)
name = regexprep(lower(methodName), '[^a-zA-Z0-9_]', '_');
end

function make_path_figure_local(fig, buildings, pathStore, successStore, startPt, goalPt, params, figTitle)
figure(fig); clf(fig); set(fig, 'Color', 'w');
ax = axes('Parent', fig); hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on'); axis(ax, 'equal'); view(ax, 38, 28);
coordScale = params.resolution; axisSize = params.mapSize .* coordScale;
xlim(ax, [1 axisSize(1)]); ylim(ax, [1 axisSize(2)]); zlim(ax, [1 axisSize(3)]);
xlabel(ax, 'X(m)'); ylabel(ax, 'Y(m)'); zlabel(ax, 'Z(m)'); title(ax, figTitle, 'FontWeight', 'bold');
for i = 1:size(buildings, 1)
    b = buildings(i,:) * coordScale;
    draw_cuboid_local(ax, b, [0.70 0.78 0.82], [0.40 0.46 0.52], 0.22);
end
styleMap = get_method_style_map_local(); legendHandles = []; legendLabels = {}; methodOrder = fieldnames(styleMap);
for i = 1:numel(methodOrder)
    fn = methodOrder{i};
    if isfield(pathStore, fn) && isfield(successStore, fn) && successStore.(fn) && ~isempty(pathStore.(fn))
        p = pathStore.(fn) * coordScale; st = styleMap.(fn);
        h = plot3(ax, p(:,1), p(:,2), p(:,3), '-', 'LineWidth', st.lineWidth, 'Color', st.color);
        legendHandles(end+1) = h; %#ok<AGROW>
        legendLabels{end+1} = st.label; %#ok<AGROW>
    end
end
s = startPt * coordScale; g = goalPt * coordScale;
hStart = scatter3(ax, s(1), s(2), s(3), 120, 'filled', 'MarkerFaceColor', [0.10 0.90 0.10], 'MarkerEdgeColor', 'k');
hGoal = scatter3(ax, g(1), g(2), g(3), 120, 'filled', 'MarkerFaceColor', [0.90 0.10 0.90], 'MarkerEdgeColor', 'k');
legendHandles = [legendHandles, hStart, hGoal]; legendLabels = [legendLabels, {'Start', 'Goal'}];
legend(ax, legendHandles, legendLabels, 'Location', 'northeastoutside'); camproj(ax, 'perspective'); hold(ax, 'off');
end

function styleMap = get_method_style_map_local()
styleMap = struct();
styleMap.full.label = 'Full'; styleMap.full.color = [0.00 0.45 0.85]; styleMap.full.lineWidth = 2.2;
styleMap.position_only_hysteresis.label = 'position-only hysteresis'; styleMap.position_only_hysteresis.color = [0.93 0.69 0.13]; styleMap.position_only_hysteresis.lineWidth = 2.0;
styleMap.single_threshold.label = 'single-threshold'; styleMap.single_threshold.color = [0.49 0.18 0.56]; styleMap.single_threshold.lineWidth = 2.0;
styleMap.no_hysteresis.label = 'no-hysteresis'; styleMap.no_hysteresis.color = [0.47 0.67 0.19]; styleMap.no_hysteresis.lineWidth = 2.0;
styleMap.fixed_weight.label = 'fixed-weight'; styleMap.fixed_weight.color = [0.25 0.25 0.25]; styleMap.fixed_weight.lineWidth = 2.0;
end

function draw_cuboid_local(ax, b, faceColor, edgeColor, faceAlpha)
x = [b(1), b(1)+b(4)]; y = [b(2), b(2)+b(5)]; z = [0, b(6)];
verts = [x(1) y(1) z(1); x(2) y(1) z(1); x(2) y(2) z(1); x(1) y(2) z(1); x(1) y(1) z(2); x(2) y(1) z(2); x(2) y(2) z(2); x(1) y(2) z(2)];
faces = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];
patch(ax, 'Vertices', verts, 'Faces', faces, 'FaceColor', faceColor, 'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.6);
end
