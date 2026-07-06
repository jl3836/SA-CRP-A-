clear; clc;

scriptDir = fileparts(mfilename('fullpath'));
moduleDir = scriptDir;
cd(moduleDir);

outDir = fullfile(moduleDir, 'results_cross_family_final');

if ~exist(outDir, 'dir')
    mkdir(outDir);
end

finalRunFile = fullfile(outDir, 'cross_results_low_medium_highonly_full.csv');
finalMapFile = fullfile(outDir, 'map_level_cross_family.csv');

assert(isfile(finalRunFile), 'Missing final run-level CSV: %s', finalRunFile);
assert(isfile(finalMapFile), 'Missing final map-level CSV: %s', finalMapFile);

runFile = finalRunFile;
mapFile = finalMapFile;

T = readtable(runFile);
M = readtable(mapFile);

fprintf('\nOriginal run-level rows: %d\n', height(T));
fprintf('Original map-level rows: %d\n', height(M));

runOut = fullfile(outDir, 'cross_results_low_medium_highonly_full.csv');
mapOut = fullfile(outDir, 'map_level_cross_family.csv');

writetable(T, runOut);
writetable(M, mapOut);

fprintf('\n=== Validate final run-level rows ===\n');

expectedRunRows = containers.Map( ...
    {'SA_CRP_Astar','chomp','rrt_star','aco','pso','de','gwo'}, ...
    {90, 90, 900, 900, 900, 900, 900});

methodIds = string(T.methodId);
keysList = keys(expectedRunRows);

for i = 1:numel(keysList)
    mid = string(keysList{i});
    n = sum(methodIds == mid);
    fprintf('%s rows = %d\n', mid, n);
    assert(n == expectedRunRows(char(mid)), ...
        'Unexpected run-level row count for %s: got %d.', mid, n);
end

assert(height(T) == 4680, 'Final run-level table should have 4680 rows, got %d.', height(T));

fprintf('\n=== Validate final map-level rows ===\n');

mapMethodIds = string(M.methodId);
expectedMethods = ["SA_CRP_Astar","chomp","rrt_star","aco","pso","de","gwo"];

for i = 1:numel(expectedMethods)
    mid = expectedMethods(i);
    n = sum(mapMethodIds == mid);
    fprintf('%s map-level rows = %d\n', mid, n);
    assert(n == 90, 'Each method should have 90 map-level rows. %s got %d.', mid, n);
end

assert(height(M) == 630, 'Final map-level table should have 630 rows, got %d.', height(M));

multiRunMethods = ["rrt_star","aco","pso","de","gwo"];
singleRunMethods = ["SA_CRP_Astar","chomp"];

for i = 1:numel(multiRunMethods)
    mid = multiRunMethods(i);
    vals = M.nRuns(mapMethodIds == mid);
    assert(all(vals == 10), '%s should have nRuns = 10.', mid);
end

for i = 1:numel(singleRunMethods)
    mid = singleRunMethods(i);
    vals = M.nRuns(mapMethodIds == mid);
    assert(all(vals == 1), '%s should have nRuns = 1.', mid);
end

fprintf('\nFinal row counts and run counts validated.\n');

input_csv = runOut;
map_level_csv = mapOut;
stat_out_dir = outDir;
stat_suffix = '';

fprintf('\n=== Recompute final statistics ===\n');
run(fullfile('scripts', 'stat_cross_family_tests.m'));

fprintf('\n=== Confirm final statistical outputs ===\n');

requiredFiles = {
    'cross_summary_low_medium_highonly_full.csv'
    'friedman_penalizedCost_overall.csv'
    'friedman_penalizedCost_by_density.csv'
    'holm_posthoc_penalizedCost_overall.csv'
    'holm_posthoc_penalizedCost_by_density.csv'
    'win_tie_loss_penalizedCost.csv'
};

for i = 1:numel(requiredFiles)
    f = fullfile(outDir, requiredFiles{i});
    fprintf('%s: %d\n', requiredFiles{i}, isfile(f));
    assert(isfile(f), 'Missing output file: %s', requiredFiles{i});
end

fprintf('\n=== Print key final results ===\n');
disp(readtable(fullfile(outDir, 'cross_summary_low_medium_highonly_full.csv')));
disp(readtable(fullfile(outDir, 'friedman_penalizedCost_overall.csv')));
disp(readtable(fullfile(outDir, 'holm_posthoc_penalizedCost_overall.csv')));
disp(readtable(fullfile(outDir, 'win_tie_loss_penalizedCost.csv')));

fprintf('\nFinal cross-family statistics are available.\n');
