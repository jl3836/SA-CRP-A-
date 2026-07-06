function [path, ok, stats] = plan_path_astar_position_only_hysteresis_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ASTAR_POSITION_ONLY_HYSTERESIS_CMP Position-only hysteresis ablation.
% This variant keeps the same local-complexity mapping and dual-threshold
% hysteresis update as the full SA-CRP-A* planner, but indexes open/closed
% lists only by voxel position. The mode history is stored only as the current
% best record attached to each voxel, so alternative histories reaching the
% same voxel can be overwritten or pruned. It is intended to test state-
% representation sufficiency, not computational acceleration.
%
% Diagnostic export:
%   stats.conflictLog records every detected mode-history conflict at a
%   position-only voxel. This log is used for the mode-history conflict case
%   study and contains the conflict voxel, stored/incoming modes, nominal risk
%   weight, hysteresis band, parent voxels, tentative cost, and action.

sz = size(occ);
numNodes = numel(occ);
[path, ok, stats] = init_outputs();
stats.positionOnlyStateCount = numNodes;

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

modeNames = {'low','high','init'};
gScore = inf(numNodes,1);
fScore = inf(numNodes,1);
parent = zeros(numNodes,1,'uint32');
closedSet = false(numNodes,1);
nodeWr = nan(numNodes,1);
nodeMode = zeros(numNodes,1,'uint8');
conflictSeen = false(numNodes,1);

[openList, openCount, inOpen] = open_list_init_cmp(numNodes, startIdx);

gScore(startIdx) = 0;
fScore(startIdx) = heuristic_cost(startPt, goalPt, params);
nodeWr(startIdx) = params.wrInit;
nodeMode(startIdx) = uint8(classify_wr_to_mode(params.wrInit, params));

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('Position-only hysteresis A* exceeded maxIterations.');
        stats.modeConflictNodeCount = nnz(conflictSeen);
        return;
    end

    [currentIdx, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen);
    if closedSet(currentIdx)
        continue;
    end

    currentPt = ind2subv(sz, currentIdx);
    currentWr = nodeWr(currentIdx);
    if ~isfinite(currentWr)
        currentWr = params.wrInit;
    end

    if currentIdx == goalIdx
        [path, pathModes] = reconstruct_position_path(parent, startIdx, currentIdx, sz, nodeMode, modeNames);
        ok = true;
        stats.finalCost = gScore(currentIdx);
        stats.goalState = uint32(currentIdx);
        stats.goalMode = pathModes{end};
        stats.pathModes = pathModes;
        stats.pathModeSwitchCount = count_switches(pathModes);
        stats.modeConflictNodeCount = nnz(conflictSeen);
        return;
    end

    closedSet(currentIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    prevPt = [];
    prevIdx = parent(currentIdx);
    if prevIdx ~= 0
        prevPt = ind2subv(sz, double(prevIdx));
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
        nbrMode = uint8(dbg.nextMode);
        storedModeBefore = nodeMode(nbrIdx);
        storedGBefore = gScore(nbrIdx);
        tentativeG = gScore(currentIdx) + stepCost;
        conflictFlag = isfinite(storedGBefore) && storedModeBefore ~= 0 && storedModeBefore ~= nbrMode;
        closedBefore = closedSet(nbrIdx);
        inOpenBefore = inOpen(nbrIdx);

        if conflictFlag
            stats.modeConflictCount = stats.modeConflictCount + 1;
            conflictSeen(nbrIdx) = true;
            if closedBefore
                stats.closedModeConflictSkipCount = stats.closedModeConflictSkipCount + 1;
                action = 'closed_skip';
            elseif tentativeG < storedGBefore
                action = 'overwrite';
            else
                action = 'not_improved_skip';
            end
            storedModeAfter = storedModeBefore;
            if strcmp(action, 'overwrite')
                storedModeAfter = nbrMode;
            end
            ev = make_conflict_event_local(numel(stats.conflictLog)+1, params, sz, ...
                nbrIdx, nbrPt, currentIdx, currentPt, currentWr, nodeMode(currentIdx), ...
                parent(nbrIdx), storedModeBefore, nbrMode, storedModeAfter, ...
                nodeWr(nbrIdx), dbg.wr, dbg, storedGBefore, tentativeG, stepCost, ...
                closedBefore, inOpenBefore, turnDeg, action);
            stats.conflictLog = append_struct_local(stats.conflictLog, ev);
        end

        if closedBefore
            continue;
        end

        if tentativeG < gScore(nbrIdx)
            if conflictFlag
                stats.modeHistoryOverwriteCount = stats.modeHistoryOverwriteCount + 1;
            end
            if dbg.switched
                stats.searchWeightSwitchCount = stats.searchWeightSwitchCount + 1;
            end
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            nodeWr(nbrIdx) = dbg.wr;
            nodeMode(nbrIdx) = nbrMode;
            fScore(nbrIdx) = tentativeG + heuristic_cost(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

stats.goalState = uint32(0);
stats.goalMode = '';
stats.pathModes = {};
stats.pathModeSwitchCount = 0;
stats.modeConflictNodeCount = nnz(conflictSeen);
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
    'positionOnlyStateCount', 0, ...
    'goalState', uint32(0), ...
    'goalMode', '', ...
    'pathModes', {{}}, ...
    'pathModeSwitchCount', 0, ...
    'modeConflictCount', 0, ...
    'modeConflictNodeCount', 0, ...
    'modeHistoryOverwriteCount', 0, ...
    'closedModeConflictSkipCount', 0, ...
    'conflictLog', init_conflict_log_local());
end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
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

function [path, pathModes] = reconstruct_position_path(parent, startIdx, goalIdx, sz, nodeMode, modeNames)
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
        error('Broken parent chain encountered during position-only path reconstruction.');
    end
    seq(end+1,1) = cur; %#ok<AGROW>
end
seq = flipud(seq);

path = zeros(numel(seq), 3);
pathModes = cell(numel(seq), 1);
for i = 1:numel(seq)
    [x, y, z] = ind2sub(sz, seq(i));
    path(i,:) = [x, y, z];
    modeIdx = double(nodeMode(seq(i)));
    if modeIdx < 1 || modeIdx > numel(modeNames)
        modeIdx = 3;
    end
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

function log = init_conflict_log_local()
log = struct('eventId', {}, 'map_id', {}, 'seed', {}, ...
    'nodeIdx', {}, 'nodeX', {}, 'nodeY', {}, 'nodeZ', {}, ...
    'Cp', {}, 'wrNominal', {}, 'TL', {}, 'TH', {}, 'inHysteresisBand', {}, ...
    'rho', {}, 'delta', {}, 'kappa', {}, ...
    'currentIdx', {}, 'currentX', {}, 'currentY', {}, 'currentZ', {}, ...
    'currentMode', {}, 'currentWr', {}, ...
    'storedParentIdx', {}, 'storedParentX', {}, 'storedParentY', {}, 'storedParentZ', {}, ...
    'storedModeBefore', {}, 'incomingMode', {}, 'storedModeAfter', {}, ...
    'storedWrBefore', {}, 'incomingWr', {}, ...
    'storedGBefore', {}, 'tentativeG', {}, 'stepCost', {}, ...
    'closedBefore', {}, 'inOpenBefore', {}, 'turnDeg', {}, 'action', {});
end

function ev = make_conflict_event_local(eventId, params, sz, nbrIdx, nbrPt, currentIdx, currentPt, currentWr, currentModeIdx, storedParentIdx, storedModeBefore, incomingMode, storedModeAfter, storedWrBefore, incomingWr, dbg, storedGBefore, tentativeG, stepCost, closedBefore, inOpenBefore, turnDeg, action)
modeNames = {'low','high','init'};
[spx, spy, spz] = idx_to_sub_or_nan_local(sz, storedParentIdx);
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
ev.currentMode = mode_name_local(currentModeIdx, modeNames);
ev.currentWr = currentWr;
ev.storedParentIdx = double(storedParentIdx);
ev.storedParentX = spx; ev.storedParentY = spy; ev.storedParentZ = spz;
ev.storedModeBefore = mode_name_local(storedModeBefore, modeNames);
ev.incomingMode = mode_name_local(incomingMode, modeNames);
ev.storedModeAfter = mode_name_local(storedModeAfter, modeNames);
ev.storedWrBefore = storedWrBefore;
ev.incomingWr = incomingWr;
ev.storedGBefore = storedGBefore;
ev.tentativeG = tentativeG;
ev.stepCost = stepCost;
ev.closedBefore = double(closedBefore);
ev.inOpenBefore = double(inOpenBefore);
ev.turnDeg = turnDeg;
ev.action = action;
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

function [x, y, z] = idx_to_sub_or_nan_local(sz, idx)
if idx == 0
    x = NaN; y = NaN; z = NaN;
else
    [x, y, z] = ind2sub(sz, double(idx));
    x = double(x); y = double(y); z = double(z);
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
