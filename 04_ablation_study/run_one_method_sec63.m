function [path, ok, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, params)
%RUN_ONE_METHOD_SEC63 Dispatch a planner for the main A-star-family comparison.

switch char(methodName)
    case 'fixed_astar'
        [path, ok, stats] = plan_path_astar_fixed_cmp(occ, startPt, goalPt, params);

    case 'SA_CRP_Astar'
        [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params);

    case 'weighted_astar'
        [path, ok, stats] = plan_path_astar_weighted_cmp(occ, startPt, goalPt, params);

    case 'dynamic_weight_astar'
        [path, ok, stats] = plan_path_astar_dynamic_weight_cmp(occ, startPt, goalPt, params);

    case 'theta_astar'
        [path, ok, stats] = plan_path_theta_astar_cmp(occ, startPt, goalPt, params);

    case 'esdf_astar'
        [path, ok, stats] = plan_path_astar_esdf_cmp(occ, startPt, goalPt, params);

    case 'ara_astar'
        [path, ok, stats] = plan_path_astar_ara_cmp(occ, startPt, goalPt, params);

    case 'fl_aw_astar'
        [path, ok, stats] = plan_path_astar_flaw_cmp(occ, startPt, goalPt, params);

    case 'full'
        [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params);

    case 'wo_normalization'
        params.complexityModel = 'no_normalization';
        [path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params);

    case 'single_threshold'
        [path, ok, stats] = plan_path_astar_single_threshold_cmp(occ, startPt, goalPt, params);

    case 'no_hysteresis'
        [path, ok, stats] = plan_path_astar_no_hysteresis_cmp(occ, startPt, goalPt, params);

    case 'fixed_weight'
        params.wrFixed = 0.5 * (params.wrLow + params.wrHigh);
        params.weFixed = 1 - params.wrFixed;
        [path, ok, stats] = plan_path_astar_fixed_cmp(occ, startPt, goalPt, params);

    otherwise
        error('Unknown method: %s', methodName);
end
end
