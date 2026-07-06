function [occ, buildings, startPt, goalPt] = create_city_map_compare(params)
%CREATE_CITY_MAP_COMPARE Create a cleaner city map with globally uniform slot-based building placement.
%   The three density levels differ only by params.mapDensityScalar, interpreted
%   as the retention ratio of candidate building slots. All other map-generation
%   settings remain fixed. This avoids the previous block-wise fill logic that
%   tended to create local clusters and overly empty regions.
%
%   Reproducibility is controlled by the caller via rng(seed,'twister').

sz = params.mapSize;
res = params.resolution;
occ = false(sz);
startPt = params.startPt;
goalPt  = params.goalPt;
zBase = get_field_or_default(params, 'mapZBase', 1);
margin = get_field_or_default(params, 'mapMargin', max(3, round(25 / res)));

mapDensityScalar = get_field_or_default(params, 'mapDensityScalar', []);
if isempty(mapDensityScalar)
    error('create_city_map_compare:MissingMapDensityScalar', ...
        'params.mapDensityScalar is required. Set it in get_compare_params.m before calling create_city_map_compare.');
end
mapDensityScalar = max(0.01, min(0.98, mapDensityScalar));

slotPitchXM = get_field_or_default(params, 'slotPitchXM', 58);
slotPitchYM = get_field_or_default(params, 'slotPitchYM', 58);
slotJitterM = get_field_or_default(params, 'slotJitterM', 10);
minBuildingGapM = get_field_or_default(params, 'minBuildingGapM', 6);
startGoalKeepoutM = get_field_or_default(params, 'startGoalKeepoutM', 28);
edgeKeepoutM = get_field_or_default(params, 'edgeKeepoutM', 22);

buildingWidthRangeM = get_field_or_default(params, 'sharedBuildingWidthRangeM', [22 42]);
buildingDepthRangeM = get_field_or_default(params, 'sharedBuildingDepthRangeM', [22 42]);
buildingHeightRangeM = get_field_or_default(params, 'sharedBuildingHeightRangeM', [50 200]);

slotPitchX = max(6, round(slotPitchXM / res));
slotPitchY = max(6, round(slotPitchYM / res));
slotJitter = max(0, round(slotJitterM / res));
minGap = max(1, round(minBuildingGapM / res));
startGoalKeepout = max(2, round(startGoalKeepoutM / res));
edgeKeepout = max(margin, round(edgeKeepoutM / res));

widthRange = max(3, round(buildingWidthRangeM ./ res));
depthRange = max(3, round(buildingDepthRangeM ./ res));
heightRange = max(4, round(buildingHeightRangeM ./ res));

buildings = zeros(0, 6);

% Build a globally uniform candidate-slot lattice with mild jitter.
xCenters = (edgeKeepout + 1):slotPitchX:(sz(1) - edgeKeepout);
yCenters = (edgeKeepout + 1):slotPitchY:(sz(2) - edgeKeepout);
if isempty(xCenters) || isempty(yCenters)
    return;
end

candidates = struct('xc', {}, 'yc', {}, 'score', {});
idx = 0;
for ix = 1:numel(xCenters)
    for iy = 1:numel(yCenters)
        xc = xCenters(ix) + randi([-slotJitter, slotJitter]);
        yc = yCenters(iy) + randi([-slotJitter, slotJitter]);
        xc = min(max(xc, edgeKeepout + 1), sz(1) - edgeKeepout);
        yc = min(max(yc, edgeKeepout + 1), sz(2) - edgeKeepout);

        if norm([xc, yc] - startPt(1:2)) < startGoalKeepout
            continue;
        end
        if norm([xc, yc] - goalPt(1:2)) < startGoalKeepout
            continue;
        end

        idx = idx + 1;
        candidates(idx).xc = xc; %#ok<AGROW>
        candidates(idx).yc = yc; %#ok<AGROW>
        candidates(idx).score = rand(); %#ok<AGROW>
    end
end

if isempty(candidates)
    return;
end

% Using a score-threshold makes low-density scenes a subset of medium/high
% under the same RNG seed, which is easier to explain and fairer.
keepMask = [candidates.score] <= mapDensityScalar;
sel = find(keepMask);
if isempty(sel)
    % Keep at least a few buildings in extremely sparse settings.
    [~, order] = sort([candidates.score], 'ascend');
    sel = order(1:min(6, numel(order)));
end

% Slightly randomize the placement order while preserving the selected set.
sel = sel(randperm(numel(sel)));

expandedOcc2D = false(sz(1), sz(2));
for k = 1:numel(sel)
    c = candidates(sel(k));
    dx = randi(widthRange);
    dy = randi(depthRange);
    dz = randi(heightRange);

    x1 = max(edgeKeepout + 1, round(c.xc - dx / 2));
    y1 = max(edgeKeepout + 1, round(c.yc - dy / 2));
    x2 = min(sz(1) - edgeKeepout, x1 + dx - 1);
    y2 = min(sz(2) - edgeKeepout, y1 + dy - 1);
    dx = x2 - x1 + 1;
    dy = y2 - y1 + 1;
    if dx < widthRange(1) || dy < depthRange(1)
        continue;
    end

    if rect_point_dist(x1, y1, x2, y2, startPt(1), startPt(2)) < startGoalKeepout
        continue;
    end
    if rect_point_dist(x1, y1, x2, y2, goalPt(1), goalPt(2)) < startGoalKeepout
        continue;
    end

    gx1 = max(1, x1 - minGap);
    gy1 = max(1, y1 - minGap);
    gx2 = min(sz(1), x2 + minGap);
    gy2 = min(sz(2), y2 + minGap);
    if any(expandedOcc2D(gx1:gx2, gy1:gy2), 'all')
        continue;
    end

    z1 = zBase;
    z2 = min(sz(3), z1 + dz - 1);
    occ(x1:x2, y1:y2, z1:z2) = true;
    expandedOcc2D(gx1:gx2, gy1:gy2) = true;
    buildings(end+1, :) = [x1, y1, z1, dx, dy, z2 - z1 + 1]; %#ok<AGROW>
end
end

function d = rect_point_dist(x1, y1, x2, y2, px, py)
dx = max([x1 - px, 0, px - x2]);
dy = max([y1 - py, 0, py - y2]);
d = hypot(dx, dy);
end

function v = get_field_or_default(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
