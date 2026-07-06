function rrtParams = get_rrt_star_params_cmp(densityLevel, runMode)
%GET_RRT_STAR_PARAMS_CMP RRT* baseline parameters for the cross-family comparison.

if nargin < 1 || isempty(densityLevel)
    densityLevel = 'medium';
end
if nargin < 2 || isempty(runMode)
    runMode = 'full';
end

densityLevel = lower(char(string(densityLevel)));
runMode = lower(char(string(runMode)));

rrtParams = struct();
rrtParams.rrtWr = 0.42;
rrtParams.rrtWe = 0.58;
rrtParams.rrtStarGoalBias = 0.10;
rrtParams.rrtStarUniformFraction = 0.15;
rrtParams.rrtStarNeighborCap = 80;

switch densityLevel
    case 'low'
        maxIter = 2500;
        stepMeters = 65;
        rewireMeters = 130;
        goalConnectMeters = 90;
        linePadMeters = 170;
        zPadMeters = 100;
        improveIters = 600;
    case 'high'
        maxIter = 5000;
        stepMeters = 45;
        rewireMeters = 105;
        goalConnectMeters = 70;
        linePadMeters = 220;
        zPadMeters = 120;
        improveIters = 1200;
    otherwise
        maxIter = 3500;
        stepMeters = 55;
        rewireMeters = 115;
        goalConnectMeters = 80;
        linePadMeters = 195;
        zPadMeters = 110;
        improveIters = 900;
end

if strcmp(runMode, 'debug3')
    maxIter = max(600, round(0.25 * maxIter));
    improveIters = max(150, round(0.25 * improveIters));
elseif strcmp(runMode, 'quick')
    maxIter = max(1200, round(0.50 * maxIter));
    improveIters = max(300, round(0.50 * improveIters));
end

rrtParams.rrtStarMaxIterations = maxIter;
rrtParams.rrtStarStepMeters = stepMeters;
rrtParams.rrtStarRewireRadiusMeters = rewireMeters;
rrtParams.rrtStarGoalConnectMeters = goalConnectMeters;
rrtParams.rrtStarSampleLinePadMeters = linePadMeters;
rrtParams.rrtStarSampleZPadMeters = zPadMeters;
rrtParams.rrtStarImproveAfterFirstSolutionIters = improveIters;
end
