function params = get_compare_params_ablation_sec64(runMode)
%GET_COMPARE_PARAMS_ABLATION_SEC64 Parameter pack for structural ablation.
% Structural ablation is evaluated on medium density by default.

if nargin < 1 || isempty(runMode)
    runMode = 'full';
end

params = get_compare_params('medium');
params.runMode = lower(runMode);
params.densityLevel = 'medium';

switch lower(params.runMode)
    case 'full'
        params.nMaps = 30;
    case 'debug3'
        params.nMaps = 3;
    otherwise
        params.nMaps = 5;
end

params.methodList = {'full','position_only_hysteresis','single_threshold','no_hysteresis','fixed_weight'};
params.singleThreshold = 0.5 * (params.TL + params.TH);
params.fixedWeightWr = 0.5 * (params.wrLow + params.wrHigh);
params.fixedWeightWe = 1 - params.fixedWeightWr;
% Retained only for legacy wo_normalization compatibility; it is not part of
% the revised main ablation methodList.
params.noNormCompGain = 5e-3;
params.boxplotMetrics = {'avgClearance','totalEvalCost_55','officialRuntime','searchSwitchRelaxationCount','modeConflictCount'};
params.boxplotMetricTitles = {'Average clearance (m)', 'Total evaluation cost (0.50/0.50)', 'Official runtime (s)', 'Search switching count', 'Mode-conflict count'};
end
