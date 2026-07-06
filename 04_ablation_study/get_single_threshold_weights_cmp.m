function [wr, we] = get_single_threshold_weights_cmp(comp, params)
%GET_SINGLE_THRESHOLD_WEIGHTS_CMP Memoryless two-level switching baseline.
midThr = get_field_or_default_local(params, 'singleThreshold', 0.5 * (params.TL + params.TH));
if comp >= midThr
    wr = params.wrHigh;
else
    wr = params.wrLow;
end
wr = min(max(wr, params.wrLow), params.wrHigh);
we = 1 - wr;
end

function v = get_field_or_default_local(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
