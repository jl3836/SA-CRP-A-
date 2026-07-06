function [path, ok, stats] = plan_path_gwo_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_GWO_CMP Grey-wolf-optimizer waypoint baseline.
[path, ok, stats] = plan_path_stochastic_waypoint_cmp('gwo', occ, startPt, goalPt, params);
end
