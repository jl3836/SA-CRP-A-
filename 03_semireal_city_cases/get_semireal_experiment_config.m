function config = get_semireal_experiment_config()
%GET_SEMIREAL_EXPERIMENT_CONFIG Shared protocol for semireal city experiments.

sceneIds = ["lujiazui", "shenzhen_oct", "suzhou_jinji_west"];
sceneNames = ["Lujiazui", "Shenzhen OCT", "Suzhou Jinji Lake West"];

% methodIds are canonical IDs used in final tables. sourceMethodIds are the
% IDs expected by the existing per-method planners.
methodIds = ["SA_CRP_Astar", "ara_star", "chomp", "aco", "gwo"];
sourceMethodIds = ["SA_CRP_Astar", "ara_astar", "chomp", "aco", "gwo"];
methodNames = ["SA-CRP-A*", "ARA*", "CHOMP", "ACO", "GWO"];
methodRunCounts = [1, 1, 1, 10, 10];

runsPerMethod = struct();
for i = 1:numel(methodIds)
    runsPerMethod.(char(methodIds(i))) = methodRunCounts(i);
    runsPerMethod.(char(sourceMethodIds(i))) = methodRunCounts(i);
end

config = struct();
config.sceneIds = sceneIds;
config.sceneNames = sceneNames;
config.methodIds = methodIds;
config.sourceMethodIds = sourceMethodIds;
config.methodNames = methodNames;
config.runsPerMethod = runsPerMethod;
config.methodRunCounts = methodRunCounts;

config.expectedScenes = numel(sceneIds);
config.expectedMethods = methodNames;
config.expectedRunLevelRows = numel(sceneIds) * sum(methodRunCounts);
config.expectedSceneMethodRows = numel(sceneIds) * numel(methodIds);
config.expectedAcrossSceneRows = numel(methodIds);

config.singleRunMethodNames = methodNames(methodRunCounts == 1);
config.repeatedRunMethodNames = methodNames(methodRunCounts > 1);
config.protocolMessage = ['Current semi-realistic urban-case results follow the cleaned protocol: ' ...
    'SA-CRP-A*, ARA*, and CHOMP are evaluated once per scene; ' ...
    'ACO and GWO are evaluated 10 times per scene; expected run-level rows = 69.'];
end
