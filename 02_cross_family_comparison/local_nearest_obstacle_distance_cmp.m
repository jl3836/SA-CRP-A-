function [dmin, avgDist] = local_nearest_obstacle_distance_cmp(occ, pt, params)
% Euclidean distance from pt to nearest obstacle within a local cube.

sz = size(occ);
r = params.riskSearchRadius;
res = params.resolution;

xs = max(1, pt(1)-r):min(sz(1), pt(1)+r);
ys = max(1, pt(2)-r):min(sz(2), pt(2)+r);
zs = max(1, pt(3)-r):min(sz(3), pt(3)+r);
subOcc = occ(xs, ys, zs);
[ix, iy, iz] = ind2sub(size(subOcc), find(subOcc));

if isempty(ix)
    dmin = params.riskSearchRadiusMeters + res;
    avgDist = params.riskSearchRadiusMeters + res;
    return;
end

obsPts = [xs(ix(:)).', ys(iy(:)).', zs(iz(:)).'];
obsPts = double(obsPts);
ptd = double(pt(:)).';

d = res * sqrt((obsPts(:,1)-ptd(1)).^2 + (obsPts(:,2)-ptd(2)).^2 + (obsPts(:,3)-ptd(3)).^2);

dmin = min(d);
avgDist = mean(d);

if isempty(dmin) || ~isfinite(dmin)
    dmin = params.riskSearchRadiusMeters + res;
end
if isempty(avgDist) || ~isfinite(avgDist)
    avgDist = params.riskSearchRadiusMeters + res;
end
end
