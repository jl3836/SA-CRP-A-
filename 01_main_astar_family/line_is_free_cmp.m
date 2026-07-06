function ok = line_is_free_cmp(occ, p1, p2, params)
%LINE_IS_FREE_CMP Strict line feasibility check for long edges.
% A long edge is feasible iff:
%   1) every sampled / traversed voxel is collision-free and passes the
%      hard-clearance feasibility test;
%   2) every local voxel-to-voxel transition respects maxStepUp/maxStepDown.

p1 = round(p1);
p2 = round(p2);

if ~point_is_feasible_cmp(occ, p1, params) || ~point_is_feasible_cmp(occ, p2, params)
    ok = false;
    return;
end

vec = double(p2 - p1);
L = norm(vec);
if L < eps
    ok = true;
    return;
end

step = max(eps, get_field_or(params, 'lineSampleStep', 0.5));
n = max(2, ceil(L / step) + 1);
ts = linspace(0, 1, n)';
pts = round(double(p1) + ts .* vec);
pts(1,:) = p1;
pts(end,:) = p2;

% Remove consecutive duplicates introduced by rounding.
keep = [true; any(diff(pts, 1, 1) ~= 0, 2)];
pts = pts(keep,:);

ok = true;
for k = 1:size(pts,1)
    if ~point_is_feasible_cmp(occ, pts(k,:), params)
        ok = false;
        return;
    end
end

for k = 2:size(pts,1)
    prevPt = pts(k-1,:);
    curPt = pts(k,:);
    delta = curPt - prevPt;
    subSteps = max(abs(delta));
    if subSteps == 0
        continue;
    end

    segPts = round(double(prevPt) + ((0:subSteps)' / subSteps) .* double(delta));
    segPts(1,:) = prevPt;
    segPts(end,:) = curPt;
    keepSeg = [true; any(diff(segPts, 1, 1) ~= 0, 2)];
    segPts = segPts(keepSeg,:);

    for s = 2:size(segPts,1)
        prevSegPt = segPts(s-1,:);
        curSegPt = segPts(s,:);
        if ~point_is_feasible_cmp(occ, curSegPt, params)
            ok = false;
            return;
        end
        dz = curSegPt(3) - prevSegPt(3);
        if dz > params.maxStepUp || dz < -params.maxStepDown
            ok = false;
            return;
        end
    end
end
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
