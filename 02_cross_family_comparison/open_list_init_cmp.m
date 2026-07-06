function [openList, openCount, inOpen] = open_list_init_cmp(totalStates, startState)
%OPEN_LIST_INIT_CMP Initialize a compact explicit open list.

totalStates = double(totalStates);
capacity = min(max(2048, ceil(totalStates * 0.01)), totalStates);
capacity = max(1, capacity);

openList = zeros(capacity, 1, 'uint32');
openCount = 1;
openList(1) = uint32(startState);

inOpen = false(totalStates, 1);
inOpen(startState) = true;
end
