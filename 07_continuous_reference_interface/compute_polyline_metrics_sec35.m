function m = compute_polyline_metrics_sec35(pathVoxel, occ, params)
%COMPUTE_POLYLINE_METRICS_SEC35 Basic metrics for a discrete polyline path.

m = struct('pathLength', NaN, 'minClearance', NaN, 'avgClearance', NaN, 'numNodes', 0);
if isempty(pathVoxel) || size(pathVoxel,1) < 2
    return;
end

seg = diff(pathVoxel,1,1);
m.pathLength = params.resolution * sum(sqrt(sum(seg.^2,2)));
m.numNodes = size(pathVoxel,1);

pts = sample_polyline_voxel(pathVoxel, 0.5);
clr = zeros(size(pts,1),1);
for i = 1:size(pts,1)
    clr(i) = get_point_clearance_cmp(occ, pts(i,:), params);
end
m.minClearance = min(clr);
m.avgClearance = mean(clr);
end

function pts = sample_polyline_voxel(pathVoxel, stepVoxel)
pts = zeros(0,3);
for i = 1:size(pathVoxel,1)-1
    p1 = double(pathVoxel(i,:));
    p2 = double(pathVoxel(i+1,:));
    d = norm(p2-p1);
    n = max(1, ceil(d / stepVoxel));
    ts = linspace(0,1,n+1)';
    segPts = round(p1 + (p2-p1).*ts);
    if i > 1
        segPts = segPts(2:end,:);
    end
    pts = [pts; segPts]; %#ok<AGROW>
end
if isempty(pts)
    pts = pathVoxel(1,:);
end
end
