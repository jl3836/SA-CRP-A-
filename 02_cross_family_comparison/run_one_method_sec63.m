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


    case 'chomp'
        [path, ok, stats] = plan_path_chomp_cmp(occ, startPt, goalPt, params);

    case 'rrt_star'
        [path, ok, stats] = plan_path_rrt_star_cmp(occ, startPt, goalPt, params);

    case 'aco'
        [path, ok, stats] = plan_path_aco_cmp(occ, startPt, goalPt, params);

    case 'pso'
        [path, ok, stats] = plan_path_pso_cmp(occ, startPt, goalPt, params);

    case 'de'
        [path, ok, stats] = plan_path_de_cmp(occ, startPt, goalPt, params);

    case 'gwo'
        [path, ok, stats] = plan_path_gwo_cmp(occ, startPt, goalPt, params);

    otherwise
        error('Unknown method: %s', methodName);
end
end
