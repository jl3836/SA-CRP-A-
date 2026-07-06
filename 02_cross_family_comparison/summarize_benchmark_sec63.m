function [S, P] = summarize_benchmark_sec63(T, proposedMethod)
%SUMMARIZE_BENCHMARK_SEC63 Summary table + paired delta table vs proposed.
%
% Path-quality metrics are computed on successful cases only, keeping the
% same statistical scope as the boxplots. This includes pathLength,
% avgClearance and totalEvalCost variants. successRate is
% still reported over all cases.
%
% penalizedTotalCost is an all-case metric: failed runs carry a fixed
% penalty from the benchmark table. functionEvaluations is kept as a
% success-only column for backward compatibility, but should also be
% reported as all-case when stochastic baselines are introduced because
% failed random runs still consume function evaluations.
%
% If the input table provides searchSuccess / postSuccess, they are also
% summarized explicitly. Paired deltas vs proposed are still computed on
% common-success cases only, but the paired table additionally reports
% full-sample case/success counts to avoid overstating the advantage.
%
%   totalEvalCost_37 / totalEvalCost_55 / totalEvalCost_73

if nargin < 2 || isempty(proposedMethod)
    proposedMethod = 'SA_CRP_Astar';
end

if ~ismember('totalEvalCost_37', T.Properties.VariableNames)
    T.totalEvalCost_37 = T.totalEvalCost;
end
if ~ismember('totalEvalCost_55', T.Properties.VariableNames)
    T.totalEvalCost_55 = T.totalEvalCost;
end
if ~ismember('totalEvalCost_73', T.Properties.VariableNames)
    T.totalEvalCost_73 = T.totalEvalCost;
end

hasSeed = ismember('seed', T.Properties.VariableNames);

if ~ismember('pathStage', T.Properties.VariableNames)
    T.pathStage = repmat({'unspecified'}, height(T), 1);
end
if ~ismember('officialFileRole', T.Properties.VariableNames)
    T.officialFileRole = repmat({'unspecified'}, height(T), 1);
end

densityVals = unique(T.density, 'stable');
methodVals = unique(T.method, 'stable');

if ~ismember('finalPathReevaluatedWeightSwitchCount', T.Properties.VariableNames)
    if ismember('reevaluatedFinalPathSwitchCount', T.Properties.VariableNames)
        T.finalPathReevaluatedWeightSwitchCount = T.reevaluatedFinalPathSwitchCount;
    elseif ismember('finalPathWeightSwitchCount', T.Properties.VariableNames)
        T.finalPathReevaluatedWeightSwitchCount = T.finalPathWeightSwitchCount;
    elseif ismember('weightSwitchCount', T.Properties.VariableNames)
        T.finalPathReevaluatedWeightSwitchCount = T.weightSwitchCount;
    else
        T.finalPathReevaluatedWeightSwitchCount = NaN(height(T),1);
    end
end
if ~ismember('finalPathWeightSwitchCount', T.Properties.VariableNames)
    T.finalPathWeightSwitchCount = T.finalPathReevaluatedWeightSwitchCount;
end
if ~ismember('reevaluatedFinalPathSwitchCount', T.Properties.VariableNames)
    T.reevaluatedFinalPathSwitchCount = T.finalPathReevaluatedWeightSwitchCount;
end
if ~ismember('weightSwitchCount', T.Properties.VariableNames)
    T.weightSwitchCount = T.finalPathReevaluatedWeightSwitchCount;
end

if ~ismember('searchRelaxationWeightSwitchCount', T.Properties.VariableNames)
    if ismember('searchSwitchRelaxationCount', T.Properties.VariableNames)
        T.searchRelaxationWeightSwitchCount = T.searchSwitchRelaxationCount;
    elseif ismember('searchWeightSwitchCount', T.Properties.VariableNames)
        T.searchRelaxationWeightSwitchCount = T.searchWeightSwitchCount;
    else
        T.searchRelaxationWeightSwitchCount = NaN(height(T),1);
    end
end
if ~ismember('searchWeightSwitchCount', T.Properties.VariableNames)
    T.searchWeightSwitchCount = T.searchRelaxationWeightSwitchCount;
end
if ~ismember('searchSwitchRelaxationCount', T.Properties.VariableNames)
    T.searchSwitchRelaxationCount = T.searchRelaxationWeightSwitchCount;
end

if ~ismember('enhancedStatePathModeSwitchCount', T.Properties.VariableNames)
    if ismember('searchPathModeSwitchCount', T.Properties.VariableNames)
        T.enhancedStatePathModeSwitchCount = T.searchPathModeSwitchCount;
    else
        T.enhancedStatePathModeSwitchCount = NaN(height(T),1);
    end
end
if ~ismember('searchPathModeSwitchCount', T.Properties.VariableNames)
    T.searchPathModeSwitchCount = T.enhancedStatePathModeSwitchCount;
end

if ~ismember('searchRuntime', T.Properties.VariableNames)
    if ismember('runtime', T.Properties.VariableNames)
        T.searchRuntime = T.runtime;
    else
        T.searchRuntime = NaN(height(T),1);
    end
end
if ~ismember('postProcessTime', T.Properties.VariableNames)
    T.postProcessTime = NaN(height(T),1);
end
if ~ismember('preprocessTime', T.Properties.VariableNames)
    T.preprocessTime = zeros(height(T),1);
end
if ~ismember('searchTime', T.Properties.VariableNames)
    T.searchTime = T.searchRuntime;
end
if ~ismember('postprocessTime', T.Properties.VariableNames)
    T.postprocessTime = T.postProcessTime;
end
if ~ismember('runtimeQueryOnly', T.Properties.VariableNames)
    T.runtimeQueryOnly = T.searchTime + T.postprocessTime;
end
if ~ismember('runtimeTotal', T.Properties.VariableNames)
    if ismember('runtime', T.Properties.VariableNames)
        T.runtimeTotal = T.runtime;
    else
        T.runtimeTotal = T.preprocessTime + T.runtimeQueryOnly;
    end
end
if ~ismember('officialRuntime', T.Properties.VariableNames)
    if ismember('runtimeTotal', T.Properties.VariableNames)
        T.officialRuntime = T.runtimeTotal;
    elseif ismember('runtime', T.Properties.VariableNames)
        T.officialRuntime = T.runtime;
    else
        T.officialRuntime = NaN(height(T),1);
    end
else
    T.officialRuntime = T.runtimeTotal;
end
if ~ismember('searchSuccess', T.Properties.VariableNames)
    T.searchSuccess = T.success;
end
if ~ismember('postSuccess', T.Properties.VariableNames)
    T.postSuccess = T.success;
end
if ~ismember('penalizedTotalCost', T.Properties.VariableNames)
    T.penalizedTotalCost = T.totalEvalCost;
end
if ~ismember('functionEvaluations', T.Properties.VariableNames)
    if ismember('expandedNodes', T.Properties.VariableNames)
        T.functionEvaluations = T.expandedNodes;
    elseif ismember('iterations', T.Properties.VariableNames)
        T.functionEvaluations = T.iterations;
    else
        T.functionEvaluations = NaN(height(T),1);
    end
end

mainMetrics = {'pathLength','avgClearance', ...
    'totalEvalCost_37','totalEvalCost_55','totalEvalCost_73', ...
    'officialRuntime','runtimeTotal','runtimeQueryOnly','preprocessTime','searchTime','searchRuntime','postprocessTime','postProcessTime','expandedNodes','functionEvaluations', ...
    'finalPathReevaluatedWeightSwitchCount','enhancedStatePathModeSwitchCount','searchRelaxationWeightSwitchCount'};
allCaseMetrics = {'penalizedTotalCost','functionEvaluations'};
rows = {};
r = 0;

varNames = {'pathStage','officialFileRole','qualityMetricScope','density','method','nCases','nSuccess','successRate', ...
    'nSearchSuccess','searchSuccessRate','nPostSuccess','postSuccessRate'};
for i = 1:numel(mainMetrics)
    varNames{end+1} = [mainMetrics{i} '_mean']; %#ok<AGROW>
    varNames{end+1} = [mainMetrics{i} '_std']; %#ok<AGROW>
    varNames{end+1} = [mainMetrics{i} '_ci95']; %#ok<AGROW>
end
for i = 1:numel(allCaseMetrics)
    varNames{end+1} = [allCaseMetrics{i} '_allCase_mean']; %#ok<AGROW>
    varNames{end+1} = [allCaseMetrics{i} '_allCase_std']; %#ok<AGROW>
    varNames{end+1} = [allCaseMetrics{i} '_allCase_ci95']; %#ok<AGROW>
end

for i = 1:numel(densityVals)
    for j = 1:numel(methodVals)
        idx = strcmp(T.density, densityVals{i}) & strcmp(T.method, methodVals{j});
        sub = T(idx,:);
        maskSuccess = (sub.success == 1);
        stageLabel = first_or_default(sub.pathStage, 'unspecified');
        roleLabel = first_or_default(sub.officialFileRole, 'unspecified');
        row = {stageLabel, roleLabel, 'success_only', densityVals{i}, methodVals{j}, height(sub), sum(maskSuccess), mean(sub.success), ...
            sum(sub.searchSuccess == 1), mean(sub.searchSuccess == 1), ...
            sum(sub.postSuccess == 1), mean(sub.postSuccess == 1)};
        for k = 1:numel(mainMetrics)
            x = sub.(mainMetrics{k});
            x = x(maskSuccess & isfinite(x));
            row{end+1} = mean_or_nan(x); %#ok<AGROW>
            row{end+1} = std_or_nan(x); %#ok<AGROW>
            row{end+1} = ci95_or_nan(x); %#ok<AGROW>
        end
        for k = 1:numel(allCaseMetrics)
            x = sub.(allCaseMetrics{k});
            x = x(isfinite(x));
            row{end+1} = mean_or_nan(x); %#ok<AGROW>
            row{end+1} = std_or_nan(x); %#ok<AGROW>
            row{end+1} = ci95_or_nan(x); %#ok<AGROW>
        end
        r = r + 1;
        rows(r,:) = row; %#ok<SAGROW>
    end
end
S = cell2table(rows, 'VariableNames', varNames);
S.totalEvalCost_mean = S.totalEvalCost_55_mean;
S.totalEvalCost_std  = S.totalEvalCost_55_std;
S.totalEvalCost_ci95 = S.totalEvalCost_55_ci95;
S.runtime_mean = S.officialRuntime_mean;
S.runtime_std  = S.officialRuntime_std;
S.runtime_ci95 = S.officialRuntime_ci95;
S.finalPathWeightSwitchCount_mean = S.finalPathReevaluatedWeightSwitchCount_mean;
S.finalPathWeightSwitchCount_std  = S.finalPathReevaluatedWeightSwitchCount_std;
S.finalPathWeightSwitchCount_ci95 = S.finalPathReevaluatedWeightSwitchCount_ci95;
S.reevaluatedFinalPathSwitchCount_mean = S.finalPathReevaluatedWeightSwitchCount_mean;
S.reevaluatedFinalPathSwitchCount_std  = S.finalPathReevaluatedWeightSwitchCount_std;
S.reevaluatedFinalPathSwitchCount_ci95 = S.finalPathReevaluatedWeightSwitchCount_ci95;
S.searchWeightSwitchCount_mean = S.searchRelaxationWeightSwitchCount_mean;
S.searchWeightSwitchCount_std  = S.searchRelaxationWeightSwitchCount_std;
S.searchWeightSwitchCount_ci95 = S.searchRelaxationWeightSwitchCount_ci95;
S.searchSwitchRelaxationCount_mean = S.searchRelaxationWeightSwitchCount_mean;
S.searchSwitchRelaxationCount_std  = S.searchRelaxationWeightSwitchCount_std;
S.searchSwitchRelaxationCount_ci95 = S.searchRelaxationWeightSwitchCount_ci95;
S.searchPathModeSwitchCount_mean = S.enhancedStatePathModeSwitchCount_mean;
S.searchPathModeSwitchCount_std  = S.enhancedStatePathModeSwitchCount_std;
S.searchPathModeSwitchCount_ci95 = S.enhancedStatePathModeSwitchCount_ci95;
S.weightSwitchCount_mean = S.finalPathReevaluatedWeightSwitchCount_mean;
S.weightSwitchCount_std  = S.finalPathReevaluatedWeightSwitchCount_std;
S.weightSwitchCount_ci95 = S.finalPathReevaluatedWeightSwitchCount_ci95;

pRows = {};
pr = 0;
pVarNames = {'pathStage','officialFileRole','pairedDeltaScope','density','baseline', ...
    'nCasesProposed','nCasesBaseline', ...
    'nSuccessProposed','nSuccessBaseline', ...
    'successRateProposed','successRateBaseline', ...
    'nOnlyProposedSuccess','nOnlyBaselineSuccess', ...
    'nCommonSuccess', ...
    'delta_avgClearance_mean', ...
    'delta_totalEvalCost_37_mean', ...
    'delta_totalEvalCost_55_mean', ...
    'delta_totalEvalCost_73_mean', ...
    'delta_penalizedTotalCost_mean', ...
    'delta_officialRuntime_mean', ...
    'delta_searchRuntime_mean', ...
    'delta_postProcessTime_mean', ...
    'delta_functionEvaluations_mean', ...
    'delta_finalPathReevaluatedWeightSwitchCount_mean', ...
    'delta_enhancedStatePathModeSwitchCount_mean', ...
    'delta_searchRelaxationWeightSwitchCount_mean', ...
    'winRate_clearance', ...
    'winRate_totalEvalCost_37', ...
    'winRate_totalEvalCost_55', ...
    'winRate_totalEvalCost_73', ...
    'winRate_penalizedTotalCost', ...
    'winRate_officialRuntime', ...
    'winRate_searchRuntime', ...
    'winRate_postProcessTime', ...
    'winRate_functionEvaluations', ...
    'winRate_finalPathReevaluatedWeightSwitchCount', ...
    'winRate_enhancedStatePathModeSwitchCount', ...
    'winRate_searchRelaxationWeightSwitchCount'};

for i = 1:numel(densityVals)
    dname = densityVals{i};
    idxPropAll = strcmp(T.density, dname) & strcmp(T.method, proposedMethod);
    subPropAll = T(idxPropAll,:);
    idxProp = idxPropAll & T.success == 1;
    stageLabel = first_or_default(subPropAll.pathStage, 'unspecified');
    roleLabel = first_or_default(subPropAll.officialFileRole, 'unspecified');
    baseCols = {'map_id','avgClearance','totalEvalCost_37','totalEvalCost_55','totalEvalCost_73','officialRuntime','runtimeTotal','runtimeQueryOnly','preprocessTime','searchTime','searchRuntime','postprocessTime','postProcessTime', ...
        'finalPathReevaluatedWeightSwitchCount','enhancedStatePathModeSwitchCount','searchRelaxationWeightSwitchCount'};
    allCaseCols = {'map_id','penalizedTotalCost','functionEvaluations'};
    if hasSeed
        baseCols = [{'seed'}, baseCols];
        allCaseCols = [{'seed'}, allCaseCols];
    end
    A = aggregate_random_runs_by_map(T(idxProp, baseCols));
    keyA = build_pair_key(A, hasSeed);
    Aall = aggregate_random_runs_by_map(T(idxPropAll, allCaseCols));
    keyAall = build_pair_key(Aall, hasSeed);

    for j = 1:numel(methodVals)
        m = methodVals{j};
        if strcmpi(m, proposedMethod), continue; end
        idxBaseAll = strcmp(T.density, dname) & strcmp(T.method, m);
        subBaseAll = T(idxBaseAll,:);
        idxBase = idxBaseAll & T.success == 1;
        B = aggregate_random_runs_by_map(T(idxBase, baseCols));
        keyB = build_pair_key(B, hasSeed);
        Ball = aggregate_random_runs_by_map(T(idxBaseAll, allCaseCols));
        keyBall = build_pair_key(Ball, hasSeed);

        nCasesProp = height(subPropAll);
        nCasesBase = height(subBaseAll);
        nSuccProp = sum(subPropAll.success == 1);
        nSuccBase = sum(subBaseAll.success == 1);
        successRateProp = mean_or_nan(subPropAll.success == 1);
        successRateBase = mean_or_nan(subBaseAll.success == 1);

        [commonKey, ia, ib] = intersect(keyA, keyB, 'stable');
        nCommonSuccess = numel(commonKey);
        [commonAllKey, iaAll, ibAll] = intersect(keyAall, keyBall, 'stable');
        nOnlyPropSuccess = max(nSuccProp - nCommonSuccess, 0);
        nOnlyBaseSuccess = max(nSuccBase - nCommonSuccess, 0);

        if isempty(commonKey)
            da = [];
            dc37 = [];
            dc55 = [];
            dc73 = [];
            dtoff = [];
            dtsearch = [];
            dtpost = [];
            dpf = [];
            dpm = [];
            dsw = [];
        else
            da = A.avgClearance(ia) - B.avgClearance(ib);
            dc37 = B.totalEvalCost_37(ib) - A.totalEvalCost_37(ia);
            dc55 = B.totalEvalCost_55(ib) - A.totalEvalCost_55(ia);
            dc73 = B.totalEvalCost_73(ib) - A.totalEvalCost_73(ia);
            dtoff = B.officialRuntime(ib) - A.officialRuntime(ia);
            dtsearch = B.searchRuntime(ib) - A.searchRuntime(ia);
            dtpost = B.postProcessTime(ib) - A.postProcessTime(ia);
            dpf = B.finalPathReevaluatedWeightSwitchCount(ib) - A.finalPathReevaluatedWeightSwitchCount(ia);
            dpm = B.enhancedStatePathModeSwitchCount(ib) - A.enhancedStatePathModeSwitchCount(ia);
            dsw = B.searchRelaxationWeightSwitchCount(ib) - A.searchRelaxationWeightSwitchCount(ia);
        end
        if isempty(commonAllKey)
            dpen = [];
            dfe = [];
        else
            dpen = Ball.penalizedTotalCost(ibAll) - Aall.penalizedTotalCost(iaAll);
            dfe = Ball.functionEvaluations(ibAll) - Aall.functionEvaluations(iaAll);
        end

        pr = pr + 1;
        pRows(pr,:) = {stageLabel, roleLabel, 'common_success', dname, m, ...
            nCasesProp, nCasesBase, ...
            nSuccProp, nSuccBase, ...
            successRateProp, successRateBase, ...
            nOnlyPropSuccess, nOnlyBaseSuccess, ...
            nCommonSuccess, ...
            mean_or_nan(da), mean_or_nan(dc37), mean_or_nan(dc55), mean_or_nan(dc73), ...
            mean_finite_or_nan(dpen), ...
            mean_or_nan(dtoff), mean_or_nan(dtsearch), mean_or_nan(dtpost), ...
            mean_finite_or_nan(dfe), ...
            mean_or_nan(dpf), mean_or_nan(dpm), mean_or_nan(dsw), ...
            mean_or_nan(da > 0), mean_or_nan(dc37 > 0), mean_or_nan(dc55 > 0), mean_or_nan(dc73 > 0), ...
            win_rate_positive(dpen), ...
            mean_or_nan(dtoff > 0), mean_or_nan(dtsearch > 0), mean_or_nan(dtpost > 0), ...
            win_rate_positive(dfe), ...
            mean_or_nan(dpf > 0), mean_or_nan(dpm > 0), mean_or_nan(dsw > 0)}; %#ok<SAGROW>
    end
end

if isempty(pRows)
    P = cell2table(cell(0, numel(pVarNames)), 'VariableNames', pVarNames);
else
    P = cell2table(pRows, 'VariableNames', pVarNames);
end

P.nCommon = P.nCommonSuccess;
P.delta_totalEvalCost_mean = P.delta_totalEvalCost_55_mean;
P.winRate_totalEvalCost = P.winRate_totalEvalCost_55;
P.delta_runtime_mean = P.delta_officialRuntime_mean;
P.winRate_runtime = P.winRate_officialRuntime;
P.delta_finalPathWeightSwitchCount_mean = P.delta_finalPathReevaluatedWeightSwitchCount_mean;
P.winRate_finalPathWeightSwitchCount = P.winRate_finalPathReevaluatedWeightSwitchCount;
P.delta_reevaluatedFinalPathSwitchCount_mean = P.delta_finalPathReevaluatedWeightSwitchCount_mean;
P.winRate_reevaluatedFinalPathSwitchCount = P.winRate_finalPathReevaluatedWeightSwitchCount;
P.delta_searchWeightSwitchCount_mean = P.delta_searchRelaxationWeightSwitchCount_mean;
P.winRate_searchWeightSwitchCount = P.winRate_searchRelaxationWeightSwitchCount;
P.delta_searchSwitchRelaxationCount_mean = P.delta_searchRelaxationWeightSwitchCount_mean;
P.winRate_searchSwitchRelaxationCount = P.winRate_searchRelaxationWeightSwitchCount;
P.delta_searchPathModeSwitchCount_mean = P.delta_enhancedStatePathModeSwitchCount_mean;
P.winRate_searchPathModeSwitchCount = P.winRate_enhancedStatePathModeSwitchCount;
P.delta_weightSwitchCount_mean = P.delta_finalPathReevaluatedWeightSwitchCount_mean;
P.winRate_weightSwitchCount = P.winRate_finalPathReevaluatedWeightSwitchCount;
end

function out = first_or_default(x, defaultVal)
if isempty(x)
    out = defaultVal;
elseif iscell(x)
    out = x{1};
else
    out = x(1);
end
end

function key = build_pair_key(A, hasSeed)
if isempty(A)
    key = strings(0,1);
    return;
end
if hasSeed
    key = strcat(string(A.seed), "|", string(A.map_id));
else
    key = string(A.map_id);
end
end

function A = aggregate_random_runs_by_map(A)
% Map-level aggregation for repeated randomRunId rows before paired
% comparison with deterministic proposed results. Stage-1 deterministic rows
% already have one record per map, so this leaves them unchanged.
if isempty(A) || ~ismember('map_id', A.Properties.VariableNames)
    return;
end
if ismember('seed', A.Properties.VariableNames)
    [G, seedVals, mapVals] = findgroups(A.seed, A.map_id);
    keyNames = {'seed','map_id'};
    keyVals = {seedVals, mapVals};
else
    [G, mapVals] = findgroups(A.map_id);
    keyNames = {'map_id'};
    keyVals = {mapVals};
end
if max(G) == height(A)
    return;
end
out = table();
for i = 1:numel(keyNames)
    out.(keyNames{i}) = keyVals{i};
end
vars = A.Properties.VariableNames;
for i = 1:numel(vars)
    name = vars{i};
    if any(strcmp(name, keyNames))
        continue;
    end
    if isnumeric(A.(name))
        out.(name) = splitapply(@mean_finite_or_nan, A.(name), G);
    end
end
A = out;
end

function v = mean_or_nan(x)
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = mean_finite_or_nan(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = win_rate_positive(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = mean(x > 0); end
end

function v = std_or_nan(x)
if numel(x) <= 1, v = 0; else, v = std(x); end
end

function v = ci95_or_nan(x)
n = numel(x);
if n <= 1
    v = 0;
else
    v = 1.96 * std(x) / sqrt(n);
end
end
