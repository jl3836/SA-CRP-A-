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


function s = upper_first(s)
if isempty(s), return; end
s = char(s);
s(1) = upper(s(1));
end


function [S, P] = summarize_benchmark_sec63(T, proposedMethod)
if nargin < 2 || isempty(proposedMethod)
    proposedMethod = 'SA_CRP_Astar';
end

densities = unique(string(T.density), 'stable');
methods   = unique(string(T.method), 'stable');

summaryRows = {};
for di = 1:numel(densities)
    dname = densities(di);
    Td = T(strcmp(string(T.density), dname), :);
    for mi = 1:numel(methods)
        mname = methods(mi);
        Tm = Td(strcmp(string(Td.method), mname), :);
        if isempty(Tm), continue; end

        succMask = table_success_mask(Tm);
        nAll  = height(Tm);
        nSucc = sum(succMask);

        summaryRows(end+1, :) = make_summary_row( ... %#ok<AGROW>
            char(dname), char(mname), nAll, ...
            mean_or_nan(Tm.success), ...
            mean_or_nan(Tm.searchSuccess), ...
            mean_or_nan(Tm.postSuccess), ...
            nSucc, ...
            mean_std_pair(Tm.pathLength(succMask)), ...
            mean_std_pair(Tm.avgClearance(succMask)), ...
            mean_std_pair(Tm.totalEvalCost_37(succMask)), ...
            mean_std_pair(Tm.totalEvalCost_55(succMask)), ...
            mean_std_pair(Tm.totalEvalCost_73(succMask)), ...
            mean_std_pair(Tm.searchRuntime(succMask | ~succMask)), ...
            mean_std_pair(Tm.officialRuntime(succMask)), ...
            mean_std_pair(Tm.searchRelaxationWeightSwitchCount(succMask)), ...
            mean_std_pair(Tm.finalPathReevaluatedWeightSwitchCount(succMask)), ...
            mean_std_pair(Tm.enhancedStatePathModeSwitchCount(succMask)) ...
            );
    end
end

S = cell2table(summaryRows, 'VariableNames', { ...
    'density','method','nAll', ...
    'successRate','searchSuccessRate','postSuccessRate','nSuccess', ...
    'pathLength_mean','pathLength_std', ...
    'avgClearance_mean','avgClearance_std', ...
    'totalEvalCost_37_mean','totalEvalCost_37_std', ...
    'totalEvalCost_55_mean','totalEvalCost_55_std', ...
    'totalEvalCost_73_mean','totalEvalCost_73_std', ...
    'searchRuntime_mean','searchRuntime_std', ...
    'officialRuntime_mean','officialRuntime_std', ...
    'searchSwitch_mean','searchSwitch_std', ...
    'finalPathSwitch_mean','finalPathSwitch_std', ...
    'modeSwitch_mean','modeSwitch_std'});

pairedRows = {};
for di = 1:numel(densities)
    dname = densities(di);
    Td = T(strcmp(string(T.density), dname), :);
    Tp = Td(strcmp(string(Td.method), string(proposedMethod)), :);
    if isempty(Tp), continue; end

    for mi = 1:numel(methods)
        mname = methods(mi);
        if strcmp(string(mname), string(proposedMethod))
            continue;
        end
        Tb = Td(strcmp(string(Td.method), mname), :);
        if isempty(Tb), continue; end

        TpSort = sortrows(Tp, {'map_id','seed'});
        TbSort = sortrows(Tb, {'map_id','seed'});
        [keysP, idxP] = make_keys(TpSort);
        [keysB, idxB] = make_keys(TbSort);
        [commonKeys, ia, ib] = intersect(keysP, keysB, 'stable');

        if isempty(commonKeys)
            continue;
        end

        TpCommon = TpSort(idxP(ia), :);
        TbCommon = TbSort(idxB(ib), :);

        succP = table_success_mask(TpCommon);
        succB = table_success_mask(TbCommon);
        commonSucc = succP & succB;

        pairedRows(end+1, :) = make_paired_row( ... %#ok<AGROW>
            char(dname), char(mname), char(proposedMethod), ...
            numel(commonKeys), ...
            sum(commonSucc), ...
            mean_or_nan(Tb.success), mean_or_nan(Tp.success), ...
            mean_std_pair(TpCommon.pathLength(commonSucc) - TbCommon.pathLength(commonSucc)), ...
            mean_std_pair(TpCommon.avgClearance(commonSucc) - TbCommon.avgClearance(commonSucc)), ...
            mean_std_pair(TpCommon.totalEvalCost_55(commonSucc) - TbCommon.totalEvalCost_55(commonSucc)), ...
            mean_std_pair(TpCommon.officialRuntime(commonSucc) - TbCommon.officialRuntime(commonSucc)), ...
            mean_or_nan((TpCommon.pathLength(commonSucc) < TbCommon.pathLength(commonSucc)) * 1.0), ...
            mean_or_nan((TpCommon.avgClearance(commonSucc) > TbCommon.avgClearance(commonSucc)) * 1.0), ...
            mean_or_nan((TpCommon.totalEvalCost_55(commonSucc) < TbCommon.totalEvalCost_55(commonSucc)) * 1.0), ...
            mean_or_nan((TpCommon.officialRuntime(commonSucc) < TbCommon.officialRuntime(commonSucc)) * 1.0) ...
            );
    end
end

P = cell2table(pairedRows, 'VariableNames', { ...
    'density','baselineMethod','proposedMethod','nMatched','nCommonSuccess', ...
    'baselineSuccessRate','proposedSuccessRate', ...
    'deltaPathLength_mean','deltaPathLength_std', ...
    'deltaAvgClearance_mean','deltaAvgClearance_std', ...
    'deltaTotalEvalCost_55_mean','deltaTotalEvalCost_55_std', ...
    'deltaOfficialRuntime_mean','deltaOfficialRuntime_std', ...
    'winRate_pathLength','winRate_avgClearance','winRate_totalEvalCost_55','winRate_officialRuntime'});
end

function row = make_summary_row(density, method, nAll, successRate, searchSuccessRate, postSuccessRate, nSuccess, varargin)
row = [{density, method, nAll, successRate, searchSuccessRate, postSuccessRate, nSuccess}, varargin];
row = [row{:}];
end

function row = make_paired_row(density, baselineMethod, proposedMethod, nMatched, nCommonSuccess, baselineSuccessRate, proposedSuccessRate, varargin)
row = [{density, baselineMethod, proposedMethod, nMatched, nCommonSuccess, baselineSuccessRate, proposedSuccessRate}, varargin];
row = [row{:}];
end

function [keys, idx] = make_keys(T)
idx = (1:height(T))';
keys = strcat(string(T.map_id), "_", string(T.seed));
end

function tf = table_success_mask(T)
if ismember('success', T.Properties.VariableNames)
    tf = T.success == 1;
elseif ismember('postSuccess', T.Properties.VariableNames)
    tf = T.postSuccess == 1;
else
    tf = true(height(T),1);
end
tf = tf & ~isnan(double(tf));
end

function out = mean_or_nan(x)
x = x(~isnan(x));
if isempty(x)
    out = NaN;
else
    out = mean(x);
end
end

function vals = mean_std_pair(x)
x = x(~isnan(x));
if isempty(x)
    vals = {NaN, NaN};
    return;
end
if islogical(x)
    x = double(x);
end
vals = {mean(x), std(x, 0)};
end
