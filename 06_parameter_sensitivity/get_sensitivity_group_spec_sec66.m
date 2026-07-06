
function spec = get_sensitivity_group_spec_sec66(groupName)
%GET_SENSITIVITY_GROUP_SPEC_SEC66 Conservative sensitivity spec for 180 m medium target.

if nargin < 1 || isempty(groupName)
    groupName = 'width';
end

groupName = lower(groupName);
spec = struct();
spec.groupName = groupName;
spec.referenceFamily = 'SA_CRP_Astar';
spec.boxplotMetrics = {'avgClearance','totalEvalCost_55','finalPathReevaluatedWeightSwitchCount', ...
    'searchRelaxationWeightSwitchCount','enhancedStatePathModeSwitchCount','officialRuntime','expandedNodes'};
spec.boxplotMetricTitles = {'Average clearance (m)', 'Total evaluation cost (0.50/0.50)', ...
    'Final-path reevaluated weight switch count', 'Search-relaxation weight switch count', ...
    'Enhanced-state path mode switch count', 'Official runtime (s)', 'Expanded nodes'};
spec.curveMetrics = spec.boxplotMetrics;
spec.curveMetricTitles = spec.boxplotMetricTitles;

switch groupName
    case 'width'
        spec.title = 'Parameter sensitivity - hysteresis width';
        spec.filePrefix = 'sec66_sensitivity_width';
        spec.parameterName = 'hysteresis_width';
        spec.referenceMethod = 'width_0_34';
        spec.referenceTag = 'width_0_34';
        spec.methodList = {'width_0_22','width_0_25','width_0_28','width_0_31','width_0_34','width_0_37','width_0_40','width_0_43','width_0_46'};
        spec.parameterValues = [0.22, 0.25, 0.28, 0.31, 0.34, 0.37, 0.40, 0.43, 0.46];
        spec.xLabel = 'Hysteresis width';

    case 'klogistic'
        spec.title = 'Parameter sensitivity - logistic slope';
        spec.filePrefix = 'sec66_sensitivity_klogistic';
        spec.parameterName = 'kLogistic';
        spec.referenceMethod = 'k_10_0';
        spec.referenceTag = 'k_10_0';
        spec.methodList = {'k_6_0','k_7_0','k_8_0','k_9_0','k_10_0','k_11_0','k_12_0','k_13_0','k_14_0'};
        spec.parameterValues = [6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0];
        spec.xLabel = 'kLogistic';

    case 'cmid'
        spec.title = 'Parameter sensitivity - logistic midpoint';
        spec.filePrefix = 'sec66_sensitivity_cmid';
        spec.parameterName = 'Cmid';
        spec.referenceMethod = 'cmid_0_19';
        spec.referenceTag = 'cmid_0_19';
        spec.methodList = {'cmid_0_15','cmid_0_16','cmid_0_17','cmid_0_18','cmid_0_19','cmid_0_20','cmid_0_21','cmid_0_22','cmid_0_23'};
        spec.parameterValues = [0.15, 0.16, 0.17, 0.18, 0.19, 0.20, 0.21, 0.22, 0.23];
        spec.xLabel = 'Cmid';

    otherwise
        error('Unknown sensitivity group: %s', groupName);
end
end
