function d = get_point_clearance_cmp(occ, pt, params)
%GET_POINT_CLEARANCE_CMP Clearance at one voxel center, in meters.
%
% Priority:
%   1) use precomputed clearance field if available;
%   2) otherwise fall back to local nearest-obstacle query.

d = NaN;
if isfield(params, 'clearanceField') && ~isempty(params.clearanceField)
    sz = size(params.clearanceField);
    idx = max([1 1 1], min(sz, round(pt)));
    d = params.clearanceField(idx(1), idx(2), idx(3));
end

if isempty(d) || ~isfinite(d)
    [d, ~] = local_nearest_obstacle_distance_cmp(occ, pt, params);
end
end
