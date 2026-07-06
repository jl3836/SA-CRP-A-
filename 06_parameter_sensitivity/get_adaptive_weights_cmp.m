function [wr, we] = get_adaptive_weights_cmp(comp, lastWr, params)
%GET_ADAPTIVE_WEIGHTS_CMP Logistic + hysteresis in the weight domain.
%
% comp low  -> wrLog near wrLow
% comp high -> wrLog near wrHigh

wrLog = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
    (1 + exp(-params.kLogistic * (comp - params.Cmid)));

if nargin < 2 || isempty(lastWr) || ~isfinite(lastWr)
    lastWr = params.wrInit;
end

highThr = params.TH;
lowThr  = params.TL;

if wrLog >= highThr
    wr = params.wrHigh;
elseif wrLog <= lowThr
    wr = params.wrLow;
else
    wr = lastWr;
end

wr = min(max(wr, params.wrLow), params.wrHigh);
we = 1 - wr;
end
