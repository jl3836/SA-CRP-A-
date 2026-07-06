function params = get_compare_params_sec63(densityLevel, runMode)
%GET_COMPARE_PARAMS_SEC63 Parameter pack for the main A-star-family comparison.
%
% Methods:
%   1) fixed_astar
%   2) weighted_astar
%   3) dynamic_weight_astar
%   4) theta_astar
%   5) esdf_astar
%   6) ara_astar
%   7) SA_CRP_Astar

if nargin < 1 || isempty(densityLevel)
    densityLevel = 'medium';
end
if nargin < 2 || isempty(runMode)
    runMode = 'full';
end

params = get_compare_params(densityLevel);
params.runMode = lower(runMode);

switch lower(params.runMode)
    case 'full'
        params.nMapsPerDensity = 30;
    case 'debug3'
        params.nMapsPerDensity = 3;
    otherwise
        params.nMapsPerDensity = 5;
end

params.methodList = {'fixed_astar','weighted_astar','dynamic_weight_astar', ...
    'theta_astar','esdf_astar','ara_astar','SA_CRP_Astar'};

params.boxplotMetrics = {'avgClearance','totalEvalCost_55','officialRuntime'};
params.boxplotMetricTitles = {'Average clearance (m)', 'Total evaluation cost (0.50/0.50)', 'Official runtime (s)'};
params.failurePenaltyCost = 1e6;

% --- Weighted / Dynamic-weight / Theta* baselines ---
params.weightedHeuristicMultiplier = 1.35;
params.dynamicHeuristicMax = 1.55;
params.thetaWr = params.wrFixed;
params.thetaWe = params.weFixed;

% --- ESDF-A* baseline ---
params.esdfWr = 0.42;
params.esdfWe = 0.58;
params.esdfRiskGain = 6.8;
params.esdfInverseRiskGain = 0.45;

% --- ARA* baseline ---
params.araEpsilonInit = 2.0;
params.araEpsilonStep = 0.25;
params.araEpsilonMin = 1.0;

% --- Single-threshold non-hysteretic baseline (kept for ablation compatibility) ---
params.flWrLow = params.wrLow;
params.flWrMid = 0.55;
params.flWrHigh = params.wrHigh;
params.flC1 = 0.18;
params.flC2 = 0.45;
params.flC3 = 0.72;

% --- Deprecated Hybrid A* baseline parameters (kept for compatibility) ---
% Use 8 heading bins and richer motion primitives to avoid under-representing
% the baseline in 3D urban canyon routing.
params.hybridWr = 0.30;
params.hybridWe = 0.70;
params.hybridNumHeading = 8;
params.hybridTurnPenalty = 0.28;
params.hybridClimbPenalty = 0.16;
params.hybridYawHeuristicPenalty = 1.20;
params.hybridMaxIterations = min(params.maxIterations, 550000);
params.hybridForwardStepSet = [1 2];
params.hybridTurnSet = [-1 0 1];
params.hybridClimbSet = [-1 0 1];
params.hybridUseGoalShot = true;
params.hybridGoalShotMaxDist = 14;
params.hybridAllowDiag = true;

params.lineSampleStep = 0.5;
end
