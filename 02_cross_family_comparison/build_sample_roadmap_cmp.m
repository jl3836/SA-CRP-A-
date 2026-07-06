function roadmap = build_sample_roadmap_cmp(occ, startPt, goalPt, params, modeTag)
%BUILD_SAMPLE_ROADMAP_CMP Build a lightweight sampled roadmap for cross-family baselines.
% The implementation is intentionally compact and engineering-oriented.

if nargin < 5
    modeTag = 'generic';
end

roadmap = struct('nodes', [], 'neighbors', {{}}, 'costs', {{}}, 'goalIdx', 2, ...
    'modeTag', modeTag, 'sampleCount', 0, 'edgeCount', 0);

sampleCount = get_mode_param(params, modeTag, 'RoadmapSampleCount', 'crossRoadmapSampleCount', 120);
kNbr = get_mode_param(params, modeTag, 'RoadmapK', 'crossRoadmapK', 10);
maxEdgeLenVox = max(2, round(get_mode_param(params, modeTag, 'RoadmapMaxEdgeLenMeters', 'crossRoadmapMaxEdgeLenMeters', 180) / params.resolution));
linePadVox = max(2, round(get_mode_param(params, modeTag, 'RoadmapLinePadMeters', 'crossRoadmapLinePadMeters', 140) / params.resolution));
zPadVox = max(1, round(get_mode_param(params, modeTag, 'RoadmapZPadMeters', 'crossRoadmapZPadMeters', 80) / params.resolution));
uniformFrac = min(max(get_mode_param(params, modeTag, 'RoadmapUniformFraction', 'crossRoadmapUniformFraction', 0.22), 0), 0.9);
goalBias = min(max(get_mode_param(params, modeTag, 'RoadmapGoalBias', 'crossRoadmapGoalBias', 0.18), 0), 0.8);

sz = size(occ);
lineMin = max(min(startPt, goalPt) - [linePadVox linePadVox zPadVox], [1 1 1]);
lineMax = min(max(startPt, goalPt) + [linePadVox linePadVox zPadVox], sz);

samples = zeros(sampleCount, 3);
nAdded = 0;
tries = 0;
maxTries = max(500, 30 * sampleCount);
while nAdded < sampleCount && tries < maxTries
    tries = tries + 1;
    r = rand();
    if r < goalBias
        t = rand();
        center = double(startPt) + t * double(goalPt - startPt);
        noise = [randn() * 0.28 * linePadVox, randn() * 0.28 * linePadVox, randn() * 0.20 * zPadVox];
        pt = round(center + noise);
    elseif r < goalBias + uniformFrac
        pt = [randi([1 sz(1)]), randi([1 sz(2)]), randi([1 sz(3)])];
    else
        pt = [randi([lineMin(1) lineMax(1)]), randi([lineMin(2) lineMax(2)]), randi([lineMin(3) lineMax(3)])];
    end
    pt = min(max(pt, [1 1 1]), sz);
    if ~point_is_feasible_cmp(occ, pt, params)
        continue;
    end
    if nAdded > 0
        if any(all(samples(1:nAdded,:) == pt, 2))
            continue;
        end
    end
    nAdded = nAdded + 1;
    samples(nAdded,:) = pt;
end
samples = samples(1:nAdded,:);

nodes = unique([startPt; goalPt; samples], 'rows', 'stable');
N = size(nodes, 1);
if N < 2
    return;
end

neighbors = cell(N, 1);
costs = cell(N, 1);
edgeCount = 0;

for i = 1:N
    diffs = double(nodes) - double(nodes(i,:));
    dist2 = sum(diffs.^2, 2);
    dist2(i) = inf;
    [~, order] = sort(dist2, 'ascend');
    added = 0;
    for jj = 1:numel(order)
        j = order(jj);
        if isinf(dist2(j))
            break;
        end
        dvox = sqrt(dist2(j));
        if dvox > maxEdgeLenVox
            if added >= max(3, ceil(0.5 * kNbr))
                break;
            else
                continue;
            end
        end
        if ~line_is_free_cmp(occ, nodes(i,:), nodes(j,:), params)
            continue;
        end
        if ~any(neighbors{i} == j)
            edgeCost = estimate_graph_edge_cost(nodes, i, j, occ, params, modeTag);
            neighbors{i}(end+1) = j; %#ok<AGROW>
            costs{i}(end+1) = edgeCost; %#ok<AGROW>
            neighbors{j}(end+1) = i; %#ok<AGROW>
            costs{j}(end+1) = edgeCost; %#ok<AGROW>
            edgeCount = edgeCount + 1;
            added = added + 1;
        end
        if added >= kNbr
            break;
        end
    end
end

% Ensure start and goal are connected if line-of-sight exists.
if isempty(neighbors{1}) || isempty(neighbors{2})
    if line_is_free_cmp(occ, startPt, goalPt, params)
        directCost = estimate_graph_edge_cost(nodes, 1, 2, occ, params, modeTag);
        neighbors{1}(end+1) = 2;
        costs{1}(end+1) = directCost;
        neighbors{2}(end+1) = 1;
        costs{2}(end+1) = directCost;
        edgeCount = edgeCount + 1;
    end
end

roadmap.nodes = nodes;
roadmap.neighbors = neighbors;
roadmap.costs = costs;
roadmap.goalIdx = 2;
roadmap.modeTag = modeTag;
roadmap.sampleCount = N - 2;
roadmap.edgeCount = edgeCount;
end

function edgeCost = estimate_graph_edge_cost(nodes, i, j, occ, params, modeTag)
fromPt = nodes(i,:);
toPt = nodes(j,:);
switch lower(modeTag)
    case 'aco'
        wr = get_field_or(params, 'acoWr', params.wrFixed);
        we = get_field_or(params, 'acoWe', params.weFixed);
    otherwise
        wr = params.wrFixed;
        we = params.weFixed;
end
[edgeCost, ~] = step_cost_line_cmp(occ, [], fromPt, toPt, params, wr, we);
end

function v = get_field_or(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function v = get_mode_param(params, modeTag, suffixName, fallbackName, defaultVal)
prefix = mode_prefix(modeTag);
fieldName = [prefix suffixName];
if isfield(params, fieldName)
    v = params.(fieldName);
elseif isfield(params, fallbackName)
    v = params.(fallbackName);
else
    v = defaultVal;
end
end

function pfx = mode_prefix(modeTag)
switch lower(modeTag)
    case 'aco'
        pfx = 'aco';
    otherwise
        pfx = 'cross';
end
end
