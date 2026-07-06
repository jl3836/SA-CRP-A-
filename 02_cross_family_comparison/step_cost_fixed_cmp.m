function [cost, turnDeg] = step_cost_fixed_cmp(occ, currentPt, nextPt, parent, currentIdx, sz, params)
%STEP_COST_FIXED_CMP One-step cost for fixed-weight A*.

[risk, ~] = local_risk_penalty_cmp(occ, nextPt, params);
[energy, turnDeg, ~, smoothCost] = local_energy_cost_cmp(currentPt, nextPt, parent, currentIdx, sz, params);
cost = params.w_re * (params.wrFixed * risk + params.weFixed * energy) + params.w_s * smoothCost;
end
