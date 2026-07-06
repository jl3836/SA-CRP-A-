function [path, ok, stats] = run_one_sensitivity_sec66(methodName, occ, startPt, goalPt, params)
%RUN_ONE_SENSITIVITY_SEC66 Always dispatch to the latest adaptive planner.
params.sensitivityLabel = lower(methodName);
[path, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params);
end
