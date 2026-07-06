function [openList, openCount, inOpen] = open_list_push_unique_cmp(openList, openCount, stateIdx, inOpen, totalStates)
%OPEN_LIST_PUSH_UNIQUE_CMP Push a state into the explicit open list once.

stateIdx = double(stateIdx);
if inOpen(stateIdx)
    return;
end

if openCount == numel(openList)
    growBy = min(max(openCount, 2048), double(totalStates) - openCount);
    if growBy < 1
        growBy = 1;
    end
    openList = [openList; zeros(growBy, 1, 'uint32')]; %#ok<AGROW>
end

openCount = openCount + 1;
openList(openCount) = uint32(stateIdx);
inOpen(stateIdx) = true;
end
