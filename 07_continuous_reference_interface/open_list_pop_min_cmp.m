function [stateIdx, openList, openCount, inOpen] = open_list_pop_min_cmp(openList, openCount, fScore, inOpen)
%OPEN_LIST_POP_MIN_CMP Pop the active state with minimum fScore.

active = double(openList(1:openCount));
[~, rel] = min(fScore(active));
stateIdx = double(active(rel));

openList(rel) = openList(openCount);
openCount = openCount - 1;
inOpen(stateIdx) = false;
end
