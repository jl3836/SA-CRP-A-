function params = get_compare_params_cross_family(densityLevel, runMode, stochasticBudgetMode)
%GET_COMPARE_PARAMS_CROSS_FAMILY Parameter pack for cross-family benchmark.
% Tuned strong-baseline preset for CHOMP, ACO, PSO, DE, and GWO.
% Optional stochasticBudgetMode: 'normal' | 'full_budget_for_quick_maps'.

if nargin < 1 || isempty(densityLevel)
    densityLevel = 'medium';
end
if nargin < 2 || isempty(runMode)
    runMode = 'full';
end
if nargin < 3 || isempty(stochasticBudgetMode)
    stochasticBudgetMode = 'normal';
end

densityLevel = lower(densityLevel);
runMode = lower(runMode);
stochasticBudgetMode = lower(stochasticBudgetMode);
validStochasticBudgetModes = {'normal', 'full_budget_for_quick_maps'};
if ~any(strcmp(stochasticBudgetMode, validStochasticBudgetModes))
    error('Unknown stochasticBudgetMode: %s', stochasticBudgetMode);
end

params = get_compare_params(densityLevel);
params.runMode = runMode;
params.stochasticBudgetMode = stochasticBudgetMode;  % 'normal' | 'full_budget_for_quick_maps'

switch runMode
    case 'full'
        params.nMapsPerDensity = 30;
    case 'debug3'
        params.nMapsPerDensity = 3;
    otherwise
        params.nMapsPerDensity = 5;
end

params.methodList = {'SA_CRP_Astar','chomp','rrt_star','aco','pso','de','gwo'};
params.boxplotMetrics = {'avgClearance','totalEvalCost_55','officialRuntime'};
params.boxplotMetricTitles = {'Average clearance (m)', 'Total evaluation cost (0.50/0.50)', 'Official runtime (s)'};
params.failurePenaltyCost = 1e6;

% Shared line-evaluation weights for non-A* cross-family baselines.
% CHOMP uses Theta* for warm-start initialization, so thetaWr/thetaWe must
% also be present here even though Theta* is not part of the method list.
params.thetaWr = params.wrFixed;
params.thetaWe = params.weFixed;
params.chompWr = 0.45; params.chompWe = 0.55;
rrtParams = get_rrt_star_params_cmp(densityLevel, runMode);
rrtParamNames = fieldnames(rrtParams);
for iRrtParam = 1:numel(rrtParamNames)
    params.(rrtParamNames{iRrtParam}) = rrtParams.(rrtParamNames{iRrtParam});
end
params.acoWr = 0.42; params.acoWe = 0.58;
params.psoWr = 0.42; params.psoWe = 0.58;
params.deWr = 0.42; params.deWe = 0.58;
params.gwoWr = 0.42; params.gwoWe = 0.58;

% Shared roadmap corridor extents.
params.crossRoadmapLinePadMeters = 150;
params.crossRoadmapZPadMeters = 90;
params.crossRoadmapMinNodes = 120;
params.crossRoadmapGoalBias = 0.22;
params.crossRoadmapUniformFraction = 0.18;
params.crossRoadmapK = 12;
params.crossRoadmapMaxEdgeLenMeters = 180;
params.crossRoadmapSampleCount = 220;

% Density / mode scaling.
[acoSamp, acoK, acoEdge, acoLinePad, acoZPad, acoGoalBias, acoUniform] = tuned_aco_roadmap(densityLevel, runMode);
[chompCtrlStep, chompMaxIters, chompSmoothW, chompObsW, chompStepSize, chompSafety, chompTol] = tuned_chomp(densityLevel, runMode, params.clearanceTargetMeters);
[acoAnts, acoIters, acoAlpha, acoBeta, acoRho, acoQ, acoElite, acoGoalW, acoStepFactor] = tuned_aco_search(densityLevel, runMode);

% CHOMP-style optimizer.
params.chompInitMethod = 'theta_astar';
params.chompControlStepMeters = chompCtrlStep;
params.chompMaxIters = chompMaxIters;
params.chompSmoothWeight = chompSmoothW;
params.chompObsWeight = chompObsW;
params.chompStepSize = chompStepSize;
params.chompSafetyDistMeters = chompSafety;
params.chompEarlyStopTol = chompTol;

% ACO roadmap + search.
params.acoRoadmapSampleCount = acoSamp;
params.acoRoadmapK = acoK;
params.acoRoadmapMaxEdgeLenMeters = acoEdge;
params.acoRoadmapLinePadMeters = acoLinePad;
params.acoRoadmapZPadMeters = acoZPad;
params.acoRoadmapGoalBias = acoGoalBias;
params.acoRoadmapUniformFraction = acoUniform;
params.acoAlpha = acoAlpha;
params.acoBeta = acoBeta;
params.acoEvaporation = acoRho;
params.acoQ = acoQ;
params.acoEliteBoost = acoElite;
params.acoMaxStepsFactor = acoStepFactor;
params.acoGoalHeuristicWeight = acoGoalW;
params.acoNumAnts = acoAnts;
params.acoNumIters = acoIters;

% Shared stochastic waypoint optimizer settings. These are cross-family
% baseline parameters only; proposed and A* family planners do not use them.
% ACO, PSO, DE, and GWO are evaluated as stochastic baselines.
% stochasticRandomRuns applies to all four methods in full cross-family runs.
[stochK, stochPop, stochIter, stochRuns] = tuned_stochastic_optimizer(densityLevel, runMode);
if strcmp(runMode, 'quick') && strcmp(params.stochasticBudgetMode, 'full_budget_for_quick_maps')
    stochPop = 30;
    stochIter = 40;
    stochRuns = 5;
end
params.stochasticNumWaypoints = stochK;
params.stochasticPopulationSize = stochPop;
params.stochasticMaxIterations = stochIter;
params.stochasticRandomRuns = stochRuns;
params.stochasticWaypointJitterMeters = 90;
params.stochasticInfeasiblePenalty = 0.20 * params.failurePenaltyCost;
params.stochasticPointPenalty = 0.05 * params.failurePenaltyCost;
params.stochasticTurnPenalty = 0.004;
params.stochasticDE_F = 0.70;
params.stochasticDE_CR = 0.85;
params.stochasticPSO_Inertia = 0.68;
params.stochasticPSO_Cognitive = 1.45;
params.stochasticPSO_Social = 1.45;

params.lineSampleStep = 0.5;
params.crossFamilyPreset = 'strong_tuned_v1';
end

function [numWaypoints, popSize, maxIters, randomRuns] = tuned_stochastic_optimizer(densityLevel, runMode)
switch densityLevel
    case 'low'
        numWaypoints = 4;
    case 'high'
        numWaypoints = 6;
    otherwise
        numWaypoints = 5;
end
switch runMode
    case 'full'
        popSize = 30;
        maxIters = 40;
        randomRuns = 10;
    case 'debug3'
        popSize = 20;
        maxIters = 20;
        randomRuns = 3;
    otherwise
        popSize = 25;
        maxIters = 30;
        randomRuns = 5;
end
end

function [samp, kNbr, edgeLen, linePad, zPad, goalBias, uniformFrac] = tuned_aco_roadmap(densityLevel, runMode)
linePad = 160; zPad = 95; goalBias = 0.20; uniformFrac = 0.22;
switch densityLevel
    case 'low'
        samp = 320; kNbr = 14; edgeLen = 205;
    case 'high'
        samp = 520; kNbr = 18; edgeLen = 150; linePad = 175; zPad = 105; goalBias = 0.24; uniformFrac = 0.18;
    otherwise
        samp = 420; kNbr = 16; edgeLen = 175; linePad = 165; zPad = 100;
end
switch runMode
    case 'full'
        samp = round(1.55 * samp);
        kNbr = max(kNbr, kNbr + 2);
    case 'debug3'
        samp = max(130, round(0.45 * samp));
        kNbr = max(9, kNbr - 3);
    otherwise
end
end

function [ctrlStep, maxIters, smoothW, obsW, stepSz, safetyDist, tol] = tuned_chomp(densityLevel, runMode, clearanceTarget)
ctrlStep = 8;
tol = 0.010;
switch densityLevel
    case 'low'
        maxIters = 180; smoothW = 0.18; obsW = 2.00; stepSz = 0.11; safetyDist = max(18.0, 0.55 * clearanceTarget);
    case 'high'
        maxIters = 300; smoothW = 0.12; obsW = 3.10; stepSz = 0.055; safetyDist = max(24.0, 0.70 * clearanceTarget);
    otherwise
        maxIters = 240; smoothW = 0.15; obsW = 2.55; stepSz = 0.075; safetyDist = max(21.0, 0.62 * clearanceTarget);
end
switch runMode
    case 'full'
        maxIters = round(1.35 * maxIters);
    case 'debug3'
        maxIters = max(80, round(0.45 * maxIters));
        stepSz = 1.15 * stepSz;
        tol = 0.018;
    otherwise
end
end

function [numAnts, numIters, alpha, beta, rho, Q, elite, goalW, maxStepsFactor] = tuned_aco_search(densityLevel, runMode)
alpha = 1.1; beta = 4.2; rho = 0.18; Q = 3.2; elite = 2.8; goalW = 0.75; maxStepsFactor = 3.0;
switch densityLevel
    case 'low'
        numAnts = 26; numIters = 60;
    case 'high'
        numAnts = 40; numIters = 100; beta = 4.6; rho = 0.15; elite = 3.2; goalW = 0.82; maxStepsFactor = 3.3;
    otherwise
        numAnts = 32; numIters = 80; beta = 4.4; rho = 0.16; elite = 3.0; goalW = 0.78; maxStepsFactor = 3.15;
end
switch runMode
    case 'full'
        numAnts = round(1.45 * numAnts);
        numIters = round(1.40 * numIters);
    case 'debug3'
        numAnts = max(12, round(0.50 * numAnts));
        numIters = max(20, round(0.45 * numIters));
    otherwise
end
end
