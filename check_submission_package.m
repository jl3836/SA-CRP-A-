function report = check_submission_package()
%CHECK_SUBMISSION_PACKAGE Sanity-check the retained submission package files.
% This checker is intentionally read-only. It verifies environment metadata,
% expected directories, documentation, retained result artifacts, selected CSV
% row counts, and module-local MATLAB source presence. It does not rerun
% experiments or modify any result files.

rootDir = fileparts(mfilename('fullpath'));
if isempty(rootDir)
    rootDir = pwd;
end

report = struct();
report.rootDir = rootDir;
report.numOK = 0;
report.numWarnings = 0;
report.numFailures = 0;
report.passed = false;
report.messages = {};
report.csvChecks = struct('label', {}, 'path', {}, 'expectedRows', {}, ...
    'actualRows', {}, 'passed', {});

fprintf('ESWA supplementary code package sanity check\n');
fprintf('Root directory: %s\n\n', rootDir);

report = checkMatlabEnvironment(report);
report = checkImageProcessingToolbox(report);

moduleDirs = { ...
    '01_main_astar_family', ...
    '02_cross_family_comparison', ...
    '03_semireal_city_cases', ...
    '04_ablation_study', ...
    '05_state_augmentation_diagnostic', ...
    '06_parameter_sensitivity', ...
    '07_continuous_reference_interface'};

for i = 1:numel(moduleDirs)
    report = checkRequiredFolder(report, rootDir, moduleDirs{i}, ...
        sprintf('Module directory %s', moduleDirs{i}));
end

rootDocs = {'README.md', 'ENVIRONMENT.md', 'REPRODUCIBILITY.md', ...
    'THIRD_PARTY_NOTICES.md', fullfile('docs', 'RESULT_FILE_INDEX.md')};
for i = 1:numel(rootDocs)
    report = checkRequiredFile(report, rootDir, rootDocs{i}, ...
        sprintf('Documentation file %s', rootDocs{i}));
end

report = checkArtifactPattern(report, rootDir, 'Retained MAT artifacts', '*.mat', 1);
report = checkArtifactPattern(report, rootDir, 'Retained PNG artifacts', '*.png', 1);
report = checkArtifactPattern(report, rootDir, 'Retained PDF artifacts', '*.pdf', 1);
report = checkArtifactPattern(report, rootDir, 'Retained GeoJSON artifacts', '*.geojson', 1);

csvChecks = makeCsvChecks();
for i = 1:numel(csvChecks)
    [report, tbl] = checkCsvRows(report, rootDir, csvChecks(i));
    if csvChecks(i).checkMethods
        report = checkCrossFamilyMethodRows(report, rootDir, csvChecks(i).relPath, tbl);
    end
end

report = checkSemirealMetadata(report, rootDir);
report = checkOfficialCostColumnNote(report, rootDir);
report = checkOsmDeclaration(report, rootDir);
report = checkSemirealAraMappingNote(report, rootDir);
report = checkCoreMatlabFunctions(report, rootDir);

report.passed = report.numFailures == 0;
fprintf('\nSummary: %d OK, %d WARN, %d FAIL\n', ...
    report.numOK, report.numWarnings, report.numFailures);

if report.passed
    fprintf('[OK] Submission package sanity check passed.\n');
else
    fprintf('[FAIL] Submission package sanity check failed. Please inspect the messages above.\n');
end

if nargout == 0
    clear report
end
end

function report = checkMatlabEnvironment(report)
releaseText = 'unknown release';
try
    releaseText = version('-release');
catch
end

isRecommended = true;
try
    isRecommended = ~verLessThan('matlab', '9.13'); % R2022b
catch
end

if isRecommended
    report = addStatus(report, 'OK', ...
        sprintf('MATLAB release detected: %s. R2022b or later is recommended.', releaseText));
else
    report = addStatus(report, 'WARN', ...
        sprintf('MATLAB release detected: %s. R2022b or later is recommended.', releaseText));
end
end

function report = checkImageProcessingToolbox(report)
hasVerEntry = ~isempty(ver('images'));
hasLicense = false;
try
    hasLicense = license('test', 'Image_Toolbox') ~= 0;
catch
end

coreFunctions = {'bwdist', 'bwconncomp', 'labelmatrix'};
availableFunctions = true(size(coreFunctions));
for i = 1:numel(coreFunctions)
    availableFunctions(i) = exist(coreFunctions{i}, 'file') == 2 || ...
        exist(coreFunctions{i}, 'builtin') == 5;
end

if hasVerEntry && hasLicense && all(availableFunctions)
    report = addStatus(report, 'OK', ...
        'Image Processing Toolbox appears available for bwdist, bwconncomp, and labelmatrix.');
else
    missingFunctions = coreFunctions(~availableFunctions);
    if isempty(missingFunctions)
        detail = 'Toolbox installation or license was not fully confirmed.';
    else
        detail = sprintf('Missing or unavailable functions: %s.', strjoin(missingFunctions, ', '));
    end
    report = addStatus(report, 'WARN', ...
        sprintf(['Image Processing Toolbox is recommended for distance-transform ' ...
        'and connected-component operations. %s'], detail));
end
end

function report = checkRequiredFolder(report, rootDir, relPath, label)
absPath = fullfile(rootDir, relPath);
if isfolder(absPath)
    report = addStatus(report, 'OK', sprintf('%s exists: %s', label, relPath));
else
    report = addStatus(report, 'FAIL', sprintf('%s is missing: %s', label, relPath));
end
end

function report = checkRequiredFile(report, rootDir, relPath, label)
absPath = fullfile(rootDir, relPath);
if isfile(absPath)
    report = addStatus(report, 'OK', sprintf('%s exists: %s', label, relPath));
else
    report = addStatus(report, 'FAIL', sprintf('%s is missing: %s', label, relPath));
end
end

function report = checkArtifactPattern(report, rootDir, label, pattern, minCount)
files = dir(fullfile(rootDir, '**', pattern));
if numel(files) >= minCount
    report = addStatus(report, 'OK', ...
        sprintf('%s found: %d file(s) matching %s', label, numel(files), pattern));
else
    report = addStatus(report, 'FAIL', ...
        sprintf('%s missing: expected at least %d file(s) matching %s', ...
        label, minCount, pattern));
end
end

function csvChecks = makeCsvChecks()
csvChecks = struct('label', {}, 'relPath', {}, 'expectedRows', {}, 'checkMethods', {});

csvChecks(end + 1) = struct( ...
    'label', 'A-star-family main run-level results', ...
    'relPath', fullfile('01_main_astar_family', 'results', ...
        'sec63_results_low_medium_highonly_full.csv'), ...
    'expectedRows', 630, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Cross-family run-level results', ...
    'relPath', fullfile('02_cross_family_comparison', 'results_cross_family_final', ...
        'cross_results_low_medium_highonly_full.csv'), ...
    'expectedRows', 4680, ...
    'checkMethods', true);

csvChecks(end + 1) = struct( ...
    'label', 'Cross-family map-level results', ...
    'relPath', fullfile('02_cross_family_comparison', 'results_cross_family_final', ...
        'map_level_cross_family.csv'), ...
    'expectedRows', 630, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Semi-real city case results', ...
    'relPath', fullfile('03_semireal_city_cases', 'semireal_final', 'results', ...
        'semireal_case_metrics.csv'), ...
    'expectedRows', 69, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Semi-real city scene-method summary', ...
    'relPath', fullfile('03_semireal_city_cases', 'semireal_final', 'results', ...
        'semireal_summary_by_scene_method.csv'), ...
    'expectedRows', 15, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Semi-real city across-scene summary', ...
    'relPath', fullfile('03_semireal_city_cases', 'semireal_final', 'results', ...
        'semireal_summary_across_scenes.csv'), ...
    'expectedRows', 5, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Ablation run-level results', ...
    'relPath', fullfile('04_ablation_study', 'results_ablation', ...
        'sec64_ablation_results_medium_full.csv'), ...
    'expectedRows', 150, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'State-augmentation diagnostic summary', ...
    'relPath', fullfile('05_state_augmentation_diagnostic', ...
        'state_augmentation_diagnostic_summary.csv'), ...
    'expectedRows', 2, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Failure-penalty sensitivity Friedman ranks', ...
    'relPath', fullfile('06_parameter_sensitivity', 'results', ...
        'failure_penalty_sensitivity_tableD1.csv'), ...
    'expectedRows', 3, ...
    'checkMethods', false);

csvChecks(end + 1) = struct( ...
    'label', 'Continuous-reference interface validation results', ...
    'relPath', fullfile('07_continuous_reference_interface', 'results', ...
        'sec35_planning_execution_validation.csv'), ...
    'expectedRows', 3, ...
    'checkMethods', false);
end

function [report, tbl] = checkCsvRows(report, rootDir, csvCheck)
tbl = table();
absPath = fullfile(rootDir, csvCheck.relPath);

csvResult = struct('label', csvCheck.label, 'path', csvCheck.relPath, ...
    'expectedRows', csvCheck.expectedRows, 'actualRows', NaN, 'passed', false);

if ~isfile(absPath)
    report.csvChecks(end + 1) = csvResult;
    report = addStatus(report, 'FAIL', ...
        sprintf('%s missing: %s', csvCheck.label, csvCheck.relPath));
    return
end

[tbl, tableReadOK, tableReadMessage] = tryReadCsvTable(absPath);
if tableReadOK
    actualRows = height(tbl);
else
    [actualRows, countOK, countMessage] = countCsvDataRows(absPath);
    if countOK
        report = addStatus(report, 'WARN', ...
            sprintf('%s readtable fallback used: %s', csvCheck.label, tableReadMessage));
    else
        report.csvChecks(end + 1) = csvResult;
        report = addStatus(report, 'FAIL', ...
            sprintf('%s could not be read: %s; %s', ...
            csvCheck.label, tableReadMessage, countMessage));
        return
    end
end

csvResult.actualRows = actualRows;
csvResult.passed = actualRows == csvCheck.expectedRows;
report.csvChecks(end + 1) = csvResult;

if csvResult.passed
    report = addStatus(report, 'OK', ...
        sprintf('%s row count matches: %d rows (%s)', ...
        csvCheck.label, actualRows, csvCheck.relPath));
else
    report = addStatus(report, 'FAIL', ...
        sprintf('%s row count mismatch: expected %d, found %d (%s)', ...
        csvCheck.label, csvCheck.expectedRows, actualRows, csvCheck.relPath));
end
end

function report = checkCrossFamilyMethodRows(report, rootDir, relPath, tbl)
absPath = fullfile(rootDir, relPath);
expectedMethods = { ...
    'SA-CRP-A*', 90; ...
    'CHOMP', 90; ...
    'RRT*', 900; ...
    'ACO', 900; ...
    'PSO', 900; ...
    'DE', 900; ...
    'GWO', 900};

[methodNames, methodCounts, methodOK, methodMessage] = getMethodCounts(tbl, absPath);
if ~methodOK
    report = addStatus(report, 'WARN', ...
        sprintf('Cross-family method row counts could not be summarized: %s', methodMessage));
    return
end

for i = 1:size(expectedMethods, 1)
    methodName = expectedMethods{i, 1};
    expectedCount = expectedMethods{i, 2};
    idx = find(strcmp(methodNames, methodName), 1);
    if isempty(idx)
        report = addStatus(report, 'FAIL', ...
            sprintf('Cross-family method %s is missing from %s', methodName, relPath));
    elseif methodCounts(idx) == expectedCount
        report = addStatus(report, 'OK', ...
            sprintf('Cross-family method %s: %d rows', methodName, methodCounts(idx)));
    else
        report = addStatus(report, 'FAIL', ...
            sprintf('Cross-family method %s row count mismatch: expected %d, found %d', ...
            methodName, expectedCount, methodCounts(idx)));
    end
end
end

function report = checkSemirealMetadata(report, rootDir)
relPath = fullfile('03_semireal_city_cases', 'semireal_final', 'results', ...
    'semireal_summary_by_scene_method.csv');
absPath = fullfile(rootDir, relPath);

if ~isfile(absPath)
    report = addStatus(report, 'FAIL', ...
        sprintf('Semi-realistic case metadata file is missing: %s', relPath));
    return
end

try
    T = readtable(absPath, 'TextType', 'string', 'VariableNamingRule', 'preserve');
catch ME
    report = addStatus(report, 'FAIL', ...
        sprintf('Semi-realistic case metadata could not be read: %s', ME.message));
    return
end

sceneColumn = findNamedColumn(T.Properties.VariableNames, {'scene'});
methodColumn = findNamedColumn(T.Properties.VariableNames, {'methodName'});
if isempty(sceneColumn) || isempty(methodColumn)
    report = addStatus(report, 'FAIL', ...
        sprintf('Semi-realistic case metadata is missing scene or methodName columns: %s', relPath));
    return
end

expectedScenes = ["lujiazui", "shenzhen_oct", "suzhou_jinji_west"];
expectedMethods = ["SA-CRP-A*", "ARA*", "CHOMP", "ACO", "GWO"];
sceneValues = unique(string(T.(sceneColumn)), 'stable');
methodValues = unique(string(T.(methodColumn)), 'stable');

if all(ismember(expectedScenes, sceneValues)) && all(ismember(expectedMethods, methodValues))
    report = addStatus(report, 'OK', ...
        'Semi-realistic case metadata contains the expected 3 scenes and 5 display methods.');
else
    report = addStatus(report, 'FAIL', ...
        sprintf('Semi-realistic case metadata mismatch. Scenes: %s. Methods: %s.', ...
        strjoin(cellstr(sceneValues), ', '), strjoin(cellstr(methodValues), ', ')));
end
end

function report = checkOfficialCostColumnNote(report, rootDir)
readmeText = readTextFile(fullfile(rootDir, 'README.md'));
indexText = readTextFile(fullfile(rootDir, 'docs', 'RESULT_FILE_INDEX.md'));
combinedText = [readmeText newline indexText];

hasOfficialCost = contains(combinedText, 'totalEvalCost_55') && ...
    contains(combinedText, 'totalEvalCost_37') && ...
    contains(combinedText, 'totalEvalCost_73') && ...
    contains(combinedText, '0.50') && ...
    contains(combinedText, 'w_r^eval') && ...
    contains(combinedText, 'w_e^eval');

if hasOfficialCost
    report = addStatus(report, 'OK', ...
        'Official cost-column note is documented in README.md or docs/RESULT_FILE_INDEX.md.');
else
    report = addStatus(report, 'FAIL', ...
        ['Official cost-column note is missing or incomplete. Expected totalEvalCost_55, ' ...
        '0.50/0.50, and w_r^eval/w_e^eval documentation.']);
end
end

function report = checkOsmDeclaration(report, rootDir)
noticeText = readTextFile(fullfile(rootDir, 'THIRD_PARTY_NOTICES.md'));
requiredTerms = {'OpenStreetMap', 'Overpass', 'ODbL', 'OpenStreetMap contributors'};
missing = {};
for i = 1:numel(requiredTerms)
    if ~contains(noticeText, requiredTerms{i})
        missing{end + 1} = requiredTerms{i}; %#ok<AGROW>
    end
end

if isempty(missing)
    report = addStatus(report, 'OK', ...
        'OpenStreetMap/Overpass/ODbL declaration is present in THIRD_PARTY_NOTICES.md.');
else
    report = addStatus(report, 'FAIL', ...
        sprintf('OpenStreetMap/Overpass/ODbL declaration is missing term(s): %s', ...
        strjoin(missing, ', ')));
end
end

function report = checkSemirealAraMappingNote(report, rootDir)
hasLegacyId = folderContainsText(fullfile(rootDir, '03_semireal_city_cases'), 'ara_astar');
if ~hasLegacyId
    report = addStatus(report, 'OK', ...
        'Semi-realistic case files do not contain the legacy ARA* method ID ara_astar.');
    return
end

readmeText = readTextFile(fullfile(rootDir, 'README.md'));
indexText = readTextFile(fullfile(rootDir, 'docs', 'RESULT_FILE_INDEX.md'));
combinedText = [readmeText newline indexText];

hasMappingNote = contains(combinedText, 'ara_astar') && ...
    contains(combinedText, 'ara_star') && ...
    contains(combinedText, 'legacy/source method ID') && ...
    contains(combinedText, 'display name `ARA*`');

if hasMappingNote
    report = addStatus(report, 'OK', ...
        'Legacy ARA* method ID ara_astar is documented as normalized to canonical ara_star.');
else
    report = addStatus(report, 'FAIL', ...
        'Legacy ARA* method ID ara_astar is present but the canonical ara_star mapping note is missing.');
end
end

function report = checkCoreMatlabFunctions(report, rootDir)
coreModules = { ...
    '01_main_astar_family', ...
    '02_cross_family_comparison', ...
    '04_ablation_study', ...
    '06_parameter_sensitivity', ...
    '07_continuous_reference_interface'};

coreFunctions = { ...
    'plan_path_astar_adaptive_cmp.m', ...
    'get_adaptive_weights_cmp.m', ...
    'local_env_complexity_cmp.m', ...
    'step_cost_adaptive_cmp.m', ...
    'smooth_and_validate_path_cmp.m'};

for i = 1:numel(coreModules)
    missing = {};
    for j = 1:numel(coreFunctions)
        relPath = fullfile(coreModules{i}, coreFunctions{j});
        if ~isfile(fullfile(rootDir, relPath))
            missing{end + 1} = relPath; %#ok<AGROW>
        end
    end

    if isempty(missing)
        report = addStatus(report, 'OK', ...
            sprintf('Core proposed-method MATLAB files exist in %s', coreModules{i}));
    else
        report = addStatus(report, 'FAIL', ...
            sprintf('Core proposed-method MATLAB files missing in %s: %s', ...
            coreModules{i}, strjoin(missing, ', ')));
    end
end
end

function [tbl, ok, message] = tryReadCsvTable(absPath)
tbl = table();
ok = false;
message = '';

warningIds = {'MATLAB:table:ModifiedAndSavedVarnames', ...
    'MATLAB:table:ModifiedVarnames'};
oldWarnings = cell(size(warningIds));
for i = 1:numel(warningIds)
    oldWarnings{i} = warning('query', warningIds{i});
    warning('off', warningIds{i});
end
cleanupObj = onCleanup(@() restoreWarnings(oldWarnings));

try
    tbl = readtable(absPath, 'VariableNamingRule', 'preserve');
    ok = true;
catch firstErr
    try
        tbl = readtable(absPath);
        ok = true;
    catch secondErr
        message = sprintf('%s | %s', firstErr.message, secondErr.message);
    end
end

clear cleanupObj
end

function restoreWarnings(oldWarnings)
for i = 1:numel(oldWarnings)
    warning(oldWarnings{i}.state, oldWarnings{i}.identifier);
end
end

function [numRows, ok, message] = countCsvDataRows(absPath)
numRows = NaN;
ok = false;
message = '';

fid = fopen(absPath, 'r');
if fid < 0
    message = sprintf('Could not open file: %s', absPath);
    return
end
cleanupObj = onCleanup(@() fclose(fid));

lineNumber = 0;
dataRows = 0;
while true
    line = fgetl(fid);
    if ~ischar(line)
        break
    end
    if isempty(strtrim(line))
        continue
    end
    lineNumber = lineNumber + 1;
    if lineNumber > 1
        dataRows = dataRows + 1;
    end
end

clear cleanupObj
numRows = dataRows;
ok = true;
end

function [methodNames, methodCounts, ok, message] = getMethodCounts(tbl, absPath)
methodNames = {};
methodCounts = [];
ok = false;
message = '';
candidateColumns = {'methodName', 'method', 'Method', 'methodId', 'algorithm', ...
    'algorithmName'};

if ~isempty(tbl) && width(tbl) > 0
    variableNames = tbl.Properties.VariableNames;
    methodColumn = findNamedColumn(variableNames, candidateColumns);
    if ~isempty(methodColumn)
        values = tbl.(methodColumn);
        [methodNames, methodCounts] = summarizeValues(values);
        ok = true;
        return
    end
end

[methodNames, methodCounts, ok, message] = getMethodCountsFromText(absPath, candidateColumns);
end

function columnName = findNamedColumn(variableNames, candidateColumns)
columnName = '';
for i = 1:numel(candidateColumns)
    idx = find(strcmpi(variableNames, candidateColumns{i}), 1);
    if ~isempty(idx)
        columnName = variableNames{idx};
        return
    end
end
end

function [names, counts] = summarizeValues(values)
if iscell(values)
    rawNames = values;
elseif isstring(values)
    rawNames = cellstr(values);
elseif iscategorical(values)
    rawNames = cellstr(values);
else
    rawNames = cellstr(num2str(values));
end

rawNames = strtrim(rawNames(:));
keep = ~cellfun(@isempty, rawNames);
rawNames = rawNames(keep);
[names, ~, idx] = unique(rawNames);
counts = accumarray(idx, 1);
end

function [methodNames, methodCounts, ok, message] = getMethodCountsFromText(absPath, candidateColumns)
methodNames = {};
methodCounts = [];
ok = false;
message = '';

fid = fopen(absPath, 'r');
if fid < 0
    message = sprintf('Could not open file: %s', absPath);
    return
end
cleanupObj = onCleanup(@() fclose(fid));

headerLine = fgetl(fid);
if ~ischar(headerLine)
    message = 'CSV header is missing.';
    return
end

header = strsplit(headerLine, ',');
methodIdx = [];
for i = 1:numel(candidateColumns)
    idx = find(strcmpi(header, candidateColumns{i}), 1);
    if ~isempty(idx)
        methodIdx = idx;
        break
    end
end

if isempty(methodIdx)
    message = sprintf('No method column found. Header columns: %s', strjoin(header, ', '));
    return
end

rawNames = {};
while true
    line = fgetl(fid);
    if ~ischar(line)
        break
    end
    if isempty(strtrim(line))
        continue
    end
    fields = strsplit(line, ',');
    if numel(fields) >= methodIdx
        rawNames{end + 1, 1} = strtrim(fields{methodIdx}); %#ok<AGROW>
    end
end

clear cleanupObj
if isempty(rawNames)
    message = 'No method values found.';
    return
end

[methodNames, ~, idx] = unique(rawNames);
methodCounts = accumarray(idx, 1);
ok = true;
end

function text = readTextFile(absPath)
text = '';
fid = fopen(absPath, 'r');
if fid < 0
    return
end
cleanupObj = onCleanup(@() fclose(fid));

data = fread(fid, '*char')';
if ~isempty(data)
    text = data;
end

clear cleanupObj
end

function found = folderContainsText(folderPath, needle)
found = false;
if ~isfolder(folderPath)
    return
end

files = dir(fullfile(folderPath, '**', '*'));
for i = 1:numel(files)
    if files(i).isdir
        continue
    end

    [~, ~, ext] = fileparts(files(i).name);
    if ~isTextLikeExtension(ext)
        continue
    end

    fileText = readTextFile(fullfile(files(i).folder, files(i).name));
    if contains(fileText, needle)
        found = true;
        return
    end
end
end

function tf = isTextLikeExtension(ext)
tf = any(strcmpi(ext, {'.m', '.md', '.txt', '.csv', '.json', '.geojson'}));
end

function report = addStatus(report, level, message)
fprintf('[%s] %s\n', level, message);
report.messages{end + 1, 1} = sprintf('[%s] %s', level, message);

switch level
    case 'OK'
        report.numOK = report.numOK + 1;
    case 'WARN'
        report.numWarnings = report.numWarnings + 1;
    case 'FAIL'
        report.numFailures = report.numFailures + 1;
    otherwise
        report.numWarnings = report.numWarnings + 1;
end
end
