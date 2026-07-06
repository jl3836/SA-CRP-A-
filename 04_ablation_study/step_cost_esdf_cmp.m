function [cost, turnDeg, dbg] = step_cost_esdf_cmp(clearanceField, currentPt, nextPt, parent, currentIdx, sz, params)
%STEP_COST_ESDF_CMP One-step cost for ESDF-A* baseline.

d = clearanceField(nextPt(1), nextPt(2), nextPt(3));
safeClr = max(params.clearanceTargetMeters, params.epsRisk);

deficit = max(0, safeClr - d) / safeClr;
risk = params.esdfRiskGain * deficit.^2 + params.esdfInverseRiskGain / (d + params.epsRisk);
risk = min(risk, params.riskClamp);

[energy, turnDeg, ~, smoothCost] = local_energy_cost_cmp(currentPt, nextPt, parent, currentIdx, sz, params);
cost = params.w_re * (params.esdfWr * risk + params.esdfWe * energy) + params.w_s * smoothCost;

dbg = struct('risk', risk, 'energy', energy, 'clearance', d);
end
