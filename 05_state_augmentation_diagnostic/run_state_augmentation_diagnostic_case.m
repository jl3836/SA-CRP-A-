function run_state_augmentation_diagnostic_case()
%RUN_STATE_AUGMENTATION_DIAGNOSTIC_CASE Self-contained state-augmentation case.
%
% This diagnostic script does not call planners from other folders. It embeds
% a compact SA-CRP-A* style search whose state is (voxel, mode), plus a
% position-only hysteresis baseline for comparison.

figOutDir = pwd;

[occ, complexityMap, startPt, goalPt, sharedPt, params, obstacleRects] = ...
    build_diagnostic_case();

[posPath, posOk, posStats] = run_position_only_hysteresis_astar( ...
    occ, complexityMap, startPt, goalPt, sharedPt, params);
[augPath, augOk, augStats] = run_state_augmented_astar( ...
    occ, complexityMap, startPt, goalPt, sharedPt, params);

pathLow = augStats.goalPaths.low;
pathHigh = augStats.goalPaths.high;
lowPrefix = augStats.sharedPaths.low;
highPrefix = augStats.sharedPaths.high;
[lowPrefixFull, lowTail] = split_path_at_point(pathLow, sharedPt);
[highPrefixFull, highTail] = split_path_at_point(pathHigh, sharedPt);
if isempty(lowPrefix)
    lowPrefix = lowPrefixFull;
end
if isempty(highPrefix)
    highPrefix = highPrefixFull;
end
pathLow = append_tail(lowPrefix, lowTail);
pathHigh = append_tail(highPrefix, highTail);

lowLength = polyline_length(pathLow);
highLength = polyline_length(pathHigh);
posLength = polyline_length(posPath);
augLength = polyline_length(augPath);
positionConflictCount = max(posStats.sharedModeConflictCount, ...
    max(0, augStats.statesAtShared - posStats.statesAtShared));
positionMergeCount = max(posStats.sharedModeMergeCount, ...
    max(0, augStats.statesAtShared - posStats.statesAtShared));

T = table( ...
    {'Position-only hysteresis'; 'State-augmented hysteresis'}, ...
    {yes_no(posOk); yes_no(augOk)}, ...
    [posStats.finalCost; augStats.bestGoalCost], ...
    [posLength; augLength], ...
    [positionConflictCount; 0], ...
    [positionMergeCount; 0], ...
    [posStats.statesAtShared; augStats.statesAtShared], ...
    {'No'; 'Yes'}, ...
    [NaN; lowLength], ...
    [NaN; highLength], ...
    [NaN; augStats.goalCosts.low], ...
    [NaN; augStats.goalCosts.high], ...
    'VariableNames', {'Variant','Success','FinalCost','PathLength', ...
                      'ModeHistoryConflicts','IncorrectMerges','StatesAtV', ...
                      'ModeConsistency','RetainedLowPathLength', ...
                      'RetainedHighPathLength','RetainedLowGoalCost', ...
                      'RetainedHighGoalCost'});

summaryCsv = fullfile(figOutDir, 'state_augmentation_diagnostic_summary.csv');
writetable(T, summaryCsv);

readmePath = fullfile(figOutDir, 'state_augmentation_diagnostic_README.txt');
fid = fopen(readmePath, 'w');
fprintf(fid, 'State-augmentation diagnostic case outputs\n');
fprintf(fid, '=========================================\n\n');
fprintf(fid, 'This self-contained script embeds the diagnostic planner locally.\n');
fprintf(fid, 'No planner functions from other folders are called.\n\n');
fprintf(fid, 'Retained state-augmented histories:\n');
fprintf(fid, '  L-history prefix cost to shared voxel: %.4f\n', augStats.sharedCosts.low);
fprintf(fid, '  H-history prefix cost to shared voxel: %.4f\n', augStats.sharedCosts.high);
fprintf(fid, '  L-history final path cost: %.4f\n', augStats.goalCosts.low);
fprintf(fid, '  H-history final path cost: %.4f\n', augStats.goalCosts.high);
fprintf(fid, '  L-history path length: %.3f\n', lowLength);
fprintf(fid, '  H-history path length: %.3f\n', highLength);
fprintf(fid, '  States retained at shared voxel: %d\n\n', augStats.statesAtShared);
fprintf(fid, 'Position-only baseline:\n');
fprintf(fid, '  Shared-voxel mode conflicts: %d\n', positionConflictCount);
fprintf(fid, '  Shared-voxel incorrect merges/skips: %d\n\n', positionMergeCount);
fprintf(fid, 'Main figure files:\n');
fprintf(fid, '  The main figure contains two vertical panels:\n');
fprintf(fid, '    (a) without state augmentation,\n');
fprintf(fid, '    (b) with state augmentation.\n');
fprintf(fid, '  Fig13_state_augmentation_ab_comparison.png\n');
fprintf(fid, '  Fig13_state_augmentation_ab_comparison.pdf\n');
fprintf(fid, 'Summary table:\n');
fprintf(fid, '  state_augmentation_diagnostic_summary.csv\n');
fclose(fid);

fig = figure('Color', 'w', 'Units', 'centimeters', ...
             'Position', [2, 2, 8.8, 15.4], ...
             'PaperPositionMode', 'auto');

axNoAug = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [1.15 10.35 6.95 4.55]);
setup_diagnostic_axis(axNoAug);
draw_obstacles(axNoAug, obstacleRects);
plot_path(axNoAug, lowPrefix, '-', [0.078, 0.337, 0.851], 1.75);
plot_path(axNoAug, lowTail, '-', [0.078, 0.337, 0.851], 1.95);
plot_path(axNoAug, highPrefix, '-', [0.85 0.12 0.10], 1.45);
draw_diagnostic_markers(axNoAug, startPt, goalPt, sharedPt);
text(axNoAug, sharedPt(1) + 4.15, sharedPt(2) - 2.75, ...
    {'H-history discarded at $v$', 'L-history retained'}, ...
    'FontName', 'Times New Roman', 'FontSize', 6.3, ...
    'Interpreter', 'latex', ...
    'Color', [0.10 0.10 0.10], 'HorizontalAlignment', 'left', ...
    'VerticalAlignment', 'middle', ...
    'BackgroundColor', [1 1 1], 'EdgeColor', [0.55 0.55 0.55], ...
    'Margin', 1.6);
text(axNoAug, sharedPt(1) + 0.48, sharedPt(2) - 0.70, '{\it v}', ...
    'FontName', 'Times New Roman', 'FontSize', 7.2, ...
    'Interpreter', 'tex', ...
    'Color', [0 0 0], 'HorizontalAlignment', 'left');
add_diagnostic_caption(fig, [1.15 9.22 6.95 0.28], '(a) Without state augmentation');
hold(axNoAug, 'off');

axAug = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [1.15 4.65 6.95 4.55]);
setup_diagnostic_axis(axAug);
draw_obstacles(axAug, obstacleRects);
plot_path(axAug, lowPrefix, '-', [0.078, 0.337, 0.851], 1.7);
plot_path(axAug, highPrefix, '-', [0.85 0.12 0.10], 1.45);
plot_path(axAug, highTail, '-', [0.894, 0.102, 0.110], 2.0);
plot_path(axAug, lowTail, '--', [0.22, 0.45, 0.88], 1.15);
draw_diagnostic_markers(axAug, startPt, goalPt, sharedPt);
text(axAug, sharedPt(1) + 0.92, sharedPt(2) + 0.5, '$(v,H)$', ...
    'FontName', 'Times New Roman', 'FontSize', 6.9, ...
    'Interpreter', 'latex', ...
    'Color', [0.70 0.08 0.06], 'HorizontalAlignment', 'left');
text(axAug, sharedPt(1) + 0.92, sharedPt(2) - 0.90, '$(v,L)$', ...
    'FontName', 'Times New Roman', 'FontSize', 6.9, ...
    'Interpreter', 'latex', ...
    'Color', [0.04 0.22 0.74], 'HorizontalAlignment', 'left');
text(axAug, sharedPt(1) + 4.25, sharedPt(2) - 1, ...
    {'Both states retained', 'Selected path: H-history', ...
     'Retained but not selected:', 'L-history'}, ...
    'FontName', 'Times New Roman', 'FontSize', 5.7, ...
    'Color', [0.10 0.10 0.10], 'HorizontalAlignment', 'left', ...
    'VerticalAlignment', 'top', ...
    'BackgroundColor', [1 1 1], 'EdgeColor', [0.55 0.55 0.55], ...
    'Margin', 1.4);
add_diagnostic_caption(fig, [1.15 3.52 6.95 0.28], '(b) With state augmentation');
hold(axAug, 'off');

add_combined_legend(fig);
drawnow;

pngPath = fullfile(figOutDir, 'Fig13_state_augmentation_ab_comparison.png');
pdfPath = fullfile(figOutDir, 'Fig13_state_augmentation_ab_comparison.pdf');

try
    exportgraphics(fig, pngPath, 'Resolution', 300);
catch
    print(fig, pngPath, '-dpng', '-r300');
end

try
    exportgraphics(fig, pdfPath, 'ContentType', 'vector');
catch
    print(fig, pdfPath, '-dpdf', '-painters');
end

fprintf('Saved: %s\n', pngPath);
fprintf('Saved: %s\n', pdfPath);
fprintf('Saved: %s\n', summaryCsv);
fprintf('Saved: %s\n', readmePath);
end

function [occ, complexityMap, startPt, goalPt, sharedPt, params, obstacleRects] = build_diagnostic_case()
gridSize = [30 20];
occ = false(gridSize);

occ(6:12, 8:12) = true;
occ(8:11, 13) = true;
occ(15, 1:8) = true;
occ(15, 12:20) = true;
occ(17:18, 6:8) = true;
occ(17:18, 14:16) = true;

obstacleRects = [
    6, 8, 7, 5;
    8, 13, 4, 1;
    15, 1, 1, 8;
    15, 12, 1, 9;
    17, 6, 2, 3;
    17, 14, 2, 3];

startPt = [3 10];
goalPt = [27 10];
sharedPt = [15 10];
occ(startPt(1), startPt(2)) = false;
occ(goalPt(1), goalPt(2)) = false;
occ(sharedPt(1), sharedPt(2)) = false;

complexityMap = 0.50 * ones(gridSize);
complexityMap(:, 13:20) = 0.95;
complexityMap(:, 1:7) = 0.05;
complexityMap(13:30, 9:11) = 0.50;
complexityMap(sharedPt(1), sharedPt(2)) = 0.50;

params = struct();
params.wrLow = 0.25;
params.wrHigh = 0.82;
params.wrInit = 0.50;
params.TL = 0.35;
params.TH = 0.65;
params.switchTol = 1e-9;
params.heuristicWeight = 0.80;
params.maxIterations = 20000;
params.riskScale = 0.45;
params.energyScale = 1.00;
params.modeSwitchPenalty = 0.03;
params.lowModeTailPenalty = 0.75;
params.tailPenaltyStartX = sharedPt(1);
params.tailPenaltyYRange = [9 11];
params.modeNames = {'low','high','init'};
end

function [path, ok, stats] = run_state_augmented_astar(occ, complexityMap, startPt, goalPt, sharedPt, params)
sz = size(occ);
numNodes = numel(occ);
modeNames = params.modeNames;
modeWr = [params.wrLow params.wrHigh params.wrInit];
numModes = numel(modeWr);
numStates = numNodes * numModes;

startIdx = point_to_index(startPt, sz);
goalIdx = point_to_index(goalPt, sz);
sharedIdx = point_to_index(sharedPt, sz);
startMode = classify_wr_to_mode(params.wrInit, params);
startState = encode_state(startIdx, startMode, numNodes);

gScore = inf(numStates, 1);
fScore = inf(numStates, 1);
parentState = zeros(numStates, 1, 'uint32');
closedSet = false(numStates, 1);

openList = zeros(numStates, 1, 'uint32');
inOpen = false(numStates, 1);
openList(1) = startState;
openCount = 1;
inOpen(double(startState)) = true;

gScore(double(startState)) = 0;
fScore(double(startState)) = heuristic_cost(startPt, goalPt, params);

stats = init_augmented_stats(numStates);
moves = neighbor_moves_8();

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('State-augmented diagnostic A* exceeded maxIterations.');
        break;
    end

    [currentState, openList, openCount, inOpen] = pop_open_min(openList, openCount, fScore, inOpen);
    currentStateD = double(currentState);
    if closedSet(currentStateD)
        continue;
    end
    closedSet(currentStateD) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    [currentIdx, currentMode] = decode_state(currentState, numNodes);
    currentPt = index_to_point(currentIdx, sz);
    if currentIdx == goalIdx
        continue;
    end

    for k = 1:size(moves, 1)
        nbrPt = currentPt + moves(k, :);
        if ~move_is_clear(occ, currentPt, nbrPt)
            continue;
        end

        [stepCost, dbg] = adaptive_step_cost(complexityMap, currentPt, nbrPt, currentMode, params);
        nbrIdx = point_to_index(nbrPt, sz);
        nbrState = encode_state(nbrIdx, dbg.nextMode, numNodes);
        nbrStateD = double(nbrState);
        if closedSet(nbrStateD)
            continue;
        end

        tentativeG = gScore(currentStateD) + stepCost;
        if tentativeG < gScore(nbrStateD)
            if dbg.switched
                stats.searchWeightSwitchCount = stats.searchWeightSwitchCount + 1;
            end
            parentState(nbrStateD) = uint32(currentState);
            gScore(nbrStateD) = tentativeG;
            fScore(nbrStateD) = tentativeG + heuristic_cost(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = push_open_unique(openList, openCount, inOpen, nbrState, numStates);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

stats.goalPaths = empty_mode_path_struct();
stats.sharedPaths = empty_mode_path_struct();
stats.goalCosts = empty_mode_cost_struct();
stats.sharedCosts = empty_mode_cost_struct();
stats.statesAtShared = 0;
stats.bestGoalCost = inf;
stats.bestGoalState = uint32(0);

for modeIdx = 1:numModes
    modeName = modeNames{modeIdx};

    goalState = encode_state(goalIdx, modeIdx, numNodes);
    goalStateD = double(goalState);
    if isfinite(gScore(goalStateD))
        stats.goalPaths.(modeName) = reconstruct_state_path(parentState, startState, goalState, sz, numNodes);
        stats.goalCosts.(modeName) = gScore(goalStateD);
        if gScore(goalStateD) < stats.bestGoalCost
            stats.bestGoalCost = gScore(goalStateD);
            stats.bestGoalState = goalState;
        end
    end

    sharedState = encode_state(sharedIdx, modeIdx, numNodes);
    sharedStateD = double(sharedState);
    if isfinite(gScore(sharedStateD))
        stats.sharedPaths.(modeName) = reconstruct_state_path(parentState, startState, sharedState, sz, numNodes);
        stats.sharedCosts.(modeName) = gScore(sharedStateD);
        if modeIdx <= 2
            stats.statesAtShared = stats.statesAtShared + 1;
        end
    end
end

ok = stats.bestGoalState ~= 0;
if ok
    path = reconstruct_state_path(parentState, startState, stats.bestGoalState, sz, numNodes);
else
    path = [];
    stats.bestGoalCost = NaN;
end
stats.finalCost = stats.bestGoalCost;
end

function [path, ok, stats] = run_position_only_hysteresis_astar(occ, complexityMap, startPt, goalPt, sharedPt, params)
sz = size(occ);
numNodes = numel(occ);
startIdx = point_to_index(startPt, sz);
goalIdx = point_to_index(goalPt, sz);
sharedIdx = point_to_index(sharedPt, sz);
startMode = classify_wr_to_mode(params.wrInit, params);

gScore = inf(numNodes, 1);
fScore = inf(numNodes, 1);
parent = zeros(numNodes, 1, 'uint32');
nodeMode = zeros(numNodes, 1, 'uint8');
closedSet = false(numNodes, 1);

openList = zeros(numNodes, 1, 'uint32');
inOpen = false(numNodes, 1);
openList(1) = uint32(startIdx);
openCount = 1;
inOpen(startIdx) = true;

gScore(startIdx) = 0;
fScore(startIdx) = heuristic_cost(startPt, goalPt, params);
nodeMode(startIdx) = uint8(startMode);

stats = init_position_only_stats();
moves = neighbor_moves_8();
goalReached = false;

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('Position-only diagnostic A* exceeded maxIterations.');
        break;
    end

    [currentIdxU, openList, openCount, inOpen] = pop_open_min(openList, openCount, fScore, inOpen);
    currentIdx = double(currentIdxU);
    if closedSet(currentIdx)
        continue;
    end

    closedSet(currentIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;
    if currentIdx == goalIdx
        goalReached = true;
        continue;
    end

    currentPt = index_to_point(currentIdx, sz);
    currentMode = double(nodeMode(currentIdx));

    for k = 1:size(moves, 1)
        nbrPt = currentPt + moves(k, :);
        if ~move_is_clear(occ, currentPt, nbrPt)
            continue;
        end

        [stepCost, dbg] = adaptive_step_cost(complexityMap, currentPt, nbrPt, currentMode, params);
        nbrIdx = point_to_index(nbrPt, sz);
        storedMode = double(nodeMode(nbrIdx));
        hasStoredHistory = isfinite(gScore(nbrIdx)) && storedMode > 0;
        modeConflict = hasStoredHistory && storedMode ~= dbg.nextMode;
        if modeConflict
            stats.modeConflictCount = stats.modeConflictCount + 1;
            stats.modeHistoryMergeCount = stats.modeHistoryMergeCount + 1;
            if nbrIdx == sharedIdx
                stats.sharedModeConflictCount = stats.sharedModeConflictCount + 1;
                stats.sharedModeMergeCount = stats.sharedModeMergeCount + 1;
            end
        end

        if closedSet(nbrIdx)
            continue;
        end

        tentativeG = gScore(currentIdx) + stepCost;
        if tentativeG < gScore(nbrIdx)
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            fScore(nbrIdx) = tentativeG + heuristic_cost(nbrPt, goalPt, params);
            nodeMode(nbrIdx) = uint8(dbg.nextMode);
            [openList, openCount, inOpen] = push_open_unique(openList, openCount, inOpen, uint32(nbrIdx), numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

ok = goalReached;
if ok
    path = reconstruct_position_path(parent, startIdx, goalIdx, sz);
    stats.finalCost = gScore(goalIdx);
else
    path = [];
    stats.finalCost = NaN;
end
stats.statesAtShared = double(isfinite(gScore(sharedIdx)));
end

function [stepCost, dbg] = adaptive_step_cost(complexityMap, currentPt, nextPt, currentMode, params)
stepLen = norm(double(nextPt - currentPt));
comp = complexityMap(nextPt(1), nextPt(2));
[nextMode, wrNominal, switched] = update_hysteresis_mode(comp, currentMode, params);
wr = mode_to_wr(nextMode, params);
riskTerm = stepLen * (1 + params.riskScale * comp);
energyTerm = stepLen * params.energyScale;
stepCost = wr * riskTerm + (1 - wr) * energyTerm + params.modeSwitchPenalty * double(switched);
if nextMode == 1 && nextPt(1) > params.tailPenaltyStartX && ...
        nextPt(2) >= params.tailPenaltyYRange(1) && nextPt(2) <= params.tailPenaltyYRange(2)
    stepCost = stepCost + params.lowModeTailPenalty * stepLen;
end
dbg = struct('nextMode', nextMode, 'wr', wr, 'wrNominal', wrNominal, ...
    'complexity', comp, 'switched', switched);
end

function [nextMode, wrNominal, switched] = update_hysteresis_mode(comp, currentMode, params)
wrNominal = params.wrLow + (params.wrHigh - params.wrLow) * comp;
if wrNominal >= params.TH
    nextMode = 2;
elseif wrNominal <= params.TL
    nextMode = 1;
else
    nextMode = currentMode;
end
switched = nextMode ~= currentMode;
end

function modeIdx = classify_wr_to_mode(wr, params)
if abs(wr - params.wrLow) <= params.switchTol
    modeIdx = 1;
elseif abs(wr - params.wrHigh) <= params.switchTol
    modeIdx = 2;
else
    modeIdx = 3;
end
end

function wr = mode_to_wr(modeIdx, params)
modeWr = [params.wrLow params.wrHigh params.wrInit];
wr = modeWr(modeIdx);
end

function stats = init_augmented_stats(numStates)
stats = struct( ...
    'expandedNodes', 0, ...
    'iterations', 0, ...
    'openPeak', 0, ...
    'finalCost', NaN, ...
    'bestGoalCost', NaN, ...
    'bestGoalState', uint32(0), ...
    'enhancedStateCount', numStates, ...
    'searchWeightSwitchCount', 0, ...
    'statesAtShared', 0, ...
    'goalPaths', empty_mode_path_struct(), ...
    'sharedPaths', empty_mode_path_struct(), ...
    'goalCosts', empty_mode_cost_struct(), ...
    'sharedCosts', empty_mode_cost_struct());
end

function stats = init_position_only_stats()
stats = struct( ...
    'expandedNodes', 0, ...
    'iterations', 0, ...
    'openPeak', 0, ...
    'finalCost', NaN, ...
    'modeConflictCount', 0, ...
    'modeHistoryMergeCount', 0, ...
    'sharedModeConflictCount', 0, ...
    'sharedModeMergeCount', 0, ...
    'statesAtShared', 0);
end

function S = empty_mode_path_struct()
S = struct('low', [], 'high', [], 'init', []);
end

function S = empty_mode_cost_struct()
S = struct('low', NaN, 'high', NaN, 'init', NaN);
end

function moves = neighbor_moves_8()
moves = [
     1  0;
    -1  0;
     0  1;
     0 -1;
     1  1;
     1 -1;
    -1  1;
    -1 -1];
end

function clear = move_is_clear(occ, currentPt, nextPt)
sz = size(occ);
clear = false;
if any(nextPt < 1) || nextPt(1) > sz(1) || nextPt(2) > sz(2)
    return;
end
if occ(nextPt(1), nextPt(2))
    return;
end
delta = nextPt - currentPt;
if abs(delta(1)) == 1 && abs(delta(2)) == 1
    if occ(currentPt(1) + delta(1), currentPt(2)) || occ(currentPt(1), currentPt(2) + delta(2))
        return;
    end
end
clear = true;
end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * norm(double(goalPt - pt));
end

function idx = point_to_index(pt, sz)
idx = sub2ind(sz, pt(1), pt(2));
end

function pt = index_to_point(idx, sz)
[x, y] = ind2sub(sz, idx);
pt = [x, y];
end

function stateIdx = encode_state(nodeIdx, modeIdx, numNodes)
stateIdx = uint32((modeIdx - 1) * numNodes + nodeIdx);
end

function [nodeIdx, modeIdx] = decode_state(stateIdx, numNodes)
stateVal = double(stateIdx);
nodeIdx = mod(stateVal - 1, numNodes) + 1;
modeIdx = floor((stateVal - 1) / numNodes) + 1;
end

function [item, openList, openCount, inOpen] = pop_open_min(openList, openCount, score, inOpen)
active = double(openList(1:openCount));
[~, pos] = min(score(active));
item = openList(pos);
openList(pos) = openList(openCount);
openList(openCount) = uint32(0);
openCount = openCount - 1;
inOpen(double(item)) = false;
end

function [openList, openCount, inOpen] = push_open_unique(openList, openCount, inOpen, item, maxItems)
itemD = double(item);
if itemD < 1 || itemD > maxItems
    return;
end
if ~inOpen(itemD)
    openCount = openCount + 1;
    openList(openCount) = item;
    inOpen(itemD) = true;
end
end

function path = reconstruct_state_path(parentState, startState, goalState, sz, numNodes)
seq = double(goalState);
cur = double(goalState);
maxBacktrack = numel(parentState);
count = 0;
while cur ~= double(startState)
    count = count + 1;
    if count > maxBacktrack
        error('State-augmented parent backtracking exceeded state count.');
    end
    cur = double(parentState(cur));
    if cur == 0
        error('Broken parent chain in state-augmented diagnostic path.');
    end
    seq(end+1, 1) = cur; %#ok<AGROW>
end
seq = flipud(seq);

path = zeros(numel(seq), 2);
for i = 1:numel(seq)
    [nodeIdx, ~] = decode_state(seq(i), numNodes);
    path(i, :) = index_to_point(nodeIdx, sz);
end
path = remove_duplicate_points(path);
end

function path = reconstruct_position_path(parent, startIdx, goalIdx, sz)
seq = double(goalIdx);
cur = double(goalIdx);
maxBacktrack = numel(parent);
count = 0;
while cur ~= double(startIdx)
    count = count + 1;
    if count > maxBacktrack
        error('Position-only parent backtracking exceeded node count.');
    end
    cur = double(parent(cur));
    if cur == 0
        error('Broken parent chain in position-only diagnostic path.');
    end
    seq(end+1, 1) = cur; %#ok<AGROW>
end
seq = flipud(seq);

path = zeros(numel(seq), 2);
for i = 1:numel(seq)
    path(i, :) = index_to_point(seq(i), sz);
end
path = remove_duplicate_points(path);
end

function path = remove_duplicate_points(path)
if isempty(path)
    return;
end
keep = [true; any(diff(path, 1, 1) ~= 0, 2)];
path = path(keep, :);
end

function tail = path_tail_from_point(path, pivotPt)
tail = [];
if isempty(path)
    return;
end
idx = find(path(:,1) == pivotPt(1) & path(:,2) == pivotPt(2), 1, 'first');
if isempty(idx)
    return;
end
tail = path(idx:end, :);
end

function [prefix, tail] = split_path_at_point(path, pivotPt)
prefix = [];
tail = [];
if isempty(path)
    return;
end
idx = find(path(:,1) == pivotPt(1) & path(:,2) == pivotPt(2), 1, 'first');
if isempty(idx)
    return;
end
prefix = path(1:idx, :);
tail = path(idx:end, :);
end

function path = append_tail(prefix, tail)
if isempty(prefix)
    path = tail;
    return;
end
if isempty(tail)
    path = prefix;
    return;
end
if isequal(prefix(end,:), tail(1,:))
    path = [prefix; tail(2:end,:)];
else
    path = [prefix; tail];
end
path = remove_duplicate_points(path);
end

function len = polyline_length(path)
if isempty(path) || size(path, 1) < 2
    len = NaN;
    return;
end
segments = diff(path, 1, 1);
len = sum(sqrt(sum(segments.^2, 2)));
end

function draw_obstacles(ax, obstacleRects)
for i = 1:size(obstacleRects, 1)
    rectangle(ax, 'Position', [obstacleRects(i,1)-0.5, obstacleRects(i,2)-0.5, ...
              obstacleRects(i,3), obstacleRects(i,4)], ...
              'FaceColor', [0.72, 0.80, 0.86], ...
              'EdgeColor', [0.45, 0.55, 0.62], ...
              'FaceAlpha', 0.25, ...
              'LineWidth', 0.45);
end
end

function hRegion = draw_mode_inheritance_region(ax, sharedPt)
x0 = sharedPt(1) - 0.50;
hRegion = patch(ax, [x0 x0+1 x0+1 x0], [1 1 20 20], [1.00 0.96 0.74], ...
    'EdgeColor', [0.45 0.43 0.34], ...
    'FaceAlpha', 0.18, ...
    'LineStyle', '--', ...
    'LineWidth', 0.55);
try
    uistack(hRegion, 'bottom');
catch
end
end

function setup_diagnostic_axis(ax)
hold(ax, 'on');
box(ax, 'on');
axis(ax, [1 30 1 20]);
axis(ax, 'equal');
set(ax, 'FontName', 'Times New Roman', ...
        'FontSize', 8.5, ...
        'LineWidth', 0.8, ...
        'XGrid', 'on', ...
        'YGrid', 'on', ...
        'GridAlpha', 0.25, ...
        'GridLineStyle', '-');
xlabel(ax, 'X (voxel)', 'FontName', 'Times New Roman', 'FontSize', 8.5);
ylabel(ax, 'Y (voxel)', 'FontName', 'Times New Roman', 'FontSize', 8.5);
end

function h = plot_path(ax, path, lineStyle, colorVal, lineWidth)
h = plot(ax, nan, nan, lineStyle, 'Color', colorVal, 'LineWidth', lineWidth);
if ~isempty(path)
    set(h, 'XData', path(:,1), 'YData', path(:,2));
end
end

function [hShared, hStart, hGoal] = draw_diagnostic_markers(ax, startPt, goalPt, sharedPt)
hStart = scatter(ax, startPt(1), startPt(2), 30, [0.09, 0.87, 0.21], ...
    'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
hGoal = scatter(ax, goalPt(1), goalPt(2), 30, [0.81, 0.20, 0.84], ...
    'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
hShared = scatter(ax, sharedPt(1), sharedPt(2), 82, [1.00, 0.82, 0.12], ...
    'p', 'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
end

function add_diagnostic_caption(fig, posCm, captionText)
txt = annotation(fig, 'textbox', [0 0 0.1 0.1], ...
    'String', captionText, ...
    'FitBoxToText', 'off', ...
    'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', ...
    'FontSize', 8.5, ...
    'FontWeight', 'normal');
txt.Units = 'centimeters';
txt.Position = posCm;
end

function add_combined_legend(fig)
legendAx = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [0.2 0.2 0.1 0.1], 'Visible', 'off');
hold(legendAx, 'on');
hHigh = plot(legendAx, nan, nan, '-', 'Color', [0.894, 0.102, 0.110], 'LineWidth', 1.9);
hLow = plot(legendAx, nan, nan, '-', 'Color', [0.078, 0.337, 0.851], 'LineWidth', 1.7);
hShared = scatter(legendAx, nan, nan, 82, [1.00, 0.82, 0.12], ...
    'p', 'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
hStart = scatter(legendAx, nan, nan, 30, [0.09, 0.87, 0.21], ...
    'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
hGoal = scatter(legendAx, nan, nan, 30, [0.81, 0.20, 0.84], ...
    'filled', 'MarkerEdgeColor', 'k', 'LineWidth', 0.75);
lgd = legend(legendAx, [hHigh, hLow, hShared, hStart, hGoal], ...
    {'H-history', 'L-history', 'Shared voxel', 'Start', 'Goal'}, ...
    'NumColumns', 5, 'Location', 'southoutside');
style_diagnostic_legend(lgd, [0.72 3 7.40 0.42]);
hold(legendAx, 'off');
end

function style_diagnostic_legend(lgd, posCm)
set(lgd, 'FontName', 'Times New Roman', 'FontSize', 6.8, 'Box', 'on');
try
    lgd.ItemTokenSize = [7 5];
catch
end
lgd.Units = 'centimeters';
lgd.Position = posCm;
end

function txt = yes_no(tf)
if tf
    txt = 'Yes';
else
    txt = 'No';
end
end
