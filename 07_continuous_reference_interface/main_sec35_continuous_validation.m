clc; clear; close all;
set(0, 'DefaultFigureVisible', 'off');
% Discrete-to-continuous reference-trajectory interface check.
% This script keeps the planning-layer result as final path and adds:
%   final path -> continuous reference trajectory -> tracked trajectory

cfg = get_sec35_exec_config();
densityList = {'low','medium','high'};
hardMinObstacleDistanceMeters = 0;

outDir = fullfile(pwd, 'results');
figDir = fullfile(pwd, 'figs');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if ~exist(figDir, 'dir'), mkdir(figDir); end

rows = cell(0, 28);
chosenByDensity = cell(1, numel(densityList));
varNames = {'scenario','density','map_id','seed','searchSuccess','finalPathSuccess','referenceSuccess','trackingSuccess', ...
    'finalPathLength_m','finalMinClearance_m','finalAvgClearance_m', ...
    'referenceLength_m','referenceMinClearance_m','referenceAvgClearance_m', ...
    'referenceMaxSpeed_mps','referenceMaxAccel_mps2','referenceMaxVz_mps','referenceMode', ...
    'trackedLength_m','trackedMinClearance_m','trackedAvgClearance_m', ...
    'meanTrackingError_m','maxTrackingError_m', ...
    'finalPositionError_m','completionTime_s','searchRuntime_s','postProcessTime_s','trajectoryGenTime_s'};

fprintf('=== Discrete-to-continuous reference-trajectory interface check ===\n');
fprintf('Reference speed cap: %.2f m/s; tracking speed cap: %.2f m/s\n', cfg.vMax, cfg.trackVMax);
for d = 1:numel(densityList)
    density = densityList{d};
    baseParams = get_compare_params_sec63(density, cfg.runMode);
    baseParams.hardMinObstacleDistanceMeters = hardMinObstacleDistanceMeters;
    baseParams.useHardMinObstacleDistance = hardMinObstacleDistanceMeters > 0;

    candidateMapIds = build_candidate_map_ids(cfg.representativeMapIds(d), baseParams.nMapsPerDensity, cfg.maxRepresentativeTrials);

    chosen = [];
    for trialIdx = 1:numel(candidateMapIds)
        mapId = candidateMapIds(trialIdx);
        seed = cfg.seedBase + d*1000 + mapId;
        params = baseParams;

        rng(seed, 'twister');
        [occ, buildings, startPt, goalPt] = create_city_map_compare(params);
        params.startPt = startPt;
        params.goalPt = goalPt;
        params.startPtMeters = params.resolution .* startPt;
        params.goalPtMeters = params.resolution .* goalPt;
        if params.useHardMinObstacleDistance
            params.clearanceField = precompute_clearance_field_cmp(occ, params);
        else
            params.clearanceField = [];
        end

        fprintf('\n[%s | map %03d | seed %d]\n', upper_first_local(density), mapId, seed);

        tSearch = tic;
        [pathRaw, ok, stats] = plan_path_astar_adaptive_cmp(occ, startPt, goalPt, params);
        searchRuntime = toc(tSearch);
        stats.searchRuntime = searchRuntime; %#ok<NASGU>
        searchSuccess = double(ok && ~isempty(pathRaw));

        postProcessTime = NaN;
        pathFinal = [];
        finalSuccess = 0;
        finalMetrics = struct('pathLength', NaN, 'minClearance', NaN, 'avgClearance', NaN);
        if searchSuccess == 1
            tPost = tic;
            pathFinal = smooth_and_validate_path_cmp(pathRaw, occ, params);
            postProcessTime = toc(tPost);
            finalSuccess = double(~isempty(pathFinal) && validate_path_constraints_cmp(pathFinal, occ, params));
            if finalSuccess == 1
                finalMetrics = compute_polyline_metrics_sec35(pathFinal, occ, params);
            end
        end

        ref = struct('success', false, 'mode', '');
        trk = struct('success', false);
        if finalSuccess == 1
            ref = build_continuous_reference_sec35(pathFinal, occ, params, cfg);
            if ref.success
                trk = simulate_tracking_sec35(ref, occ, params, cfg);
            end
        end

        fprintf('  search=%d, final=%d, ref=%d, track=%d\n', searchSuccess, finalSuccess, ...
            double(getfield_def(ref,'success',false)), double(getfield_def(trk,'success',false)));

        % Prefer a full interface-chain success. If not available, keep
        % the first valid planning-layer result as a fallback.
        if isempty(chosen) && finalSuccess == 1
            chosen = pack_result_local(density, mapId, seed, searchSuccess, finalSuccess, ref, trk, ...
                finalMetrics, searchRuntime, postProcessTime, pathFinal, occ, buildings, params);
        end
        if getfield_def(ref,'success',false) && getfield_def(trk,'success',false)
            chosen = pack_result_local(density, mapId, seed, searchSuccess, finalSuccess, ref, trk, ...
                finalMetrics, searchRuntime, postProcessTime, pathFinal, occ, buildings, params);
            break;
        end
    end

    if isempty(chosen)
        warning('No valid result found for density = %s.', density);
        continue;
    end

    chosenByDensity{d} = chosen;

    if getfield_def(chosen.ref,'success',false) && getfield_def(chosen.trk,'success',false)
        fig2 = fullfile(figDir, sprintf('sec35_ref_vs_tracked_%s_map%03d.pdf', lower(density), chosen.mapId));
        plot_sec35_tracking_result(fig2, chosen.pathFinal, chosen.ref, chosen.trk, chosen.params, density, chosen.mapId, chosen.buildings);
        fprintf('  Saved figure PDF: %s\n', fig2);
    end

    rows(end+1,:) = {format_scenario_label_local(density, chosen.mapId, chosen.seed), ...
        density, chosen.mapId, chosen.seed, chosen.searchSuccess, chosen.finalSuccess, ...
        double(getfield_def(chosen.ref,'success',false)), double(getfield_def(chosen.trk,'success',false)), ...
        chosen.finalMetrics.pathLength, chosen.finalMetrics.minClearance, chosen.finalMetrics.avgClearance, ...
        getfield_def(chosen.ref,'pathLength',NaN), getfield_def(chosen.ref,'minClearance',NaN), getfield_def(chosen.ref,'avgClearance',NaN), ...
        getfield_def(chosen.ref,'maxSpeed',NaN), getfield_def(chosen.ref,'maxAccel',NaN), getfield_def(chosen.ref,'maxVz',NaN), ...
        getfield_def(chosen.ref,'mode',''), ...
        getfield_def(chosen.trk,'pathLength',NaN), getfield_def(chosen.trk,'minClearance',NaN), getfield_def(chosen.trk,'avgClearance',NaN), ...
        getfield_def(chosen.trk,'meanTrackingError',NaN), getfield_def(chosen.trk,'maxTrackingError',NaN), ...
        getfield_def(chosen.trk,'finalPositionError',NaN), getfield_def(chosen.trk,'completionTime',NaN), ...
        chosen.searchRuntime, chosen.postProcessTime, getfield_def(chosen.ref,'generationTime',NaN)}; %#ok<SAGROW>
end


% The paper version uses three separate 1x2 PDF figures (low/medium/high) generated
% inside the loop above. Combined summary figures are intentionally not generated.
% If a combined figure is needed later, uncomment and call:
%   plot_sec35_final_vs_reference_combined(...)
%   plot_sec35_tracking_result_combined_scene(...)

T = cell2table(rows, 'VariableNames', varNames);
outFile = fullfile(outDir, 'sec35_planning_execution_validation.csv');
writetable(T, outFile);
fprintf('\nSaved interface-checking table to:\n%s\n', outFile);
fprintf('All done.\n');
drawnow;

function ids = build_candidate_map_ids(preferredId, nMaps, maxTrials)
allIds = 1:nMaps;
allIds = [preferredId, allIds(allIds ~= preferredId)];
ids = allIds(1:min(numel(allIds), maxTrials));
end

function s = pack_result_local(density, mapId, seed, searchSuccess, finalSuccess, ref, trk, finalMetrics, searchRuntime, postProcessTime, pathFinal, occ, buildings, params)
s = struct('density', density, 'mapId', mapId, 'seed', seed, ...
    'searchSuccess', searchSuccess, 'finalSuccess', finalSuccess, ...
    'ref', ref, 'trk', trk, 'finalMetrics', finalMetrics, ...
    'searchRuntime', searchRuntime, 'postProcessTime', postProcessTime, ...
    'pathFinal', pathFinal, 'occ', occ, 'buildings', buildings, 'params', params);
end

function v = getfield_def(s, name, defaultVal)
if isstruct(s) && isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function s = upper_first_local(s)
s = char(s);
if ~isempty(s), s(1) = upper(s(1)); end
end

function label = format_scenario_label_local(density, mapId, seed)
label = sprintf('%s (map %03d, seed %d)', upper_first_local(density), mapId, seed);
end
