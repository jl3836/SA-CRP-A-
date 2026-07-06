function ok = point_is_feasible_cmp(occ, pt, params)
%POINT_IS_FEASIBLE_CMP Hard feasibility check for one voxel.
% A point is feasible iff:
%   1) it lies inside the map,
%   2) it is not occupied,
%   3) when the hard-min-clearance switch is enabled, its clearance is not
%      smaller than params.hardMinObstacleDistanceMeters.

sz = size(occ);
pt = round(pt);
if any(pt < 1) || pt(1) > sz(1) || pt(2) > sz(2) || pt(3) > sz(3)
    ok = false;
    return;
end

if occ(pt(1), pt(2), pt(3))
    ok = false;
    return;
end

useHard = false;
hardMin = 0;
if isfield(params, 'useHardMinObstacleDistance')
    useHard = logical(params.useHardMinObstacleDistance);
end
if isfield(params, 'hardMinObstacleDistanceMeters')
    hardMin = double(params.hardMinObstacleDistanceMeters);
end

if ~useHard || hardMin <= 0
    ok = true;
    return;
end

clr = get_point_clearance_cmp(occ, pt, params);
ok = isfinite(clr) && (clr >= hardMin - 1e-9);
end
