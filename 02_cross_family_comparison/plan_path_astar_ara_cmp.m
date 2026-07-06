function [path, ok, stats] = plan_path_astar_ara_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ASTAR_ARA_CMP 3D ARA* baseline on the same 26-neighbor grid.
% This implementation uses the standard ARA* improve-round structure with
% OPEN / CLOSED / INCONS reuse as epsilon decreases.

sz = size(occ);
numNodes = numel(occ);
path = [];
ok = false;
stats = struct('expandedNodes',0, 'iterations',0, 'openPeak',0, 'finalCost',NaN, ...
    'searchWeightSwitchCount',0, 'avgHeuristicMultiplier',NaN, ...
    'initialHeuristicMultiplier',NaN, 'finalHeuristicMultiplier',NaN, ...
    'numImproveRounds',0);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

epsInit = get_field_or(params, 'araEpsilonInit', 2.0);
epsStep = get_field_or(params, 'araEpsilonStep', 0.25);
epsMin  = max(1.0, get_field_or(params, 'araEpsilonMin', 1.0));
if epsInit < epsMin
    epsInit = epsMin;
end

gScore = inf(numNodes,1);
parent = zeros(numNodes,1, 'uint32');
closedSet = false(numNodes,1);
inIncons = false(numNodes,1);

[openList, openCount, inOpen] = open_list_init_cmp(numNodes, startIdx);
gScore(startIdx) = 0;
currentEps = epsInit;
roundWeights = [];

while true
    stats.numImproveRounds = stats.numImproveRounds + 1;
    roundWeights(end+1) = currentEps; %#ok<AGROW>

    [gScore, parent, closedSet, inIncons, openList, openCount, inOpen, okRound, stats] = ...
        ara_improve_path(occ, startPt, goalPt, params, moves, sz, goalPt, goalIdx, ...
        currentEps, gScore, parent, closedSet, inIncons, openList, openCount, inOpen, stats);

    if ~okRound
        break;
    end

    if currentEps <= epsMin + 1e-12
        ok = true;
        break;
    end

    inconsIdx = find(inIncons);
    for ii = 1:numel(inconsIdx)
        idx = inconsIdx(ii);
        [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, idx, inOpen, numNodes);
    end
    inIncons(:) = false;
    closedSet(:) = false;
    currentEps = max(epsMin, currentEps - epsStep);
end

if ok && isfinite(gScore(goalIdx))
    path = reconstruct_path(parent, startIdx, goalIdx, sz);
    stats.finalCost = gScore(goalIdx);
    stats.initialHeuristicMultiplier = epsInit;
    stats.finalHeuristicMultiplier = currentEps;
    stats.avgHeuristicMultiplier = mean(roundWeights);
else
    path = [];
    ok = false;
    stats.initialHeuristicMultiplier = epsInit;
    stats.finalHeuristicMultiplier = currentEps;
    if ~isempty(roundWeights)
        stats.avgHeuristicMultiplier = mean(roundWeights);
    end
end
end

function [gScore, parent, closedSet, inIncons, openList, openCount, inOpen, okRound, stats] = ...
    ara_improve_path(occ, startPt, goalPt, params, moves, sz, goalPtMeters, goalIdx, ...
    epsCurrent, gScore, parent, closedSet, inIncons, openList, openCount, inOpen, stats)

numNodes = numel(occ);
okRound = false;

while openCount > 0
    openIdx = openList(1:openCount);
    openF = inf(numel(openIdx),1);
    for ii = 1:numel(openIdx)
        idx = openIdx(ii);
        pt = ind2subv(sz, idx);
        openF(ii) = gScore(idx) + epsCurrent * heuristic_cost(pt, goalPtMeters, params);
    end
    [minOpenF, rel] = min(openF);
    currentIdx = openIdx(rel);

    if isfinite(gScore(goalIdx)) && gScore(goalIdx) <= minOpenF
        okRound = true;
        return;
    end

    inOpen(currentIdx) = false;
    lastIdx = openList(openCount);
    openList(rel) = lastIdx;
    openList(openCount) = uint32(0);
    openCount = openCount - 1;

    if closedSet(currentIdx)
        continue;
    end

    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('ARA* exceeded maxIterations.');
        return;
    end

    currentPt = ind2subv(sz, currentIdx);
    closedSet(currentIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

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

        nbrIdx = sub2ind(sz, nbrPt(1), nbrPt(2), nbrPt(3));
        [stepCost, turnDeg] = step_cost_fixed_cmp(occ, currentPt, nbrPt, parent, currentIdx, sz, params);
        if turnDeg > params.maxTurnDeg
            continue;
        end

        tentativeG = gScore(currentIdx) + stepCost;
        if tentativeG < gScore(nbrIdx)
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            if ~closedSet(nbrIdx)
                [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
            else
                inIncons(nbrIdx) = true;
            end
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

if isfinite(gScore(goalIdx))
    okRound = true;
end
end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
end

function pt = ind2subv(sz, idx)
[x, y, z] = ind2sub(sz, idx);
pt = [x, y, z];
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
