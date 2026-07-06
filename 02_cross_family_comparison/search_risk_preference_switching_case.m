clc; clear; close all;
%SEARCH_RISK_PREFERENCE_SWITCHING_CASE Find a representative switching case.
%
% This script does not modify any algorithm or benchmark result. It rebuilds
% individual medium/high maps and runs only SA-CRP-A* for case-level
% decision profiling, then exports a search summary and one risk-preference
% curve for the best switching example.
%
% Selection criteria:
%   1) wr_logistic crosses above TH at least once;
%   2) wr_logistic falls below TL at least once;
%   3) wr_final switches between efficiency-oriented and safety-oriented
%      modes at least once.

runMode = 'full';
densityList = {'medium','high'};
mapIds = 1:30;
seedBase = 1000;
proposedMethod = 'SA_CRP_Astar';

scriptDir = fileparts(mfilename('fullpath'));
outDir = fullfile(scriptDir, 'figures_decision_behavior');
if ~exist(outDir, 'dir'), mkdir(outDir); end

rows = {};
profiles = {};
r = 0;
bestIdx = [];
bestScore = -inf;

for d = 1:numel(densityList)
    density = densityList{d};
    for mapId = mapIds
        seed = seedBase + (d + 1) * 1000 + mapId;
        fprintf('Scanning %s map%03d seed%d...\n', density, mapId, seed);

        rng(seed, 'twister');
        params = get_compare_params_cross_family(density, runMode);
        [occ, ~, startPt, goalPt] = create_city_map_compare(params);
        params.startPt = startPt;
        params.goalPt = goalPt;
        params.startPtMeters = params.resolution .* startPt;
        params.goalPtMeters = params.resolution .* goalPt;
        params.hardMinObstacleDistanceMeters = 0;
        params.useHardMinObstacleDistance = false;
        params.clearanceField = [];

        [pathRaw, ok, stats] = run_one_method_sec63(proposedMethod, occ, startPt, goalPt, params);
        if ~ok || isempty(pathRaw) || size(pathRaw,1) < 2
            prof = empty_profile();
        else
            prof = compute_decision_profile(occ, pathRaw, params);
        end

        crossesHigh = any(prof.wrLogistic > params.TH);
        crossesLow = any(prof.wrLogistic < params.TL);
        modeSwitches = count_mode_switches(prof.wrFinal, params);
        hasFinalSwitch = modeSwitches >= 1;
        amp = finite_range(prof.wrLogistic);
        score = double(crossesHigh) + double(crossesLow) + 2 * double(hasFinalSwitch) + ...
            modeSwitches + amp;

        r = r + 1;
        rows(r,:) = {density, mapId, seed, ok, size(pathRaw,1), ...
            crossesHigh, crossesLow, hasFinalSwitch, modeSwitches, ...
            min_or_nan(prof.wrLogistic), max_or_nan(prof.wrLogistic), ...
            min_or_nan(prof.wrFinal), max_or_nan(prof.wrFinal), ...
            min_or_nan(prof.complexity), max_or_nan(prof.complexity), ...
            get_field_or(stats, 'expandedNodes', NaN), get_field_or(stats, 'iterations', NaN), score}; %#ok<SAGROW>
        profiles{r} = prof; %#ok<SAGROW>

        if crossesHigh && crossesLow && hasFinalSwitch && score > bestScore
            bestScore = score;
            bestIdx = r;
        end
    end
end

summaryVars = {'density','map_id','seed','ok','rawPathNodeCount', ...
    'crossesAboveTH','fallsBelowTL','hasFinalModeSwitch','finalModeSwitchCount', ...
    'minWrLogistic','maxWrLogistic','minWrFinal','maxWrFinal', ...
    'minComplexity','maxComplexity','expandedNodes','iterations','selectionScore'};
S = cell2table(rows, 'VariableNames', summaryVars);
summaryFile = fullfile(outDir, 'risk_preference_switching_case_search_summary.csv');
writetable(S, summaryFile);

if isempty(bestIdx)
    warning('No medium/high case satisfied all switching criteria. Search summary saved to:\n%s', summaryFile);
    return;
end

best = S(bestIdx,:);
prof = profiles{bestIdx};
fprintf('\nSelected switching case: %s map%03d seed%d\n', best.density{1}, best.map_id, best.seed);
fprintf('  wr_logistic range: %.4f to %.4f | wr_final range: %.4f to %.4f | switches=%d\n', ...
    best.minWrLogistic, best.maxWrLogistic, best.minWrFinal, best.maxWrFinal, best.finalModeSwitchCount);

profileFile = fullfile(outDir, sprintf('risk_preference_profile_%s_map%03d_seed%d.csv', ...
    best.density{1}, best.map_id, best.seed));
writetable(profile_to_table(prof), profileFile);

fig = figure('Color','w', 'Position', [100 100 1120 640]);
ax = axes('Parent', fig);
plot_risk_preference_curve(ax, prof, best.density{1}, best.map_id, best.seed);
baseName = sprintf('risk_preference_curve_switching_%s_map%03d_seed%d', best.density{1}, best.map_id, best.seed);
save_publication_figure(fig, outDir, baseName);

fprintf('Saved search summary to:\n%s\n', summaryFile);
fprintf('Saved selected profile to:\n%s\n', profileFile);
fprintf('Saved switching risk-preference figure as:\n%s.[png|fig|pdf]\n', fullfile(outDir, baseName));

function prof = compute_decision_profile(occ, pathRaw, params)
n = size(pathRaw,1) - 1;
prof = struct();
prof.step = (1:n)';
prof.cumDistance = cumulative_distance_at_segment_start(pathRaw, params);
prof.complexity = nan(n,1);
prof.wrLogistic = nan(n,1);
prof.wrFinal = nan(n,1);
prof.TL = repmat(params.TL, n, 1);
prof.TH = repmat(params.TH, n, 1);
prof.updateMode = strings(n,1);

lastWr = params.wrInit;
for i = 1:n
    pt = pathRaw(i,:);
    [comp, ~] = local_env_complexity_cmp(occ, pt, params);
    wrLog = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
        (1 + exp(-params.kLogistic * (comp - params.Cmid)));
    if wrLog >= params.TH
        wrFinal = params.wrHigh;
        updateMode = "direct safety";
    elseif wrLog <= params.TL
        wrFinal = params.wrLow;
        updateMode = "direct efficiency";
    else
        wrFinal = lastWr;
        if abs(wrFinal - params.wrHigh) <= 1e-6
            updateMode = "hysteresis-inherited safety";
        elseif abs(wrFinal - params.wrLow) <= 1e-6
            updateMode = "hysteresis-inherited efficiency";
        else
            updateMode = "hysteresis-inherited initial";
        end
    end
    prof.complexity(i) = comp;
    prof.wrLogistic(i) = wrLog;
    prof.wrFinal(i) = wrFinal;
    prof.updateMode(i) = updateMode;
    lastWr = wrFinal;
end
end

function plot_risk_preference_curve(ax, prof, density, mapId, seed)
hold(ax, 'on');
plot(ax, prof.cumDistance, prof.complexity, '-', 'LineWidth', 2.0, ...
    'Color', [0.15 0.15 0.15], 'DisplayName', 'complexity C');
plot(ax, prof.cumDistance, prof.wrLogistic, '--', 'LineWidth', 2.0, ...
    'Color', [0.10 0.40 0.85], 'DisplayName', 'nominal risk weight');
plot(ax, prof.cumDistance, prof.wrFinal, '-', 'LineWidth', 2.5, ...
    'Color', [0.88 0.10 0.08], 'DisplayName', 'final risk weight');
plot(ax, prof.cumDistance, prof.TL, ':', 'LineWidth', 1.8, ...
    'Color', [0.10 0.60 0.25], 'DisplayName', 'lower threshold TL');
plot(ax, prof.cumDistance, prof.TH, ':', 'LineWidth', 1.8, ...
    'Color', [0.50 0.20 0.75], 'DisplayName', 'upper threshold TH');
grid(ax, 'on');
box(ax, 'on');
xlabel(ax, 'Cumulative raw-path distance (m)');
ylabel(ax, 'Decision value');
title(ax, '(b) Risk-preference profile', 'FontWeight', 'bold');
subtitle(ax, sprintf('%s density, map %03d, seed %d; adaptive mode switching case', ...
    density, mapId, seed), 'FontSize', 9);
legend(ax, 'Location', 'best');
set(ax, 'FontName', 'Arial', 'FontSize', 11);
hold(ax, 'off');
end

function T = profile_to_table(prof)
T = table(prof.step, prof.cumDistance, prof.complexity, prof.wrLogistic, ...
    prof.wrFinal, prof.TL, prof.TH, prof.updateMode, ...
    'VariableNames', {'step','cumDistance_m','complexity','wr_logistic', ...
    'wr_final','TL','TH','updateMode'});
end

function save_publication_figure(fig, outDir, baseName)
pngFile = fullfile(outDir, [baseName '.png']);
figFile = fullfile(outDir, [baseName '.fig']);
pdfFile = fullfile(outDir, [baseName '.pdf']);
try
    exportgraphics(fig, pngFile, 'Resolution', 300);
catch
    print(fig, pngFile, '-dpng', '-r300');
end
try
    savefig(fig, figFile);
catch ME
    warning('Could not save FIG file %s: %s', figFile, ME.message);
end
try
    exportgraphics(fig, pdfFile, 'ContentType', 'vector');
catch
    try
        print(fig, pdfFile, '-dpdf', '-bestfit');
    catch ME
        warning('Could not save PDF file %s: %s', pdfFile, ME.message);
    end
end
close(fig);
end

function n = count_mode_switches(wrFinal, params)
mode = classify_mode(wrFinal, params);
mode = mode(isfinite(mode));
if numel(mode) <= 1
    n = 0;
else
    n = sum(diff(mode) ~= 0);
end
end

function mode = classify_mode(wrFinal, params)
mode = nan(size(wrFinal));
tol = max(1e-6, 1e-4 * max(abs(params.wrHigh - params.wrLow), 1));
for i = 1:numel(wrFinal)
    wr = wrFinal(i);
    if ~isfinite(wr)
        continue;
    elseif abs(wr - params.wrHigh) <= tol
        mode(i) = 2;
    elseif abs(wr - params.wrLow) <= tol
        mode(i) = 1;
    elseif abs(wr - params.wrHigh) < abs(wr - params.wrLow)
        mode(i) = 2;
    else
        mode(i) = 1;
    end
end
end

function d = cumulative_distance_at_segment_start(pathVoxel, params)
seg = params.resolution * sqrt(sum(diff(double(pathVoxel), 1, 1).^2, 2));
d = [0; cumsum(seg)];
d = d(1:end-1);
end

function prof = empty_profile()
prof = struct('step', [], 'cumDistance', [], 'complexity', [], ...
    'wrLogistic', [], 'wrFinal', [], 'TL', [], 'TH', [], 'updateMode', strings(0,1));
end

function v = finite_range(x)
x = x(isfinite(x));
if isempty(x), v = 0; else, v = max(x) - min(x); end
end

function v = min_or_nan(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = min(x); end
end

function v = max_or_nan(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = max(x); end
end

function v = get_field_or(s, name, defaultVal)
if isstruct(s) && isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end
