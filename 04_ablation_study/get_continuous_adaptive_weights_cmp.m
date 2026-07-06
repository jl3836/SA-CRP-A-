function [wr, we] = get_continuous_adaptive_weights_cmp(comp, params)
%GET_CONTINUOUS_ADAPTIVE_WEIGHTS_CMP Memoryless continuous logistic baseline.
wr = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
    (1 + exp(-params.kLogistic * (comp - params.Cmid)));
wr = min(max(wr, params.wrLow), params.wrHigh);
we = 1 - wr;
end
