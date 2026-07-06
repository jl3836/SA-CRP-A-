function [path, ok, stats] = plan_path_chomp_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_CHOMP_CMP Lightweight CHOMP-style trajectory optimizer.

path = [];
ok = false;
stats = struct('expandedNodes',0,'iterations',0,'openPeak',0,'finalCost',NaN, ...
    'searchWeightSwitchCount',0,'preprocessTime',0,'searchTime',0);

tPre = tic;
initMethod = get_field_or(params, 'chompInitMethod', 'theta_astar');
switch lower(initMethod)
    case 'fixed_astar'
        [initPath, okInit, initStats] = plan_path_astar_fixed_cmp(occ, startPt, goalPt, params);
    otherwise
        [initPath, okInit, initStats] = plan_path_theta_astar_cmp(occ, startPt, goalPt, params);
        if ~(okInit && ~isempty(initPath))
            [initPath, okInit, initStats] = plan_path_astar_fixed_cmp(occ, startPt, goalPt, params);
        end
end

stats.expandedNodes = get_field_or(initStats, 'expandedNodes', 0);
stats.openPeak = get_field_or(initStats, 'openPeak', 0);
if ~(okInit && ~isempty(initPath))
    stats.preprocessTime = toc(tPre);
    return;
end

if ~isfield(params, 'clearanceField') || isempty(params.clearanceField)
    params.clearanceField = precompute_clearance_field_cmp(occ, params);
end

controlStepVox = max(1.0, get_field_or(params, 'chompControlStepMeters', 10) / params.resolution);
Q = resample_path_controls(double(initPath), controlStepVox);
if size(Q,1) < 4
    path = initPath;
    ok = true;
    stats.finalCost = polyline_len(path);
    stats.preprocessTime = toc(tPre);
    return;
end

smoothW = get_field_or(params, 'chompSmoothWeight', 0.26);
obsW = get_field_or(params, 'chompObsWeight', 1.10);
stepSize = get_field_or(params, 'chompStepSize', 0.22);
maxIters = get_field_or(params, 'chompMaxIters', 90);
safetyDist = get_field_or(params, 'chompSafetyDistMeters', params.clearanceTargetMeters);
earlyStopTol = get_field_or(params, 'chompEarlyStopTol', 0.03);
sz = size(occ);

bestPath = initPath;
bestMetrics = local_eval_path(initPath, occ, params);
bestCost = bestMetrics.score;
lastDelta = inf;
stats.preprocessTime = toc(tPre);
tSearch = tic;
for it = 1:maxIters
    Qprev = Q;
    for i = 2:size(Q,1)-1
        gSmooth = 2 * (2*Q(i,:) - Q(i-1,:) - Q(i+1,:));
        [pot, gObs] = obstacle_grad(Q(i,:), params.clearanceField, params, safetyDist);
        grad = smoothW * gSmooth + obsW * pot * gObs;
        Q(i,:) = Q(i,:) - stepSize * grad;
        Q(i,:) = min(max(Q(i,:), [1 1 1]), sz);
    end
    Q(1,:) = startPt;
    Q(end,:) = goalPt;
    delta = norm(Q(:) - Qprev(:)) / max(1, numel(Q));
    if delta > lastDelta * 1.40
        stepSize = max(0.02, 0.82 * stepSize);
    elseif delta < 0.5 * lastDelta
        stepSize = min(0.30, 1.04 * stepSize);
    end
    lastDelta = delta;

    cand = round(Q);
    cand = unique(cand, 'rows', 'stable');
    if size(cand,1) >= 2 && validate_path_constraints_cmp(cand, occ, params)
        cand2 = smooth_and_validate_path_cmp(cand, occ, params);
        if ~isempty(cand2) && validate_path_constraints_cmp(cand2, occ, params)
            cand = cand2;
        end
        candMetrics = local_eval_path(cand, occ, params);
        candCost = candMetrics.score;
        if candCost <= bestCost + 1e-6
            bestPath = cand;
            bestCost = candCost;
            bestMetrics = candMetrics; %#ok<NASGU>
        end
    end
    if delta < earlyStopTol
        stats.iterations = it;
        break;
    end
    stats.iterations = it;
end

path = bestPath;
ok = ~isempty(path);
stats.finalCost = bestCost;
stats.searchTime = toc(tSearch);
end

function Q = resample_path_controls(path, stepVox)
seg = diff(path,1,1);
segLen = sqrt(sum(seg.^2,2));
totalLen = sum(segLen);
if totalLen < 1e-6
    Q = path;
    return;
end
nCtrl = max(ceil(totalLen / stepVox) + 1, 6);
s = [0; cumsum(segLen)];
ss = linspace(0, totalLen, nCtrl)';
Q = interp1(s, path, ss, 'linear');
Q(1,:) = path(1,:);
Q(end,:) = path(end,:);
end

function [pot, gObs] = obstacle_grad(q, clearanceField, params, safetyDist)
pt = round(q);
sz = size(clearanceField);
pt = min(max(pt, [2 2 2]), sz - 1);
d = clearanceField(pt(1), pt(2), pt(3));
if ~isfinite(d)
    d = 0;
end
if d >= safetyDist
    pot = 0;
    gObs = [0 0 0];
    return;
end
pot = (safetyDist - d) / max(safetyDist, 1e-6);
gx = 0.5 * (clearanceField(pt(1)+1,pt(2),pt(3)) - clearanceField(pt(1)-1,pt(2),pt(3)));
gy = 0.5 * (clearanceField(pt(1),pt(2)+1,pt(3)) - clearanceField(pt(1),pt(2)-1,pt(3)));
gz = 0.5 * (clearanceField(pt(1),pt(2),pt(3)+1) - clearanceField(pt(1),pt(2),pt(3)-1));
gObs = -[gx gy gz];
if norm(gObs) > 1e-9
    gObs = gObs / norm(gObs);
end
end


function M = local_eval_path(path, occ, params)
metrics = compute_path_metrics_sec63(occ, path, params, 'chomp');
clrTarget = max(params.clearanceTargetMeters, 1e-6);
minClrPenalty = max(0, clrTarget - metrics.minClearance) / clrTarget;
avgClrPenalty = max(0, 0.9 * clrTarget - metrics.avgClearance) / clrTarget;
M.score = metrics.pathLength + 22.0 * minClrPenalty + 10.0 * avgClrPenalty + 0.015 * metrics.totalEvalCost_55;
M.metrics = metrics;
end

function L = polyline_len(path)
if isempty(path) || size(path,1) < 2
    L = inf;
else
    d = diff(path,1,1);
    L = sum(sqrt(sum(d.^2,2)));
end
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
