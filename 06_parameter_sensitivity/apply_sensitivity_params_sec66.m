function params = apply_sensitivity_params_sec66(params, groupName, methodName)
%APPLY_SENSITIVITY_PARAMS_SEC66 Apply one-factor parameter sweep setting.

if nargin < 2 || isempty(groupName)
    groupName = 'width';
end
if nargin < 3 || isempty(methodName)
    error('methodName is required.');
end

groupName = lower(groupName);
methodName = lower(methodName);

params.sensitivityGroup = groupName;
params.sensitivityMethod = methodName;
params.sensitivityFamily = 'SA_CRP_Astar';
params.sensitivityLabel = methodName;

if ~isfield(params, 'TL_default') || isempty(params.TL_default)
    params.TL_default = params.TL;
end
if ~isfield(params, 'TH_default') || isempty(params.TH_default)
    params.TH_default = params.TH;
end
if ~isfield(params, 'kLogistic_default') || isempty(params.kLogistic_default)
    params.kLogistic_default = params.kLogistic;
end
if ~isfield(params, 'Cmid_default') || isempty(params.Cmid_default)
    params.Cmid_default = params.Cmid;
end

params.TL = params.TL_default;
params.TH = params.TH_default;
params.kLogistic = params.kLogistic_default;
params.Cmid = params.Cmid_default;

switch groupName
    case 'width'
        widthVal = parse_width_suffix_local(methodName, 'width_');
        mid = 0.5 * (params.TL_default + params.TH_default);
        params.TL = mid - 0.5 * widthVal;
        params.TH = mid + 0.5 * widthVal;
        margin = 0.02;
        params.TL = max(params.wrLow + margin, params.TL);
        params.TH = min(params.wrHigh - margin, params.TH);
        if params.TL >= params.TH
            error('Invalid hysteresis width after clipping for %s.', methodName);
        end
        params.sensitivityValue = widthVal;

    case 'klogistic'
        kVal = parse_numeric_suffix_local(methodName, 'k_');
        params.kLogistic = kVal;
        params.sensitivityValue = kVal;

    case 'cmid'
        cVal = parse_numeric_suffix_local(methodName, 'cmid_');
        params.Cmid = cVal;
        params.sensitivityValue = cVal;

    otherwise
        error('Unknown sensitivity group: %s', groupName);
end
end

function v = parse_width_suffix_local(methodName, prefix)
raw = erase(methodName, prefix);
if contains(raw, '_')
    raw2 = strrep(raw, '_', '.');
    v = str2double(raw2);
else
    v = str2double(raw) / 1000;
end
if ~isfinite(v)
    error('Failed to parse width value from methodName=%s', methodName);
end
end

function v = parse_numeric_suffix_local(methodName, prefix)
raw = erase(methodName, prefix);
raw = strrep(raw, '_', '.');
v = str2double(raw);
if ~isfinite(v)
    error('Failed to parse numeric value from methodName=%s', methodName);
end
end
