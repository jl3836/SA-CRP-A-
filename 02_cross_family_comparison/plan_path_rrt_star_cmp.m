function [path, ok, stats] = plan_path_rrt_star_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_RRT_STAR_CMP RRT* planner for the cross-family comparison.
% The returned path is an unsmoothed voxel path. Final shortcut smoothing and
% validation should be handled by the unified benchmark pipeline.

tAll = tic;
tSearch = tic;

startPt = round(double(startPt(:)'));
goalPt = round(double(goalPt(:)'));
params = with_rrt_defaults(params);

stats = init_stats();
path = zeros(0, 3);
ok = false;

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    stats.runtime = toc(tAll);
    stats.searchRuntime = toc(tSearch);
    stats.searchTime = stats.searchRuntime;
    return;
end

mapSize = size(occ);
resolution = max(eps, double(params.resolution));
stepVox = max(1, double(params.rrtStarStepMeters) / resolution);
rewireVox = max(1, double(params.rrtStarRewireRadiusMeters) / resolution);
goalConnectVox = max(1, double(params.rrtStarGoalConnectMeters) / resolution);
maxIter = max(1, round(double(params.rrtStarMaxIterations)));
improveIters = max(0, round(double(params.rrtStarImproveAfterFirstSolutionIters)));

nodes = zeros(maxIter + 2, 3);
parent = zeros(maxIter + 2, 1);
cost = inf(maxIter + 2, 1);
nodes(1,:) = startPt;
cost(1) = 0;
numNodes = 1;

bestGoalParent = 0;
bestGoalCost = inf;
firstSolutionIter = NaN;

for iter = 1:maxIter
    stats.iterations = iter;

    samplePt = sample_free_point(occ, startPt, goalPt, params, mapSize);
    if isempty(samplePt)
        continue;
    end

    nearestIdx = nearest_node(nodes, numNodes, samplePt);
    newPt = steer_toward(nodes(nearestIdx,:), samplePt, stepVox, mapSize);
    if all(newPt == nodes(nearestIdx,:)) || ~point_is_feasible_cmp(occ, newPt, params)
        continue;
    end
    if ~line_is_free_cmp(occ, nodes(nearestIdx,:), newPt, params)
        continue;
    end

    neighborIdx = nearby_nodes(nodes, numNodes, newPt, rewireVox, params.rrtStarNeighborCap);
    [bestParent, bestCost, evalCount] = choose_parent(occ, nodes, parent, cost, neighborIdx, nearestIdx, newPt, params);
    stats.functionEvaluations = stats.functionEvaluations + evalCount;
    if bestParent == 0 || ~isfinite(bestCost)
        continue;
    end

    numNodes = numNodes + 1;
    nodes(numNodes,:) = newPt;
    parent(numNodes) = bestParent;
    cost(numNodes) = bestCost;
    stats.expandedNodes = numNodes - 1;

    [parent, cost, evalCount] = rewire_neighbors(occ, nodes, parent, cost, neighborIdx, numNodes, params);
    stats.functionEvaluations = stats.functionEvaluations + evalCount;
    if bestGoalParent ~= 0
        bestGoalCost = cost(bestGoalParent) + edge_cost(occ, nodes, parent, bestGoalParent, goalPt, params);
        stats.functionEvaluations = stats.functionEvaluations + 1;
    end

    distToGoal = norm(double(newPt - goalPt));
    if distToGoal < stats.bestGoalDistance
        stats.bestGoalDistance = distToGoal * resolution;
    end

    if distToGoal <= goalConnectVox && line_is_free_cmp(occ, newPt, goalPt, params)
        goalCost = cost(numNodes) + edge_cost(occ, nodes, parent, numNodes, goalPt, params);
        stats.functionEvaluations = stats.functionEvaluations + 1;
        if goalCost < bestGoalCost
            bestGoalParent = numNodes;
            bestGoalCost = goalCost;
            if isnan(firstSolutionIter)
                firstSolutionIter = iter;
            end
        end
    end

    if ~isnan(firstSolutionIter) && iter >= firstSolutionIter + improveIters
        break;
    end
end

if bestGoalParent == 0
    [bestGoalParent, bestGoalCost, evalCount] = find_late_goal_connection( ...
        occ, nodes, parent, cost, numNodes, goalPt, goalConnectVox, params);
    stats.functionEvaluations = stats.functionEvaluations + evalCount;
end

if bestGoalParent ~= 0
    path = backtrack_path(nodes, parent, bestGoalParent, goalPt);
    ok = size(path, 1) >= 2 && all(path(1,:) == startPt) && all(path(end,:) == goalPt);
    stats.finalCost = bestGoalCost;
end

stats.numNodes = numNodes;
stats.runtime = toc(tAll);
stats.searchRuntime = toc(tSearch);
stats.searchTime = stats.searchRuntime;
stats.postprocessTime = max(0, stats.runtime - stats.searchRuntime);
end

function params = with_rrt_defaults(params)
defaults = get_rrt_star_params_cmp('medium', 'full');
names = fieldnames(defaults);
for i = 1:numel(names)
    if ~isfield(params, names{i}) || isempty(params.(names{i}))
        params.(names{i}) = defaults.(names{i});
    end
end
if ~isfield(params, 'resolution') || isempty(params.resolution)
    params.resolution = 1;
end
if ~isfield(params, 'lineSampleStep') || isempty(params.lineSampleStep)
    params.lineSampleStep = 0.5;
end
if ~isfield(params, 'maxStepUp') || isempty(params.maxStepUp)
    params.maxStepUp = inf;
end
if ~isfield(params, 'maxStepDown') || isempty(params.maxStepDown)
    params.maxStepDown = inf;
end
end

function stats = init_stats()
stats = struct();
stats.expandedNodes = 0;
stats.iterations = 0;
stats.functionEvaluations = 0;
stats.finalCost = inf;
stats.runtime = 0;
stats.searchRuntime = 0;
stats.searchTime = 0;
stats.preprocessTime = 0;
stats.postprocessTime = 0;
stats.bestGoalDistance = inf;
stats.numNodes = 1;
end

function samplePt = sample_free_point(occ, startPt, goalPt, params, mapSize)
samplePt = [];
maxAttempts = 80;
for attempt = 1:maxAttempts
    if rand < params.rrtStarGoalBias
        cand = goalPt;
    elseif rand < params.rrtStarUniformFraction
        cand = uniform_sample(mapSize);
    else
        cand = corridor_sample(startPt, goalPt, params, mapSize);
    end
    cand = clamp_point(round(cand), mapSize);
    if point_is_feasible_cmp(occ, cand, params)
        samplePt = cand;
        return;
    end
end
end

function pt = uniform_sample(mapSize)
pt = [randi(mapSize(1)), randi(mapSize(2)), randi(mapSize(3))];
end

function pt = corridor_sample(startPt, goalPt, params, mapSize)
resolution = max(eps, double(params.resolution));
linePad = max(1, round(double(params.rrtStarSampleLinePadMeters) / resolution));
zPad = max(1, round(double(params.rrtStarSampleZPadMeters) / resolution));
t = rand;
center = double(startPt) + t * double(goalPt - startPt);
offset = [(2 * rand(1, 2) - 1) * linePad, (2 * rand - 1) * zPad];
pt = clamp_point(round(center + offset), mapSize);
end

function pt = clamp_point(pt, mapSize)
pt = max(pt, [1 1 1]);
pt = min(pt, mapSize(1:3));
end

function idx = nearest_node(nodes, numNodes, pt)
d = sum((nodes(1:numNodes,:) - double(pt)).^2, 2);
[~, idx] = min(d);
end

function newPt = steer_toward(fromPt, toPt, stepVox, mapSize)
vec = double(toPt - fromPt);
dist = norm(vec);
if dist <= stepVox
    newPt = round(toPt);
else
    newPt = round(double(fromPt) + (stepVox / max(dist, eps)) * vec);
end
newPt = clamp_point(newPt, mapSize);
end

function idx = nearby_nodes(nodes, numNodes, pt, radiusVox, neighborCap)
d = sqrt(sum((nodes(1:numNodes,:) - double(pt)).^2, 2));
idx = find(d <= radiusVox);
if isempty(idx)
    [~, idx] = min(d);
end
if numel(idx) > neighborCap
    [~, order] = sort(d(idx), 'ascend');
    idx = idx(order(1:neighborCap));
end
end

function [bestParent, bestCost, evalCount] = choose_parent(occ, nodes, parent, cost, neighborIdx, nearestIdx, newPt, params)
evalCount = 0;
bestParent = nearestIdx;
bestCost = cost(nearestIdx) + edge_cost(occ, nodes, parent, nearestIdx, newPt, params);
evalCount = evalCount + 1;

for k = 1:numel(neighborIdx)
    cand = neighborIdx(k);
    if cand == nearestIdx || ~line_is_free_cmp(occ, nodes(cand,:), newPt, params)
        continue;
    end
    candCost = cost(cand) + edge_cost(occ, nodes, parent, cand, newPt, params);
    evalCount = evalCount + 1;
    if candCost < bestCost
        bestParent = cand;
        bestCost = candCost;
    end
end
end

function [parent, cost, evalCount] = rewire_neighbors(occ, nodes, parent, cost, neighborIdx, newIdx, params)
evalCount = 0;
for k = 1:numel(neighborIdx)
    cand = neighborIdx(k);
    if cand == newIdx || cand == parent(newIdx)
        continue;
    end
    if ~line_is_free_cmp(occ, nodes(newIdx,:), nodes(cand,:), params)
        continue;
    end
    newCost = cost(newIdx) + edge_cost(occ, nodes, parent, newIdx, nodes(cand,:), params);
    evalCount = evalCount + 1;
    if newCost + 1e-12 < cost(cand) && ~would_create_cycle(parent, cand, newIdx)
        parent(cand) = newIdx;
        cost(cand) = newCost;
        [cost, childEvalCount] = propagate_descendant_costs(occ, nodes, parent, cost, cand, params);
        evalCount = evalCount + childEvalCount;
    end
end
end

function [cost, evalCount] = propagate_descendant_costs(occ, nodes, parent, cost, rootIdx, params)
evalCount = 0;
queue = rootIdx;
head = 1;
while head <= numel(queue)
    cur = queue(head);
    head = head + 1;
    children = find(parent == cur);
    for i = 1:numel(children)
        child = children(i);
        cost(child) = cost(cur) + edge_cost(occ, nodes, parent, cur, nodes(child,:), params);
        evalCount = evalCount + 1;
        queue(end+1) = child; %#ok<AGROW>
    end
end
end

function tf = would_create_cycle(parent, nodeIdx, proposedParent)
tf = false;
cur = proposedParent;
while cur ~= 0
    if cur == nodeIdx
        tf = true;
        return;
    end
    cur = parent(cur);
end
end

function c = edge_cost(occ, nodes, parent, fromIdx, toPt, params)
prevPt = [];
if parent(fromIdx) ~= 0
    prevPt = nodes(parent(fromIdx), :);
end
[c, ~, ~, ~, ~] = step_cost_line_cmp(occ, prevPt, nodes(fromIdx,:), toPt, params, params.rrtWr, params.rrtWe);
end

function [bestParent, bestCost, evalCount] = find_late_goal_connection(occ, nodes, parent, cost, numNodes, goalPt, goalConnectVox, params)
evalCount = 0;
bestParent = 0;
bestCost = inf;
d = sqrt(sum((nodes(1:numNodes,:) - double(goalPt)).^2, 2));
[~, order] = sort(d, 'ascend');
order = order(1:min(numel(order), max(25, params.rrtStarNeighborCap)));
for k = 1:numel(order)
    idx = order(k);
    if d(idx) > goalConnectVox * 2
        continue;
    end
    if ~line_is_free_cmp(occ, nodes(idx,:), goalPt, params)
        continue;
    end
    candCost = cost(idx) + edge_cost(occ, nodes, parent, idx, goalPt, params);
    evalCount = evalCount + 1;
    if candCost < bestCost
        bestParent = idx;
        bestCost = candCost;
    end
end
end

function path = backtrack_path(nodes, parent, lastIdx, goalPt)
idx = lastIdx;
if all(nodes(lastIdx,:) == goalPt)
    rev = zeros(0, 3);
else
    rev = goalPt;
end
while idx ~= 0
    rev = [nodes(idx,:); rev]; %#ok<AGROW>
    idx = parent(idx);
end
path = rev;
if size(path, 1) > 1
    keep = [true; any(diff(path, 1, 1) ~= 0, 2)];
    path = path(keep, :);
end
end
