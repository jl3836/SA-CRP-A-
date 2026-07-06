function [energy, turnDeg, thetaRad, smoothCost] = local_energy_cost_cmp(currentPt, nextPt, parent, currentIdx, sz, params)

res = params.resolution;
segVec = double(nextPt - currentPt);
dij = res * norm(segVec);
dh = res * abs(segVec(3));

turnDeg = 0;
prevIdx = parent(currentIdx);
if prevIdx ~= 0
    [px, py, pz] = ind2sub(sz, double(prevIdx));
    prevPt = [px, py, pz];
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
