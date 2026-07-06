% RRT* full900 run-level benchmark runner.
% This script writes only to the final cross-family result folder.

clear; clc;

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    scriptDir = pwd;
end
parentDir = fileparts(scriptDir);
addpath(scriptDir);
addpath(parentDir);

resultsDir = fullfile(parentDir, 'results_cross_family_final');
if ~exist(resultsDir, 'dir')
    mkdir(resultsDir);
end

densityList = {'low','medium','high'};
mapIds = 1:30;
runsPerMap = 10;
runMode = 'full900';
paramRunMode = 'full';
seedBase = 1000;
outputFile = fullfile(resultsDir, 'rrt_star_runlevel.csv');

T = load_existing_results(outputFile);
plannedRuns = numel(densityList) * numel(mapIds) * runsPerMap;

fprintf('=== RRT* full900 run-level benchmark ===\n');
fprintf('Output: %s\n', outputFile);
fprintf('Densities: %s\n', strjoin(densityList, ', '));
fprintf('Maps: %s | runs per map: %d\n', mat2str(mapIds), runsPerMap);
fprintf('Planned runs: %d | existing rows: %d\n', plannedRuns, height(T));

for d = 1:numel(densityList)
    density = densityList{d};
    for iMap = 1:numel(mapIds)
        mapId = mapIds(iMap);
        seed = seedBase + d * 1000 + mapId;

        params = get_compare_params_cross_family(density, paramRunMode, 'normal');
        params = merge_structs(params, get_rrt_star_params_cmp(density, paramRunMode));
        params.runMode = runMode;
        params.rrtFullParamMode = paramRunMode;
        params.wrFixed = params.rrtWr;
        params.weFixed = params.rrtWe;

        rng(seed, 'twister');
        [occ, ~, startPt, goalPt] = create_city_map_compare(params);
        params.mapSize = size(occ);
        params.startPt = startPt;
        params.goalPt = goalPt;
        params.startPtMeters = params.resolution .* startPt;
        params.goalPtMeters = params.resolution .* goalPt;
        params.useHardMinObstacleDistance = false;
        params.hardMinObstacleDistanceMeters = 0;
        params.clearanceField = [];

        for runId = 1:runsPerMap
            if is_completed(T, density, mapId, runId)
                fprintf('Skip existing RRT* full900 %s map%03d run%03d\n', density, mapId, runId);
                continue;
            end

            plannerSeed = seed * 100 + runId;
            rng(plannerSeed, 'twister');
            [row, pathPost, stats] = run_single_full900_case( ...
                occ, startPt, goalPt, params, density, mapId, seed, plannerSeed, runMode, runId);

            T = append_result_row(T, row);
            T = sort_results(T, densityList);
            writetable(T, outputFile);

            fprintf('RRT* full900 %s map%03d run%03d success=%d runtime=%.4f s pathNodes=%d treeNodes=%d savedRows=%d\n', ...
                density, mapId, runId, row.success, row.officialRuntime, size(pathPost, 1), stats.numNodes, height(T));
        end
    end
end

T = sort_results(deduplicate_results(T), densityList);
writetable(T, outputFile);
print_summary(T, densityList, outputFile);

function [row, pathPost, stats] = run_single_full900_case(occ, startPt, goalPt, params, density, mapId, seed, plannerSeed, runMode, runId)
methodId = 'rrt_star';
methodName = 'RRT*';
row = empty_result_row();
pathPost = [];

[pathRaw, okSearch, stats] = plan_path_rrt_star_cmp(occ, startPt, goalPt, params);
searchSuccess = double(okSearch && ~isempty(pathRaw) && validate_path_constraints_cmp(pathRaw, occ, params));
searchTime = getf(stats, 'searchTime', getf(stats, 'searchRuntime', getf(stats, 'runtime', NaN)));

tPost = tic;
if searchSuccess == 1
    pathPost = smooth_and_validate_path_cmp(pathRaw, occ, params);
end
postprocessTime = toc(tPost);
postSuccess = double(~isempty(pathPost) && validate_path_constraints_cmp(pathPost, occ, params));
successVal = postSuccess;
officialRuntime = searchTime + postprocessTime;

if successVal == 1
    metrics = compute_path_metrics_sec63(occ, pathPost, params, methodId);
    pathLength = metrics.pathLength;
    avgClearance = metrics.avgClearance;
    minClearance = metrics.minClearance;
    totalEvalCost = metrics.totalEvalCost;
    penalizedTotalCost = metrics.totalEvalCost;
    failureReason = "";
else
    pathLength = NaN;
    avgClearance = NaN;
    minClearance = NaN;
    totalEvalCost = NaN;
    penalizedTotalCost = params.failurePenaltyCost;
    if searchSuccess == 1
        failureReason = "postprocess_failed";
    else
        failureReason = "search_failed";
    end
    pathPost = [];
end

row.density = string(density);
row.mapId = mapId;
row.seed = seed;
row.plannerSeed = plannerSeed;
row.runId = runId;
row.methodId = string(methodId);
row.methodName = string(methodName);
row.success = successVal;
row.failureReason = string(failureReason);
row.pathLength = pathLength;
row.avgClearance = avgClearance;
row.minClearance = minClearance;
row.totalEvalCost = totalEvalCost;
row.penalizedTotalCost = penalizedTotalCost;
row.officialRuntime = officialRuntime;
row.searchTime = searchTime;
row.postprocessTime = postprocessTime;
row.numPathNodes = size(pathPost, 1);
row.numTreeNodes = getf(stats, 'numNodes', NaN);
row.iterations = getf(stats, 'iterations', NaN);
row.functionEvaluations = getf(stats, 'functionEvaluations', NaN);
row.runMode = string(runMode);
row.searchSuccess = searchSuccess;
row.postSuccess = postSuccess;
end

function row = empty_result_row()
row = struct( ...
    'density', "", ...
    'mapId', NaN, ...
    'seed', NaN, ...
    'plannerSeed', NaN, ...
    'runId', NaN, ...
    'methodId', "", ...
    'methodName', "", ...
    'success', NaN, ...
    'failureReason', "", ...
    'pathLength', NaN, ...
    'avgClearance', NaN, ...
    'minClearance', NaN, ...
    'totalEvalCost', NaN, ...
    'penalizedTotalCost', NaN, ...
    'officialRuntime', NaN, ...
    'searchTime', NaN, ...
    'postprocessTime', NaN, ...
    'numPathNodes', NaN, ...
    'numTreeNodes', NaN, ...
    'iterations', NaN, ...
    'functionEvaluations', NaN, ...
    'runMode', "", ...
    'searchSuccess', NaN, ...
    'postSuccess', NaN);
end

function T = load_existing_results(outputFile)
T = struct2table(repmat(empty_result_row(), 0, 1));
if ~exist(outputFile, 'file')
    return;
end

T = readtable(outputFile, 'TextType', 'string');
requiredVars = T.Properties.VariableNames;
templateVars = struct2table(empty_result_row()).Properties.VariableNames;
missingVars = setdiff(templateVars, requiredVars);
if ~isempty(missingVars)
    error('Existing RRT* full900 CSV is missing required columns: %s', strjoin(missingVars, ', '));
end
T = T(:, templateVars);
if height(T) > 0 && any(string(T.methodId) ~= "rrt_star")
    error('Existing RRT* full900 CSV contains non-RRT* methodId values.');
end
T = deduplicate_results(T);
end

function done = is_completed(T, density, mapId, runId)
if isempty(T) || height(T) == 0
    done = false;
    return;
end
done = any(string(T.density) == string(density) & T.mapId == mapId & T.runId == runId);
end

function T = append_result_row(T, row)
T = [T; struct2table(row)]; %#ok<AGROW>
T = deduplicate_results(T);
end

function T = deduplicate_results(T)
if isempty(T) || height(T) == 0
    return;
end
keys = string(T.density) + "|" + string(T.mapId) + "|" + string(T.runId);
[~, idx] = unique(keys, 'last');
T = T(sort(idx), :);
end

function T = sort_results(T, densityList)
if isempty(T) || height(T) == 0
    return;
end
densityRank = zeros(height(T), 1);
for i = 1:numel(densityList)
    densityRank(string(T.density) == string(densityList{i})) = i;
end
[~, order] = sortrows([densityRank, T.mapId, T.runId]);
T = T(order, :);
end

function print_summary(T, densityList, outputFile)
successMask = T.success == 1;
fprintf('\nRRT* full900 summary\n');
fprintf('total runs: %d\n', height(T));
fprintf('success count: %d\n', sum(successMask));
fprintf('success rate: %.4f\n', mean(T.success));
fprintf('success rate by density:\n');
for i = 1:numel(densityList)
    density = string(densityList{i});
    mask = string(T.density) == density;
    fprintf('  %s: %.4f\n', density, mean(T.success(mask)));
end
fprintf('mean path length on success: %.6g\n', mean_finite(T.pathLength(successMask)));
fprintf('mean avg clearance on success: %.6g\n', mean_finite(T.avgClearance(successMask)));
fprintf('mean min clearance on success: %.6g\n', mean_finite(T.minClearance(successMask)));
fprintf('mean total cost on success: %.6g\n', mean_finite(T.totalEvalCost(successMask)));
fprintf('mean penalized cost all-case: %.6g\n', mean_finite(T.penalizedTotalCost));
fprintf('mean runtime: %.6g\n', mean_finite(T.officialRuntime));
fprintf('max runtime: %.6g\n', max_finite(T.officialRuntime));
fprintf('failure reasons:\n');
print_failure_reasons(T.failureReason, T.success);
fprintf('Saved RRT* full900 CSV: %s\n', outputFile);
end

function print_failure_reasons(reasons, success)
reasons = string(reasons);
failedReasons = reasons(success ~= 1);
if isempty(failedReasons)
    fprintf('  none: 0\n');
    return;
end
failedReasons(strlength(failedReasons) == 0) = "unknown_failure";
labels = unique(failedReasons);
for i = 1:numel(labels)
    fprintf('  %s: %d\n', labels(i), sum(failedReasons == labels(i)));
end
end

function out = merge_structs(base, extra)
out = base;
names = fieldnames(extra);
for i = 1:numel(names)
    out.(names{i}) = extra.(names{i});
end
end

function v = getf(s, fieldName, defaultValue)
if isstruct(s) && isfield(s, fieldName)
    v = s.(fieldName);
else
    v = defaultValue;
end
end

function mu = mean_finite(v)
v = v(isfinite(v));
if isempty(v)
    mu = NaN;
else
    mu = mean(v);
end
end

function mx = max_finite(v)
v = v(isfinite(v));
if isempty(v)
    mx = NaN;
else
    mx = max(v);
end
end
