function [path, ok, stats] = plan_path_theta_astar_cmp(occ, startPt, goalPt, params)
% 3D Theta* with 26-neighborhood and strict line-of-sight parent relaxation.
% Long LOS edges must satisfy the same collision/clearance/climb constraints
% as post-processing shortcuts.

sz = size(occ);
numNodes = numel(occ);
path = [];
ok = false;
stats = struct('expandedNodes',0, 'iterations',0, 'openPeak',0, 'finalCost',NaN, 'searchWeightSwitchCount',0);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

gScore = inf(numNodes,1);
fScore = inf(numNodes,1);
parent = zeros(numNodes,1, 'uint32');
closedSet = false(numNodes,1);

[openList, openCount, inOpen] = open_list_init_cmp(numNodes, startIdx);
gScore(startIdx) = 0;
fScore(startIdx) = heuristic_cost(startPt, goalPt, params);

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('Theta* exceeded maxIterations.');
        return;
    end

    [currentIdx, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen);
    if closedSet(currentIdx)
        continue;
    end
    currentPt = ind2subv(sz, currentIdx);

    if currentIdx == goalIdx
        path = reconstruct_path(parent, startIdx, goalIdx, sz);
        ok = true;
        stats.finalCost = gScore(goalIdx);
        return;
    end

    closedSet(currentIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    parentIdx = double(parent(currentIdx));
    hasParent = parentIdx ~= 0;
    if hasParent
        parentPt = ind2subv(sz, parentIdx);
        parentParentIdx = double(parent(parentIdx));
        if parentParentIdx ~= 0
            prevParentPt = ind2subv(sz, parentParentIdx);
        else
            prevParentPt = [];
        end
    else
        parentPt = [];
        prevParentPt = [];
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

        nbrIdx = sub2ind(sz, nbrPt(1), nbrPt(2), nbrPt(3));
        if closedSet(nbrIdx)
            continue;
        end

        bestG = inf;
        bestParent = currentIdx;

        [stepCostCur, turnDegCur] = step_cost_fixed_cmp(occ, currentPt, nbrPt, parent, currentIdx, sz, params);
        if turnDegCur <= params.maxTurnDeg
            bestG = gScore(currentIdx) + stepCostCur;
        end

        if hasParent && line_is_free_cmp(occ, parentPt, nbrPt, params)
            [stepCostLos, turnDegLos] = step_cost_line_cmp(occ, prevParentPt, parentPt, nbrPt, params, params.thetaWr, params.thetaWe);
            if turnDegLos <= params.maxTurnDeg
                gLos = gScore(parentIdx) + stepCostLos;
                if gLos < bestG
                    bestG = gLos;
                    bestParent = parentIdx;
                end
            end
        end

        if bestG < gScore(nbrIdx)
            parent(nbrIdx) = uint32(bestParent);
            gScore(nbrIdx) = bestG;
            fScore(nbrIdx) = bestG + heuristic_cost(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end
end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
end

function pt = ind2subv(sz, idx)
[x, y, z] = ind2sub(sz, idx);
pt = [x, y, z];
end
