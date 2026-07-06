function [cost, turnDeg, riskMean, energy, smoothCost] = step_cost_line_cmp(occ, prevPt, fromPt, toPt, params, wr, we)
%STEP_COST_LINE_CMP Line-of-sight edge cost for Theta* style planners.
% prevPt may be empty to indicate no previous direction.

if nargin < 6 || isempty(wr)
    wr = params.wrFixed;
end
if nargin < 7 || isempty(we)
    we = params.weFixed;
end

segVec = double(toPt - fromPt);
energy = params.lambda_d * params.resolution * norm(segVec) + ...
         params.lambda_h * params.resolution * abs(segVec(3));

turnDeg = 0;
if ~isempty(prevPt)
    v1 = double(fromPt - prevPt);
    v2 = double(toPt - fromPt);
    if norm(v1) > 0 && norm(v2) > 0
        c = dot(v1, v2) / (norm(v1) * norm(v2));
        c = max(-1, min(1, c));
        turnDeg = acosd(c);
    end
end

thetaRad = deg2rad(turnDeg);
smoothCost = thetaRad ^ 2;

sampleStep = max(0.5, get_field_or(params, 'lineSampleStep', 0.5));
L = norm(segVec);
n = max(2, ceil(L / sampleStep) + 1);
ts = linspace(0, 1, n)';
riskVals = zeros(n-1, 1);
for i = 2:n
    pt = round(double(fromPt) + ts(i) * segVec);
    [riskVals(i-1), ~] = local_risk_penalty_cmp(occ, pt, params);
end
riskMean = mean(riskVals);

cost = params.w_re * (wr * riskMean + we * energy) + params.w_s * smoothCost;
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
