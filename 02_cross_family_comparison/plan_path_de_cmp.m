function [path, ok, stats] = plan_path_de_cmp(occ, startPt, goalPt, params)
%PLAN_PATH_DE_CMP Differential-evolution waypoint optimizer baseline.
[path, ok, stats] = plan_path_stochastic_waypoint_cmp('de', occ, startPt, goalPt, params);
end
