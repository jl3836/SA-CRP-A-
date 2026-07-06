function [path, ok, stats] = plan_path_aco_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_ACO_CMP Ant-colony search on a sampled roadmap.
% Uses a roadmap shortest-path warm start to stabilize convergence.

path = [];
ok = false;
stats = struct('expandedNodes',0,'iterations',0,'openPeak',0,'finalCost',NaN, ...
    'searchWeightSwitchCount',0,'preprocessTime',0,'searchTime',0);
if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    return;
end
if isfield(params, 'crossRoadmapAco') && ~isempty(params.crossRoadmapAco)
    roadmap = params.crossRoadmapAco;
else
    tPre = tic;
    roadmap = build_sample_roadmap_cmp(occ, startPt, goalPt, params, 'aco');
    stats.preprocessTime = toc(tPre);
end
nodes = roadmap.nodes; neighbors = roadmap.neighbors; costs = roadmap.costs;
N = size(nodes,1);
if N < 2
    return;
end

% ACO uses graph-search seeding as method-specific initialization.
tPre = tic;
[startPath, okSeed, seedStats] = find_path_in_graph_astar_cmp(roadmap, goalPt);
stats.preprocessTime = stats.preprocessTime + toc(tPre);
bestPath = startPath;
if okSeed
    bestCost = path_cost_from_indices(bestPath, costs, neighbors);
else
    bestCost = inf;
end

numAnts = get_field_or(params, 'acoNumAnts', 14);
numIters = get_field_or(params, 'acoNumIters', 28);
alpha = get_field_or(params, 'acoAlpha', 1.0);
beta = get_field_or(params, 'acoBeta', 3.2);
rho = min(max(get_field_or(params, 'acoEvaporation', 0.28), 0.01), 0.95);
Q = get_field_or(params, 'acoQ', 2.5);
elite = get_field_or(params, 'acoEliteBoost', 1.8);
goalW = get_field_or(params, 'acoGoalHeuristicWeight', 0.55);
maxSteps = max(ceil(get_field_or(params, 'acoMaxStepsFactor', 2.2) * N), 12);

tau = ones(N, N);
if okSeed && numel(bestPath) >= 2
    tau = reinforce_path(tau, bestPath, Q / max(bestCost, 1e-6) * elite);
end

goalIdx = roadmap.goalIdx;
stats.iterations = numIters;
stats.openPeak = numAnts;
stats.functionEvaluations = numAnts * numIters;
expandedApprox = 0;
tSearch = tic;
for it = 1:numIters
    iterBestPath = [];
    iterBestCost = inf;
    deposits = zeros(N, N);
    for ant = 1:numAnts
        cur = 1;
        visited = false(N,1);
        visited(cur) = true;
        antPath = cur;
        antCost = 0;
        for step = 1:maxSteps
            if cur == goalIdx
                break;
            end
            nbr = neighbors{cur};
            cst = costs{cur};
            if isempty(nbr)
                break;
            end
            mask = ~visited(nbr);
            candNbr = nbr(mask);
            candCost = cst(mask);
            if isempty(candNbr)
                [~, ord] = sort(cst, 'ascend');
                take = min(3, numel(ord));
                candNbr = nbr(ord(1:take));
                candCost = cst(ord(1:take));
            end
            desir = zeros(numel(candNbr),1);
            for q = 1:numel(candNbr)
                j = candNbr(q);
                hgoal = norm(double(nodes(goalIdx,:) - nodes(j,:)));
                eta = 1 / max(candCost(q) + goalW * hgoal, 1e-6);
                desir(q) = (tau(cur,j)^alpha) * (eta^beta);
            end
            if ~all(isfinite(desir)) || sum(desir) <= 0
                [~, minIdx] = min(candCost);
                next = candNbr(minIdx);
                nextCost = candCost(minIdx);
            else
                p = desir / sum(desir);
                nextSel = roulette_select(p);
                next = candNbr(nextSel);
                nextCost = candCost(nextSel);
            end
            antPath(end+1) = next; %#ok<AGROW>
            antCost = antCost + nextCost;
            cur = next;
            visited(cur) = true;
            expandedApprox = expandedApprox + 1;
            if cur == goalIdx
                break;
            end
        end
        if antPath(end) == goalIdx
            dep = Q / max(antCost, 1e-6);
            deposits = reinforce_path(deposits, antPath, dep);
            if antCost < iterBestCost
                iterBestCost = antCost;
                iterBestPath = antPath;
            end
            if antCost < bestCost
                bestCost = antCost;
                bestPath = antPath;
                ok = true;
            end
        end
    end
    tau = (1 - rho) * tau + deposits;
    if ~isempty(bestPath)
        tau = reinforce_path(tau, bestPath, elite * Q / max(bestCost, 1e-6));
    end
    if ~isempty(iterBestPath) && iterBestCost < bestCost
        bestCost = iterBestCost;
        bestPath = iterBestPath;
        ok = true;
    end
end

stats.searchTime = toc(tSearch);
stats.expandedNodes = expandedApprox;
stats.finalCost = bestCost;
if ~ok && okSeed
    ok = true;
    bestPath = startPath;
    bestCost = path_cost_from_indices(bestPath, costs, neighbors);
end
if ok && ~isempty(bestPath)
    path = nodes(bestPath, :);
    stats.finalCost = bestCost;
    stats.expandedNodes = max(stats.expandedNodes, seedStats.expandedNodes);
else
    path = [];
end
end

function idx = roulette_select(p)
r = rand();
c = cumsum(p(:));
idx = find(r <= c, 1, 'first');
if isempty(idx)
    idx = numel(p);
end
end

function tau = reinforce_path(tau, pathIdx, val)
for t = 2:numel(pathIdx)
    a = pathIdx(t-1); b = pathIdx(t);
    tau(a,b) = tau(a,b) + val;
    tau(b,a) = tau(b,a) + val;
end
end

function total = path_cost_from_indices(pathIdx, costs, neighbors)
total = 0;
for t = 2:numel(pathIdx)
    a = pathIdx(t-1); b = pathIdx(t);
    pos = find(neighbors{a} == b, 1, 'first');
    if isempty(pos)
        total = inf;
        return;
    end
    total = total + costs{a}(pos);
end
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
