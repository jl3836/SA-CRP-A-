function [path, ok, stats] = plan_path_astar_dynamic_weight_cmp(occ, startPt, goalPt, params)
% 3D Dynamic-Weight A*: heuristic multiplier decays toward 1 near goal.

sz = size(occ);
numNodes = numel(occ);
path = [];
ok = false;
stats = struct('expandedNodes',0, 'iterations',0, 'openPeak',0, 'finalCost',NaN, ...
    'searchWeightSwitchCount',0, 'avgHeuristicMultiplier', NaN, ...
    'minHeuristicMultiplier', NaN, 'maxHeuristicMultiplier', NaN);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

moves = get_neighbor_moves_26();
startIdx = sub2ind(sz, startPt(1), startPt(2), startPt(3));
goalIdx  = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

wMax = get_field_or(params, 'dynamicHeuristicMax', 1.55);
baseDist = max(norm(double(goalPt - startPt)), eps);

wMem = nan(numNodes,1);
gScore = inf(numNodes,1);
fScore = inf(numNodes,1);
parent = zeros(numNodes,1, 'uint32');
closedSet = false(numNodes,1);

[openList, openCount, inOpen] = open_list_init_cmp(numNodes, startIdx);
gScore(startIdx) = 0;
wStart = dynamic_multiplier(startPt, goalPt, wMax, baseDist);
wMem(startIdx) = wStart;
fScore(startIdx) = gScore(startIdx) + weighted_heuristic_cost(startPt, goalPt, params, wStart);

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('Dynamic Weight A* exceeded maxIterations.');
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
        validW = wMem(isfinite(wMem));
        if ~isempty(validW)
            stats.avgHeuristicMultiplier = mean(validW);
            stats.minHeuristicMultiplier = min(validW);
            stats.maxHeuristicMultiplier = max(validW);
        end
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

        [stepCost, turnDeg] = step_cost_fixed_cmp(occ, currentPt, nbrPt, parent, currentIdx, sz, params);
        if turnDeg > params.maxTurnDeg
            continue;
        end

        tentativeG = gScore(currentIdx) + stepCost;
        if tentativeG < gScore(nbrIdx)
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            wH = dynamic_multiplier(nbrPt, goalPt, wMax, baseDist);
            wMem(nbrIdx) = wH;
            fScore(nbrIdx) = tentativeG + weighted_heuristic_cost(nbrPt, goalPt, params, wH);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end
end

function wH = dynamic_multiplier(pt, goalPt, wMax, baseDist)
dGoal = norm(double(goalPt - pt));
progress = 1.0 - min(1.0, dGoal / baseDist);
wH = 1.0 + (wMax - 1.0) * (1.0 - progress);
end

function h = weighted_heuristic_cost(pt, goalPt, params, wH)
h = wH * params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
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
