function [path, ok, stats] = plan_path_hybrid_astar_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_HYBRID_ASTAR_CMP Strengthened heading-aware 3D Hybrid A* baseline.
% Compared with the earlier simplified reference, this version uses:
%   - 8 heading bins (cardinal + diagonal)
%   - richer forward step set [1 2]
%   - optional goal-shot connection in open space
% to provide a fairer baseline.
% Long edges (primitive sweep + goal-shot) now reuse the strict line
% feasibility check, and the open frontier is managed by the same explicit
% open-list style used in the other benchmark planners.

path = [];
ok = false;

sz = size(occ);
nHead = params.hybridNumHeading;
numVox = prod(sz);
numStates = numVox * nHead;

stats = struct('expandedNodes',0, 'iterations',0, 'openPeak',0, ...
    'finalCost',NaN, 'searchWeightSwitchCount',0);

if ~point_is_feasible_cmp(occ, startPt, params) || ~point_is_feasible_cmp(occ, goalPt, params)
    warning('Start or goal is occupied.');
    return;
end

headingDirs = get_heading_dirs_8();
turnSet = params.hybridTurnSet;
stepSet = params.hybridForwardStepSet;
climbSet = params.hybridClimbSet;

startHeading = infer_heading_8(startPt, goalPt);
startState = encode_state(startPt, startHeading, sz, nHead);
goalVoxIdx = sub2ind(sz, goalPt(1), goalPt(2), goalPt(3));

% Use double for safety; memory still acceptable for low-only package.
gScore = inf(numStates,1);
fScore = inf(numStates,1);
parent = zeros(numStates,1,'uint32');
closedSet = false(numStates,1);

[openList, openCount, inOpen] = open_list_init_cmp(numStates, startState);
gScore(startState) = 0;
fScore(startState) = heuristic_cost(startPt, startHeading, goalPt, params);

bestGoalState = uint32(0);
bestGoalCost = inf;

while openCount > 0
    stats.iterations = stats.iterations + 1;
    if stats.iterations > params.hybridMaxIterations
        warning('Hybrid A* exceeded maxIterations.');
        return;
    end

    [curState, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen);
    if closedSet(curState)
        continue;
    end
    [curPt, curHeading] = decode_state(curState, sz, nHead);

    curVoxIdx = sub2ind(sz, curPt(1), curPt(2), curPt(3));
    if curVoxIdx == goalVoxIdx
        bestGoalState = uint32(curState);
        bestGoalCost = gScore(curState);
        break;
    end

    % Goal-shot in open space for stronger baseline behavior.
    if params.hybridUseGoalShot
        goalDist = norm(double(goalPt - curPt));
        if goalDist <= params.hybridGoalShotMaxDist && line_is_free_cmp(occ, curPt, goalPt, params)
            tentativeGoalCost = gScore(curState) + direct_edge_cost(curPt, goalPt, params, occ);
            if tentativeGoalCost < bestGoalCost
                bestGoalState = uint32(curState);
                bestGoalCost = tentativeGoalCost;
            end
        end
    end

    closedSet(curState) = true;
    stats.expandedNodes = stats.expandedNodes + 1;

    for it = 1:numel(turnSet)
        newHeading = wrap_heading(curHeading + turnSet(it), nHead);
        dir = headingDirs(newHeading,:);

        for is = 1:numel(stepSet)
            stepLen = stepSet(is);
            dxy = stepLen * double(dir);

            for iz = 1:numel(climbSet)
                dz = climbSet(iz);
                if dz > params.maxStepUp || dz < -params.maxStepDown
                    continue;
                end

                nbrPt = round(curPt + [dxy(1), dxy(2), dz]);
                if any(nbrPt < 1) || nbrPt(1) > sz(1) || nbrPt(2) > sz(2) || nbrPt(3) > sz(3)
                    continue;
                end
                if ~point_is_feasible_cmp(occ, nbrPt, params)
                    continue;
                end
                if ~line_is_free_cmp(occ, curPt, nbrPt, params)
                    continue;
                end

                nbrState = encode_state(nbrPt, newHeading, sz, nHead);
                if closedSet(nbrState)
                    continue;
                end

                [risk, ~] = local_risk_penalty_cmp(occ, nbrPt, params);
                edgeLen = params.resolution * norm(double(nbrPt - curPt));
                dh = params.resolution * abs(double(dz));
                energy = params.lambda_d * edgeLen + params.lambda_h * dh;

                turnPenalty = params.hybridTurnPenalty * abs(turnSet(it));
                climbPenalty = params.hybridClimbPenalty * abs(dz);
                stepCost = params.w_re * (params.hybridWr * risk + params.hybridWe * energy) ...
                    + params.w_s * turnPenalty + climbPenalty;

                tentativeG = gScore(curState) + stepCost;
                if tentativeG < gScore(nbrState)
                    parent(nbrState) = uint32(curState);
                    gScore(nbrState) = tentativeG;
                    fScore(nbrState) = tentativeG + heuristic_cost(nbrPt, newHeading, goalPt, params);
                    [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, nbrState, inOpen, numStates);
                end
            end
        end
    end

    stats.openPeak = max(stats.openPeak, openCount);
end

if bestGoalState ~= 0
    path = reconstruct_hybrid_path(parent, startState, bestGoalState, sz, nHead);
    [bestGoalPt, ~] = decode_state(bestGoalState, sz, nHead);
    if ~isequal(bestGoalPt, goalPt)
        path = [path; goalPt];
    end
    ok = true;
    stats.finalCost = bestGoalCost;
end
end

function h = heuristic_cost(pt, heading, goalPt, params)
xyDist = norm(double(goalPt(1:2) - pt(1:2)));
zDist = abs(double(goalPt(3) - pt(3)));
goalHeading = infer_heading_8(pt, goalPt);
yawMismatch = heading_distance(heading, goalHeading, params.hybridNumHeading);
h = params.resolution * xyDist + params.lambda_h * params.resolution * zDist ...
    + params.hybridYawHeuristicPenalty * yawMismatch;
end

function c = direct_edge_cost(p1, p2, params, occ)
mid = round((double(p1)+double(p2))/2);
[risk, ~] = local_risk_penalty_cmp(occ, mid, params);
edgeLen = params.resolution * norm(double(p2 - p1));
dh = params.resolution * abs(double(p2(3)-p1(3)));
energy = params.lambda_d * edgeLen + params.lambda_h * dh;
c = params.w_re * (params.hybridWr * risk + params.hybridWe * energy);
end

function dirs = get_heading_dirs_8()
dirs = [ ...
    1 0; ...   % E
    1 1; ...   % NE
    0 1; ...   % N
   -1 1; ...   % NW
   -1 0; ...   % W
   -1 -1; ...  % SW
    0 -1; ...  % S
    1 -1];     % SE
end

function stateIdx = encode_state(pt, heading, sz, nHead)
voxIdx = sub2ind(sz, pt(1), pt(2), pt(3));
stateIdx = uint32((heading - 1) * prod(sz) + voxIdx);
end

function [pt, heading] = decode_state(stateIdx, sz, nHead) %#ok<INUSD>
voxIdx = double(mod(double(stateIdx) - 1, prod(sz)) + 1);
heading = floor((double(stateIdx) - 1) / prod(sz)) + 1;
[x, y, z] = ind2sub(sz, voxIdx);
pt = [x, y, z];
end

function path = reconstruct_hybrid_path(parent, startState, goalState, sz, nHead)
seq = double(goalState);
cur = double(goalState);
maxBacktrack = numel(parent);
count = 0;
while cur ~= double(startState)
    count = count + 1;
    if count > maxBacktrack
        error('Hybrid parent backtracking exceeded state count.');
    end
    cur = double(parent(cur));
    if cur == 0
        error('Broken parent chain encountered during Hybrid path reconstruction.');
    end
    seq(end+1,1) = cur; %#ok<AGROW>
end
seq = flipud(seq);

path = zeros(numel(seq), 3);
for i = 1:numel(seq)
    [pt, ~] = decode_state(seq(i), sz, nHead);
    path(i,:) = pt;
end
path = unique(path, 'rows', 'stable');
end

function h = infer_heading_8(p1, p2)
d = double(p2(1:2) - p1(1:2));
if norm(d) < eps
    h = 1;
    return;
end
angles = atan2d(get_heading_dirs_8(:,2), get_heading_dirs_8(:,1));
tgt = atan2d(d(2), d(1));
diffAng = abs(wrapTo180_local(angles - tgt));
[~, h] = min(diffAng);
end

function h = wrap_heading(h, nHead)
h = mod(h - 1, nHead) + 1;
end

function d = heading_distance(h1, h2, nHead)
d = abs(h1 - h2);
d = min(d, nHead - d);
end

function ang = wrapTo180_local(ang)
ang = mod(ang + 180, 360) - 180;
end
