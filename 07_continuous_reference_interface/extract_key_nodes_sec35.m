function keyPath = extract_key_nodes_sec35(finalPath, cfg, resolution)
%EXTRACT_KEY_NODES_SEC35 Extract key nodes from a final polyline path.
% Keep start/end, obvious turns, and periodically spaced nodes to avoid
% over-collapsing nearly straight paths in sparse scenes.

if nargin < 3 || isempty(resolution)
    resolution = 1.0;
end

if isempty(finalPath) || size(finalPath,1) <= 2
    keyPath = finalPath;
    return;
end

N = size(finalPath,1);
keep = false(N,1);
keep(1) = true;
keep(end) = true;
turnKeepDeg = cfg.turnKeepDeg;
keepSpacingVoxel = max(1, cfg.keepSpacingMeters / max(resolution, eps));
lastKeep = 1;
accDist = 0;

for i = 2:N-1
    vPrev = double(finalPath(i,:) - finalPath(i-1,:));
    vNext = double(finalPath(i+1,:) - finalPath(i,:));
    stepLen = norm(vPrev);
    accDist = accDist + stepLen;

    keepTurn = false;
    if norm(vPrev) >= eps && norm(vNext) >= eps
        c = dot(vPrev, vNext) / (norm(vPrev) * norm(vNext));
        c = max(-1, min(1, c));
        ang = acosd(c);
        keepTurn = (ang > turnKeepDeg);
    end

    keepSpacing = accDist >= keepSpacingVoxel;
    if keepTurn || keepSpacing
        keep(i) = true;
        lastKeep = i; %#ok<NASGU>
        accDist = 0;
    end
end

keyPath = finalPath(keep,:);
keyPath = remove_duplicate_rows_local(keyPath);

% Ensure enough key nodes for low-density or almost straight paths.
minCount = min(max(2, cfg.minKeyNodeCount), N);
if size(keyPath,1) < minCount
    if N <= minCount
        keyPath = finalPath;
    else
        idx = unique(round(linspace(1, N, minCount)));
        keyPath = finalPath(idx,:);
    end
end

% Always preserve original order and remove accidental duplicates again.
keyPath = remove_duplicate_rows_local(keyPath);
if size(keyPath,1) < 2
    keyPath = [finalPath(1,:); finalPath(end,:)];
end
end

function A = remove_duplicate_rows_local(A)
if isempty(A) || size(A,1) < 2
    return;
end
mask = [true; any(diff(A,1,1) ~= 0, 2)];
A = A(mask,:);
end
