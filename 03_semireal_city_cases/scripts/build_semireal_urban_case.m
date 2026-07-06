function caseFile = build_semireal_urban_case()
%BUILD_SEMIREAL_URBAN_CASE Build a 1000 m x 1000 m x 300 m urban voxel case.
%
% The script first looks for 03_semireal_city_cases/workspace/data/buildings.geojson, expected to
% contain OSM building footprints. If it is absent or unusable, it falls
% back to a deterministic irregular block layout. The output map keeps the
% same resolution and dimensions as the main experiments: 5 m/voxel and
% 200 x 200 x 60 voxels.

projectRoot = semireal_project_root();
dataDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'data');
if ~exist(dataDir, 'dir'), mkdir(dataDir); end

geojsonFile = fullfile(dataDir, 'buildings.geojson');
caseFile = fullfile(dataDir, 'semireal_urban_case.mat');

mapMeta = struct();
mapMeta.caseName = 'semireal_urban_case';
mapMeta.mapSizeMeters = [1000 1000 300];
mapMeta.resolution = 5.0;
mapMeta.mapSize = round(mapMeta.mapSizeMeters ./ mapMeta.resolution);
mapMeta.goalAltitudeMeters = 180;
mapMeta.useFixedBenchmarkEndpoints = true;
mapMeta.fixedStartMeters = [80 100 10];
mapMeta.fixedGoalMeters = [920 900 180];
mapMeta.fixedEndpointKeepoutRadiusMeters = 20;
mapMeta.randomHeightSeed = 20260603;
mapMeta.generatedAt = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss'));
mapMeta.geojsonFile = geojsonFile;

rng(mapMeta.randomHeightSeed, 'twister');
[buildingFootprints, buildingHeights, heightSources, sourceInfo] = load_geojson_buildings(geojsonFile, mapMeta);
if isempty(buildingFootprints)
    [buildingFootprints, buildingHeights, heightSources, sourceInfo] = fallback_building_layout(mapMeta);
end

[occGrid, validMask] = voxelize_buildings(buildingFootprints, buildingHeights, mapMeta);
buildingFootprints = buildingFootprints(validMask);
buildingHeights = buildingHeights(validMask);
heightSources = heightSources(validMask);

if get_field_or_default(mapMeta, 'useFixedBenchmarkEndpoints', false)
    occGrid = clear_fixed_endpoint_keepout(occGrid, mapMeta);
end

[start, goal, endpointInfo] = select_semireal_endpoints(occGrid, buildingFootprints, buildingHeights, mapMeta);

mapMeta.sourceInfo = sourceInfo;
mapMeta.heightSources = heightSources;
mapMeta.numBuildings = numel(buildingFootprints);
mapMeta.heightRangeMeters = [min(buildingHeights), max(buildingHeights)];
mapMeta.startVoxel = start;
mapMeta.goalVoxel = goal;
mapMeta.startMeters = voxel_to_meters(start, mapMeta);
mapMeta.goalMeters = voxel_to_meters(goal, mapMeta);
mapMeta.endpointInfo = endpointInfo;

save(caseFile, 'occGrid', 'buildingFootprints', 'buildingHeights', ...
    'start', 'goal', 'mapMeta', '-v7.3');

fprintf('Saved semireal urban case to: %s\n', caseFile);
fprintf('semireal map size: [%d %d %d] voxels, resolution %.1f m/voxel\n', ...
    size(occGrid,1), size(occGrid,2), size(occGrid,3), mapMeta.resolution);
fprintf('number of buildings: %d\n', numel(buildingFootprints));
fprintf('building height range: %.1f-%.1f m\n', min(buildingHeights), max(buildingHeights));
fprintf('start voxel: [%d %d %d], meters: [%.1f %.1f %.1f]\n', ...
    start(1), start(2), start(3), mapMeta.startMeters);
fprintf('goal voxel:  [%d %d %d], meters: [%.1f %.1f %.1f]\n', ...
    goal(1), goal(2), goal(3), mapMeta.goalMeters);
end

function projectRoot = semireal_project_root()
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
end

function [footprints, heights, heightSources, sourceInfo] = load_geojson_buildings(geojsonFile, mapMeta)
footprints = {};
heights = [];
heightSources = {};
sourceInfo = struct('type', 'fallback_not_used', 'detail', '');

if ~exist(geojsonFile, 'file')
    sourceInfo = struct('type', 'fallback', 'detail', 'GeoJSON file not found.');
    return;
end

try
    geoText = fileread(geojsonFile);
    if ~isempty(geoText) && geoText(1) == char(65279)
        geoText = geoText(2:end);
    end
    geo = jsondecode(geoText);
catch ME
    warning('Could not decode GeoJSON (%s). Using fallback layout.', ME.message);
    sourceInfo = struct('type', 'fallback', 'detail', 'GeoJSON decode failed.');
    return;
end

if ~isfield(geo, 'features') || isempty(geo.features)
    sourceInfo = struct('type', 'fallback', 'detail', 'GeoJSON has no features.');
    return;
end

bbox = infer_geojson_bbox(geo);
features = geo.features;
if ~isstruct(features)
    sourceInfo = struct('type', 'fallback', 'detail', 'GeoJSON features are not structs.');
    return;
end

rng(mapMeta.randomHeightSeed, 'twister');
for i = 1:numel(features)
    if ~isfield(features(i), 'geometry') || isempty(features(i).geometry)
        continue;
    end
    rings = extract_outer_rings(features(i).geometry);
    if isempty(rings)
        continue;
    end
    props = struct();
    if isfield(features(i), 'properties') && ~isempty(features(i).properties)
        props = features(i).properties;
    end
    [h, hSource] = building_height_from_properties(props);
    if ~isfinite(h)
        h = 30 + (220 - 30) * rand();
        hSource = 'seeded_random_30_220m';
    end
    h = max(8, min(mapMeta.mapSizeMeters(3), h));

    for r = 1:numel(rings)
        lonLat = rings{r};
        if size(lonLat, 1) < 3
            continue;
        end
        xy = lonlat_to_local_1000m(lonLat, bbox);
        xy = remove_duplicate_vertices(xy);
        if size(xy,1) < 3 || abs(polyarea(xy(:,1), xy(:,2))) < 35
            continue;
        end
        footprints{end+1,1} = xy; %#ok<AGROW>
        heights(end+1,1) = h; %#ok<AGROW>
        heightSources{end+1,1} = hSource; %#ok<AGROW>
    end
end

if isempty(footprints)
    sourceInfo = struct('type', 'fallback', 'detail', 'No usable GeoJSON polygons after parsing.');
else
    sourceInfo = struct();
    sourceInfo.type = 'osm_geojson';
    sourceInfo.geojsonFile = geojsonFile;
    sourceInfo.bboxLonLat = bbox;
    sourceInfo.numInputFeatures = numel(features);
    if isfield(geo, 'metadata')
        sourceInfo.metadata = geo.metadata;
    end
end
end

function bbox = infer_geojson_bbox(geo)
if isfield(geo, 'metadata') && isfield(geo.metadata, 'bbox') && numel(geo.metadata.bbox) >= 4
    bbox = double(geo.metadata.bbox(:))';
    return;
end
if isfield(geo, 'bbox') && numel(geo.bbox) >= 4
    bbox = double(geo.bbox(:))';
    return;
end

allLonLat = [];
for i = 1:numel(geo.features)
    rings = extract_outer_rings(geo.features(i).geometry);
    for r = 1:numel(rings)
        allLonLat = [allLonLat; rings{r}]; %#ok<AGROW>
    end
end
if isempty(allLonLat)
    bbox = [0 0 1 1];
else
    bbox = [min(allLonLat(:,1)), min(allLonLat(:,2)), ...
        max(allLonLat(:,1)), max(allLonLat(:,2))];
end
end

function rings = extract_outer_rings(geom)
rings = {};
if ~isfield(geom, 'type') || ~isfield(geom, 'coordinates')
    return;
end

geomType = lower(char(geom.type));
switch geomType
    case 'polygon'
        ring = first_ring_from_coordinates(geom.coordinates);
        if ~isempty(ring)
            rings{1,1} = ring;
        end
    case 'multipolygon'
        coords = geom.coordinates;
        if iscell(coords)
            for i = 1:numel(coords)
                ring = first_ring_from_coordinates(coords{i});
                if ~isempty(ring)
                    rings{end+1,1} = ring; %#ok<AGROW>
                end
            end
        elseif isnumeric(coords)
            dims = size(coords);
            if numel(dims) >= 4
                for i = 1:dims(1)
                    ring = squeeze(coords(i,1,:,:));
                    ring = numeric_ring_to_nx2(ring);
                    if ~isempty(ring)
                        rings{end+1,1} = ring; %#ok<AGROW>
                    end
                end
            end
        end
end
end

function ring = first_ring_from_coordinates(coords)
ring = [];
if iscell(coords)
    if isempty(coords)
        return;
    end
    first = coords{1};
    if iscell(first) && ~isempty(first)
        first = first{1};
    end
    ring = cell_or_numeric_ring_to_nx2(first);
elseif isnumeric(coords)
    A = squeeze(coords);
    if ndims(A) == 3
        A = squeeze(A(1,:,:));
    end
    ring = numeric_ring_to_nx2(A);
end
end

function ring = cell_or_numeric_ring_to_nx2(x)
if isnumeric(x)
    ring = numeric_ring_to_nx2(x);
    return;
end
ring = [];
if ~iscell(x)
    return;
end
ring = nan(numel(x), 2);
for i = 1:numel(x)
    pt = x{i};
    if isnumeric(pt) && numel(pt) >= 2
        ring(i,:) = double(pt(1:2));
    elseif iscell(pt) && numel(pt) >= 2
        ring(i,:) = [double(pt{1}), double(pt{2})];
    end
end
ring = ring(all(isfinite(ring),2), :);
end

function ring = numeric_ring_to_nx2(A)
A = double(squeeze(A));
if isempty(A)
    ring = [];
elseif size(A,2) == 2
    ring = A;
elseif size(A,1) == 2
    ring = A';
else
    ring = reshape(A, [], 2);
end
ring = ring(all(isfinite(ring),2), :);
end

function xy = lonlat_to_local_1000m(lonLat, bbox)
west = bbox(1); south = bbox(2); east = bbox(3); north = bbox(4);
if abs(east - west) < eps || abs(north - south) < eps
    xy = zeros(size(lonLat,1), 2);
    return;
end
x = (lonLat(:,1) - west) ./ (east - west) * 1000;
y = (lonLat(:,2) - south) ./ (north - south) * 1000;
xy = [x, y];
end

function [heightMeters, source] = building_height_from_properties(props)
heightMeters = NaN;
source = '';
if isempty(props) || ~isstruct(props)
    return;
end

hText = get_property_value(props, {'height', 'building:height', 'est_height', 'roof:height'});
if ~isempty(hText)
    [h, ok] = parse_height_text(hText);
    if ok
        heightMeters = h;
        source = 'height';
        return;
    end
end

levelText = get_property_value(props, {'building:levels', 'building_levels', ...
    'building_x003A_levels', 'buildingx003alevels', 'levels'});
if ~isempty(levelText)
    levels = parse_first_number(levelText);
    if isfinite(levels) && levels > 0
        heightMeters = 3.5 * levels;
        source = 'building_levels_x_3p5m';
    end
end
end

function value = get_property_value(props, candidates)
value = [];
names = fieldnames(props);
normNames = cellfun(@normalize_key, names, 'UniformOutput', false);
for c = 1:numel(candidates)
    key = normalize_key(candidates{c});
    idx = find(strcmp(normNames, key), 1, 'first');
    if ~isempty(idx)
        value = props.(names{idx});
        return;
    end
end
end

function key = normalize_key(s)
s = lower(char(s));
key = regexprep(s, '[^a-z0-9]', '');
end

function [heightMeters, ok] = parse_height_text(x)
heightMeters = NaN;
ok = false;
if isnumeric(x)
    heightMeters = double(x(1));
    ok = isfinite(heightMeters);
    return;
end
s = lower(strtrim(char(string(x))));
num = parse_first_number(s);
if ~isfinite(num)
    return;
end
if contains(s, 'ft') || contains(s, 'feet')
    num = num * 0.3048;
end
heightMeters = num;
ok = true;
end

function num = parse_first_number(x)
num = NaN;
s = char(string(x));
tok = regexp(s, '[-+]?\d+(\.\d+)?', 'match', 'once');
if ~isempty(tok)
    num = str2double(tok);
end
end

function xy = remove_duplicate_vertices(xy)
if isempty(xy)
    return;
end
keep = [true; any(abs(diff(xy,1,1)) > 1e-9, 2)];
xy = xy(keep,:);
if size(xy,1) > 2 && norm(xy(1,:) - xy(end,:)) < 1e-9
    xy = xy(1:end-1,:);
end
end

function [footprints, heights, heightSources, sourceInfo] = fallback_building_layout(mapMeta)
sourceInfo = struct('type', 'deterministic_fallback', ...
    'detail', 'Irregular hand-built block layout with fixed random heights.');
rng(mapMeta.randomHeightSeed, 'twister');

footprints = {};
heights = [];
heightSources = {};

blocks = {
    [120 110; 300 95; 335 205; 250 275; 120 245]
    [430 80; 625 95; 650 260; 505 310; 410 240]
    [720 120; 910 135; 940 315; 810 350; 700 275]
    [95 415; 285 390; 330 555; 180 650; 70 575]
    [420 430; 610 405; 690 565; 560 695; 400 610]
    [760 430; 930 450; 945 665; 800 720; 730 590]
    [135 760; 330 735; 350 915; 175 950; 95 880]
    [470 765; 690 740; 720 910; 540 960; 420 865]
    };

for b = 1:numel(blocks)
    base = blocks{b};
    c = mean(base, 1);
    for k = 1:3
        scale = 0.32 + 0.10 * rand();
        theta = (k - 2) * 0.18 + 0.10 * randn();
        offset = 42 * [cos(2*pi*k/3 + 0.3*b), sin(2*pi*k/3 + 0.2*b)];
        xy = (base - c) * scale;
        R = [cos(theta) -sin(theta); sin(theta) cos(theta)];
        xy = xy * R' + c + offset;
        xy = add_irregular_indent(xy, 15 + 15 * rand());
        if polyarea(xy(:,1), xy(:,2)) > 450
            footprints{end+1,1} = xy; %#ok<AGROW>
            heights(end+1,1) = 30 + (220 - 30) * rand(); %#ok<AGROW>
            heightSources{end+1,1} = 'fallback_seeded_random_30_220m'; %#ok<AGROW>
        end
    end
end

% A few deliberately tall landmarks near the northeast goal region.
landmarks = {
    [785 760; 875 748; 910 830; 865 910; 760 890], 220
    [610 190; 710 170; 755 265; 685 350; 590 305], 185
    [250 520; 345 495; 385 610; 310 705; 220 650], 155
    };
for i = 1:size(landmarks,1)
    footprints{end+1,1} = landmarks{i,1}; %#ok<AGROW>
    heights(end+1,1) = landmarks{i,2}; %#ok<AGROW>
    heightSources{end+1,1} = 'fallback_named_landmark'; %#ok<AGROW>
end
end

function xyOut = add_irregular_indent(xy, mag)
n = size(xy,1);
xyOut = zeros(2*n, 2);
c = mean(xy, 1);
for i = 1:n
    j = mod(i, n) + 1;
    xyOut(2*i-1,:) = xy(i,:);
    mid = 0.52 * xy(i,:) + 0.48 * xy(j,:);
    inward = c - mid;
    if norm(inward) > 1e-9
        inward = inward / norm(inward);
    end
    xyOut(2*i,:) = mid + inward * mag * (0.35 + rand());
end
end

function [occGrid, validMask] = voxelize_buildings(footprints, heights, mapMeta)
sz = mapMeta.mapSize;
res = mapMeta.resolution;
occGrid = false(sz);
validMask = false(numel(footprints), 1);

xCenters = ((1:sz(1)) - 0.5) * res;
yCenters = ((1:sz(2)) - 0.5) * res;
[X, Y] = ndgrid(xCenters, yCenters);

for i = 1:numel(footprints)
    xy = footprints{i};
    if isempty(xy) || size(xy,1) < 3 || ~isfinite(heights(i))
        continue;
    end
    mask = inpolygon(X, Y, xy(:,1), xy(:,2));
    if nnz(mask) < 2
        continue;
    end
    zTop = max(1, min(sz(3), ceil(heights(i) / res)));
    for z = 1:zTop
        occGrid(:,:,z) = occGrid(:,:,z) | mask;
    end
    validMask(i) = true;
end
end

function occGrid = clear_fixed_endpoint_keepout(occGrid, mapMeta)
radiusMeters = get_field_or_default(mapMeta, 'fixedEndpointKeepoutRadiusMeters', 20);
radiusVox = max(1, ceil(radiusMeters / mapMeta.resolution));
endpointMeters = [
    mapMeta.fixedStartMeters
    mapMeta.fixedGoalMeters
    ];

for e = 1:size(endpointMeters, 1)
    center = meters_to_voxel(endpointMeters(e,:), mapMeta);
    xs = max(1, center(1)-radiusVox):min(size(occGrid,1), center(1)+radiusVox);
    ys = max(1, center(2)-radiusVox):min(size(occGrid,2), center(2)+radiusVox);
    zs = max(1, center(3)-radiusVox):min(size(occGrid,3), center(3)+radiusVox);
    for x = xs
        for y = ys
            for z = zs
                dMeters = norm(double([x y z] - center) .* mapMeta.resolution);
                if dMeters <= radiusMeters
                    occGrid(x,y,z) = false;
                end
            end
        end
    end
end
end

function [start, goal, endpointInfo] = select_semireal_endpoints(occGrid, footprints, heights, mapMeta)
res = mapMeta.resolution;
sz = mapMeta.mapSize;
footprintOcc = any(occGrid, 3);
lowZ = max(2, round(15 / res));
clearance2D = distance_transform_2d(~footprintOcc, res);

if get_field_or_default(mapMeta, 'useFixedBenchmarkEndpoints', false)
    start = meters_to_voxel(mapMeta.fixedStartMeters, mapMeta);
    goal = meters_to_voxel(mapMeta.fixedGoalMeters, mapMeta);
    if ~point_free(occGrid, start) || ~point_free(occGrid, goal)
        error('Fixed benchmark start or goal is occupied after endpoint keepout clearing.');
    end

    endpointInfo = struct();
    endpointInfo.selectionPolicy = 'fixed_main_benchmark_endpoints';
    endpointInfo.startClearance2D = clearance2D(start(1), start(2));
    endpointInfo.startAnchorMeters = mapMeta.fixedStartMeters(1:2);
    endpointInfo.targetBuildingIndex = NaN;
    endpointInfo.targetBuildingHeightMeters = NaN;
    endpointInfo.goalAltitudeMeters = mapMeta.fixedGoalMeters(3);
    endpointInfo.startGoalHorizontalDistanceMeters = norm(mapMeta.fixedGoalMeters(1:2) - mapMeta.fixedStartMeters(1:2));
    dxy = abs(mapMeta.fixedGoalMeters(1:2) - mapMeta.fixedStartMeters(1:2));
    endpointInfo.diagonalBalance = min(dxy) / max(max(dxy), eps);
    endpointInfo.pairScore = NaN;
    endpointInfo.goalNearbyFreeVoxelCount = local_free_voxel_count(occGrid, goal, 3);
    endpointInfo.connectivityCheck = 'fixed_endpoint_keepout_checked';
    return;
end

startCandidates = build_diagonal_start_candidates(occGrid, clearance2D, lowZ, mapMeta);
goalCandidates = build_facade_goal_candidates(occGrid, footprints, heights, mapMeta);

if isempty(startCandidates)
    freeLow = ~occGrid(:,:,lowZ);
    scoreMap = clearance2D;
    scoreMap(~freeLow) = -inf;
    [~, idx] = max(scoreMap(:));
    [sx, sy] = ind2sub(sz(1:2), idx);
    startCandidates = struct('pt', [sx sy lowZ], 'clearance', clearance2D(sx, sy), ...
        'anchorMeters', [sx sy] * res, 'label', 'fallback_global_clearance');
end
if isempty(goalCandidates)
    error('Could not place a high-altitude semireal goal near a facade.');
end

[start, goal, pairInfo] = choose_diagonal_endpoint_pair(occGrid, startCandidates, goalCandidates, mapMeta);
[goal, connectedBy] = ensure_goal_reachable_component(occGrid, start, goal);
if ~point_free(occGrid, start) || ~point_free(occGrid, goal)
    error('Internal endpoint check failed: start or goal is occupied.');
end

endpointInfo = struct();
endpointInfo.selectionPolicy = 'paired_diagonal_low_open_start_to_high_facade_goal';
endpointInfo.startClearance2D = pairInfo.startClearance;
endpointInfo.startAnchorMeters = pairInfo.startAnchorMeters;
endpointInfo.targetBuildingIndex = pairInfo.targetBuildingIndex;
endpointInfo.targetBuildingHeightMeters = pairInfo.targetHeight;
endpointInfo.goalAltitudeMeters = pairInfo.goalAltitudeMeters;
endpointInfo.startGoalHorizontalDistanceMeters = pairInfo.horizontalDistanceMeters;
endpointInfo.diagonalBalance = pairInfo.diagonalBalance;
endpointInfo.pairScore = pairInfo.score;
endpointInfo.goalNearbyFreeVoxelCount = local_free_voxel_count(occGrid, goal, 3);
endpointInfo.connectivityCheck = connectedBy;
end

function candidates = build_diagonal_start_candidates(occGrid, clearance2D, lowZ, mapMeta)
anchors = [
     70   80
     80  930
    930   70
    930  930
    120  520
    500   75
    500  930
    940  500
    ];
labels = {'southwest','northwest','southeast','northeast', ...
    'west_mid','south_mid','north_mid','east_mid'};

candidates = struct('pt', {}, 'clearance', {}, 'anchorMeters', {}, 'label', {});
for i = 1:size(anchors, 1)
    [pt, clearance] = find_open_low_point_near_anchor(occGrid, clearance2D, lowZ, anchors(i,:), mapMeta);
    if isempty(pt)
        continue;
    end
    if ~candidate_exists(candidates, pt)
        candidates(end+1) = struct('pt', pt, 'clearance', clearance, ...
            'anchorMeters', anchors(i,:), 'label', labels{i}); %#ok<AGROW>
    end
end
end

function [pt, clearance] = find_open_low_point_near_anchor(occGrid, clearance2D, lowZ, anchorMeters, mapMeta)
res = mapMeta.resolution;
sz = mapMeta.mapSize;
anchorVoxel = meters_to_voxel([anchorMeters 15], mapMeta);
searchRadiiMeters = [60 100 150 220 320];
pt = [];
clearance = NaN;
for rr = 1:numel(searchRadiiMeters)
    r = max(1, round(searchRadiiMeters(rr) / res));
    xs = max(1, anchorVoxel(1)-r):min(sz(1), anchorVoxel(1)+r);
    ys = max(1, anchorVoxel(2)-r):min(sz(2), anchorVoxel(2)+r);
    bestScore = -inf;
    bestPt = [];
    bestClearance = NaN;
    for x = xs
        for y = ys
            q = [x y lowZ];
            if ~point_free(occGrid, q)
                continue;
            end
            qMeters = [x y] * res;
            dAnchor = norm(qMeters - anchorMeters);
            score = clearance2D(x,y) - 0.035 * dAnchor;
            if clearance2D(x,y) >= 5 && score > bestScore
                bestScore = score;
                bestPt = q;
                bestClearance = clearance2D(x,y);
            end
        end
    end
    if ~isempty(bestPt)
        pt = bestPt;
        clearance = bestClearance;
        return;
    end
end
end

function tf = candidate_exists(candidates, pt)
tf = false;
for i = 1:numel(candidates)
    if isequal(candidates(i).pt, pt)
        tf = true;
        return;
    end
end
end

function goalCandidates = build_facade_goal_candidates(occGrid, footprints, heights, mapMeta)
res = mapMeta.resolution;
sz = mapMeta.mapSize;
goalAltitudeMeters = get_field_or_default(mapMeta, 'goalAltitudeMeters', 180);
zGoal = min(sz(3) - 1, max(1, round(goalAltitudeMeters / res)));
[~, order] = sort(heights(:), 'descend');
maxBuildings = min(numel(order), 140);
goalCandidates = struct('pt', {}, 'buildingIndex', {}, 'height', {}, ...
    'freeCount', {}, 'goalAltitudeMeters', {});

for oi = 1:maxBuildings
    bIdx = order(oi);
    if heights(bIdx) < goalAltitudeMeters
        continue;
    end
    mask = footprint_mask(footprints{bIdx}, sz, res);
    if nnz(mask) < 2
        continue;
    end
    nearMask = conv2(double(mask), ones(5), 'same') > 0 & ~mask;
    [cx, cy] = find(nearMask);
    if isempty(cx)
        continue;
    end
    xy = footprints{bIdx};
    centroid = mean(xy, 1);
    candMeters = [((cx - 0.5) * res), ((cy - 0.5) * res)];
    chosenIdx = select_facade_direction_samples(candMeters, centroid, 10);
    for kk = 1:numel(chosenIdx)
        k = chosenIdx(kk);
        pt = [cx(k), cy(k), zGoal];
        if point_free(occGrid, pt)
            freeCount = local_free_voxel_count(occGrid, pt, 3);
            if freeCount >= 20
                goalCandidates(end+1) = struct('pt', pt, 'buildingIndex', bIdx, ...
                    'height', heights(bIdx), 'freeCount', freeCount, ...
                    'goalAltitudeMeters', goalAltitudeMeters); %#ok<AGROW>
            end
        end
    end
end
end

function chosenIdx = select_facade_direction_samples(candMeters, centroid, maxPerBuilding)
angles = atan2(candMeters(:,2) - centroid(2), candMeters(:,1) - centroid(1));
bins = linspace(-pi, pi, maxPerBuilding + 1);
chosenIdx = [];
for b = 1:maxPerBuilding
    inBin = find(angles >= bins(b) & angles < bins(b+1));
    if isempty(inBin)
        continue;
    end
    d = sum((candMeters(inBin,:) - centroid).^2, 2);
    [~, rel] = min(d);
    chosenIdx(end+1,1) = inBin(rel); %#ok<AGROW>
end
if isempty(chosenIdx)
    [~, order] = sort(sum((candMeters - centroid).^2, 2), 'ascend');
    chosenIdx = order(1:min(maxPerBuilding, numel(order)));
end
end

function [start, goal, pairInfo] = choose_diagonal_endpoint_pair(occGrid, startCandidates, goalCandidates, mapMeta)
res = mapMeta.resolution;
[L, hasLabels] = free_component_labels(occGrid);
bestScore = -inf;
bestI = 1;
bestJ = 1;
bestDist = NaN;
bestBalance = NaN;

for i = 1:numel(startCandidates)
    s = startCandidates(i).pt;
    sMeters = double(s(1:2)) * res;
    sLabel = 0;
    if hasLabels
        sLabel = L(s(1), s(2), s(3));
    end
    for j = 1:numel(goalCandidates)
        g = goalCandidates(j).pt;
        if hasLabels && sLabel > 0 && L(g(1), g(2), g(3)) ~= sLabel
            continue;
        end
        gMeters = double(g(1:2)) * res;
        dxy = abs(gMeters - sMeters);
        horizontalDist = norm(dxy);
        diagonalBalance = min(dxy) / max(max(dxy), eps);
        heightBonus = 0.35 * min(goalCandidates(j).height, mapMeta.mapSizeMeters(3));
        clearanceBonus = 1.2 * startCandidates(i).clearance;
        spanBonus = 260 * diagonalBalance + 0.35 * horizontalDist;
        if horizontalDist < 0.45 * norm(mapMeta.mapSizeMeters(1:2))
            spanBonus = spanBonus - 280;
        end
        score = spanBonus + heightBonus + clearanceBonus + 0.08 * goalCandidates(j).freeCount;
        if score > bestScore
            bestScore = score;
            bestI = i;
            bestJ = j;
            bestDist = horizontalDist;
            bestBalance = diagonalBalance;
        end
    end
end

if ~isfinite(bestScore)
    for i = 1:numel(startCandidates)
        sMeters = double(startCandidates(i).pt(1:2)) * res;
        for j = 1:numel(goalCandidates)
            gMeters = double(goalCandidates(j).pt(1:2)) * res;
            dxy = abs(gMeters - sMeters);
            horizontalDist = norm(dxy);
            diagonalBalance = min(dxy) / max(max(dxy), eps);
            score = horizontalDist + 220 * diagonalBalance + 0.25 * goalCandidates(j).height;
            if score > bestScore
                bestScore = score;
                bestI = i;
                bestJ = j;
                bestDist = horizontalDist;
                bestBalance = diagonalBalance;
            end
        end
    end
end

start = startCandidates(bestI).pt;
goal = goalCandidates(bestJ).pt;
pairInfo = struct();
pairInfo.startClearance = startCandidates(bestI).clearance;
pairInfo.startAnchorMeters = startCandidates(bestI).anchorMeters;
pairInfo.startAnchorLabel = startCandidates(bestI).label;
pairInfo.targetBuildingIndex = goalCandidates(bestJ).buildingIndex;
pairInfo.targetHeight = goalCandidates(bestJ).height;
pairInfo.goalAltitudeMeters = goalCandidates(bestJ).goalAltitudeMeters;
pairInfo.horizontalDistanceMeters = bestDist;
pairInfo.diagonalBalance = bestBalance;
pairInfo.score = bestScore;
end

function [L, ok] = free_component_labels(occGrid)
ok = false;
L = [];
try
    CC = bwconncomp(~occGrid, 26);
    L = labelmatrix(CC);
    ok = true;
catch
end
end

function D = distance_transform_2d(freeMask, res)
try
    D = bwdist(~freeMask) * res;
catch
    [xObs, yObs] = find(~freeMask);
    D = zeros(size(freeMask));
    if isempty(xObs)
        D(:) = inf;
        return;
    end
    for x = 1:size(freeMask,1)
        for y = 1:size(freeMask,2)
            D(x,y) = min(hypot(x - xObs, y - yObs)) * res;
        end
    end
end
end

function mask = footprint_mask(xy, sz, res)
xCenters = ((1:sz(1)) - 0.5) * res;
yCenters = ((1:sz(2)) - 0.5) * res;
[X, Y] = ndgrid(xCenters, yCenters);
mask = inpolygon(X, Y, xy(:,1), xy(:,2));
end

function [goalOut, status] = ensure_goal_reachable_component(occGrid, start, goal)
goalOut = goal;
status = 'not_available';
try
    CC = bwconncomp(~occGrid, 26);
    L = labelmatrix(CC);
    startLabel = L(start(1), start(2), start(3));
    goalLabel = L(goal(1), goal(2), goal(3));
    if startLabel > 0 && startLabel == goalLabel
        status = 'start_goal_same_26_connected_component';
        return;
    end
    status = 'adjusted_to_start_component_near_goal';
    r = 10;
    xs = max(1, goal(1)-r):min(size(occGrid,1), goal(1)+r);
    ys = max(1, goal(2)-r):min(size(occGrid,2), goal(2)+r);
    zs = max(1, goal(3)-r):min(size(occGrid,3), goal(3)+r);
    best = [];
    bestScore = inf;
    for x = xs
        for y = ys
            for z = zs
                if L(x,y,z) == startLabel
                    score = norm(double([x y z] - goal));
                    if score < bestScore
                        best = [x y z]; %#ok<AGROW>
                        bestScore = score;
                    end
                end
            end
        end
    end
    if ~isempty(best)
        goalOut = best;
    else
        status = 'component_mismatch_no_local_adjustment';
    end
catch
    status = 'bwconncomp_unavailable';
end
end

function n = local_free_voxel_count(occGrid, pt, r)
xs = max(1, pt(1)-r):min(size(occGrid,1), pt(1)+r);
ys = max(1, pt(2)-r):min(size(occGrid,2), pt(2)+r);
zs = max(1, pt(3)-r):min(size(occGrid,3), pt(3)+r);
n = nnz(~occGrid(xs, ys, zs));
end

function tf = point_free(occGrid, pt)
pt = round(pt);
tf = all(pt >= 1) && pt(1) <= size(occGrid,1) && pt(2) <= size(occGrid,2) && ...
    pt(3) <= size(occGrid,3) && ~occGrid(pt(1), pt(2), pt(3));
end

function pt = meters_to_voxel(meters, mapMeta)
pt = max(1, min(mapMeta.mapSize, round(meters ./ mapMeta.resolution)));
end

function meters = voxel_to_meters(pt, mapMeta)
meters = double(pt) .* mapMeta.resolution;
end

function v = get_field_or_default(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
