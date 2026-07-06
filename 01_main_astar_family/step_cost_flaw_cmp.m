function [cost, turnDeg, dbg] = step_cost_flaw_cmp(occ, currentPt, nextPt, parent, currentIdx, sz, params)
%STEP_COST_FLAW_CMP One-step cost for FL-AW-A* baseline.

[risk, riskDbg] = local_risk_penalty_cmp(occ, nextPt, params);
[energy, turnDeg, ~, smoothCost] = local_energy_cost_cmp(currentPt, nextPt, parent, currentIdx, sz, params);
[comp, feat] = local_env_complexity_cmp(occ, nextPt, params);
[wr, we] = get_fl_aw_weights_cmp(comp, params);

cost = params.w_re * (wr * risk + we * energy) + params.w_s * smoothCost;

dbg = struct();
dbg.wr = wr;
dbg.we = we;
dbg.comp = comp;
dbg.rho = feat.rho;
dbg.delta = feat.delta;
dbg.kappa = feat.kappa;
dbg.risk = risk;
dbg.energy = energy;
dbg.turnDeg = turnDeg;
dbg.dmin = riskDbg.dmin;
dbg.avgDist = riskDbg.avgDist;
end
