%% =========================
% reconstruct_path.m
%% =========================
function path = reconstruct_path(parent, startIdx, goalIdx, sz)
seq = double(goalIdx);
cur = double(goalIdx);
maxBacktrack = numel(parent);
count = 0;
while cur ~= double(startIdx)
    count = count + 1;
    if count > maxBacktrack
        error('Parent backtracking exceeded node count.');
    end
    cur = double(parent(cur));
    if cur == 0
        error('Broken parent chain encountered during path reconstruction.');
    end
    seq(end+1,1) = cur; %#ok<AGROW>
end
seq = flipud(seq);
[x, y, z] = ind2sub(sz, seq);
path = [x(:), y(:), z(:)];
end