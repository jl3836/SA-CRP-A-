function params = get_compare_params(densityLevel)
%GET_COMPARE_PARAMS Unified parameters for main manuscript experiments.
%   low / medium / high share the same planner parameters; scene density is
%   controlled only by one scalar, params.mapDensityScalar, which represents
%   the retained proportion of candidate building slots in a unified map
%   generator.

if nargin < 1 || isempty(densityLevel)
    densityLevel = 'medium';
end

densityLevel = lower(char(densityLevel));
params = struct();

%% -------------------------
% Scene size and endpoints
%% -------------------------
params.resolution = 5.0;                  % m / voxel
params.mapSizeMeters = [1000, 1000, 300];
params.mapSize = round(params.mapSizeMeters ./ params.resolution);  % [200 200 60]
params.plotAxesInMeters = true;

params.startPtMeters = [80, 100, 10];
params.goalPtMeters  = [920, 900, 180];
params.startPt = round(params.startPtMeters ./ params.resolution);
params.goalPt  = round(params.goalPtMeters  ./ params.resolution);

params.endpointFreeRadiusMeters = 40.0;
params.endpointFreeRadius = max(2, round(params.endpointFreeRadiusMeters / params.resolution));
params.densityLevel = densityLevel;

%% -------------------------
% Unified slot-based map density representation
%% -------------------------
% The three scene types differ only by one scalar: mapDensityScalar.
% It controls the retained proportion of globally distributed candidate
% building slots. All other geometry settings remain fixed.
switch densityLevel
    case 'low'
        params.mapDensityScalar = 0.4;
    case 'high'
        params.mapDensityScalar = 0.8;
    otherwise  % medium
        params.mapDensityScalar = 0.6;
end
params.slotPitchXM = 58;
params.slotPitchYM = 58;
params.slotJitterM = 10;
params.minBuildingGapM = 6;
params.startGoalKeepoutM = 28;
params.edgeKeepoutM = 22;

params.sharedBuildingWidthRangeM = [25 35];
params.sharedBuildingDepthRangeM = [45 60];
params.sharedBuildingHeightRangeM = [60 200];

params.mapMarginMeters = 25.0;
params.mapMargin = max(3, round(params.mapMarginMeters / params.resolution));
params.mapZBase = 1;

%% -------------------------
% Unified risk preference parameters
%% -------------------------
switch densityLevel
    case 'low'
        params.clearanceTargetMeters = 38.0;
        params.riskGain = 7;
        params.inverseRiskGain = 0.6;
        params.centralGapHalfWidthMeters = 15.0;

    case 'high'
        params.clearanceTargetMeters = 38.0;
        params.riskGain = 7;
        params.inverseRiskGain = 0.60;
        params.centralGapHalfWidthMeters = 15.0;

    otherwise  % medium
        params.clearanceTargetMeters = 38.0;
        params.riskGain = 7.0;
        params.inverseRiskGain = 0.60;
        params.centralGapHalfWidthMeters = 15.0;
end
params.centralGapHalfWidth = max(2, round(params.centralGapHalfWidthMeters / params.resolution));

params.riskSearchRadiusMeters = 35.0;
params.riskSearchRadius = max(2, round(params.riskSearchRadiusMeters / params.resolution));
params.riskClamp = 25.0;
params.epsRisk = 1e-3;

%% -------------------------
% Search parameters
%% -------------------------
params.neighborMode = 26;
params.heuristicWeight = 1.0;
params.maxIterations = 700000;
params.maxStepUp = 1;
params.maxStepDown = 1;
params.maxTurnDeg = 90;

%% -------------------------
% Common cost parameters
%% -------------------------
params.w_re = 0.92;
params.w_s  = 0.08;
params.ws   = params.w_s;

params.lambda_d = 0.68;
params.lambda_h = 0.32;
params.lambda_theta = 0.00;

params.enablePostSmooth = true;
params.lineSampleStep = 0.5;

params.useHardMinObstacleDistance = false;
params.hardMinObstacleDistanceMeters = 0;
params.hardMinObstacleDistanceChoicesMeters = [0 10 15 20];
params.clearanceField = [];

%% -------------------------
% Fixed-weight baseline
%% -------------------------
params.wrFixed = 0.30;
params.weFixed = 0.70;
params.evalWr = params.wrFixed;
params.evalWe = params.weFixed;

%% -------------------------
% Local complexity window
%% -------------------------
params.winHalfSizeMeters = [50, 50, 20];
params.winHalfSize = max(1, round(params.winHalfSizeMeters ./ params.resolution));
params.alphaC = 0.24;
params.betaC  = 0.42;
params.gammaC = 0.34;
params.epsComplexity = 1e-3;
params.maxSenseDist = 45.0;

%% -------------------------
% Logistic + hysteresis
%% -------------------------
params.wrInit = 0.35;

switch densityLevel
    case 'low'
        params.kLogistic = 10.0;
        params.Cmid = 0.19;
        params.wrLow = 0.26;
        params.wrHigh = 0.82;
        params.OmegaL = 0.365;
        params.OmegaH = 0.705;

    case 'high'
        params.kLogistic = 10.0;
        params.Cmid = 0.19;
        params.wrLow = 0.26;
        params.wrHigh = 0.82;
        params.OmegaL = 0.365;
        params.OmegaH = 0.705;

    otherwise  % medium
        params.kLogistic = 10.0;
        params.Cmid = 0.19;
        params.wrLow = 0.26;
        params.wrHigh = 0.82;
        params.OmegaL = 0.365;
        params.OmegaH = 0.705;
end

params.TL = params.OmegaL;
params.TH = params.OmegaH;
params.stateAugModeCount = 3;
params.stateAugModeNames = {'low','high','init'};
params.stateAugInitModeName = 'init';
params.stateAugStateDefinition = '(voxel, mode), mode in {low, high, init}';
params.switchTol = 1e-3;
end
