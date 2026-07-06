function [S, P] = summarize_benchmark_sec63(T, proposedMethod)
%SUMMARIZE_BENCHMARK_SEC63 Summary table + paired delta table vs proposed.
%
% Summary metrics are computed on successful cases only, keeping the same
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

densityVals = unique(T.density, 'stable');
methodVals = unique(T.method, 'stable');

if ~ismember('finalPathWeightSwitchCount', T.Properties.VariableNames)
    if ismember('weightSwitchCount', T.Properties.VariableNames)
        T.finalPathWeightSwitchCount = T.weightSwitchCount;
    else
        T.finalPathWeightSwitchCount = NaN(height(T),1);
    end
end
if ~ismember('searchWeightSwitchCount', T.Properties.VariableNames)
    T.searchWeightSwitchCount = NaN(height(T),1);
end
if ~ismember('searchSwitchRelaxationCount', T.Properties.VariableNames)
    if ismember('searchWeightSwitchCount', T.Properties.VariableNames)
        T.searchSwitchRelaxationCount = T.searchWeightSwitchCount;
    else
        T.searchSwitchRelaxationCount = NaN(height(T),1);
    end
end
if ~ismember('reevaluatedFinalPathSwitchCount', T.Properties.VariableNames)
    if ismember('finalPathWeightSwitchCount', T.Properties.VariableNames)
        T.reevaluatedFinalPathSwitchCount = T.finalPathWeightSwitchCount;
    else
        T.reevaluatedFinalPathSwitchCount = NaN(height(T),1);
    end
end
if ~ismember('searchPathModeSwitchCount', T.Properties.VariableNames)
    T.searchPathModeSwitchCount = NaN(height(T),1);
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
if ~ismember('officialRuntime', T.Properties.VariableNames)
    if ismember('runtime', T.Properties.VariableNames)
        T.officialRuntime = T.runtime;
    else
        T.officialRuntime = NaN(height(T),1);
    end
end
if ~ismember('searchSuccess', T.Properties.VariableNames)
    T.searchSuccess = T.success;
end
if ~ismember('postSuccess', T.Properties.VariableNames)
    T.postSuccess = T.success;
end

if ~ismember('modeConflictCount', T.Properties.VariableNames)
    T.modeConflictCount = NaN(height(T),1);
end
if ~ismember('modeConflictNodeCount', T.Properties.VariableNames)
    T.modeConflictNodeCount = NaN(height(T),1);
end
if ~ismember('modeHistoryOverwriteCount', T.Properties.VariableNames)
    T.modeHistoryOverwriteCount = NaN(height(T),1);
end
if ~ismember('closedModeConflictSkipCount', T.Properties.VariableNames)
    T.closedModeConflictSkipCount = NaN(height(T),1);
end

mainMetrics = {'pathLength','avgClearance', ...
    'totalEvalCost_37','totalEvalCost_55','totalEvalCost_73', ...
    'officialRuntime','searchRuntime','postProcessTime','expandedNodes', ...
    'reevaluatedFinalPathSwitchCount','searchPathModeSwitchCount','searchSwitchRelaxationCount', ...
    'modeConflictCount','modeConflictNodeCount','modeHistoryOverwriteCount','closedModeConflictSkipCount'};
rows = {};
r = 0;

varNames = {'density','method','nCases','nSuccess','successRate', ...
    'nSearchSuccess','searchSuccessRate','nPostSuccess','postSuccessRate'};
for i = 1:numel(mainMetrics)
    varNames{end+1} = [mainMetrics{i} '_mean']; %#ok<AGROW>
    varNames{end+1} = [mainMetrics{i} '_std']; %#ok<AGROW>
    varNames{end+1} = [mainMetrics{i} '_ci95']; %#ok<AGROW>
end

for i = 1:numel(densityVals)
    for j = 1:numel(methodVals)
        idx = strcmp(T.density, densityVals{i}) & strcmp(T.method, methodVals{j});
        sub = T(idx,:);
        maskSuccess = (sub.success == 1);
        row = {densityVals{i}, methodVals{j}, height(sub), sum(maskSuccess), mean(sub.success), ...
            sum(sub.searchSuccess == 1), mean(sub.searchSuccess == 1), ...
            sum(sub.postSuccess == 1), mean(sub.postSuccess == 1)};
        for k = 1:numel(mainMetrics)
            x = sub.(mainMetrics{k});
            x = x(maskSuccess & isfinite(x));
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
S.finalPathWeightSwitchCount_mean = S.reevaluatedFinalPathSwitchCount_mean;
S.finalPathWeightSwitchCount_std  = S.reevaluatedFinalPathSwitchCount_std;
S.finalPathWeightSwitchCount_ci95 = S.reevaluatedFinalPathSwitchCount_ci95;
S.searchWeightSwitchCount_mean = S.searchSwitchRelaxationCount_mean;
S.searchWeightSwitchCount_std  = S.searchSwitchRelaxationCount_std;
S.searchWeightSwitchCount_ci95 = S.searchSwitchRelaxationCount_ci95;
S.weightSwitchCount_mean = S.reevaluatedFinalPathSwitchCount_mean;
S.weightSwitchCount_std  = S.reevaluatedFinalPathSwitchCount_std;
S.weightSwitchCount_ci95 = S.reevaluatedFinalPathSwitchCount_ci95;

pRows = {};
pr = 0;
pVarNames = {'density','baseline', ...
    'nCasesProposed','nCasesBaseline', ...
    'nSuccessProposed','nSuccessBaseline', ...
    'successRateProposed','successRateBaseline', ...
    'nOnlyProposedSuccess','nOnlyBaselineSuccess', ...
    'nCommonSuccess', ...
    'delta_avgClearance_mean', ...
    'delta_totalEvalCost_37_mean', ...
    'delta_totalEvalCost_55_mean', ...
    'delta_totalEvalCost_73_mean', ...
    'delta_officialRuntime_mean', ...
    'delta_searchRuntime_mean', ...
    'delta_postProcessTime_mean', ...
    'delta_reevaluatedFinalPathSwitchCount_mean', ...
    'delta_searchPathModeSwitchCount_mean', ...
    'delta_searchSwitchRelaxationCount_mean', ...
    'winRate_clearance', ...
    'winRate_totalEvalCost_37', ...
    'winRate_totalEvalCost_55', ...
    'winRate_totalEvalCost_73', ...
    'winRate_officialRuntime', ...
    'winRate_searchRuntime', ...
    'winRate_postProcessTime', ...
    'winRate_reevaluatedFinalPathSwitchCount', ...
    'winRate_searchPathModeSwitchCount', ...
    'winRate_searchSwitchRelaxationCount'};

for i = 1:numel(densityVals)
    dname = densityVals{i};
    idxPropAll = strcmp(T.density, dname) & strcmp(T.method, proposedMethod);
    subPropAll = T(idxPropAll,:);
    idxProp = idxPropAll & T.success == 1;
    baseCols = {'map_id','avgClearance','totalEvalCost_37','totalEvalCost_55','totalEvalCost_73','officialRuntime','searchRuntime','postProcessTime', ...
        'reevaluatedFinalPathSwitchCount','searchPathModeSwitchCount','searchSwitchRelaxationCount', ...
    'modeConflictCount','modeConflictNodeCount','modeHistoryOverwriteCount','closedModeConflictSkipCount'};
    if hasSeed
        baseCols = [{'seed'}, baseCols];
    end
    A = T(idxProp, baseCols);
    keyA = build_pair_key(A, hasSeed);

    for j = 1:numel(methodVals)
        m = methodVals{j};
        if strcmpi(m, proposedMethod), continue; end
        idxBaseAll = strcmp(T.density, dname) & strcmp(T.method, m);
        subBaseAll = T(idxBaseAll,:);
        idxBase = idxBaseAll & T.success == 1;
        B = T(idxBase, baseCols);
        keyB = build_pair_key(B, hasSeed);

        nCasesProp = height(subPropAll);
        nCasesBase = height(subBaseAll);
        nSuccProp = sum(subPropAll.success == 1);
        nSuccBase = sum(subBaseAll.success == 1);
        successRateProp = mean_or_nan(subPropAll.success == 1);
        successRateBase = mean_or_nan(subBaseAll.success == 1);

        [commonKey, ia, ib] = intersect(keyA, keyB, 'stable');
        nCommonSuccess = numel(commonKey);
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
            dpf = B.reevaluatedFinalPathSwitchCount(ib) - A.reevaluatedFinalPathSwitchCount(ia);
            dpm = B.searchPathModeSwitchCount(ib) - A.searchPathModeSwitchCount(ia);
            dsw = B.searchSwitchRelaxationCount(ib) - A.searchSwitchRelaxationCount(ia);
        end

        pr = pr + 1;
        pRows(pr,:) = {dname, m, ...
            nCasesProp, nCasesBase, ...
            nSuccProp, nSuccBase, ...
            successRateProp, successRateBase, ...
            nOnlyPropSuccess, nOnlyBaseSuccess, ...
            nCommonSuccess, ...
            mean_or_nan(da), mean_or_nan(dc37), mean_or_nan(dc55), mean_or_nan(dc73), ...
            mean_or_nan(dtoff), mean_or_nan(dtsearch), mean_or_nan(dtpost), ...
            mean_or_nan(dpf), mean_or_nan(dpm), mean_or_nan(dsw), ...
            mean_or_nan(da > 0), mean_or_nan(dc37 > 0), mean_or_nan(dc55 > 0), mean_or_nan(dc73 > 0), ...
            mean_or_nan(dtoff > 0), mean_or_nan(dtsearch > 0), mean_or_nan(dtpost > 0), ...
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
P.delta_finalPathWeightSwitchCount_mean = P.delta_reevaluatedFinalPathSwitchCount_mean;
P.winRate_finalPathWeightSwitchCount = P.winRate_reevaluatedFinalPathSwitchCount;
P.delta_searchWeightSwitchCount_mean = P.delta_searchSwitchRelaxationCount_mean;
P.winRate_searchWeightSwitchCount = P.winRate_searchSwitchRelaxationCount;
P.delta_weightSwitchCount_mean = P.delta_reevaluatedFinalPathSwitchCount_mean;
P.winRate_weightSwitchCount = P.winRate_reevaluatedFinalPathSwitchCount;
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

function v = mean_or_nan(x)
if isempty(x), v = NaN; else, v = mean(x); end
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
