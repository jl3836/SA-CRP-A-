function metrics = compute_path_metrics_sec63(occ, path, params, methodName)
%COMPUTE_PATH_METRICS_SEC63 Common-path evaluation for all manuscript-facing A-star-family comparison methods.
%
%
%
% searchLikeCost:

n = size(path, 1);
res = params.resolution;

metrics = init_metrics();
if isempty(path) || n < 1
    return;
end

seg = diff(path, 1, 1);
segLen = res * sqrt(sum(seg.^2, 2));
metrics.numWaypoints = n;
metrics.pathLength = sum(segLen);
metrics.heightChange = res * sum(abs(seg(:,3)));

[pathSamples, sampleOwners] = sample_path_dense(path, params);
clearance = zeros(size(pathSamples,1), 1);
compAtSample = nan(size(pathSamples,1), 1);
wrAtSample = nan(size(pathSamples,1), 1);
weAtSample = nan(size(pathSamples,1), 1);
riskAtSample = nan(size(pathSamples,1), 1);

lastWr = params.wrInit;
pathSwitchCount = 0;

for i = 1:size(pathSamples,1)
    pt = pathSamples(i,:);
    [dmin, ~] = local_nearest_obstacle_distance_cmp(occ, pt, params);
    clearance(i) = dmin;

    [riskVal, compVal, wrVal, weVal] = get_sample_terms(occ, pt, params, methodName, lastWr);
    riskAtSample(i) = riskVal;
    compAtSample(i) = compVal;
    wrAtSample(i) = wrVal;
    weAtSample(i) = weVal;

    if i > 1 && abs(wrVal - lastWr) > params.switchTol
        pathSwitchCount = pathSwitchCount + 1;
    end
    lastWr = wrVal;
end

metrics.minClearance = min(clearance);
metrics.avgClearance = mean(clearance);
metrics.clearanceSampleCount = numel(clearance);
metrics.minRiskSample = min(riskAtSample);
metrics.maxRiskSample = max(riskAtSample);
metrics.avgRiskSample = mean(riskAtSample);
metrics.minComplexity = nanmin_safe(compAtSample);
metrics.maxComplexity = nanmax_safe(compAtSample);
metrics.minWr = min(wrAtSample);
metrics.maxWr = max(wrAtSample);
metrics.minWe = min(weAtSample);
metrics.maxWe = max(weAtSample);

EVAL37 = [0.30, 0.70];
EVAL55 = [0.50, 0.50];
EVAL73 = [0.70, 0.30];

metrics.totalEvalCost_37 = 0;
metrics.totalEvalCost_55 = 0;
metrics.totalEvalCost_73 = 0;
metrics.totalEvalCost = 0;

lastWr = params.wrInit;
totalTurnDeg = 0;
turnCount = 0;

for i = 2:n
    currentPt = path(i-1,:);
    nextPt = path(i,:);
    segVec = double(nextPt - currentPt);
    dij = res * norm(segVec);
    dh = res * abs(segVec(3));

    if i >= 3
        v1 = double(path(i-1,:) - path(i-2,:));
        v2 = double(path(i,:)   - path(i-1,:));
        if norm(v1) > 0 && norm(v2) > 0
            c = dot(v1, v2) / (norm(v1) * norm(v2));
            c = max(-1, min(1, c));
            turnDeg = acosd(c);
            totalTurnDeg = totalTurnDeg + turnDeg;
            turnCount = turnCount + 1;
        else
            turnDeg = 0;
        end
    else
        turnDeg = 0;
    end

    thetaRad = deg2rad(turnDeg);
    smoothCost = thetaRad ^ 2;
    energy = params.lambda_d * dij + params.lambda_h * dh;

    segMask = (sampleOwners == (i-1));
    segPts = pathSamples(segMask, :);
    if isempty(segPts)
        segPts = nextPt;
    end

    riskVals = zeros(size(segPts,1),1);
    compVals = zeros(size(segPts,1),1);
    wrVals = zeros(size(segPts,1),1);
    weVals = zeros(size(segPts,1),1);

    for s = 1:size(segPts,1)
        [riskVals(s), compVals(s), wrVals(s), weVals(s)] = ...
            get_sample_terms(occ, segPts(s,:), params, methodName, lastWr);
        lastWr = wrVals(s);
    end

    riskMean = mean(riskVals);
    compMean = mean(compVals);
    wrMean = mean(wrVals);
    weMean = mean(weVals);

    metrics.totalRisk = metrics.totalRisk + riskMean;
    metrics.totalEnergy = metrics.totalEnergy + energy;
    metrics.totalSmooth = metrics.totalSmooth + smoothCost;
    metrics.totalSmoothWeighted = metrics.totalSmoothWeighted + params.w_s * smoothCost;

    metrics.totalEvalCost_37 = metrics.totalEvalCost_37 + ...
        params.w_re * (EVAL37(1) * riskMean + EVAL37(2) * energy) + ...
        params.w_s * smoothCost;

    metrics.totalEvalCost_55 = metrics.totalEvalCost_55 + ...
        params.w_re * (EVAL55(1) * riskMean + EVAL55(2) * energy) + ...
        params.w_s * smoothCost;

    metrics.totalEvalCost_73 = metrics.totalEvalCost_73 + ...
        params.w_re * (EVAL73(1) * riskMean + EVAL73(2) * energy) + ...
        params.w_s * smoothCost;

    metrics.searchLikeCost = metrics.searchLikeCost + ...
        params.w_re * (wrMean * riskMean + weMean * energy) + ...
        params.w_s * smoothCost;

    metrics.avgComplexity = metrics.avgComplexity + compMean;
    metrics.avgWr = metrics.avgWr + wrMean;
    metrics.avgWe = metrics.avgWe + weMean;
end

metrics.totalEvalCost = metrics.totalEvalCost_55;
metrics.totalTurnDeg = totalTurnDeg;
metrics.turnCount = turnCount;
if turnCount > 0
    metrics.avgTurnDeg = totalTurnDeg / turnCount;
else
    metrics.avgTurnDeg = 0;
end

if n >= 2
    denom = (n - 1);
    metrics.avgComplexity = metrics.avgComplexity / denom;
    metrics.avgWr = metrics.avgWr / denom;
    metrics.avgWe = metrics.avgWe / denom;
else
    metrics.avgComplexity = 0;
    metrics.avgWr = wrAtSample(1);
    metrics.avgWe = weAtSample(1);
end

metrics.finalPathReevaluatedWeightSwitchCount = pathSwitchCount;
metrics.weightSwitchCount = pathSwitchCount; % backward-compatible alias
metrics.finalPathWeightSwitchCount = pathSwitchCount;
metrics.reevaluatedFinalPathSwitchCount = pathSwitchCount;
metrics.enhancedStatePathModeSwitchCount = NaN;
metrics.searchPathModeSwitchCount = NaN;
metrics.searchRelaxationWeightSwitchCount = NaN;
metrics.searchSwitchRelaxationCount = NaN;
metrics.searchRuntime = NaN;
metrics.postProcessTime = NaN;
metrics.officialRuntime = NaN;
end

function [riskVal, compVal, wrVal, weVal] = get_sample_terms(occ, pt, params, methodName, lastWr)
switch char(methodName)
    case 'SA_CRP_Astar'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        [compVal, ~] = local_env_complexity_cmp(occ, pt, params);
        [wrVal, weVal] = get_adaptive_weights_cmp(compVal, lastWr, params);


    case {'weighted_astar','dynamic_weight_astar','theta_astar','ara_astar'}
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = params.wrFixed;
        weVal = params.weFixed;

    case 'esdf_astar'
        compVal = 0;
        d = lookup_clearance(occ, pt, params);
        riskVal = clearance_penalty(d, params.esdfRiskGain, params.esdfInverseRiskGain, params);
        wrVal = params.esdfWr;
        weVal = params.esdfWe;

    case 'chomp'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'chompWr', params.wrFixed);
        weVal = get_field_or(params, 'chompWe', params.weFixed);

    case 'rrt_star'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'rrtWr', params.wrFixed);
        weVal = get_field_or(params, 'rrtWe', params.weFixed);

    case 'aco'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'acoWr', params.wrFixed);
        weVal = get_field_or(params, 'acoWe', params.weFixed);

    case 'pso'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'psoWr', params.wrFixed);
        weVal = get_field_or(params, 'psoWe', params.weFixed);

    case 'de'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'deWr', params.wrFixed);
        weVal = get_field_or(params, 'deWe', params.weFixed);

    case 'gwo'
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = get_field_or(params, 'gwoWr', params.wrFixed);
        weVal = get_field_or(params, 'gwoWe', params.weFixed);

    otherwise % fixed_astar
        [riskVal, ~] = local_risk_penalty_cmp(occ, pt, params);
        compVal = 0;
        wrVal = params.wrFixed;
        weVal = params.weFixed;
end
end

function d = lookup_clearance(occ, pt, params)
if isfield(params, 'clearanceField') && ~isempty(params.clearanceField)
    d = params.clearanceField(pt(1), pt(2), pt(3));
else
    [d, ~] = local_nearest_obstacle_distance_cmp(occ, pt, params);
end
end

function risk = clearance_penalty(d, gain1, gain2, params)
safeClr = max(params.clearanceTargetMeters, params.epsRisk);
deficit = max(0, safeClr - d) / safeClr;
risk = gain1 * deficit.^2 + gain2 / (d + params.epsRisk);
risk = min(risk, params.riskClamp);
end


function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function [samples, owners] = sample_path_dense(path, params)
if size(path,1) == 1
    samples = path;
    owners = 0;
    return;
end

stepVoxel = max(0.25, get_field_or_default(params, 'lineSampleStep', 0.5));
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

function metrics = init_metrics()
metrics = struct();
metrics.numWaypoints = 0;
metrics.pathLength = 0;
metrics.heightChange = 0;
metrics.minClearance = NaN;
metrics.avgClearance = NaN;
metrics.clearanceSampleCount = 0;
metrics.totalTurnDeg = 0;
metrics.avgTurnDeg = 0;
metrics.turnCount = 0;
metrics.totalRisk = 0;
metrics.totalEnergy = 0;
metrics.totalSmooth = 0;
metrics.totalSmoothWeighted = 0;
metrics.totalEvalCost = 0;
metrics.totalEvalCost_37 = 0;
metrics.totalEvalCost_55 = 0;
metrics.totalEvalCost_73 = 0;
metrics.searchLikeCost = 0;
metrics.avgComplexity = 0;
metrics.minComplexity = NaN;
metrics.maxComplexity = NaN;
metrics.avgWr = 0;
metrics.minWr = NaN;
metrics.maxWr = NaN;
metrics.avgWe = 0;
metrics.minWe = NaN;
metrics.maxWe = NaN;
metrics.minRiskSample = NaN;
metrics.maxRiskSample = NaN;
metrics.avgRiskSample = NaN;
metrics.finalPathReevaluatedWeightSwitchCount = 0;
metrics.weightSwitchCount = 0;
metrics.finalPathWeightSwitchCount = 0;
metrics.reevaluatedFinalPathSwitchCount = 0;
metrics.enhancedStatePathModeSwitchCount = NaN;
metrics.searchPathModeSwitchCount = NaN;
metrics.searchRelaxationWeightSwitchCount = NaN;
metrics.searchSwitchRelaxationCount = NaN;
metrics.searchRuntime = NaN;
metrics.postProcessTime = NaN;
metrics.officialRuntime = NaN;
end

function v = get_field_or_default(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function v = nanmin_safe(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = min(x); end
end

function v = nanmax_safe(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = max(x); end
end
