function [wr, we] = get_fl_aw_weights_cmp(comp, params)
%GET_FL_AW_WEIGHTS_CMP Fuzzy-like continuous weight mapping without hysteresis.
%
% This baseline is intentionally memoryless so that the search may switch
% its preference more frequently than SA-CRP-A*.

c = max(0, min(1, comp));
x = [0, params.flC1, params.flC2, params.flC3, 1.0];
y = [params.flWrLow, params.flWrLow, params.flWrMid, params.flWrHigh, params.flWrHigh];
wr = interp1(x, y, c, 'linear');
wr = min(max(wr, params.flWrLow), params.flWrHigh);
we = 1 - wr;
end
