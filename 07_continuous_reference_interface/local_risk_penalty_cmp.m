function [risk, dbg] = local_risk_penalty_cmp(occ, pt, params)
%LOCAL_RISK_PENALTY_CMP Clearance-aware local risk penalty.
% Unlike plain 1/d, this penalty becomes meaningfully large when the local
% clearance falls below a target safety distance.

[dmin, avgDist] = local_nearest_obstacle_distance_cmp(occ, pt, params);
safeClr = max(params.clearanceTargetMeters, params.epsRisk);

deficitMin = max(0, safeClr - dmin) / safeClr;
deficitAvg = max(0, safeClr - avgDist) / safeClr;

risk = params.riskGain * (0.75 * deficitMin.^2 + 0.25 * deficitAvg.^2) + ...
       params.inverseRiskGain / (dmin + params.epsRisk);
risk = min(risk, params.riskClamp);

dbg = struct('dmin', dmin, 'avgDist', avgDist, ...
    'deficitMin', deficitMin, 'deficitAvg', deficitAvg, 'safeClr', safeClr);
end
