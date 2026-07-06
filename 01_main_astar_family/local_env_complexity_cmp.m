function [comp, feat] = local_env_complexity_cmp(occ, pt, params)
%LOCAL_ENV_COMPLEXITY_CMP
% Improved local complexity descriptor:
%   rho   : local occupancy density
%   delta : proximity-to-obstacle pressure
%   kappa : corridor crowding from directional free reach
%
% comp in [0,1]. Larger comp means tighter / riskier local space.

sz = size(occ);
hx = params.winHalfSize(1);
hy = params.winHalfSize(2);
hz = params.winHalfSize(3);
res = params.resolution;

xs = max(1, pt(1)-hx):min(sz(1), pt(1)+hx);
ys = max(1, pt(2)-hy):min(sz(2), pt(2)+hy);
zs = max(1, pt(3)-hz):min(sz(3), pt(3)+hz);
subOcc = occ(xs, ys, zs);

rho = nnz(subOcc) / max(numel(subOcc), 1);
freeRatio = 1 - rho;

[dmin, avgDist] = local_nearest_obstacle_distance_cmp(occ, pt, params);
refSense = max(params.maxSenseDist, params.epsComplexity);

% closer obstacles -> larger delta
proximityMin = 1 - min(dmin / refSense, 1);
proximityAvg = 1 - min(avgDist / refSense, 1);
delta = 0.7 * proximityMin + 0.3 * proximityAvg;

aheadX = directional_reach(occ, pt, [1 0 0], hx);
backX  = directional_reach(occ, pt, [-1 0 0], hx);
aheadY = directional_reach(occ, pt, [0 1 0], hy);
backY  = directional_reach(occ, pt, [0 -1 0], hy);
aheadZ = directional_reach(occ, pt, [0 0 1], hz);
backZ  = directional_reach(occ, pt, [0 0 -1], hz);

widthX = (aheadX + backX + 1) / max(2*hx + 1, 1);
widthY = (aheadY + backY + 1) / max(2*hy + 1, 1);
widthZ = (aheadZ + backZ + 1) / max(2*hz + 1, 1);

openness = 0.42 * widthX + 0.42 * widthY + 0.16 * widthZ;
kappa = 1 - openness;

comp = params.alphaC * rho + params.betaC * delta + params.gammaC * kappa;
comp = max(0, min(1, comp));

feat = struct('rho', rho, 'delta', delta, 'kappa', kappa, ...
    'freeRatio', freeRatio, 'avgDist', avgDist, 'minDist', dmin, ...
    'widthX', widthX, 'widthY', widthY, 'widthZ', widthZ);
end

function reach = directional_reach(occ, pt, dirVec, maxStep)
reach = 0;
q = double(pt);
sz = size(occ);
for k = 1:maxStep
    q = q + dirVec;
    qi = round(q);
    if qi(1) < 1 || qi(1) > sz(1) || qi(2) < 1 || qi(2) > sz(2) || qi(3) < 1 || qi(3) > sz(3)
        break;
    end
    if occ(qi(1), qi(2), qi(3))
        break;
    end
    reach = reach + 1;
end
end
