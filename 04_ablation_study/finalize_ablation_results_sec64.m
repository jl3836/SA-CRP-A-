%FINALIZE_ABLATION_RESULTS_SEC64 Rebuild ablation summary outputs from run-level CSV.
%
% This script does not run path planning. It reads the existing run-level
% results and regenerates summary, paired-vs-full, and paper workbook artifacts.

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    scriptDir = pwd;
end
cd(scriptDir);
addpath(scriptDir);

expectedMethods = {'full','position_only_hysteresis','single_threshold','no_hysteresis','fixed_weight'};
expectedRows = 30 * numel(expectedMethods);
runMode = 'full';

outDir = fullfile(scriptDir, 'results_ablation');
runFile = fullfile(outDir, ['sec64_ablation_results_medium_' runMode '.csv']);
summaryFile = fullfile(outDir, ['sec64_ablation_summary_medium_' runMode '.csv']);
pairedFile = fullfile(outDir, ['sec64_ablation_vs_full_medium_' runMode '.csv']);
paperFile = fullfile(outDir, ['sec64_ablation_paper_tables_medium_' runMode '.xlsx']);

if ~isfile(runFile)
    fprintf('FAIL: missing run-level ablation results: %s\n', local_name(runFile));
    fprintf('Please run:\n');
    fprintf('run(''main_ablation_structural_sec64.m'')\n');
    error('Cannot finalize ablation results without run-level CSV.');
end

T = readtable(runFile, 'TextType', 'string');
if height(T) ~= expectedRows
    fprintf('FAIL: run-level ablation results have %d rows; expected %d.\n', height(T), expectedRows);
    fprintf('Please run:\n');
    fprintf('run(''main_ablation_structural_sec64.m'')\n');
    error('Cannot finalize ablation results with unexpected run-level row count.');
end

validate_run_level_protocol(T, expectedMethods);

[S, P] = summarize_benchmark_sec63(T, 'full');
writetable(S, summaryFile);
writetable(P, pairedFile);

T_paper = make_paper_table_local(S, expectedMethods);
if exist(paperFile, 'file')
    delete(paperFile);
end
writetable(T_paper, paperFile, 'Sheet', 'paper_table');
writetable(S, paperFile, 'Sheet', 'summary_post');
writetable(P, paperFile, 'Sheet', 'paired_vs_full');
writetable(T, paperFile, 'Sheet', 'post_each_map');

fprintf('\nFinalized ablation outputs from existing run-level CSV:\n');
fprintf('- %s\n', local_name(summaryFile));
fprintf('- %s\n', local_name(pairedFile));
fprintf('- %s\n', local_name(paperFile));

function validate_run_level_protocol(T, expectedMethods)
required = {'method', 'map_id', 'success'};
missing = setdiff(required, T.Properties.VariableNames, 'stable');
assert(isempty(missing), 'Run-level CSV missing required columns: %s', strjoin(missing, ', '));

actualMethods = sort(string(unique(T.method)));
actualMethods = actualMethods(:);
expected = sort(string(expectedMethods));
expected = expected(:);
assert(numel(actualMethods) == numel(expected) && all(actualMethods == expected), ...
    'Run-level method list is not exactly the five-method protocol.');
assert(~any(string(T.method) == "wo_normalization"), ...
    'Run-level CSV contains excluded method wo_normalization.');

for i = 1:numel(expected)
    sub = T(string(T.method) == expected(i), :);
    assert(numel(unique(double(sub.map_id))) == 30, ...
        '%s should contain 30 maps.', char(expected(i)));
    assert(all(double(sub.success) == 1), ...
        '%s should have 100%% success before finalization.', char(expected(i)));
end
end

function T_paper = make_paper_table_local(S, methodList)
rows = cell(numel(methodList), 11);
for i = 1:numel(methodList)
    m = methodList{i};
    idx = strcmp(string(S.method), string(m));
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

function name = local_name(filePath)
[parent, base, ext] = fileparts(filePath);
[~, parentName] = fileparts(parent);
name = fullfile(parentName, [base ext]);
name = strrep(name, '\', '/');
end
