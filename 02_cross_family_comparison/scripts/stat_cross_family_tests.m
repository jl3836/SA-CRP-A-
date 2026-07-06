clc;
%STAT_CROSS_FAMILY_TESTS MATLAB statistical tests for cross-family results.
%
% This script only reads existing CSV files and writes statistical tables and
% figures. It does not run any planner and does not modify benchmark results.
%
% Usage:
%   run('02_cross_family_comparison/scripts/stat_cross_family_tests.m')

scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
resultDir = fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family_final');
outDir = resultDir;
statSuffix = '';
mapLevelCsv = '';
writeManuscriptInsertFile = false;
makeCdDiagram = false;

if exist('stat_suffix', 'var') && ~isempty(stat_suffix)
    statSuffix = char(stat_suffix);
elseif evalin('caller', 'exist(''stat_suffix'', ''var'')')
    statSuffix = char(evalin('caller', 'stat_suffix'));
end

if exist('stat_out_dir', 'var') && ~isempty(stat_out_dir)
    outDir = stat_out_dir;
elseif evalin('caller', 'exist(''stat_out_dir'', ''var'')')
    outDir = evalin('caller', 'stat_out_dir');
elseif exist('out_dir', 'var') && ~isempty(out_dir)
    outDir = out_dir;
elseif evalin('caller', 'exist(''out_dir'', ''var'')')
    outDir = evalin('caller', 'out_dir');
end
if ~exist(outDir, 'dir'), mkdir(outDir); end

if exist('write_manuscript_insert_file', 'var') && ~isempty(write_manuscript_insert_file)
    writeManuscriptInsertFile = logical(write_manuscript_insert_file);
elseif evalin('caller', 'exist(''write_manuscript_insert_file'', ''var'')')
    writeManuscriptInsertFile = logical(evalin('caller', 'write_manuscript_insert_file'));
end

if exist('make_cd_diagram', 'var') && ~isempty(make_cd_diagram)
    makeCdDiagram = logical(make_cd_diagram);
elseif evalin('caller', 'exist(''make_cd_diagram'', ''var'')')
    makeCdDiagram = logical(evalin('caller', 'make_cd_diagram'));
end

if exist('proposed_name', 'var') && ~isempty(proposed_name)
    proposedName = proposed_name;
else
    proposedName = 'SA-CRP-A*';
end
mainMetric = 'penalizedCost_all';
scopes = {'overall','low','medium','high'};
preferredMethods = {'SA-CRP-A*','CHOMP','RRT*','ACO','PSO','DE','GWO'};
stochasticMethods = {'RRT*','ACO','PSO','DE','GWO'};

if exist('map_level_csv', 'var') && ~isempty(map_level_csv)
    mapLevelCsv = map_level_csv;
elseif evalin('caller', 'exist(''map_level_csv'', ''var'')')
    mapLevelCsv = evalin('caller', 'map_level_csv');
else
    defaultMapLevelCsv = fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family_final', 'map_level_cross_family.csv');
    if exist(defaultMapLevelCsv, 'file')
        mapLevelCsv = defaultMapLevelCsv;
    end
end

if exist('input_csv', 'var') && ~isempty(input_csv)
    inputCsv = input_csv;
elseif evalin('caller', 'exist(''input_csv'', ''var'')')
    inputCsv = evalin('caller', 'input_csv');
else
    defaultInputCsv = fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family_final', 'cross_results_low_medium_highonly_full.csv');
    if exist(defaultInputCsv, 'file')
        inputCsv = defaultInputCsv;
    else
        inputCsv = choose_input_csv(projectRoot);
    end
end
fprintf('=== Cross-family statistical tests (MATLAB) ===\n');
fprintf('Input CSV: %s\n', inputCsv);

rawT = read_and_canonicalize(inputCsv);
rawRows = height(rawT);
if ~isempty(mapLevelCsv)
    mapLevelRaw = readtable(mapLevelCsv, 'TextType', 'string');
    mapT = map_level_for_stats(mapLevelRaw);
    summary = build_summary_from_map_level(mapLevelRaw);
    writetable(summary, fullfile(outDir, ['cross_summary_low_medium_highonly_full' statSuffix '.csv']));
else
    mapT = aggregate_map_level(rawT);
    writetable(mapT, fullfile(outDir, ['map_level_cross_family' statSuffix '.csv']));
end

availableMethods = unique(string(mapT.methodName), 'stable');
preferredMethods = cellstr(string(preferredMethods(ismember(string(preferredMethods), availableMethods))));
methods = intersect_stable(preferredMethods, unique(cellstr(mapT.methodName), 'stable'));
if ~any(strcmp(methods, proposedName)) && any(strcmp(cellstr(mapT.methodName), proposedName))
    methods = [{proposedName}, methods];
end
if numel(methods) < 2
    methods = unique(cellstr(mapT.methodName), 'stable')';
end

friedmanAll = struct();
friedmanRowsOverall = {};
friedmanRowsByDensity = {};
for s = 1:numel(scopes)
    scope = scopes{s};
    fr = run_friedman_scope(mapT, scope, mainMetric, methods);
    friedmanAll.(scope) = fr;
    rows = friedman_rows(fr);
    if strcmp(scope, 'overall')
        friedmanRowsOverall = rows;
    else
        friedmanRowsByDensity = [friedmanRowsByDensity; rows]; %#ok<AGROW>
    end
end
writetable(cell2table(friedmanRowsOverall, 'VariableNames', friedman_varnames()), ...
    fullfile(outDir, ['friedman_penalizedCost_overall' statSuffix '.csv']));
writetable(cell2table(friedmanRowsByDensity, 'VariableNames', friedman_varnames()), ...
    fullfile(outDir, ['friedman_penalizedCost_by_density' statSuffix '.csv']));

suppRows = {};
suppMetrics = {'totalCost_success','avgClearance_success','runtime_all','successRate_map'};
for m = 1:numel(suppMetrics)
    for s = 1:numel(scopes)
        fr = run_friedman_scope(mapT, scopes{s}, suppMetrics{m}, methods);
        suppRows = [suppRows; friedman_rows(fr)]; %#ok<AGROW>
    end
end
writetable(cell2table(suppRows, 'VariableNames', friedman_varnames()), ...
    fullfile(outDir, ['friedman_supplementary_metrics' statSuffix '.csv']));

baselines = setdiff_stable(methods, {proposedName});
holmOverall = run_holm_scope(mapT, 'overall', mainMetric, proposedName, baselines);
holmByDensity = cell(0, numel(holm_varnames()));
for s = 2:numel(scopes)
    holmByDensity = [holmByDensity; run_holm_scope(mapT, scopes{s}, mainMetric, proposedName, baselines)]; %#ok<AGROW>
end
writetable(cell2table(holmOverall, 'VariableNames', holm_varnames()), ...
    fullfile(outDir, ['holm_posthoc_penalizedCost_overall' statSuffix '.csv']));
writetable(cell2table(holmByDensity, 'VariableNames', holm_varnames()), ...
    fullfile(outDir, ['holm_posthoc_penalizedCost_by_density' statSuffix '.csv']));

bestRows = run_proposed_vs_best_stochastic(mapT, scopes, proposedName, stochasticMethods, mainMetric);
writetable(cell2table(bestRows, 'VariableNames', best_stochastic_varnames()), ...
    fullfile(outDir, ['proposed_vs_best_stochastic_penalizedCost' statSuffix '.csv']));

wtlRows = run_win_tie_loss(mapT, scopes, proposedName, baselines, mainMetric);
writetable(cell2table(wtlRows, 'VariableNames', wtl_varnames()), ...
    fullfile(outDir, ['win_tie_loss_penalizedCost' statSuffix '.csv']));

if makeCdDiagram
    for s = 1:numel(scopes)
        scope = scopes{s};
        try
            plot_cd_diagram(friedmanAll.(scope), ...
                fullfile(outDir, ['cd_diagram_penalizedCost_' scope statSuffix]));
        catch ME
            warning('Optional CD diagram generation skipped: %s', ME.message);
        end
    end
end

if writeManuscriptInsertFile && isempty(statSuffix)
    write_manuscript_insert(fullfile(outDir, 'manuscript_statistical_tests_insert_cn.txt'), ...
        friedmanAll.overall, holmOverall, bestRows, proposedName);
end

fprintf('Raw rows: %d\n', rawRows);
fprintf('Map-level rows: %d\n', height(mapT));
fprintf('Densities found: %s\n', strjoin(unique(cellstr(mapT.density), 'stable'), ', '));
fprintf('Methods found: %s\n', strjoin(unique(cellstr(mapT.methodName), 'stable'), ', '));
fprintf('Output directory: %s\n', outDir);
fprintf('Main Friedman n_blocks: %d, p-value: %s\n', friedmanAll.overall.nBlocks, fmt_p(friedmanAll.overall.pValue));
for s = 2:numel(scopes)
    fr = friedmanAll.(scopes{s});
    fprintf('%s Friedman n_blocks: %d, p-value: %s\n', scopes{s}, fr.nBlocks, fmt_p(fr.pValue));
end
if ~isempty(bestRows)
    idx = strcmp(bestRows(:,1), 'overall');
    if any(idx)
        r = bestRows(find(idx,1),:);
        fprintf('Best stochastic baseline: %s\n', r{2});
        fprintf('Proposed vs best stochastic p-value: %s\n', fmt_p(r{8}));
    end
end
fprintf('Done.\n');

function inputCsv = choose_input_csv(projectRoot)
candidates = {
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family_final', 'cross_results_low_medium_highonly_full.csv')
    fullfile(projectRoot, 'results_cross_family_final', 'cross_results_low_medium_highonly_full.csv')
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family', 'cross_results_checkpoint_low_medium_highonly_full.csv')
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family', 'cross_results_final.csv')
    fullfile(projectRoot, 'results_cross_family', 'cross_results_checkpoint_low_medium_highonly_full.csv')
    fullfile(projectRoot, 'results_cross_family', 'cross_results_final.csv')
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family', 'cross_results_low_medium_highonly_full.csv')
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family', 'cross_results_post_low_medium_highonly_full.csv')
    };

globDirs = {fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family_final'), ...
    fullfile(projectRoot, 'results_cross_family_final'), ...
    fullfile(projectRoot, '02_cross_family_comparison', 'results_cross_family'), ...
    fullfile(projectRoot, 'results_cross_family')};
for d = 1:numel(globDirs)
    if exist(globDirs{d}, 'dir')
        files = dir(fullfile(globDirs{d}, 'cross_results*.csv'));
        for i = 1:numel(files)
            candidates{end+1,1} = fullfile(files(i).folder, files(i).name); %#ok<AGROW>
        end
    end
end

bestScore = [-inf -inf -inf -inf];
inputCsv = '';
seen = containers.Map('KeyType','char','ValueType','logical');
for i = 1:numel(candidates)
    p = candidates{i};
    if isempty(p) || isKey(seen, p), continue; end
    seen(p) = true;
    if ~exist(p, 'file'), continue; end
    try
        T = read_and_canonicalize(p);
        densities = unique(cellstr(T.density));
        hasAll = all(ismember({'low','medium','high'}, densities));
        priority = 0;
        [~, nm, ext] = fileparts(p);
        fname = lower([nm ext]);
        if strcmp(fname, 'cross_results_low_medium_highonly_full.csv') && contains(lower(p), 'results_cross_family_final')
            priority = 4;
        elseif strcmp(fname, 'cross_results_low_medium_highonly_full.csv')
            priority = 3;
        elseif strcmp(fname, 'cross_results_final.csv')
            priority = 2;
        elseif contains(fname, 'checkpoint')
            priority = 1;
        end
        score = [double(hasAll), height(T), width(T), priority];
        if lexicographic_gt(score, bestScore)
            bestScore = score;
            inputCsv = p;
        end
    catch
        continue;
    end
end
if isempty(inputCsv)
    error('No cross-family CSV found. Please place the result CSV under 02_cross_family_comparison/results_cross_family.');
end
end

function tf = lexicographic_gt(a, b)
tf = false;
for i = 1:numel(a)
    if a(i) > b(i), tf = true; return; end
    if a(i) < b(i), return; end
end
end

function T = read_and_canonicalize(csvFile)
T = readtable(csvFile);
T = canonicalize_columns(T);
required = {'density','mapId','methodName','success'};
for i = 1:numel(required)
    if ~ismember(required{i}, T.Properties.VariableNames)
        error('Missing required column "%s". Available columns: %s', ...
            required{i}, strjoin(T.Properties.VariableNames, ', '));
    end
end

T.density = lower(cellstr(string(T.density)));
T.methodName = cellfun(@canonical_method_name, cellstr(string(T.methodName)), 'UniformOutput', false);
T.mapId = force_numeric(T.mapId);
T.success = force_numeric(T.success);

numericCols = {'pathLength','avgClearance','totalEvalCost', ...
    'penalizedTotalCost','officialRuntime','runtime','preprocessTime', ...
    'searchTime','searchRuntime','postprocessTime','postProcessTime', ...
    'runtimeQueryOnly','runtimeTotal'};
for i = 1:numel(numericCols)
    col = numericCols{i};
    if ismember(col, T.Properties.VariableNames)
        T.(col) = force_numeric(T.(col));
    end
end
if ~ismember('totalEvalCost', T.Properties.VariableNames)
    T.totalEvalCost = nan(height(T),1);
end
if ~ismember('pathLength', T.Properties.VariableNames)
    T.pathLength = nan(height(T),1);
end
if ~ismember('avgClearance', T.Properties.VariableNames)
    T.avgClearance = nan(height(T),1);
end
if ~ismember('penalizedTotalCost', T.Properties.VariableNames)
    T.penalizedTotalCost = T.totalEvalCost;
    T.penalizedTotalCost(T.success ~= 1 | ~isfinite(T.penalizedTotalCost)) = 1e6;
end
if ~ismember('officialRuntime', T.Properties.VariableNames)
    if ismember('runtimeTotal', T.Properties.VariableNames)
        T.officialRuntime = T.runtimeTotal;
    elseif ismember('runtime', T.Properties.VariableNames)
        T.officialRuntime = T.runtime;
    elseif ismember('searchRuntime', T.Properties.VariableNames)
        T.officialRuntime = T.searchRuntime;
    else
        T.officialRuntime = nan(height(T),1);
    end
elseif ismember('runtimeTotal', T.Properties.VariableNames)
    T.officialRuntime = T.runtimeTotal;
end
end

function T = canonicalize_columns(T)
vars = T.Properties.VariableNames;
T = rename_if_present(T, vars, {'map_id','mapid','map'}, 'mapId');
T = rename_if_present(T, T.Properties.VariableNames, {'method','method_name'}, 'methodName');
T = rename_if_present(T, T.Properties.VariableNames, {'runtime_total'}, 'runtimeTotal');
T = rename_if_present(T, T.Properties.VariableNames, {'runtime_query_only'}, 'runtimeQueryOnly');
T = rename_if_present(T, T.Properties.VariableNames, {'preprocess_time'}, 'preprocessTime');
T = rename_if_present(T, T.Properties.VariableNames, {'search_time'}, 'searchTime');
T = rename_if_present(T, T.Properties.VariableNames, {'postprocess_time'}, 'postprocessTime');
T = rename_if_present(T, T.Properties.VariableNames, {'official_runtime'}, 'officialRuntime');
if ~ismember('officialRuntime', T.Properties.VariableNames)
    if ismember('runtimeTotal', T.Properties.VariableNames)
        T.officialRuntime = T.runtimeTotal;
    else
        T = rename_if_present(T, T.Properties.VariableNames, {'runtime'}, 'officialRuntime');
    end
elseif ismember('runtimeTotal', T.Properties.VariableNames)
    T.officialRuntime = T.runtimeTotal;
end
T = rename_if_present(T, T.Properties.VariableNames, {'randomRunId','random_run_id','run_id'}, 'runId');
if ~ismember('totalEvalCost', T.Properties.VariableNames)
    T = rename_if_present(T, T.Properties.VariableNames, {'totalEvalCost_55'}, 'totalEvalCost');
end
end

function T = rename_if_present(T, vars, aliases, target)
if ismember(target, T.Properties.VariableNames), return; end
for i = 1:numel(aliases)
    idx = find(strcmpi(vars, aliases{i}), 1);
    if ~isempty(idx)
        T.Properties.VariableNames{idx} = target;
        return;
    end
end
end

function x = force_numeric(x)
if isnumeric(x), x = double(x); return; end
if iscell(x), x = string(x); end
x = str2double(string(x));
end

function name = canonical_method_name(raw)
s = lower(strtrim(char(raw)));
s = strrep(s, '-', '_');
s = strrep(s, '*', 'star');
s = strrep(s, ' ', '_');
if contains(s, 'sa_crp_astar') || contains(s, 'sacrpastar') || contains(s, 'sa_crp_a')
    name = 'SA-CRP-A*';
elseif strcmp(s, 'chomp')
    name = 'CHOMP';
elseif any(strcmp(s, {'rrt_star','rrtstar','rrtstar_star','rrt'})) || contains(s, 'rrt')
    name = 'RRT*';
elseif strcmp(s, 'aco')
    name = 'ACO';
elseif strcmp(s, 'pso')
    name = 'PSO';
elseif strcmp(s, 'de')
    name = 'DE';
elseif strcmp(s, 'gwo')
    name = 'GWO';
elseif any(strcmp(s, {'ara_astar','ara_star','ara'}))
    name = 'ARA*';
else
    name = char(raw);
end
end

function mapT = aggregate_map_level(T)
[G, density, mapId, methodName] = findgroups(T.density, T.mapId, T.methodName);
n = max(G);
rows = cell(n, 12);
for g = 1:n
    idx = G == g;
    succ = T.success(idx) == 1;
    rows{g,1} = density{g};
    rows{g,2} = mapId(g);
    rows{g,3} = sprintf('%s_%g', density{g}, mapId(g));
    rows{g,4} = methodName{g};
    rows{g,5} = sum(idx);
    rows{g,6} = mean(T.success(idx), 'omitnan');
    rows{g,7} = mean_success(T.pathLength(idx), succ);
    rows{g,8} = mean_success(T.avgClearance(idx), succ);
    rows{g,9} = mean_success(T.totalEvalCost(idx), succ);
    rows{g,10} = mean(T.penalizedTotalCost(idx), 'omitnan');
    rows{g,11} = mean(T.officialRuntime(idx), 'omitnan');
end
mapT = cell2table(rows, 'VariableNames', {'density','mapId','block','methodName','n_runs', ...
    'successRate_map','pathLength_success','avgClearance_success', ...
    'totalCost_success','penalizedCost_all','runtime_all'});
mapT.methodName = cellstr(string(mapT.methodName));
mapT.density = cellstr(string(mapT.density));
end

function mapT = map_level_for_stats(M)
M = canonicalize_map_level_table(M);
mapT = table();
mapT.density = cellstr(M.density);
mapT.mapId = M.mapId;
mapT.block = cellstr(M.block);
mapT.methodName = cellstr(M.methodName);
mapT.n_runs = M.nRuns;
mapT.successRate_map = M.successRate;
mapT.pathLength_success = M.pathLength;
mapT.avgClearance_success = M.avgClearance;
mapT.totalCost_success = M.totalEvalCost_55;
mapT.penalizedCost_all = M.penalizedTotalCost;
mapT.runtime_all = M.officialRuntime;
end

function S = build_summary_from_map_level(M)
M = canonicalize_map_level_table(M);
[G, density, methodId, methodName] = findgroups(M.density, M.methodId, M.methodName);
nGroups = max(G);
rows = cell(nGroups, 1);
for g = 1:nGroups
    sub = M(G == g, :);
    row = table();
    row.density = density(g);
    row.methodId = methodId(g);
    row.methodName = methodName(g);
    row.nMaps = height(sub);
    row.meanMapSuccessRate = mean_finite(sub.successRate);
    row.pathLength_mean = mean_finite(sub.pathLength);
    row.pathLength_std = std_finite(sub.pathLength);
    row.avgClearance_mean = mean_finite(sub.avgClearance);
    row.avgClearance_std = std_finite(sub.avgClearance);
    row.totalEvalCost_55_mean = mean_finite(sub.totalEvalCost_55);
    row.totalEvalCost_55_std = std_finite(sub.totalEvalCost_55);
    row.penalizedTotalCost_mean = mean_finite(sub.penalizedTotalCost);
    row.penalizedTotalCost_std = std_finite(sub.penalizedTotalCost);
    row.preprocessTime_mean = mean_finite(sub.preprocessTime);
    row.searchTime_mean = mean_finite(sub.searchTime);
    row.postprocessTime_mean = mean_finite(sub.postprocessTime);
    row.runtimeQueryOnly_mean = row.searchTime_mean + row.postprocessTime_mean;
    row.runtimeTotal_mean = row.preprocessTime_mean + row.searchTime_mean + row.postprocessTime_mean;
    row.officialRuntime_mean = row.runtimeTotal_mean;
    row.runtimeTotal_std = std_finite(sub.runtimeTotal);
    row.functionEvaluations_mean = mean_finite(sub.functionEvaluations);
    rows{g} = row;
end
S = vertcat(rows{:});
S = sortrows(S, {'density','methodId'});
end

function M = canonicalize_map_level_table(M)
M = rename_if_present(M, M.Properties.VariableNames, {'map_id','map'}, 'mapId');
M = rename_if_present(M, M.Properties.VariableNames, {'method','method_name'}, 'methodName');
if ~ismember('methodName', M.Properties.VariableNames) && ismember('methodId', M.Properties.VariableNames)
    M.methodName = arrayfun(@canonical_method_name, cellstr(string(M.methodId)), 'UniformOutput', false);
end
if ~ismember('methodId', M.Properties.VariableNames)
    M.methodId = arrayfun(@method_id_from_name, cellstr(string(M.methodName)), 'UniformOutput', false);
end
M.density = lower(string(M.density));
M.methodName = string(cellfun(@canonical_method_name, cellstr(string(M.methodName)), 'UniformOutput', false));
M.methodId = string(cellfun(@method_id_from_name, cellstr(string(M.methodId)), 'UniformOutput', false));
M.mapId = force_numeric(M.mapId);
if ismember('block', M.Properties.VariableNames)
    M.block = string(M.block);
else
    M.block = strings(height(M), 1);
    for i = 1:height(M)
        M.block(i) = sprintf('%s_%g', M.density(i), M.mapId(i));
    end
end

M.nRuns = map_numeric_col(M, {'nRuns','n_runs','nRandomRuns'}, 1);
M.successRate = map_numeric_col(M, {'successRate','successRate_map'}, NaN);
M.pathLength = map_numeric_col(M, {'pathLength','pathLength_success'}, NaN);
M.avgClearance = map_numeric_col(M, {'avgClearance','avgClearance_success'}, NaN);
M.totalEvalCost_55 = map_numeric_col(M, {'totalEvalCost_55','totalCost_success','totalEvalCost'}, NaN);
M.penalizedTotalCost = map_numeric_col(M, {'penalizedTotalCost','penalizedCost_all'}, NaN);
M.preprocessTime = map_numeric_col(M, {'preprocessTime'}, 0);
M.searchTime = map_numeric_col(M, {'searchTime'}, NaN);
M.postprocessTime = map_numeric_col(M, {'postprocessTime','postProcessTime'}, 0);
M.runtimeQueryOnly = map_numeric_col(M, {'runtimeQueryOnly'}, M.searchTime + M.postprocessTime);
M.runtimeTotal = map_numeric_col(M, {'runtimeTotal','runtime_all','officialRuntime','runtime'}, M.preprocessTime + M.searchTime + M.postprocessTime);
M.officialRuntime = map_numeric_col(M, {'officialRuntime','runtimeTotal','runtime_all','runtime'}, M.runtimeTotal);
M.functionEvaluations = map_numeric_col(M, {'functionEvaluations','expandedNodes'}, NaN);
end

function x = map_numeric_col(T, aliases, defaultVal)
n = height(T);
if isscalar(defaultVal)
    x = repmat(double(defaultVal), n, 1);
else
    x = double(defaultVal(:));
end
vars = T.Properties.VariableNames;
for i = 1:numel(aliases)
    idx = find(strcmpi(vars, aliases{i}), 1);
    if ~isempty(idx)
        x = force_numeric(T.(vars{idx}));
        x = x(:);
        return;
    end
end
end

function id = method_id_from_name(raw)
s = lower(strtrim(char(raw)));
s = strrep(s, '-', '_');
s = strrep(s, '*', 'star');
s = strrep(s, ' ', '_');
if contains(s, 'sa_crp_astar') || contains(s, 'sacrpastar') || contains(s, 'sa_crp_a')
    id = 'SA_CRP_Astar';
elseif strcmp(s, 'chomp')
    id = 'chomp';
elseif any(strcmp(s, {'rrt_star','rrtstar','rrtstar_star','rrt'})) || contains(s, 'rrt')
    id = 'rrt_star';
elseif strcmp(s, 'aco')
    id = 'aco';
elseif strcmp(s, 'pso')
    id = 'pso';
elseif strcmp(s, 'de')
    id = 'de';
elseif strcmp(s, 'gwo')
    id = 'gwo';
else
    id = s;
end
end

function v = mean_success(x, succ)
if ~any(succ)
    v = NaN;
else
    v = mean(x(succ), 'omitnan');
end
end

function v = mean_finite(x)
x = double(x);
x = x(isfinite(x));
if isempty(x)
    v = NaN;
else
    v = mean(x);
end
end

function v = std_finite(x)
x = double(x);
x = x(isfinite(x));
if numel(x) <= 1
    v = 0;
else
    v = std(x);
end
end

function fr = run_friedman_scope(mapT, scope, metric, methods)
[pivot, usedMethods] = make_complete_pivot(mapT, scope, metric, methods);
fr = struct('scope', scope, 'metric', metric, 'nBlocks', size(pivot,1), ...
    'methods', {usedMethods}, 'meanValues', [], 'avgRanks', [], ...
    'statistic', NaN, 'pValue', NaN, 'pivot', pivot);
if isempty(pivot) || size(pivot,1) < 2 || size(pivot,2) < 2
    return;
end
higherBetter = is_higher_better(metric);
rankInput = pivot;
if higherBetter
    rankInput = -rankInput;
end
ranks = zeros(size(rankInput));
for i = 1:size(rankInput,1)
    ranks(i,:) = tied_ranks(rankInput(i,:));
end
fr.avgRanks = mean(ranks, 1, 'omitnan');
fr.meanValues = mean(pivot, 1, 'omitnan');
n = size(pivot,1);
k = size(pivot,2);
Rbar = fr.avgRanks;
stat = (12*n/(k*(k+1))) * sum(Rbar.^2) - 3*n*(k+1);
fr.statistic = stat;
fr.pValue = chi_square_sf(stat, k-1);
end

function [pivot, usedMethods] = make_complete_pivot(mapT, scope, metric, methods)
if strcmp(scope, 'overall')
    S = mapT;
else
    S = mapT(strcmpi(mapT.density, scope), :);
end
usedMethods = intersect_stable(methods, unique(cellstr(S.methodName), 'stable'));
blocks = unique(cellstr(S.block), 'stable');
pivot = nan(numel(blocks), numel(usedMethods));
for b = 1:numel(blocks)
    for m = 1:numel(usedMethods)
        idx = strcmp(S.block, blocks{b}) & strcmp(S.methodName, usedMethods{m});
        if any(idx)
            vals = S.(metric)(idx);
            pivot(b,m) = mean(vals, 'omitnan');
        end
    end
end
keep = all(isfinite(pivot), 2);
pivot = pivot(keep,:);
end

function r = tied_ranks(x)
[xs, order] = sort(x);
rSorted = zeros(size(x));
i = 1;
while i <= numel(xs)
    j = i;
    while j < numel(xs) && abs(xs(j+1)-xs(i)) <= 1e-12
        j = j + 1;
    end
    rSorted(i:j) = mean(i:j);
    i = j + 1;
end
r = zeros(size(x));
r(order) = rSorted;
end

function rows = friedman_rows(fr)
rows = cell(numel(fr.methods), numel(friedman_varnames()));
for i = 1:numel(fr.methods)
    rows(i,:) = {fr.scope, fr.metric, fr.nBlocks, fr.methods{i}, ...
        get_vec(fr.meanValues, i), get_vec(fr.avgRanks, i), fr.statistic, fr.pValue};
end
end

function vars = friedman_varnames()
vars = {'scope','metric','n_blocks','method','mean_value','avg_rank','friedman_statistic','p_value'};
end

function rows = run_holm_scope(mapT, scope, metric, control, baselines)
rows = cell(numel(baselines), numel(holm_varnames()));
pvals = nan(numel(baselines),1);
for i = 1:numel(baselines)
    [c, b] = paired_values(mapT, scope, metric, control, baselines{i});
    [stat, p] = wilcoxon_signed_rank_less(c, b);
    r = rank_biserial(c, b);
    pvals(i) = p;
    rows(i,:) = {scope, metric, control, baselines{i}, numel(c), mean(c,'omitnan'), ...
        mean(b,'omitnan'), mean(c-b,'omitnan'), stat, p, NaN, NaN, false, r, ...
        cliffs_delta_paired(c, b), interpret_effect(r)};
end
if isempty(rows), return; end
[pHolm, holmAlpha, reject] = holm_adjust(pvals, 0.05);
for i = 1:numel(baselines)
    rows{i,11} = pHolm(i);
    rows{i,12} = holmAlpha(i);
    rows{i,13} = reject(i);
end
end

function vars = holm_varnames()
vars = {'scope','metric','control','baseline','n_pairs','control_mean','baseline_mean', ...
    'mean_diff','wilcoxon_stat','p_value_raw','p_value_holm','holm_alpha','reject_0_05', ...
    'rank_biserial_effect_size','cliffs_delta','interpretation'};
end

function [c, b] = paired_values(mapT, scope, metric, control, baseline)
[pivot, usedMethods] = make_complete_pivot(mapT, scope, metric, {control, baseline});
if numel(usedMethods) < 2 || isempty(pivot)
    c = [];
    b = [];
    return;
end
cIdx = find(strcmp(usedMethods, control), 1);
bIdx = find(strcmp(usedMethods, baseline), 1);
if isempty(cIdx) || isempty(bIdx)
    c = [];
    b = [];
else
    c = pivot(:,cIdx);
    b = pivot(:,bIdx);
end
end

function [Wstat, p] = wilcoxon_signed_rank_less(c, b)
% One-sided paired Wilcoxon test for lower-is-better: H1 control < baseline.
d = c - b;
d = d(isfinite(d) & abs(d) > 1e-12);
n = numel(d);
if n == 0
    Wstat = 0;
    p = 1;
    return;
end
r = tied_ranks(abs(d));
Wplus = sum(r(d > 0));   % positive means control > baseline
Wstat = Wplus;           % lower tail favors control < baseline
mu = n*(n+1)/4;
sigma = sqrt(n*(n+1)*(2*n+1)/24);
if sigma <= 0
    p = 1;
else
    z = (Wstat - mu + 0.5) / sigma;
    p = normal_cdf(z);
end
end

function r = rank_biserial(c, b)
diff = b - c; % positive favors control for lower-is-better metrics
diff = diff(isfinite(diff) & abs(diff) > 1e-12);
n = numel(diff);
if n == 0
    r = 0;
    return;
end
ranks = tied_ranks(abs(diff));
wPlus = sum(ranks(diff > 0));
wMinus = sum(ranks(diff < 0));
r = (wPlus - wMinus) / (n*(n+1)/2);
end

function d = cliffs_delta_paired(c, b)
c = c(isfinite(c));
b = b(isfinite(b));
if isempty(c) || isempty(b)
    d = NaN;
    return;
end
better = 0; worse = 0;
for i = 1:numel(c)
    better = better + sum(c(i) < b);
    worse = worse + sum(c(i) > b);
end
d = (better - worse) / (numel(c)*numel(b));
end

function [pHolm, holmAlpha, reject] = holm_adjust(pvals, alpha)
m = numel(pvals);
pHolm = nan(size(pvals));
holmAlpha = nan(size(pvals));
reject = false(size(pvals));
[~, order] = sort(pvals);
prevAdj = 0;
stillRejecting = true;
for rankIdx = 1:m
    idx = order(rankIdx);
    p = pvals(idx);
    holmAlpha(idx) = alpha / (m - rankIdx + 1);
    if ~isfinite(p)
        adj = NaN;
        rej = false;
        stillRejecting = false;
    else
        adj = min(1, max(prevAdj, (m - rankIdx + 1) * p));
        prevAdj = adj;
        rej = stillRejecting && p <= holmAlpha(idx);
        if ~rej, stillRejecting = false; end
    end
    pHolm(idx) = adj;
    reject(idx) = rej;
end
end

function rows = run_proposed_vs_best_stochastic(mapT, scopes, control, stochasticMethods, metric)
rows = cell(0, numel(best_stochastic_varnames()));
for s = 1:numel(scopes)
    scope = scopes{s};
    best = best_stochastic(mapT, scope, stochasticMethods, metric);
    if isempty(best), continue; end
    [c, b] = paired_values(mapT, scope, metric, control, best);
    [stat, p] = wilcoxon_signed_rank_less(c, b);
    r = rank_biserial(c, b);
    [wins, ties, losses] = win_tie_loss_counts(c, b);
    rows(end+1,:) = {scope, best, numel(c), mean(c,'omitnan'), mean(b,'omitnan'), ...
        mean(c-b,'omitnan'), stat, p, r, wins, ties, losses}; %#ok<AGROW>
end
end

function vars = best_stochastic_varnames()
vars = {'scope','best_stochastic_method','n_pairs','proposed_mean','best_stochastic_mean', ...
    'mean_diff','wilcoxon_stat','p_value','rank_biserial_effect_size','wins','ties','losses'};
end

function best = best_stochastic(mapT, scope, stochasticMethods, metric)
if strcmp(scope, 'overall')
    S = mapT;
else
    S = mapT(strcmpi(mapT.density, scope), :);
end
best = '';
bestVal = inf;
for i = 1:numel(stochasticMethods)
    idx = strcmp(S.methodName, stochasticMethods{i});
    if ~any(idx), continue; end
    v = mean(S.(metric)(idx), 'omitnan');
    if isfinite(v) && v < bestVal
        bestVal = v;
        best = stochasticMethods{i};
    end
end
end

function rows = run_win_tie_loss(mapT, scopes, control, baselines, metric)
rows = cell(0, numel(wtl_varnames()));
for s = 1:numel(scopes)
    for i = 1:numel(baselines)
        [c, b] = paired_values(mapT, scopes{s}, metric, control, baselines{i});
        [wins, ties, losses] = win_tie_loss_counts(c, b);
        n = numel(c);
        rows(end+1,:) = {scopes{s}, baselines{i}, n, wins, ties, losses, ...
            safe_div(wins,n), safe_div(losses,n)}; %#ok<AGROW>
    end
end
end

function vars = wtl_varnames()
vars = {'scope','baseline','n_blocks','wins','ties','losses','win_rate','loss_rate'};
end

function [wins, ties, losses] = win_tie_loss_counts(c, b)
epsVal = 1e-9;
wins = sum(c < b - epsVal);
ties = sum(abs(c - b) <= epsVal);
losses = sum(c > b + epsVal);
end

function plot_cd_diagram(fr, outBase)
if isempty(fr.avgRanks) || fr.nBlocks < 2
    return;
end
[ranks, order] = sort(fr.avgRanks, 'ascend');
methods = fr.methods(order);
k = numel(methods);
qAlpha = nemenyi_q_alpha(k);
CD = qAlpha * sqrt(k*(k+1)/(6*fr.nBlocks));

fig = figure('Color','w', 'Units','centimeters', 'Position',[2 2 20 11], 'Visible','off');
ax = axes(fig);
hold(ax, 'on');
xlim(ax, [0.75, k+0.25]);
ylim(ax, [-0.5, k+1.15]);
set(ax, 'YTick', [], 'FontName','Times New Roman', 'FontSize', 10, ...
    'LineWidth',0.85, 'GridAlpha',0.14);
grid(ax, 'on');
box(ax, 'off');
xlabel(ax, 'Average rank (lower is better)', 'FontName','Times New Roman');
title(ax, sprintf('Critical difference diagram: %s (%s)', fr.metric, fr.scope), ...
    'FontName','Times New Roman', 'FontWeight','bold');

yAxis = k * 0.50;
plot(ax, [1 k], [yAxis yAxis], 'k-', 'LineWidth', 1.0);
for r = 1:k
    plot(ax, [r r], [yAxis-0.05 yAxis+0.05], 'k-', 'LineWidth', 0.8);
    text(ax, r, yAxis-0.18, sprintf('%d', r), 'HorizontalAlignment','center', ...
        'VerticalAlignment','top', 'FontName','Times New Roman', 'FontSize', 9);
end
for i = 1:k
    y = k - i;
    plot(ax, ranks(i), yAxis, 'o', 'MarkerFaceColor',[0.84 0.15 0.12], ...
        'MarkerEdgeColor','none', 'MarkerSize',5);
    plot(ax, [ranks(i) ranks(i)], [yAxis y], '-', 'Color',[0.35 0.35 0.35], 'LineWidth',0.8);
    if mod(i,2) == 1
        ha = 'right'; xText = ranks(i) - 0.08;
    else
        ha = 'left'; xText = ranks(i) + 0.08;
    end
    text(ax, xText, y, sprintf('%s (%.2f)', methods{i}, ranks(i)), ...
        'HorizontalAlignment', ha, 'FontName','Times New Roman', 'FontSize', 9);
end
cdY = k + 0.55;
plot(ax, [1, min(k,1+CD)], [cdY cdY], 'k-', 'LineWidth', 1.3);
plot(ax, [1 1], [cdY-0.08 cdY+0.08], 'k-', 'LineWidth', 0.9);
plot(ax, [min(k,1+CD) min(k,1+CD)], [cdY-0.08 cdY+0.08], 'k-', 'LineWidth', 0.9);
text(ax, 1+CD/2, cdY+0.12, sprintf('CD = %.2f', CD), 'HorizontalAlignment','center', ...
    'FontName','Times New Roman', 'FontSize', 9);
hold(ax, 'off');
exportgraphics(fig, [outBase '.png'], 'Resolution', 300, 'BackgroundColor','white');
exportgraphics(fig, [outBase '.pdf'], 'ContentType','vector', 'BackgroundColor','white');
close(fig);
end

function q = nemenyi_q_alpha(k)
tableK = 2:12;
tableQ = [1.960 2.343 2.569 2.728 2.850 2.949 3.031 3.102 3.164 3.219 3.268];
if k <= 12
    q = tableQ(find(tableK == k, 1));
else
    q = tableQ(end);
end
end

function write_manuscript_insert(fileName, fr, holmRows, bestRows, proposedName)
saRank = NaN;
idx = find(strcmp(fr.methods, proposedName), 1);
if ~isempty(idx), saRank = fr.avgRanks(idx); end
bestName = 'NA'; bestP = NaN; bestR = NaN; wins = 0; ties = 0; losses = 0;
if ~isempty(bestRows)
    idxBest = find(strcmp(bestRows(:,1), 'overall'), 1);
    if ~isempty(idxBest)
        bestName = bestRows{idxBest,2};
        bestP = bestRows{idxBest,8};
        bestR = bestRows{idxBest,9};
        wins = bestRows{idxBest,10};
        ties = bestRows{idxBest,11};
        losses = bestRows{idxBest,12};
    end
end
sigNames = {};
if ~isempty(holmRows)
    for i = 1:size(holmRows,1)
        if logical(holmRows{i,13})
            sigNames{end+1} = holmRows{i,4}; %#ok<AGROW>
        end
    end
end
if isempty(sigNames), sigText = 'none'; else, sigText = strjoin(sigNames, ', '); end
txt = sprintf([ ...
    'Suggested insertion point\n-------------------------\n' ...
    'Place this material after the cross-family comparison section as a statistical comparison of cross-paradigm baselines.\n\n' ...
    'Ready-to-adapt manuscript wording\n----------------------------------\n' ...
    'To test whether the all-case penalized total cost differences are statistically supported, density-map pairs were treated as blocks. Friedman ranking was applied to all cross-paradigm methods, with %s used as the control in a Holm post-hoc test. For stochastic optimization baselines, the method with the lowest map-level mean penalized cost among RRT*, ACO, PSO, DE, and GWO was selected as the best stochastic baseline and compared with %s using a paired Wilcoxon signed-rank test and effect-size analysis.\n\n' ...
    'The overall Friedman test indicates method-level differences in all-case penalized total cost (N = %d, p = %s). The average rank of %s is %s. Among stochastic optimization baselines, %s is the best stochastic baseline in the current results. In the paired comparison against it, the Wilcoxon p-value for %s is %s, the matched-pairs rank-biserial effect size is %s, and the win/tie/loss count is %d/%d/%d. In the Holm post-hoc test, the baselines judged significantly different from %s at the 0.05 level are: %s. Overall, the results indicate that %s provides a statistically supported and stable all-case cost advantage under the unified map-level evaluation protocol.\n\n' ...
    'Suggested table titles\n----------------------\n' ...
    'Table X Friedman ranking results for all cross-paradigm methods based on all-case penalized total cost.\n' ...
    'Table X Holm post-hoc test results using SA-CRP-A* as the control method.\n' ...
    'Table X Paired comparison between SA-CRP-A* and the best stochastic baseline.\n\n' ...
    'Suggested figure title\n----------------------\n' ...
    'Fig. X Critical difference diagram of cross-paradigm methods based on all-case penalized total cost.\n\n' ...
    'Conservative wording note\n-------------------------\n' ...
    'Avoid claims such as "dominates all methods in all metrics". Prefer: The results indicate that SA-CRP-A* provides a statistically supported and stable all-case cost advantage under the unified map-level evaluation protocol.\n'], ...
    proposedName, proposedName, fr.nBlocks, fmt_p(fr.pValue), proposedName, fmt_num(saRank), ...
    bestName, proposedName, fmt_p(bestP), fmt_num(bestR), wins, ties, losses, ...
    proposedName, sigText, proposedName);
fid = fopen(fileName, 'w', 'n', 'UTF-8');
if fid < 0, error('Could not write %s', fileName); end
cleanupObj = onCleanup(@() fclose(fid)); %#ok<NASGU>
fprintf(fid, '%s', txt);
end

function tf = is_higher_better(metric)
tf = any(strcmp(metric, {'avgClearance_success','successRate_map'}));
end

function p = chi_square_sf(x, df)
if ~isfinite(x) || df <= 0
    p = NaN;
else
    p = gammainc(x/2, df/2, 'upper');
end
end

function p = normal_cdf(z)
p = 0.5 * erfc(-z / sqrt(2));
end

function out = intersect_stable(a, b)
out = {};
for i = 1:numel(a)
    if any(strcmp(b, a{i}))
        out{end+1} = a{i}; %#ok<AGROW>
    end
end
end

function out = setdiff_stable(a, b)
out = {};
for i = 1:numel(a)
    if ~any(strcmp(b, a{i}))
        out{end+1} = a{i}; %#ok<AGROW>
    end
end
end

function v = get_vec(x, i)
if isempty(x) || numel(x) < i
    v = NaN;
else
    v = x(i);
end
end

function y = safe_div(a, b)
if b == 0, y = NaN; else, y = a / b; end
end

function txt = interpret_effect(r)
if ~isfinite(r)
    txt = 'unknown';
elseif abs(r) < 0.1
    txt = 'negligible';
elseif abs(r) < 0.3
    txt = 'small';
elseif abs(r) < 0.5
    txt = 'medium';
else
    txt = 'large';
end
end

function s = fmt_p(x)
if ~isfinite(x)
    s = 'NA';
elseif x < 1e-4
    s = sprintf('%.2e', x);
else
    s = sprintf('%.4f', x);
end
end

function s = fmt_num(x)
if ~isfinite(x)
    s = 'NA';
else
    s = sprintf('%.3f', x);
end
end
