function clearanceField = precompute_clearance_field_cmp(occ, params)
%PRECOMPUTE_CLEARANCE_FIELD_CMP Try exact ESDF via bwdist.
%
% Output unit: meters.
% If bwdist is unavailable, return [] and let downstream code fall back to
% on-demand local nearest-obstacle queries.

try
    clearanceField = bwdist(occ) * params.resolution;
catch
    clearanceField = [];
end
end
