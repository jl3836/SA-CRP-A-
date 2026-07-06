function [nodePath, ok, stats] = find_path_in_graph_astar_cmp(roadmap, goalPt)
%FIND_PATH_IN_GRAPH_ASTAR_CMP A* search on a roadmap graph.

nodes = roadmap.nodes;
neighbors = roadmap.neighbors;
costs = roadmap.costs;
N = size(nodes,1);
nodePath = [];
ok = false;
stats = struct('expandedNodes',0,'iterations',0,'openPeak',0,'finalCost',NaN);
if N < 2
    return;
end
startIdx = 1;
goalIdx = roadmap.goalIdx;

g = inf(N,1);
f = inf(N,1);
parent = zeros(N,1,'uint32');
closed = false(N,1);
[openList, openCount, inOpen] = open_list_init_cmp(N, startIdx);
g(startIdx) = 0;
f(startIdx) = norm(double(nodes(goalIdx,:) - nodes(startIdx,:)));

while openCount > 0
    stats.iterations = stats.iterations + 1;
    [curIdx, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, f, inOpen);
    if closed(curIdx)
        continue;
    end
    if curIdx == goalIdx
        nodePath = reconstruct_graph_path(parent, startIdx, goalIdx);
        ok = true;
        stats.finalCost = g(goalIdx);
        return;
    end
    closed(curIdx) = true;
    stats.expandedNodes = stats.expandedNodes + 1;
    nbr = neighbors{curIdx};
    cst = costs{curIdx};
    for k = 1:numel(nbr)
        nidx = nbr(k);
        if closed(nidx)
            continue;
        end
        tentative = g(curIdx) + cst(k);
        if tentative < g(nidx)
            g(nidx) = tentative;
            parent(nidx) = uint32(curIdx);
            h = norm(double(goalPt - nodes(nidx,:)));
            f(nidx) = tentative + h;
            [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nidx, inOpen, N);
        end
    end
    stats.openPeak = max(stats.openPeak, openCount);
end
end

function path = reconstruct_graph_path(parent, startIdx, goalIdx)
if goalIdx == 0
    path = [];
    return;
end
cur = goalIdx;
path = cur;
while cur ~= startIdx
    cur = double(parent(cur));
    if cur <= 0
        path = [];
        return;
    end
    path = [cur; path]; %#ok<AGROW>
end
end
