function ok = validate_path_constraints_cmp(path, occ, params)
%VALIDATE_PATH_CONSTRAINTS_CMP Validate a post-processed path under strict constraints.
% Checks line feasibility (collision/clearance/climb) and turning-angle limits.

if isempty(path) || size(path,1) < 2
    ok = false;
    return;
end
ok = true;

for i = 2:size(path,1)
    p1 = path(i-1,:);
    p2 = path(i,:);
    if ~line_is_free_cmp(occ, p1, p2, params)
        ok = false;
        return;
    end

    if i >= 3
        v1 = double(path(i-1,:) - path(i-2,:));
        v2 = double(path(i,:)   - path(i-1,:));
        if norm(v1) > 0 && norm(v2) > 0
            c = dot(v1, v2) / (norm(v1) * norm(v2));
            c = max(-1, min(1, c));
            turnDeg = acosd(c);
            if turnDeg > params.maxTurnDeg
                ok = false;
                return;
            end
        end
    end
end
end
