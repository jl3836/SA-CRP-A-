clc; clear; close all;
%SELECT_REPRESENTATIVE_DECISION_BEHAVIOR_CASE
% Build a candidate table explaining why high/map003/seed4003 was selected
% for risk-preference visualization.
%
% This script does not change algorithms, does not run the full benchmark,
% and does not modify benchmark result files. It first tries to reuse
% available SA-CRP-A* path-detail XLSX files. If a candidate detail file is
% missing, it regenerates only that single high-density map and runs only
% SA-CRP-A* to recover path-level decision details.

runMode = 'full';
density = 'high';
mapIds = 1:30;
seedBase = 1000;
methodName = 'SA_CRP_Astar';
saveCandidateProfiles = true;

scriptDir = fileparts(mfilename('fullpath'));
outDir = fullfile(scriptDir, 'figures_decision_behavior');
detailDir = fullfile(scriptDir, 'results_cross_family');
profileDir = fullfile(outDir, 'decision_switching_candidate_profiles');
summaryFile = fullfile(outDir, 'decision_switching_candidate_summary.csv');
resultFile = fullfile(detailDir, 'cross_results_low_medium_highonly_full.csv');

if ~exist(outDir, 'dir'), mkdir(outDir); end
if saveCandidateProfiles && ~exist(profileDir, 'dir'), mkdir(profileDir); end

benchmarkRows = read_benchmark_rows(resultFile);
rows = {};

for mapId = mapIds
    seed = seedBase + 3000 + mapId;
    fprintf('Evaluating candidate %s map%03d seed%d...\n', density, mapId, seed);

    params = get_compare_params_cross_family(density, runMode);
    params.hardMinObstacleDistanceMeters = 0;
    params.useHardMinObstacleDistance = false;
    params.clearanceField = [];

    [benchSuccess, benchTotalCost, benchRuntime] = lookup_benchmark_metrics( ...
        benchmarkRows, density, mapId, seed, methodName);

    detailSource = "single_case_export";
    profile = [];
    ok = false;
    totalCost = benchTotalCost;
    runtime = benchRuntime;

    xlsxFile = find_detail_xlsx(detailDir, mapId, seed);
    if strlength(xlsxFile) > 0
        try
            profile = read_profile_from_xlsx(xlsxFile, params);
            ok = benchSuccess || ~isempty(profile.step);
            detailSource = "xlsx_detail";
        catch ME
            warning('Could not read detail xlsx for map%03d seed%d: %s', mapId, seed, ME.message);
            profile = [];
        end
    end

    if isempty(profile)
        rng(seed, 'twister');
        [occ, ~, startPt, goalPt] = create_city_map_compare(params);
        params.startPt = startPt;
        params.goalPt = goalPt;
        params.startPtMeters = params.resolution .* startPt;
        params.goalPtMeters = params.resolution .* goalPt;
        params.clearanceField = [];

        tSearch = tic;
        [pathRaw, ok, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, params);
        elapsed = toc(tSearch);
        if isstruct(stats)
            stats.searchRuntime = elapsed;
            stats.runtime = elapsed;
        else
            stats = struct('searchRuntime', elapsed, 'runtime', elapsed);
        end

        if ok && ~isempty(pathRaw) && size(pathRaw,1) >= 2
            profile = compute_decision_profile(occ, pathRaw, params);
            if isnan(totalCost)
                m = compute_path_metrics_sec63(occ, pathRaw, params, methodName);
                totalCost = m.totalEvalCost_55;
            end
            if isnan(runtime)
                runtime = elapsed;
            end
            if saveCandidateProfiles
                profileFile = fullfile(profileDir, sprintf( ...
                    'decision_profile_%s_map%03d_seed%d.csv', density, mapId, seed));
                writetable(profile_to_table(profile), profileFile);
            end
        else
            profile = empty_profile();
        end
    end

    successFlag = logical(benchSuccess || ok);
    mode = classify_mode(profile.wrFinal, params);
    [lToH, hToL, totalSwitches] = count_mode_transitions(mode);
    crossesAboveTH = count_up_crossings(profile.wrLogistic, params.TH);
    crossesBelowTL = count_down_crossings(profile.wrLogistic, params.TL);
    pattern = mode_pattern(mode);
    preferredPattern = contains(pattern, "L-H-L-H") || contains(pattern, "H-L-H");

    rows(end+1,:) = {density, mapId, seed, successFlag, ...
        lToH, hToL, totalSwitches, crossesAboveTH, crossesBelowTL, ...
        mean_or_nan(profile.complexity), max_or_nan(profile.complexity), ...
        totalCost, runtime, pattern, preferredPattern, detailSource, ...
        false, ""}; %#ok<SAGROW>
end

T = cell2table(rows, 'VariableNames', { ...
    'density','mapId','seed','success', ...
    'L_to_H_switches','H_to_L_switches','finalRiskModeSwitches', ...
    'wrLogisticCrossesAboveTH','wrLogisticCrossesBelowTL', ...
    'meanComplexity','maxComplexity','totalCost','runtime', ...
    'finalModePattern','hasPreferredSwitchingPattern','detailSource', ...
    'selected_for_visualization','selection_reason'});

selectedIdx = select_visualization_case(T);
selectedFlag = repmat("false", height(T), 1);
if ~isnan(selectedIdx)
    selectedFlag(selectedIdx) = "true";
    T.selection_reason(selectedIdx) = "clear adaptive risk-preference switching behavior";
end
T.selected_for_visualization = selectedFlag;

writetable(T, summaryFile);
fprintf('Saved decision switching candidate summary:\n%s\n', summaryFile);

function rows = read_benchmark_rows(resultFile)
if exist(resultFile, 'file')
    rows = readtable(resultFile, 'TextType', 'string');
else
    warning('Benchmark result file not found. Runtime/total cost will be computed only when single-case paths are regenerated.');
    rows = table();
end
end

function [successFlag, totalCost, runtime] = lookup_benchmark_metrics(R, density, mapId, seed, methodName)
successFlag = false;
totalCost = NaN;
runtime = NaN;
if isempty(R) || height(R) == 0
    return;
end
mask = strcmpi(string(R.density), density) & R.map_id == mapId & ...
    R.seed == seed & strcmpi(string(R.method), methodName);
if ismember('pathStage', R.Properties.VariableNames)
    postMask = mask & strcmpi(string(R.pathStage), 'post_smoothed_final_path');
    if any(postMask)
        mask = postMask;
    end
end
idx = find(mask, 1);
if isempty(idx)
    return;
end
successFlag = numeric_or_logical(R.success(idx)) > 0;
if ismember('totalEvalCost_55', R.Properties.VariableNames)
    totalCost = double(R.totalEvalCost_55(idx));
elseif ismember('totalEvalCost', R.Properties.VariableNames)
    totalCost = double(R.totalEvalCost(idx));
end
if ismember('officialRuntime', R.Properties.VariableNames)
    runtime = double(R.officialRuntime(idx));
elseif ismember('runtime', R.Properties.VariableNames)
    runtime = double(R.runtime(idx));
end
end

function xlsxFile = find_detail_xlsx(detailDir, mapId, seed)
pattern = sprintf('*map%03d_seed%d*.xlsx', mapId, seed);
files = dir(fullfile(detailDir, pattern));
if isempty(files)
    xlsxFile = "";
else
    xlsxFile = string(fullfile(files(1).folder, files(1).name));
end
end

function profile = read_profile_from_xlsx(xlsxFile, params)
sheets = string(sheetnames(xlsxFile));
required = ["complexity","wr_logistic","wr_final","TL","TH"];
for i = 1:numel(sheets)
    T = readtable(xlsxFile, 'Sheet', sheets(i), 'VariableNamingRule', 'preserve', 'TextType', 'string');
    vars = string(T.Properties.VariableNames);
    idx = find_required_columns(vars, required);
    if all(idx > 0)
        n = height(T);
        profile = struct();
        profile.step = (1:n)';
        profile.cumulativeDistance = nan(n,1);
        profile.x = nan(n,1);
        profile.y = nan(n,1);
        profile.z = nan(n,1);
        profile.complexity = table_col_as_double(T, idx(1));
        profile.wrLogistic = table_col_as_double(T, idx(2));
        profile.wrFinal = table_col_as_double(T, idx(3));
        profile.TL = table_col_as_double(T, idx(4));
        profile.TH = table_col_as_double(T, idx(5));
        profile.updateMode = infer_update_modes(profile.wrLogistic, profile.wrFinal, params);
        profile.actualMode = classify_mode_text(profile.wrFinal, params);
        return;
    end
end
error('No sheet in %s contains required decision columns: %s', xlsxFile, strjoin(required, ', '));
end

function idx = find_required_columns(vars, required)
idx = zeros(size(required));
lowerVars = lower(vars);
for i = 1:numel(required)
    hit = find(strcmpi(vars, required(i)), 1);
    if isempty(hit)
        hit = find(contains(lowerVars, lower(required(i))), 1);
    end
    if ~isempty(hit)
        idx(i) = hit;
    end
end
end

function profile = compute_decision_profile(occ, pathRaw, params)
n = size(pathRaw,1) - 1;
profile = struct();
profile.step = (1:n)';
profile.cumulativeDistance = cumulative_distance_at_segment_start(pathRaw, params);
ptsMeters = double(pathRaw(1:n,:)) * params.resolution;
profile.x = ptsMeters(:,1);
profile.y = ptsMeters(:,2);
profile.z = ptsMeters(:,3);
profile.complexity = nan(n,1);
profile.wrLogistic = nan(n,1);
profile.wrFinal = nan(n,1);
profile.TL = repmat(params.TL, n, 1);
profile.TH = repmat(params.TH, n, 1);
profile.updateMode = strings(n,1);
profile.actualMode = strings(n,1);

lastWr = params.wrInit;
for i = 1:n
    pt = pathRaw(i,:);
    [comp, ~] = local_env_complexity_cmp(occ, pt, params);
    wrLog = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
        (1 + exp(-params.kLogistic * (comp - params.Cmid)));
    if wrLog >= params.TH
        wrFinal = params.wrHigh;
        updateMode = "direct safety";
    elseif wrLog <= params.TL
        wrFinal = params.wrLow;
        updateMode = "direct efficiency";
    else
        wrFinal = lastWr;
        if strcmp(classify_one_mode_text(wrFinal, params), "safety-oriented")
            updateMode = "hysteresis-inherited safety";
        else
            updateMode = "hysteresis-inherited efficiency";
        end
    end

    profile.complexity(i) = comp;
    profile.wrLogistic(i) = wrLog;
    profile.wrFinal(i) = wrFinal;
    profile.updateMode(i) = updateMode;
    profile.actualMode(i) = classify_one_mode_text(wrFinal, params);
    lastWr = wrFinal;
end
end

function T = profile_to_table(profile)
T = table(profile.step, profile.cumulativeDistance, profile.x, profile.y, profile.z, ...
    profile.complexity, profile.wrLogistic, profile.wrFinal, profile.TL, profile.TH, ...
    profile.updateMode, profile.actualMode, ...
    'VariableNames', {'step','cumulativeDistance','x','y','z','complexity', ...
    'wr_logistic','wr_final','TL','TH','updateMode','actualMode'});
end

function updateMode = infer_update_modes(wrLogistic, wrFinal, params)
n = numel(wrFinal);
updateMode = strings(n,1);
for i = 1:n
    if wrLogistic(i) >= params.TH
        updateMode(i) = "direct safety";
    elseif wrLogistic(i) <= params.TL
        updateMode(i) = "direct efficiency";
    elseif strcmp(classify_one_mode_text(wrFinal(i), params), "safety-oriented")
        updateMode(i) = "hysteresis-inherited safety";
    else
        updateMode(i) = "hysteresis-inherited efficiency";
    end
end
end

function modeText = classify_mode_text(wrFinal, params)
modeText = strings(size(wrFinal));
for i = 1:numel(wrFinal)
    modeText(i) = classify_one_mode_text(wrFinal(i), params);
end
end

function modeText = classify_one_mode_text(wr, params)
tol = max(1e-6, 1e-4 * max(abs(params.wrHigh - params.wrLow), 1));
if ~isfinite(wr)
    modeText = "unknown";
elseif abs(wr - params.wrHigh) <= tol
    modeText = "safety-oriented";
elseif abs(wr - params.wrLow) <= tol
    modeText = "efficiency-oriented";
elseif abs(wr - params.wrHigh) < abs(wr - params.wrLow)
    modeText = "safety-oriented";
else
    modeText = "efficiency-oriented";
end
end

function mode = classify_mode(wrFinal, params)
mode = nan(size(wrFinal));
tol = max(1e-6, 1e-4 * max(abs(params.wrHigh - params.wrLow), 1));
for i = 1:numel(wrFinal)
    wr = wrFinal(i);
    if ~isfinite(wr)
        continue;
    elseif abs(wr - params.wrHigh) <= tol
        mode(i) = 2;
    elseif abs(wr - params.wrLow) <= tol
        mode(i) = 1;
    elseif abs(wr - params.wrHigh) < abs(wr - params.wrLow)
        mode(i) = 2;
    else
        mode(i) = 1;
    end
end
end

function [lToH, hToL, totalSwitches] = count_mode_transitions(mode)
mode = mode(isfinite(mode));
if numel(mode) <= 1
    lToH = 0; hToL = 0; totalSwitches = 0;
    return;
end
d = diff(mode);
lToH = sum(d > 0);
hToL = sum(d < 0);
totalSwitches = sum(d ~= 0);
end

function n = count_up_crossings(x, threshold)
x = x(isfinite(x));
n = 0;
for i = 2:numel(x)
    if x(i-1) <= threshold && x(i) > threshold
        n = n + 1;
    end
end
end

function n = count_down_crossings(x, threshold)
x = x(isfinite(x));
n = 0;
for i = 2:numel(x)
    if x(i-1) >= threshold && x(i) < threshold
        n = n + 1;
    end
end
end

function pattern = mode_pattern(mode)
mode = mode(isfinite(mode));
if isempty(mode)
    pattern = "";
    return;
end
keep = [true; diff(mode(:)) ~= 0];
compressed = mode(keep);
tokens = strings(size(compressed));
tokens(compressed == 1) = "L";
tokens(compressed == 2) = "H";
pattern = strjoin(tokens, "-");
end

function idx = select_visualization_case(T)
eligible = T.success & T.L_to_H_switches >= 1 & T.H_to_L_switches >= 1;
preferredMap = find(eligible & T.mapId == 3 & T.seed == 4003, 1);
if ~isempty(preferredMap)
    idx = preferredMap;
    return;
end
eligibleIdx = find(eligible);
if isempty(eligibleIdx)
    idx = NaN;
    return;
end
score = 100 * double(T.hasPreferredSwitchingPattern(eligibleIdx)) + ...
    10 * double(T.L_to_H_switches(eligibleIdx) >= 1 & T.H_to_L_switches(eligibleIdx) >= 1) + ...
    T.finalRiskModeSwitches(eligibleIdx) + ...
    T.wrLogisticCrossesAboveTH(eligibleIdx) + ...
    T.wrLogisticCrossesBelowTL(eligibleIdx);
[~, bestLocal] = max(score);
idx = eligibleIdx(bestLocal);
end

function d = cumulative_distance_at_segment_start(pathRaw, params)
seg = params.resolution * sqrt(sum(diff(double(pathRaw), 1, 1).^2, 2));
d = [0; cumsum(seg)];
d = d(1:end-1);
end

function profile = empty_profile()
profile = struct('step', [], 'cumulativeDistance', [], 'x', [], 'y', [], 'z', [], ...
    'complexity', [], 'wrLogistic', [], 'wrFinal', [], 'TL', [], 'TH', [], ...
    'updateMode', strings(0,1), 'actualMode', strings(0,1));
end

function v = table_col_as_double(T, idx)
raw = T{:,idx};
if isnumeric(raw)
    v = double(raw);
else
    v = str2double(string(raw));
end
v = v(:);
end

function v = numeric_or_logical(x)
if islogical(x)
    v = double(x);
elseif isnumeric(x)
    v = double(x);
else
    v = str2double(string(x));
end
end

function v = mean_or_nan(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = max_or_nan(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = max(x); end
end
