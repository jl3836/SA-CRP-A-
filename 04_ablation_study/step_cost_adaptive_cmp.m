function [cost, turnDeg, dbg] = step_cost_adaptive_cmp(occ, currentPt, nextPt, prevPt, lastWr, params)
%STEP_COST_ADAPTIVE_CMP One-step cost for adaptive A* on the enhanced graph.
% The predecessor point is passed explicitly so the turn/smooth term remains
% correct even though the search parent now lives in the enhanced state space.

[risk, riskDbg] = local_risk_penalty_cmp(occ, nextPt, params);
[energy, turnDeg, ~, smoothCost] = local_energy_cost_explicit_prev(currentPt, nextPt, prevPt, params);
[comp, feat] = local_env_complexity_cmp(occ, nextPt, params);
[wrNominal, weNominal] = get_continuous_adaptive_weights_cmp(comp, params);
[wr, we] = get_adaptive_weights_cmp(comp, lastWr, params);

cost = params.w_re * (wr * risk + we * energy) + params.w_s * smoothCost;

if abs(wr - params.wrLow) <= params.switchTol
    nextMode = 1;
elseif abs(wr - params.wrHigh) <= params.switchTol
    nextMode = 2;
else
    nextMode = 3;
end

switched = abs(wr - lastWr) > params.switchTol;

dbg = struct();
dbg.wr = wr;
dbg.we = we;
dbg.wrNominal = wrNominal;
dbg.weNominal = weNominal;
dbg.TL = params.TL;
dbg.TH = params.TH;
dbg.lastWr = lastWr;
dbg.comp = comp;
dbg.rho = feat.rho;
dbg.delta = feat.delta;
dbg.kappa = feat.kappa;
dbg.risk = risk;
dbg.energy = energy;
dbg.turnDeg = turnDeg;
dbg.thetaRad = deg2rad(turnDeg);
dbg.smoothCost = smoothCost;
dbg.dmin = riskDbg.dmin;
dbg.avgDist = riskDbg.avgDist;
dbg.nextMode = nextMode;
dbg.switched = switched;
end

function [energy, turnDeg, thetaRad, smoothCost] = local_energy_cost_explicit_prev(currentPt, nextPt, prevPt, params)
res = params.resolution;
segVec = double(nextPt - currentPt);
dij = res * norm(segVec);
dh = res * abs(segVec(3));

turnDeg = 0;
if nargin >= 3 && ~isempty(prevPt)
    v1 = double(currentPt - prevPt);
    v2 = double(nextPt - currentPt);
    if norm(v1) > 0 && norm(v2) > 0
        c = dot(v1, v2) / (norm(v1) * norm(v2));
        c = max(-1, min(1, c));
        turnDeg = acosd(c);
    end
end

thetaRad = deg2rad(turnDeg);
smoothCost = thetaRad ^ 2;
energy = params.lambda_d * dij + params.lambda_h * dh;
end
