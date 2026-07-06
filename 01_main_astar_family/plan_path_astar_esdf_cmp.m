function [path, ok, stats] = plan_path_astar_esdf_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ASTAR_ESDF_CMP
% Fixed-weight A* with ESDF-based clearance penalty.
%

sz = size(occ);
numNodes = numel(occ);
path = [];
ok = false;

stats = struct( ...
    'expandedNodes', 0, ...
    'iterations', 0, ...
    'openPeak', 0, ...
    'finalCost', NaN, ...
    'searchWeightSwitchCount', 0, ...
    'preprocessTime', NaN, ...
    'searchTime', NaN, ...
    'totalTime', NaN);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

if isfield(params, 'clearanceField') && ~isempty(params.clearanceField) ...
        && isequal(size(params.clearanceField), size(occ))
    clearanceField = params.clearanceField;
    stats.preprocessTime = 0;
else
    tPre = tic;
    clearanceField = precompute_clearance_field_cmp(occ, params);
    stats.preprocessTime = toc(tPre);
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

gScore = inf(numNodes,1);
fScore = inf(numNodes,1);
parent = zeros(numNodes,1,'uint32');
closedSet = false(numNodes,1);

[openList, openCount, inOpen] = open_list_init_cmp(numNodes, startIdx);
gScore(startIdx) = 0;
fScore(startIdx) = heuristic_cost(startPt, goalPt, params);

tSearch = tic;

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('ESDF-A* exceeded maxIterations.');
        stats.searchTime = toc(tSearch);
        stats.totalTime = stats.preprocessTime + stats.searchTime;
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
        stats.searchTime = toc(tSearch);
        stats.totalTime = stats.preprocessTime + stats.searchTime;
        return;
    end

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
        if closedSet(nbrIdx)
            continue;
        end

        [stepCost, turnDeg] = step_cost_esdf_cmp(clearanceField, currentPt, nbrPt, parent, currentIdx, sz, params);
        if turnDeg > params.maxTurnDeg
            continue;
        end

        tentativeG = gScore(currentIdx) + stepCost;
        if tentativeG < gScore(nbrIdx)
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            fScore(nbrIdx) = tentativeG + heuristic_cost(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

stats.searchTime = toc(tSearch);
stats.totalTime = stats.preprocessTime + stats.searchTime;

end

function h = heuristic_cost(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
end

function pt = ind2subv(sz, idx)
[x, y, z] = ind2sub(sz, idx);
pt = [x, y, z];
end
