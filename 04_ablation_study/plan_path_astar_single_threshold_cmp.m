function [path, ok, stats] = plan_path_astar_single_threshold_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ASTAR_SINGLE_THRESHOLD_CMP Memoryless single-threshold adaptive A*.
[path, ok, stats] = plan_path_astar_memoryless_adaptive_local(occ, startPt, goalPt, params, 'single_threshold');
end

function [path, ok, stats] = plan_path_astar_memoryless_adaptive_local(occ, startPt, goalPt, params, policyName)
sz = size(occ);
numNodes = numel(occ);
path = [];
ok = false;
stats = struct('expandedNodes',0, 'iterations',0, 'openPeak',0, ...
    'finalCost',NaN, 'searchWeightSwitchCount',0);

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
fScore(startIdx) = heuristic_cost_local(startPt, goalPt, params);

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.maxIterations
        warning('single-threshold ablation exceeded maxIterations.');
        return;
    end

    [currentIdx, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen);
    if closedSet(currentIdx)
        continue;
    end
    currentPt = ind2subv_local(sz, currentIdx);

    if currentIdx == goalIdx
        path = reconstruct_path_local(parent, startIdx, goalIdx, sz);
        ok = true;
        stats.finalCost = gScore(goalIdx);
        return;
    end

    closedSet(currentIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    [curComp, ~] = local_env_complexity_cmp(occ, currentPt, params);
    switch lower(policyName)
        case 'single_threshold'
            [curWr, ~] = get_single_threshold_weights_cmp(curComp, params);
        otherwise
            [curWr, ~] = get_continuous_adaptive_weights_cmp(curComp, params);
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

        [stepCost, turnDeg, dbg] = step_cost_memoryless_adaptive_local(occ, currentPt, nbrPt, parent, currentIdx, sz, params, policyName);
        if turnDeg > params.maxTurnDeg
            continue;
        end

        tentativeG = gScore(currentIdx) + stepCost;
        if tentativeG < gScore(nbrIdx)
            if abs(dbg.wr - curWr) > params.switchTol
                stats.searchWeightSwitchCount = stats.searchWeightSwitchCount + 1;
            end
            parent(nbrIdx) = uint32(currentIdx);
            gScore(nbrIdx) = tentativeG;
            fScore(nbrIdx) = tentativeG + heuristic_cost_local(nbrPt, goalPt, params);
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrIdx, inOpen, numNodes);
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end
end

function [cost, turnDeg, dbg] = step_cost_memoryless_adaptive_local(occ, currentPt, nextPt, parent, currentIdx, sz, params, policyName)
[risk, riskDbg] = local_risk_penalty_cmp(occ, nextPt, params);
[energy, turnDeg, ~, smoothCost] = local_energy_cost_cmp(currentPt, nextPt, parent, currentIdx, sz, params);
[comp, feat] = local_env_complexity_cmp(occ, nextPt, params);
switch lower(policyName)
    case 'single_threshold'
        [wr, we] = get_single_threshold_weights_cmp(comp, params);
    otherwise
        [wr, we] = get_continuous_adaptive_weights_cmp(comp, params);
end
cost = params.w_re * (wr * risk + we * energy) + params.w_s * smoothCost;
dbg = struct('wr',wr,'we',we,'comp',comp,'rho',feat.rho,'delta',feat.delta,'kappa',feat.kappa, ...
    'risk',risk,'energy',energy,'turnDeg',turnDeg,'dmin',riskDbg.dmin,'avgDist',riskDbg.avgDist);
end

function h = heuristic_cost_local(pt, goalPt, params)
h = params.heuristicWeight * params.resolution * norm(double(goalPt - pt));
end

function pt = ind2subv_local(sz, idx)
[x, y, z] = ind2sub(sz, idx);
pt = [x, y, z];
end

function path = reconstruct_path_local(parent, startIdx, goalIdx, sz)
seq = zeros(0,1,'uint32');
cur = goalIdx;
while cur ~= 0
    seq(end+1,1) = uint32(cur); %#ok<AGROW>
    if cur == startIdx
        break;
    end
    cur = parent(cur);
end
if isempty(seq) || seq(end) ~= startIdx
    path = [];
    return;
end
seq = flipud(seq);
path = zeros(numel(seq), 3);
for i = 1:numel(seq)
    [x,y,z] = ind2sub(sz, seq(i));
    path(i,:) = [x y z];
end
end
