function [path, ok, stats, paramsUsed] = run_one_method_ablation_sec64(methodName, occ, startPt, goalPt, params)
%RUN_ONE_METHOD_ABLATION_SEC64 Dispatcher for structural ablation variants.
paramsUsed = params;
paramsUsed.complexityModel = 'normalized';

switch lower(methodName)
    case 'full'
        [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, paramsUsed);

    case 'position_only_hysteresis'
        paramsUsed.complexityModel = 'normalized';
        [path, ok, stats] = plan_path_astar_position_only_hysteresis_cmp(occ, startPt, goalPt, paramsUsed);

    case 'wo_normalization'
        paramsUsed.complexityModel = 'no_normalization';
        [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, paramsUsed);

    case 'single_threshold'
        paramsUsed.complexityModel = 'normalized';
        [path, ok, stats] = plan_path_astar_single_threshold_cmp(occ, startPt, goalPt, paramsUsed);

    case 'no_hysteresis'
        paramsUsed.complexityModel = 'normalized';
        [path, ok, stats] = plan_path_astar_no_hysteresis_cmp(occ, startPt, goalPt, paramsUsed);

    case 'fixed_weight'
        paramsUsed.complexityModel = 'normalized';
        paramsUsed.wrFixed = params.fixedWeightWr;
        paramsUsed.weFixed = params.fixedWeightWe;
        paramsUsed.evalWr = paramsUsed.wrFixed;
        paramsUsed.evalWe = paramsUsed.weFixed;
        [path, ok, stats] = plan_path_astar_fixed_cmp(occ, startPt, goalPt, paramsUsed);

    otherwise
        error('Unknown structural ablation method: %s', methodName);
end
end
