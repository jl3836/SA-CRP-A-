function pathOut = smooth_and_validate_path_cmp(pathIn, occ, params)
%SMOOTH_AND_VALIDATE_PATH_CMP Lightweight post-processing with strict fallback.
% First removes redundant collinear points, then tries greedy shortcutting.
% Any shortcut must satisfy the same strict line-feasibility checks used by
% Theta* / Hybrid long edges. If a smoothed path violates constraints, the
% routine falls back to a less aggressive variant or the original path.

pathOut = pathIn;
if isempty(pathIn) || size(pathIn,1) < 3
    return;
end

path1 = pathIn(1,:);
for i = 2:size(pathIn,1)-1
    v1 = double(pathIn(i,:) - pathIn(i-1,:));
    v2 = double(pathIn(i+1,:) - pathIn(i,:));
    if norm(v1) < eps || norm(v2) < eps
        continue;
    end
    c = dot(v1, v2) / (norm(v1) * norm(v2));
    if abs(c - 1) > 1e-8
        path1 = [path1; pathIn(i,:)]; %#ok<AGROW>
    end
end
path1 = [path1; pathIn(end,:)];

path2 = path1(1,:);
i = 1;
while i < size(path1,1)
    jBest = i + 1;
    for j = size(path1,1):-1:(i+1)
        if line_is_free_cmp(occ, path1(i,:), path1(j,:), params)
            jBest = j;
            break;
        end
    end
    path2 = [path2; path1(jBest,:)]; %#ok<AGROW>
    i = jBest;
end

if validate_path_constraints_cmp(path2, occ, params)
    pathOut = path2;
elseif validate_path_constraints_cmp(path1, occ, params)
    pathOut = path1;
else
    pathOut = pathIn;
end
end
