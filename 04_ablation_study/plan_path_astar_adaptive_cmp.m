function [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ASTAR_ADAPTIVE_CMP 3D A* with true state enhancement.
% State = (voxel, mode), where mode stores the hysteresis memory required
% by the adaptive weight update.
%
% Modes:
%   1) low  -> wr = wrLow
%   2) high -> wr = wrHigh
%   3) init -> wr = wrInit
%
% Runtime fairness note:
%   The enhanced-state search uses the same explicit open-list style now
%   adopted by the other benchmark planners, so runtime comparisons are no
%   longer confounded by giving only one method a different frontier scan.

sz = size(occ);
numNodes = numel(occ);
[path, ok, stats] = init_outputs();

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

modeNames = {'low','high','init'};
modeWr = [params.wrLow, params.wrHigh, params.wrInit];
numModes = numel(modeWr);
numStates = numNodes * numModes;
stats.enhancedStateCount = numStates;
startMode = classify_wr_to_mode(params.wrInit, params);
startState = encode_state(startIdx, startMode, numNodes);

% Dense score/parent arrays are retained for simplicity/auditability.
gScore = inf(numStates,1);
fScore = inf(numStates,1);
parentState = zeros(numStates,1,'uint32');
closedSet = false(numStates,1);

[openList, openCount, inOpen] = open_list_init_cmp(numStates, startState);

heur0 = heuristic_cost(startPt, goalPt, params);
gScore(startState) = 0;
fScore(startState) = heur0;

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('Adaptive A* exceeded maxIterations.');
        return;
    end

    [currentState, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen);
    if closedSet(currentState)
        continue;
    end

    [currentIdx, currentMode] = decode_state(currentState, numNodes);
    currentPt = ind2subv(sz, currentIdx);
    currentWr = modeWr(currentMode);

    if currentIdx == goalIdx
        [path, pathModes] = reconstruct_enhanced_path(parentState, startState, currentState, sz, numNodes, modeNames);
        ok = true;
        stats.finalCost = gScore(currentState);
        stats.goalState = uint32(currentState);
        stats.goalMode = modeNames{currentMode};
        stats.pathModes = pathModes;
        stats.pathModeSwitchCount = count_switches(pathModes);
        return;
    end

    closedSet(currentState) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    prevPt = [];
    prevState = parentState(currentState);
    if prevState ~= 0
        [prevIdx, ~] = decode_state(prevState, numNodes);
        prevPt = ind2subv(sz, prevIdx);
    end

    for k = 1:size(moves,1)
        nbrPt = currentPt + moves(k,:);
        if any(nbrPt < 1) || nbrPt(1) > sz(1) || nbrPt(2) > sz(2) || nbrPt(3) > sz(3)
            continue;
        end
        if ~point_is_feasible_cmp(occ, nbrPt, params)
            continue;
        end

        dz = nbrPt(3) - currentPt(3);
        if dz > params.maxStepUp || dz < -params.maxStepDown
            continue;
        end

        [stepCost, turnDeg, dbg] = step_cost_adaptive_cmp( ...
            occ, currentPt, nbrPt, prevPt, currentWr, params);
        if turnDeg > params.maxTurnDeg
            continue;
        end

        nbrIdx = sub2ind(sz, nbrPt(1), nbrPt(2), nbrPt(3));
        nbrMode = dbg.nextMode;
        nbrState = double(encode_state(nbrIdx, nbrMode, numNodes));

        if closedSet(nbrState)
            continue;
        end

        tentativeG = gScore(currentState) + stepCost;
        if tentativeG < gScore(nbrState)
            [hasOtherMode, otherModeName, otherG, otherClosed] = find_existing_other_mode_local(nbrIdx, nbrMode, gScore, closedSet, numNodes, modeNames);
            if hasOtherMode
                stats.augmentedMultiModeCount = stats.augmentedMultiModeCount + 1;
                ev = make_multimode_event_local(numel(stats.multiModeLog)+1, params, sz, ...
                    nbrIdx, nbrPt, currentIdx, currentPt, currentMode, currentWr, ...
                    nbrMode, dbg, tentativeG, stepCost, turnDeg, otherModeName, otherG, otherClosed);
                stats.multiModeLog = append_struct_local(stats.multiModeLog, ev);
            end
            if dbg.switched
                stats.searchWeightSwitchCount = stats.searchWeightSwitchCount + 1;
            end
            parentState(nbrState) = uint32(currentState);
            gScore(nbrState) = tentativeG;
            fScore(nbrState) = tentativeG + heuristic_cost(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrState, inOpen, numStates);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

stats.goalState = uint32(0);
stats.goalMode = '';
stats.pathModes = {};
stats.pathModeSwitchCount = 0;
end

function [path, ok, stats] = init_outputs()
path = [];
ok = false;
stats = struct( ...
    'expandedNodes', 0, ...
    'iterations', 0, ...
    'openPeak', 0, ...
    'finalCost', NaN, ...
    'searchWeightSwitchCount', 0, ...
    'nModes', 3, ...
    'modeNames', {{'low','high','init'}}, ...
    'enhancedStateCount', 0, ...
    'goalState', uint32(0), ...
    'goalMode', '', ...
    'pathModes', {{}}, ...
    'pathModeSwitchCount', 0, ...
    'modeConflictCount', 0, ...
    'modeConflictNodeCount', 0, ...
    'modeHistoryOverwriteCount', 0, ...
    'closedModeConflictSkipCount', 0, ...
    'augmentedMultiModeCount', 0, ...
    'multiModeLog', init_multimode_log_local());
end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
end

function stateIdx = encode_state(nodeIdx, modeIdx, numNodes)
stateIdx = uint32((modeIdx - 1) * numNodes + nodeIdx);
end

function [nodeIdx, modeIdx] = decode_state(stateIdx, numNodes)
stateVal = double(stateIdx);
nodeIdx = mod(stateVal - 1, numNodes) + 1;
modeIdx = floor((stateVal - 1) / numNodes) + 1;
end

function pt = ind2subv(sz, idx)
[x, y, z] = ind2sub(sz, idx);
pt = [x, y, z];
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

function [path, pathModes] = reconstruct_enhanced_path(parentState, startState, goalState, sz, numNodes, modeNames)
seq = double(goalState);
cur = double(goalState);
maxBacktrack = numel(parentState);
count = 0;
while cur ~= double(startState)
    count = count + 1;
    if count > maxBacktrack
        error('Adaptive parent backtracking exceeded enhanced state count.');
    end
    cur = double(parentState(cur));
    if cur == 0
        error('Broken parent chain encountered during adaptive path reconstruction.');
    end
    seq(end+1,1) = cur; %#ok<AGROW>
end
seq = flipud(seq);

path = zeros(numel(seq), 3);
pathModes = cell(numel(seq), 1);
for i = 1:numel(seq)
    [nodeIdx, modeIdx] = decode_state(seq(i), numNodes);
    [x, y, z] = ind2sub(sz, nodeIdx);
    path(i,:) = [x, y, z];
    pathModes{i} = modeNames{modeIdx};
end

keep = [true; any(diff(path,1,1) ~= 0, 2)];
path = path(keep,:);
pathModes = pathModes(keep,:);
end

function n = count_switches(pathModes)
if isempty(pathModes)
    n = 0;
    return;
end
n = 0;
for i = 2:numel(pathModes)
    if ~strcmp(pathModes{i}, pathModes{i-1})
        n = n + 1;
    end
end
end


function log = init_multimode_log_local()
log = struct('eventId', {}, 'map_id', {}, 'seed', {}, ...
    'nodeIdx', {}, 'nodeX', {}, 'nodeY', {}, 'nodeZ', {}, ...
    'Cp', {}, 'wrNominal', {}, 'TL', {}, 'TH', {}, 'inHysteresisBand', {}, ...
    'rho', {}, 'delta', {}, 'kappa', {}, ...
    'currentIdx', {}, 'currentX', {}, 'currentY', {}, 'currentZ', {}, ...
    'currentMode', {}, 'currentWr', {}, ...
    'acceptedMode', {}, 'acceptedWr', {}, 'tentativeG', {}, 'stepCost', {}, ...
    'turnDeg', {}, 'otherModeAtSameVoxel', {}, 'otherModeG', {}, 'otherModeClosed', {}, ...
    'action', {});
end

function [hasOtherMode, otherModeName, otherG, otherClosed] = find_existing_other_mode_local(nodeIdx, modeIdx, gScore, closedSet, numNodes, modeNames)
hasOtherMode = false;
otherModeName = 'none';
otherG = NaN;
otherClosed = 0;
for m = 1:numel(modeNames)
    if m == modeIdx
        continue;
    end
    st = double(encode_state(nodeIdx, m, numNodes));
    if isfinite(gScore(st)) || closedSet(st)
        hasOtherMode = true;
        otherModeName = modeNames{m};
        otherG = gScore(st);
        otherClosed = double(closedSet(st));
        return;
    end
end
end

function ev = make_multimode_event_local(eventId, params, sz, nbrIdx, nbrPt, currentIdx, currentPt, currentMode, currentWr, acceptedMode, dbg, tentativeG, stepCost, turnDeg, otherModeName, otherG, otherClosed)
modeNames = {'low','high','init'};
ev = struct();
ev.eventId = eventId;
ev.map_id = get_param_or_nan_local(params, 'map_id');
ev.seed = get_param_or_nan_local(params, 'seed');
ev.nodeIdx = double(nbrIdx);
ev.nodeX = double(nbrPt(1)); ev.nodeY = double(nbrPt(2)); ev.nodeZ = double(nbrPt(3));
ev.Cp = dbg.comp;
ev.wrNominal = get_dbg_or_nan_local(dbg, 'wrNominal');
ev.TL = get_dbg_or_nan_local(dbg, 'TL');
ev.TH = get_dbg_or_nan_local(dbg, 'TH');
ev.inHysteresisBand = double(ev.wrNominal > ev.TL && ev.wrNominal < ev.TH);
ev.rho = dbg.rho; ev.delta = dbg.delta; ev.kappa = dbg.kappa;
ev.currentIdx = double(currentIdx);
ev.currentX = double(currentPt(1)); ev.currentY = double(currentPt(2)); ev.currentZ = double(currentPt(3));
ev.currentMode = mode_name_local(currentMode, modeNames);
ev.currentWr = currentWr;
ev.acceptedMode = mode_name_local(acceptedMode, modeNames);
ev.acceptedWr = dbg.wr;
ev.tentativeG = tentativeG;
ev.stepCost = stepCost;
ev.turnDeg = turnDeg;
ev.otherModeAtSameVoxel = otherModeName;
ev.otherModeG = otherG;
ev.otherModeClosed = otherClosed;
ev.action = 'kept_as_augmented_state';
end

function log = append_struct_local(log, ev)
if isempty(log)
    log = ev;
else
    log(end+1) = ev; %#ok<AGROW>
end
end

function name = mode_name_local(modeIdx, modeNames)
modeIdx = double(modeIdx);
if modeIdx >= 1 && modeIdx <= numel(modeNames)
    name = modeNames{modeIdx};
else
    name = 'none';
end
end

function v = get_param_or_nan_local(params, name)
if isfield(params, name)
    v = params.(name);
else
    v = NaN;
end
end

function v = get_dbg_or_nan_local(dbg, name)
if isfield(dbg, name)
    v = dbg.(name);
else
    v = NaN;
end
end
