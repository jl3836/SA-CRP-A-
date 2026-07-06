function [path, ok, stats] = plan_path_stochastic_waypoint_cmp(methodName, occ, startPt, goalPt, params)
%PLAN_PATH_STOCHASTIC_WAYPOINT_CMP Shared waypoint optimizer for PSO/DE/GWO.
% Candidate representation:
%   path = [start; waypoint_1; ...; waypoint_K; goal]

path = [];
ok = false;
popSize = get_field_or(params, 'stochasticPopulationSize', 12);
maxIters = get_field_or(params, 'stochasticMaxIterations', 12);
numWaypoints = get_field_or(params, 'stochasticNumWaypoints', 4);
nVars = 3 * numWaypoints;
evalBudget = popSize * maxIters;
stats = init_stats(maxIters, popSize, evalBudget);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    stats.failureReason = 'invalid_start_or_goal';
    stats.finalCost = params.failurePenaltyCost;
    return;
end

lb = repmat([1 1 1], 1, numWaypoints);
ub = repmat(params.mapSize(:)', 1, numWaypoints);
pop = initialize_population(popSize, numWaypoints, startPt, goalPt, occ, params);
pop = clamp_pop(pop, lb, ub);

score = inf(popSize,1);
paths = cell(popSize,1);
valid = false(popSize,1);
for i = 1:popSize
    [score(i), paths{i}, valid(i)] = evaluate_candidate(methodName, pop(i,:), occ, startPt, goalPt, params);
end
[bestCost, bestIdx] = min(score);
bestVec = pop(bestIdx,:);
bestPath = paths{bestIdx};
bestValid = valid(bestIdx);

switch lower(methodName)
    case 'pso'
        [bestVec, bestPath, bestCost, bestValid, score, valid] = run_pso(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters);
    case 'de'
        [bestVec, bestPath, bestCost, bestValid, score, valid] = run_de(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters);
    case 'gwo'
        [bestVec, bestPath, bestCost, bestValid, score, valid] = run_gwo(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters);
    otherwise
        error('Unknown stochastic method: %s', methodName);
end

stats.finalCost = bestCost;
stats.bestObjective = bestCost;
stats.bestVector = bestVec;
stats.populationFinalCostMean = mean_finite(score);
stats.failurePenaltyCost = params.failurePenaltyCost;
validCount = sum(valid);
stats.validCandidateCount = validCount;
if bestValid && ~isempty(bestPath)
    path = bestPath;
    ok = true;
    stats.failureReason = '';
else
    path = [];
    ok = false;
    if validCount == 0
        stats.failureReason = 'no_valid_candidate';
    else
        stats.failureReason = 'collision_or_infeasible';
    end
    stats.finalCost = params.failurePenaltyCost;
end
end

function [bestVec, bestPath, bestCost, bestValid, score, valid] = run_pso(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters)
[popSize, nVars] = size(pop);
w = get_field_or(params, 'stochasticPSO_Inertia', 0.68);
c1 = get_field_or(params, 'stochasticPSO_Cognitive', 1.45);
c2 = get_field_or(params, 'stochasticPSO_Social', 1.45);
vel = zeros(popSize, nVars);
pbest = pop;
pbestScore = score;
for it = 2:maxIters
    for i = 1:popSize
        vel(i,:) = w * vel(i,:) + c1 * rand(1,nVars) .* (pbest(i,:) - pop(i,:)) + c2 * rand(1,nVars) .* (bestVec - pop(i,:));
        pop(i,:) = clamp_vec(pop(i,:) + vel(i,:), lb, ub);
        [candScore, candPath, candValid] = evaluate_candidate('pso', pop(i,:), occ, startPt, goalPt, params);
        score(i) = candScore;
        paths{i} = candPath;
        valid(i) = candValid;
        if candScore < pbestScore(i)
            pbest(i,:) = pop(i,:);
            pbestScore(i) = candScore;
        end
        if candScore < bestCost
            bestVec = pop(i,:);
            bestPath = candPath;
            bestCost = candScore;
            bestValid = candValid;
        end
    end
end
end

function [bestVec, bestPath, bestCost, bestValid, score, valid] = run_de(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters)
[popSize, nVars] = size(pop);
F = get_field_or(params, 'stochasticDE_F', 0.70);
CR = get_field_or(params, 'stochasticDE_CR', 0.85);
for it = 2:maxIters
    for i = 1:popSize
        idx = randperm_except(popSize, i, 3);
        mutant = pop(idx(1),:) + F * (pop(idx(2),:) - pop(idx(3),:));
        mutant = clamp_vec(mutant, lb, ub);
        cross = rand(1,nVars) < CR;
        cross(randi(nVars)) = true;
        trial = pop(i,:);
        trial(cross) = mutant(cross);
        [trialScore, trialPath, trialValid] = evaluate_candidate('de', trial, occ, startPt, goalPt, params);
        if trialScore < score(i)
            pop(i,:) = trial;
            score(i) = trialScore;
            paths{i} = trialPath;
            valid(i) = trialValid;
        end
        if score(i) < bestCost
            bestVec = pop(i,:);
            bestPath = paths{i};
            bestCost = score(i);
            bestValid = valid(i);
        end
    end
end
end

function [bestVec, bestPath, bestCost, bestValid, score, valid] = run_gwo(pop, score, paths, valid, bestVec, bestPath, bestCost, bestValid, occ, startPt, goalPt, params, lb, ub, maxIters)
[popSize, nVars] = size(pop);
for it = 2:maxIters
    [~, ord] = sort(score, 'ascend');
    alpha = pop(ord(1),:);
    beta = pop(ord(min(2,popSize)),:);
    delta = pop(ord(min(3,popSize)),:);
    a = 2 - 2 * (it - 1) / max(maxIters, 1);
    for i = 1:popSize
        xNew = zeros(1,nVars);
        leaders = {alpha, beta, delta};
        for q = 1:3
            r1 = rand(1,nVars);
            r2 = rand(1,nVars);
            A = 2 * a * r1 - a;
            C = 2 * r2;
            D = abs(C .* leaders{q} - pop(i,:));
            xNew = xNew + (leaders{q} - A .* D) / 3;
        end
        pop(i,:) = clamp_vec(xNew, lb, ub);
        [score(i), paths{i}, valid(i)] = evaluate_candidate('gwo', pop(i,:), occ, startPt, goalPt, params);
        if score(i) < bestCost
            bestVec = pop(i,:);
            bestPath = paths{i};
            bestCost = score(i);
            bestValid = valid(i);
        end
    end
end
end

function pop = initialize_population(popSize, numWaypoints, startPt, goalPt, occ, params)
nVars = 3 * numWaypoints;
pop = zeros(popSize, nVars);
startD = double(startPt);
goalD = double(goalPt);
jitterVox = get_field_or(params, 'stochasticWaypointJitterMeters', 90) / params.resolution;
for i = 1:popSize
    pts = zeros(numWaypoints,3);
    initMode = mod(i - 1, 3);
    switch initMode
        case 0
            for k = 1:numWaypoints
                t = k / (numWaypoints + 1);
                base = (1 - t) * startD + t * goalD;
                jitter = jitterVox * randn(1,3);
                pts(k,:) = clamp_point(round(base + jitter), params.mapSize);
            end
        case 1
            for k = 1:numWaypoints
                pts(k,:) = sample_free_point(occ, params, startPt, goalPt);
            end
            pts = order_waypoints_along_mission(pts, startPt, goalPt);
        otherwise
            for k = 1:numWaypoints
                pts(k,:) = sample_clearance_biased_point(occ, params, startPt, goalPt);
            end
            pts = order_waypoints_along_mission(pts, startPt, goalPt);
    end
    pop(i,:) = reshape(pts', 1, nVars);
end
end

function [cost, path, isValid] = evaluate_candidate(methodName, vec, occ, startPt, goalPt, params)
waypoints = reshape(vec, 3, [])';
waypoints = clamp_points(round(waypoints), params.mapSize);
path = [round(startPt); waypoints; round(goalPt)];
path = remove_consecutive_duplicates(path);
isValid = validate_path_constraints_cmp(path, occ, params);
seg = diff(double(path), 1, 1);
energyCost = params.lambda_d * params.resolution * sum(sqrt(sum(seg.^2, 2))) + ...
    params.lambda_h * params.resolution * sum(abs(seg(:,3)));
smoothnessCost = compute_smoothness_cost(path);
denseRiskMean = dense_risk_mean(occ, path, params);
[wr, we] = get_method_weights(methodName, params);
penalty = feasibility_penalty(occ, path, params);
if ~isValid
    penalty = penalty + get_field_or(params, 'stochasticInfeasiblePenalty', 0.20 * params.failurePenaltyCost);
end
cost = params.w_re * (wr * denseRiskMean + we * energyCost) + ...
    params.w_s * smoothnessCost + penalty;
if ~isfinite(cost)
    cost = params.failurePenaltyCost;
end
end

function pts = clamp_points(pts, mapSize)
for i = 1:size(pts,1)
    pts(i,:) = clamp_point(pts(i,:), mapSize);
end
end

function pt = clamp_point(pt, mapSize)
pt = round(pt);
pt = max(pt, [1 1 1]);
pt = min(pt, mapSize(:)');
end

function pt = sample_free_point(occ, params, startPt, goalPt)
maxTries = 120;
for t = 1:maxTries
    if rand() < 0.65
        pt = sample_corridor_point(params, startPt, goalPt);
    else
        pt = [randi(params.mapSize(1)), randi(params.mapSize(2)), randi(params.mapSize(3))];
    end
    pt = clamp_point(pt, params.mapSize);
    if point_is_feasible_cmp(occ, pt, params)
        return;
    end
end
pt = clamp_point(round((double(startPt) + double(goalPt)) / 2), params.mapSize);
end

function pt = sample_clearance_biased_point(occ, params, startPt, goalPt)
bestPt = sample_free_point(occ, params, startPt, goalPt);
bestClr = -inf;
nCand = 10;
for i = 1:nCand
    cand = sample_free_point(occ, params, startPt, goalPt);
    if point_is_feasible_cmp(occ, cand, params)
        clr = get_point_clearance_cmp(occ, cand, params);
        if isfinite(clr) && clr > bestClr
            bestClr = clr;
            bestPt = cand;
        end
    end
end
pt = bestPt;
end

function pt = sample_corridor_point(params, startPt, goalPt)
t = rand();
base = (1 - t) * double(startPt) + t * double(goalPt);
jitterVox = get_field_or(params, 'stochasticWaypointJitterMeters', 90) / params.resolution;
pt = round(base + jitterVox * randn(1,3));
end

function pts = order_waypoints_along_mission(pts, startPt, goalPt)
axisVec = double(goalPt) - double(startPt);
if norm(axisVec) < eps || isempty(pts)
    return;
end
proj = (double(pts) - double(startPt)) * axisVec(:);
[~, ord] = sort(proj, 'ascend');
pts = pts(ord,:);
end

function penalty = feasibility_penalty(occ, path, params)
penalty = 0;
pointPenalty = get_field_or(params, 'stochasticPointPenalty', 0.05 * params.failurePenaltyCost);
for i = 1:size(path,1)
    if ~point_is_feasible_cmp(occ, path(i,:), params)
        penalty = penalty + pointPenalty;
    end
end
for i = 2:size(path,1)
    if ~line_is_free_cmp(occ, path(i-1,:), path(i,:), params)
        penalty = penalty + pointPenalty;
    end
end
end

function riskMean = dense_risk_mean(occ, path, params)
[samples, ~] = sample_path_dense_local(path, params);
if isempty(samples)
    riskMean = params.riskClamp;
    return;
end
riskVals = zeros(size(samples,1), 1);
for i = 1:size(samples,1)
    if point_is_feasible_cmp(occ, samples(i,:), params)
        [riskVals(i), ~] = local_risk_penalty_cmp(occ, samples(i,:), params);
    else
        riskVals(i) = params.riskClamp;
    end
end
riskMean = mean(riskVals);
end

function smoothnessCost = compute_smoothness_cost(path)
smoothnessCost = 0;
for i = 3:size(path,1)
    v1 = double(path(i-1,:) - path(i-2,:));
    v2 = double(path(i,:) - path(i-1,:));
    if norm(v1) > 0 && norm(v2) > 0
        c = dot(v1, v2) / (norm(v1) * norm(v2));
        c = max(-1, min(1, c));
        smoothnessCost = smoothnessCost + deg2rad(acosd(c))^2;
    end
end
end

function [wr, we] = get_method_weights(methodName, params)
switch lower(methodName)
    case 'pso'
        wr = get_field_or(params, 'psoWr', params.wrFixed);
        we = get_field_or(params, 'psoWe', params.weFixed);
    case 'de'
        wr = get_field_or(params, 'deWr', params.wrFixed);
        we = get_field_or(params, 'deWe', params.weFixed);
    case 'gwo'
        wr = get_field_or(params, 'gwoWr', params.wrFixed);
        we = get_field_or(params, 'gwoWe', params.weFixed);
    otherwise
        wr = params.wrFixed;
        we = params.weFixed;
end
end

function [samples, owners] = sample_path_dense_local(path, params)
if size(path,1) == 1
    samples = path;
    owners = 0;
    return;
end
stepVoxel = max(0.25, get_field_or(params, 'lineSampleStep', 0.5));
samples = zeros(0,3);
owners = zeros(0,1);
for i = 1:size(path,1)-1
    p1 = double(path(i,:));
    p2 = double(path(i+1,:));
    d = norm(p2 - p1);
    m = max(1, ceil(d / stepVoxel));
    ts = linspace(0, 1, m+1)';
    pts = round(p1 + (p2 - p1) .* ts);
    if i > 1
        pts = pts(2:end,:);
    end
    samples = [samples; pts]; %#ok<AGROW>
    owners = [owners; repmat(i, size(pts,1), 1)]; %#ok<AGROW>
end
end

function p = remove_consecutive_duplicates(p)
if size(p,1) <= 1
    return;
end
keep = [true; any(diff(p, 1, 1) ~= 0, 2)];
p = p(keep,:);
end

function pop = clamp_pop(pop, lb, ub)
for i = 1:size(pop,1)
    pop(i,:) = clamp_vec(pop(i,:), lb, ub);
end
end

function x = clamp_vec(x, lb, ub)
x = min(max(x, lb), ub);
end

function idx = randperm_except(n, excludeIdx, k)
pool = setdiff(1:n, excludeIdx);
if numel(pool) < k
    pool = 1:n;
end
rp = pool(randperm(numel(pool), k));
idx = rp(:)';
end

function stats = init_stats(maxIters, popSize, evalBudget)
stats = struct();
stats.expandedNodes = evalBudget;
stats.iterations = maxIters;
stats.openPeak = popSize;
stats.finalCost = NaN;
stats.searchWeightSwitchCount = 0;
stats.searchRelaxationWeightSwitchCount = 0;
stats.functionEvaluations = evalBudget;
stats.failureReason = '';
end

function v = mean_finite(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
