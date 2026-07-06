%% =========================
% get_neighbor_moves_26.m
%% =========================
function moves = get_neighbor_moves_26()
[vx, vy, vz] = ndgrid(-1:1, -1:1, -1:1);
moves = [vx(:), vy(:), vz(:)];
moves(all(moves == 0, 2), :) = [];
end