clc; clear; close all;
set(groot, 'defaultAxesFontName', 'Arial');
set(groot, 'defaultTextFontName', 'Arial');
set(groot, 'defaultLegendFontName', 'Arial');

% Main A-star-family manuscript comparison:
% fixed_astar / weighted_astar / dynamic_weight_astar / theta_astar / esdf_astar / ara_astar / SA_CRP_Astar
%
%        totalEvalCost_37 : 0.30 / 0.70
%        totalEvalCost_55 : 0.50 / 0.50
%        totalEvalCost_73 : 0.70 / 0.30
%
runMode = 'full';   % 'debug3' | 'quick' | 'full'
densityList = {'low','medium','high'};   % 'low','medium','high'
seedBase = 1000;

% ===== optional switches =====
showLastRound3DFigure = true;   % true/false: pop up the last benchmark round 3D figure after the run
saveBoxplotFigures = false;     % true/false: save sec63_box_* boxplot PNG files
lastRound3DFigurePosition = [100 80 1560 760];

% Hard minimum obstacle distance switch (shared by all planners).
% Allowed values: 0 / 10 / 15 / 20 (meters).
%   0  -> off
%   10 -> require at least 10 m clearance
%   15 -> require at least 15 m clearance
%   20 -> require at least 20 m clearance
hardMinObstacleDistanceMeters = 0;

outDir = fullfile(pwd, 'results');
figDir = fullfile(pwd, 'figs');
if ~exist(outDir, 'dir'), mkdir(outDir); end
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

            rowIdx = rowIdx + 1;
            rowsRaw(rowIdx,:) = make_row_sec63(density, k, seed, methodName, searchSuccessVal, searchSuccessVal, postSuccessVal, metricsRaw, stats, params); %#ok<SAGROW>
            rowsPost(rowIdx,:) = make_row_sec63(density, k, seed, methodName, postSuccessVal, searchSuccessVal, postSuccessVal, metricsPost, stats, params); %#ok<SAGROW>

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
        lastRoundTitle = sprintf('%s-density representative path comparison', upper_first(density));

        fig = figure('Color','w', 'Position', [100 80 1360 820]);
        make_path_figure_sec63(fig, buildings, pathStore, successStore, startPt, goalPt, params, ...
            lastRoundTitle);

        figName = sprintf('sec63_paths_%s_map%03d_%s', lower(density), k, lower(runMode));
        if ~exist(figDir, 'dir')
            mkdir(figDir);
        end

        set(fig, 'Color', 'w');
        set(fig, 'InvertHardcopy', 'off');

        % -------- High-resolution raster export only --------
        pngPath = fullfile(figDir, [figName, '.png']);
        exportgraphics(fig, pngPath, ...
            'Resolution', 400, ...
            'BackgroundColor', 'white');

        fprintf('Saved route figure:\n  %s\n', pngPath);
        close(fig);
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
    'clearanceTarget_m','riskGain','inverseRiskGain','riskSearchRadius_m','riskClamp'};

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
lastRoundTitle);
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

function row = make_row_sec63(density, mapId, seed, method, successVal, searchSuccessVal, postSuccessVal, m, stats, params)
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
    params.riskSearchRadiusMeters, params.riskClamp};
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

coordScale = params.resolution;
axisSize   = params.mapSize .* coordScale;

% keep input for compatibility, but do not display a global title
if nargin < 8 %#ok<INUSD>
    figTitle = '';
end

% =========================
% Axes layout
% Left 3D panel lowered together with the legend
% Right top-view panel slightly smaller and moved further right
% =========================
set(fig, 'Units', 'centimeters');
figPos = get(fig, 'Position');
if figPos(3) < 36 || figPos(4) < 24
    figPos(3) = max(figPos(3), 36);
    figPos(4) = max(figPos(4), 24);
    set(fig, 'Position', figPos);
end

ax3d = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [1.9 0.8 14.8 14.8]);
hold(ax3d, 'on');
grid(ax3d, 'on');
box(ax3d, 'on');
axis(ax3d, 'equal');
view(ax3d, 40, 24);
camproj(ax3d, 'perspective');
ax3d.GridAlpha      = 0.08;
ax3d.MinorGridAlpha = 0.04;
ax3d.LineWidth      = 0.8;
ax3d.FontSize       = 12;
ax3d.FontName       = 'Arial';
ax3d.Layer          = 'top';
xlim(ax3d, [1 axisSize(1)]);
ylim(ax3d, [1 axisSize(2)]);
zlim(ax3d, [1 axisSize(3)]);
xlabel(ax3d, 'X [m]', 'FontSize', 13, 'FontName', 'Arial');
ylabel(ax3d, 'Y [m]', 'FontSize', 13, 'FontName', 'Arial');
zlabel(ax3d, 'Z [m]', 'FontSize', 13, 'FontName', 'Arial');

axTop = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [24.2 4.0 10.8 10.8]);
hold(axTop, 'on');
grid(axTop, 'on');
box(axTop, 'on');
axis(axTop, 'equal');
view(axTop, 2);
axTop.GridAlpha      = 0.08;
axTop.MinorGridAlpha = 0.04;
axTop.LineWidth      = 0.8;
axTop.FontSize       = 12;
axTop.FontName       = 'Arial';
axTop.Layer          = 'top';
xlim(axTop, [1 axisSize(1)]);
ylim(axTop, [1 axisSize(2)]);
xlabel(axTop, 'X [m]', 'FontSize', 13, 'FontName', 'Arial');
ylabel(axTop, 'Y [m]', 'FontSize', 13, 'FontName', 'Arial');

% Match top-view ticks/range to 3D panel x-y axes
axTop.XLim  = ax3d.XLim;
axTop.YLim  = ax3d.YLim;
axTop.XTick = ax3d.XTick;
axTop.YTick = ax3d.YTick;

% =========================
% Draw buildings
% =========================
buildingFace = [0.73 0.80 0.85];
buildingEdge = [0.52 0.59 0.64];
for i = 1:size(buildings, 1)
    b = buildings(i,:) * coordScale;
    draw_cuboid_local(ax3d, b, buildingFace, buildingEdge, 1.0);
    draw_footprint_local(axTop, b, buildingFace, buildingEdge, 1.0);
end

% =========================
% Draw paths
% =========================
styleMap    = get_method_style_map();
methodOrder = {'fixed_astar','weighted_astar','dynamic_weight_astar', ...
               'theta_astar','esdf_astar','ara_astar','SA_CRP_Astar'};

legendHandles = gobjects(0);
legendLabels  = {};

for i = 1:numel(methodOrder)
    fn = methodOrder{i};
    if isfield(pathStore, fn) && isfield(successStore, fn) && ...
            successStore.(fn) && ~isempty(pathStore.(fn))

        p  = pathStore.(fn) * coordScale;
        st = styleMap.(fn);

        h3 = plot3(ax3d, p(:,1), p(:,2), p(:,3), '-', ...
            'LineWidth', st.lineWidth, 'Color', st.color);

        plot(axTop, p(:,1), p(:,2), '-', ...
            'LineWidth', st.lineWidth, 'Color', st.color);

        legendHandles(end+1) = h3; %#ok<AGROW>
        legendLabels{end+1}  = st.label; %#ok<AGROW>
    end
end

% =========================
% Start / Goal
% =========================
s = startPt * coordScale;
g = goalPt  * coordScale;

hStart3 = scatter3(ax3d, s(1), s(2), s(3), 95, 'filled', ...
    'MarkerFaceColor', [0.12 0.86 0.18], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
hGoal3  = scatter3(ax3d, g(1), g(2), g(3), 95, 'filled', ...
    'MarkerFaceColor', [0.88 0.18 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);

scatter(axTop, s(1), s(2), 70, 'filled', ...
    'MarkerFaceColor', [0.12 0.86 0.18], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
scatter(axTop, g(1), g(2), 70, 'filled', ...
    'MarkerFaceColor', [0.88 0.18 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);

legendHandles = [legendHandles, hStart3, hGoal3];
legendLabels  = [legendLabels, {'Start', 'Goal'}];

% Legend inside the 3D panel: 3 columns, centered near the top of the left panel
lgd = legend(ax3d, legendHandles, legendLabels, ...
    'Location', 'north', ...
    'NumColumns', 3, ...
    'FontSize', 11.5, ...
    'FontName', 'Arial', ...
    'Box', 'on');
lgd.Color     = [1 1 1];
lgd.EdgeColor = [0.70 0.70 0.70];
lgd.ItemTokenSize = [18, 10];
lgd.Units = 'centimeters';
ax3dPos = get(ax3d, 'Position');   % [x y w h] in centimeters
lgd.Position = [ax3dPos(1) + 0.8, ax3dPos(2) + ax3dPos(4) - 2.2, ax3dPos(3) - 1.6, 1.7];

hold(ax3d, 'off');
hold(axTop, 'off');
end

function styleMap = get_method_style_map()
styleMap = struct();

styleMap.fixed_astar.label = 'Fixed A*';
styleMap.fixed_astar.color = [0.10 0.45 0.82];
styleMap.fixed_astar.lineWidth = 1.5;

styleMap.weighted_astar.label = 'Weighted A*';
styleMap.weighted_astar.color = [0.15 0.68 0.88];
styleMap.weighted_astar.lineWidth = 1.5;

styleMap.dynamic_weight_astar.label = 'Dynamic Weight A*';
styleMap.dynamic_weight_astar.color = [0.24 0.68 0.46];
styleMap.dynamic_weight_astar.lineWidth = 1.5;

styleMap.theta_astar.label = 'Theta*';
styleMap.theta_astar.color = [0.46 0.24 0.76];
styleMap.theta_astar.lineWidth = 2.2;

styleMap.esdf_astar.label = 'ESDF-A*';
styleMap.esdf_astar.color = [0.00 0.62 0.28];
styleMap.esdf_astar.lineWidth = 1.6;

styleMap.ara_astar.label = 'ARA*';
styleMap.ara_astar.color = [0.86 0.56 0.12];
styleMap.ara_astar.lineWidth = 2.2;

styleMap.SA_CRP_Astar.label = 'SA-CRP-A*';
styleMap.SA_CRP_Astar.color = [0.92 0.22 0.10];
styleMap.SA_CRP_Astar.lineWidth = 3.2;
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

function draw_footprint_local(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2);
dx = b(4); dy = b(5);
patch(ax, [x x+dx x+dx x], [y y y+dy y+dy], faceColor, ...
    'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end

function t = normalize_path_figure_title(~)
t = 'Representative path comparison in an urban obstacle scenario';
end
function s = upper_first(s)
if isempty(s), return; end
s = char(s);
s(1) = upper(s(1));
end
