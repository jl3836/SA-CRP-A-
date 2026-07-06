function [path, ok, stats] = plan_path_pso_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_PSO_CMP PSO waypoint optimizer baseline.
[path, ok, stats] = plan_path_stochastic_waypoint_cmp('pso', occ, startPt, goalPt, params);
end
