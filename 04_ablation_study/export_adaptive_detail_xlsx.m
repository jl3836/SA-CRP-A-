function export_adaptive_detail_xlsx(pathRaw, pathFinal, occ, params, xlsxFile, statsInfo)
%EXPORT_ADAPTIVE_DETAIL_XLSX Export raw-search and final-evaluation path details.
%
% Usage:
%   export_adaptive_detail_xlsx(pathRaw, pathFinal, occ, params, xlsxFile)
%   export_adaptive_detail_xlsx(pathRaw, pathFinal, occ, params, xlsxFile, statsInfo)
%   export_adaptive_detail_xlsx(pathFinal, occ, params, xlsxFile)
%
% Output sheets:
%   1) StaticInfo
%   2) RawSearchPath
%   3) FinalEvalPath

if nargin < 6
    statsInfo = struct();
end

if nargin == 4
    xlsxFile = params;
    params = occ;
    occ = pathFinal;
    pathFinal = pathRaw;
    pathRaw = [];
elseif nargin < 5
    error('export_adaptive_detail_xlsx expects 4, 5, or 6 inputs.');
end

if nargin < 5 || isempty(xlsxFile)
    xlsxFile = 'adaptive_path_parameter_details.xlsx';
end
if isempty(pathRaw)
    pathRaw = pathFinal;
end
if isempty(pathFinal)
    pathFinal = pathRaw;
end
if isempty(pathRaw) || size(pathRaw, 1) < 2
    warning('Path is empty or too short. Skip xlsx export.');
    return;
end

[pathDir, ~, ~] = fileparts(xlsxFile);
if ~isempty(pathDir) && ~exist(pathDir, 'dir')
    mkdir(pathDir);
end

modeNames = get_field_or_default(params, 'stateAugModeNames', {'low','high','init'});
if iscell(modeNames)
    modeNamesText = strjoin(modeNames, ', ');
else
    modeNamesText = char(string(modeNames));
end

staticRows = {
    'Parameter', 'Value';
    'Method', 'SA-CRP-A*';
    'Export note', 'The workbook separates the raw search path from the final path after smoothing and validation.';
    'Detail scope', 'Dynamic rows are recomputed along the selected path and are used for path interpretation, not expanded-node search logs.';
    'step_cost definition', 'step_cost = w_re*(wr*risk + we*energy) + w_s*smoothCost';
    'Map size voxels', mat2str(params.mapSize);
    'Resolution m per voxel', params.resolution;
    'Start voxel', mat2str(params.startPt);
    'Goal voxel', mat2str(params.goalPt);
    'Start meters', mat2str(params.startPtMeters);
    'Goal meters', mat2str(params.goalPtMeters);
    'Neighbor mode', get_field_or_default(params, 'neighborMode', 'N/A');
    'Heuristic weight', get_field_or_default(params, 'heuristicWeight', NaN);
    'w_re', get_field_or_default(params, 'w_re', NaN);
    'w_s', get_field_or_default(params, 'w_s', NaN);
    'lambda_d', get_field_or_default(params, 'lambda_d', NaN);
    'lambda_h', get_field_or_default(params, 'lambda_h', NaN);
    'wrInit', get_field_or_default(params, 'wrInit', NaN);
    'wrLow', get_field_or_default(params, 'wrLow', NaN);
    'wrHigh', get_field_or_default(params, 'wrHigh', NaN);
    'kLogistic', get_field_or_default(params, 'kLogistic', NaN);
    'Cmid', get_field_or_default(params, 'Cmid', NaN);
    'OmegaL', get_field_or_default(params, 'OmegaL', NaN);
    'OmegaH', get_field_or_default(params, 'OmegaH', NaN);
    'TL', get_field_or_default(params, 'TL', NaN);
    'TH', get_field_or_default(params, 'TH', NaN);
    'State augmentation mode count', get_field_or_default(params, 'stateAugModeCount', 3);
    'State augmentation mode names', modeNamesText;
    'State augmentation definition', get_field_or_default(params, 'stateAugStateDefinition', '(voxel, mode), mode in {low, high, init}');
    'clearanceTargetMeters', get_field_or_default(params, 'clearanceTargetMeters', NaN);
    'riskGain', get_field_or_default(params, 'riskGain', NaN);
    'inverseRiskGain', get_field_or_default(params, 'inverseRiskGain', NaN);
    'riskSearchRadiusMeters', get_field_or_default(params, 'riskSearchRadiusMeters', NaN);
    'riskClamp', get_field_or_default(params, 'riskClamp', NaN);
    'winHalfSize', mat2str(get_field_or_default(params, 'winHalfSize', []));
    'alphaC', get_field_or_default(params, 'alphaC', NaN);
    'betaC', get_field_or_default(params, 'betaC', NaN);
    'gammaC', get_field_or_default(params, 'gammaC', NaN);
    'Search relaxation switch count', get_field_or_default(statsInfo, 'searchRelaxationWeightSwitchCount', get_field_or_default(statsInfo, 'searchWeightSwitchCount', NaN));
    'Raw-path reevaluated switch count', get_field_or_default(statsInfo, 'finalPathReevaluatedWeightSwitchCountRaw', get_field_or_default(statsInfo, 'finalPathWeightSwitchCountRaw', NaN));
    'Final-path reevaluated switch count', get_field_or_default(statsInfo, 'finalPathReevaluatedWeightSwitchCountPost', get_field_or_default(statsInfo, 'finalPathWeightSwitchCountPost', NaN))
    };

header = {'Step','CurrentVoxel','NextVoxel','CurrentMeters','NextMeters', ...
    'SegmentLengthMeters','HeightChangeMeters','TurnAngleDegrees','smooth_cost', ...
    'dminMeters','avgDistMeters','risk_raw','energy_raw', ...
    'rho','delta','kappa','complexity', ...
    'wr_logistic','OmegaL','OmegaH','TL','TH','ThresholdState','WeightUpdate', ...
    'wr_final','we_final','step_cost', ...
    'cumRisk','cumEnergy','cumSmooth','cumTotalCost'};

rowsRaw = build_detail_rows(pathRaw, occ, params, header);
rowsFinal = build_detail_rows(pathFinal, occ, params, header);

writecell(staticRows, xlsxFile, 'Sheet', 'StaticInfo', 'Range', 'A1');
writecell([header; rowsRaw], xlsxFile, 'Sheet', 'RawSearchPath', 'Range', 'A1');
writecell([header; rowsFinal], xlsxFile, 'Sheet', 'FinalEvalPath', 'Range', 'A1');
end

function rows = build_detail_rows(path, occ, params, header)
if isempty(path) || size(path, 1) < 2
    rows = cell(0, numel(header));
    return;
end

rows = cell(size(path, 1) - 1, numel(header));
lastWr = get_field_or_default(params, 'wrInit', 0.3);
cumRisk = 0; cumEnergy = 0; cumSmooth = 0; cumTotal = 0;

for i = 2:size(path, 1)
    currentPt = path(i - 1, :);
    nextPt = path(i, :);

    curM = currentPt * params.resolution;
    nxtM = nextPt * params.resolution;
    segLen = params.resolution * norm(double(nextPt - currentPt));
    dh = params.resolution * abs(double(nextPt(3) - currentPt(3)));

    turnDeg = 0;
    if i >= 3
        v1 = double(path(i - 1, :) - path(i - 2, :));
        v2 = double(path(i, :) - path(i - 1, :));
        if norm(v1) > 0 && norm(v2) > 0
            c = dot(v1, v2) / (norm(v1) * norm(v2));
            c = max(-1, min(1, c));
            turnDeg = acosd(c);
        end
    end
    smoothCost = deg2rad(turnDeg)^2;
    energy = params.lambda_d * segLen + params.lambda_h * dh;

    [riskRaw, riskDbg] = local_risk_penalty_cmp(occ, nextPt, params);
    [comp, feat] = local_env_complexity_cmp(occ, nextPt, params);

    wrLog = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
        (1 + exp(-params.kLogistic * (comp - params.Cmid)));

    if wrLog >= params.TH
        stateLabel = 'above_upper_threshold';
        updateLabel = 'switch_to_wrHigh';
    elseif wrLog <= params.TL
        stateLabel = 'below_lower_threshold';
        updateLabel = 'switch_to_wrLow';
    else
        stateLabel = 'inside_hysteresis_band';
        updateLabel = 'keep_lastWr';
    end

    [wrFinal, weFinal] = get_adaptive_weights_cmp(comp, lastWr, params);
    stepCost = params.w_re * (wrFinal * riskRaw + weFinal * energy) + params.w_s * smoothCost;

    cumRisk = cumRisk + riskRaw;
    cumEnergy = cumEnergy + energy;
    cumSmooth = cumSmooth + smoothCost;
    cumTotal = cumTotal + stepCost;

    rows(i - 1, :) = {
        i - 1, mat2str(currentPt), mat2str(nextPt), mat2str(curM), mat2str(nxtM), ...
        segLen, dh, turnDeg, smoothCost, ...
        riskDbg.dmin, riskDbg.avgDist, riskRaw, energy, ...
        feat.rho, feat.delta, feat.kappa, comp, ...
        wrLog, params.OmegaL, params.OmegaH, params.TL, params.TH, stateLabel, updateLabel, ...
        wrFinal, weFinal, stepCost, ...
        cumRisk, cumEnergy, cumSmooth, cumTotal};

    lastWr = wrFinal;
end
end

function v = get_field_or_default(s, name, defaultVal)
if isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
