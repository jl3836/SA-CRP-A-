clc; clear; close all;
%PLOT_DECISION_BEHAVIOR_THREE_DENSITY_PAIRS_SUBMISSION_STYLE
% Export three separate complexity/risk-preference pair figures:
%   low    map005 seed2005
%   medium map004 seed3004
%   high   map003 seed4003
%
% This script runs only SA-CRP-A* for the selected qualitative cases. It
% does not run the full benchmark and does not modify benchmark result files.

set_submission_defaults();

scriptDir = fileparts(mfilename('fullpath'));
addpath(scriptDir);
outDir = fullfile(scriptDir, 'figures_decision_behavior');
if ~exist(outDir, 'dir'), mkdir(outDir); end

runMode = 'full';
methodName = 'SA_CRP_Astar';
xyStride = 4;

caseList = [
    struct('density', 'low',    'mapId', 5, 'seed', 2005)
    struct('density', 'medium', 'mapId', 4, 'seed', 3004)
    struct('density', 'high',   'mapId', 3, 'seed', 4003)
    ];

fprintf('=== Export separate low/medium/high complexity-risk figures ===\n');
for i = 1:numel(caseList)
    spec = caseList(i);
    fprintf('\n--- %s density: map%03d seed%d ---\n', ...
        spec.density, spec.mapId, spec.seed);

    caseData = recover_decision_case(spec.density, runMode, ...
        spec.mapId, spec.seed, methodName);

    profileFile = fullfile(outDir, sprintf( ...
        'selected_decision_profile_%s_map%03d_seed%d.csv', ...
        spec.density, spec.mapId, spec.seed));
    write_profile_table(profileFile, caseData.profile);

    zProjectionLevels = unique(round(linspace(1, caseData.params.mapSize(3), 10)));
    [xs, ys, CprojCube] = compute_complexity_cube(caseData.occ, ...
        caseData.params, xyStride, zProjectionLevels);
    Ctop = max_omitnan(CprojCube, 3);

    baseName = sprintf( ...
        'decision_behavior_pair_ab_complexity_risk_%s_map%03d_seed%d_submission_style', ...
        spec.density, spec.mapId, spec.seed);
    plot_decision_behavior_pair(outDir, baseName, xs, ys, Ctop, caseData);
end

fprintf('\nSaved three separate density figures under:\n%s\n', outDir);

function caseData = recover_decision_case(density, runMode, mapId, seed, methodName)
rng(seed, 'twister');
params = get_compare_params_cross_family(density, runMode);
[occ, buildings, startPt, goalPt] = create_city_map_compare(params);
params.startPt = startPt;
params.goalPt = goalPt;
params.startPtMeters = params.resolution .* startPt;
params.goalPtMeters = params.resolution .* goalPt;
params.hardMinObstacleDistanceMeters = 0;
params.useHardMinObstacleDistance = false;
params.clearanceField = [];

[pathRaw, ok, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, params);
if ~ok || isempty(pathRaw) || size(pathRaw, 1) < 2
    error('SA-CRP-A* failed on %s map%03d seed%d; cannot draw decision behavior.', ...
        density, mapId, seed);
end
fprintf('Recovered raw path with %d nodes. ExpandedNodes=%s\n', ...
    size(pathRaw, 1), numeric_to_text(get_field_or(stats, 'expandedNodes', NaN)));

profile = compute_decision_profile(occ, pathRaw, params);
caseData = struct('density', density, 'runMode', runMode, 'mapId', mapId, ...
    'seed', seed, 'params', params, 'occ', occ, 'buildings', buildings, ...
    'startPt', startPt, 'goalPt', goalPt, 'pathRaw', pathRaw, ...
    'profile', profile);
end

function profile = compute_decision_profile(occ, pathRaw, params)
n = size(pathRaw, 1) - 1;
profile = struct();
profile.step = (1:n)';
profile.pathVoxel = double(pathRaw);
profile.pathMeters = double(pathRaw) * params.resolution;
profile.segmentMeters = double(pathRaw(1:n,:)) * params.resolution;
profile.cumulativeDistance = cumulative_distance_at_segment_start(pathRaw, params);
profile.complexity = nan(n, 1);
profile.wrLogistic = nan(n, 1);
profile.wrFinal = nan(n, 1);
profile.TL = repmat(params.TL, n, 1);
profile.TH = repmat(params.TH, n, 1);
profile.updateMode = strings(n, 1);
profile.actualMode = strings(n, 1);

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
        if strcmp(classify_actual_mode(wrFinal, params), "safety-oriented")
            updateMode = "hysteresis-inherited safety";
        else
            updateMode = "hysteresis-inherited efficiency";
        end
    end

    profile.complexity(i) = comp;
    profile.wrLogistic(i) = wrLog;
    profile.wrFinal(i) = wrFinal;
    profile.updateMode(i) = updateMode;
    profile.actualMode(i) = classify_actual_mode(wrFinal, params);
    lastWr = wrFinal;
end
end

function write_profile_table(profileFile, profile)
T = table(profile.step, profile.cumulativeDistance, ...
    profile.segmentMeters(:,1), profile.segmentMeters(:,2), profile.segmentMeters(:,3), ...
    profile.complexity, profile.wrLogistic, profile.wrFinal, profile.TL, profile.TH, ...
    profile.updateMode, profile.actualMode, ...
    'VariableNames', {'step','cumulativeDistance','x','y','z','complexity', ...
    'wr_logistic','wr_final','TL','TH','updateMode','actualMode'});
writetable(T, profileFile);
fprintf('Wrote decision profile:\n%s\n', profileFile);
end

function [xs, ys, Ccube] = compute_complexity_cube(occ, params, xyStride, zLevels)
xs = 1:xyStride:params.mapSize(1);
ys = 1:xyStride:params.mapSize(2);
Ccube = nan(numel(ys), numel(xs), numel(zLevels));
for iz = 1:numel(zLevels)
    z = zLevels(iz);
    fprintf('Computing local complexity slice z=%d (%d/%d)\n', z, iz, numel(zLevels));
    for ix = 1:numel(xs)
        for iy = 1:numel(ys)
            pt = [xs(ix), ys(iy), z];
            if point_is_feasible_cmp(occ, pt, params)
                [Ccube(iy, ix, iz), ~] = local_env_complexity_cmp(occ, pt, params);
            end
        end
    end
end
end

function plot_decision_behavior_pair(outDir, baseName, xs, ys, Ctop, caseData)
fig = figure('Color','w', 'Units','centimeters', 'Position', [2 2 36 20], ...
    'Renderer', 'opengl');
leftAxesPos = [0.055 0.380 0.280 0.500];
rightAxesPos = [0.505 0.380 0.400 0.500];

axA = axes('Parent', fig, 'Units', 'normalized', 'Position', leftAxesPos);
plot_complexity_heatmap(axA, xs, ys, Ctop, caseData.buildings, ...
    caseData.profile, caseData.params, '(a) Local complexity heatmap');
set_axes_position_normalized(axA, leftAxesPos);
set_latest_colorbar_position(fig, [0.365 0.380 0.014 0.500]);

axB = axes('Parent', fig, 'Units', 'normalized', 'Position', rightAxesPos);
plot_risk_preference_profile(axB, caseData.profile, '(b) Risk-preference profile');
set_axes_position_normalized(axB, rightAxesPos);
position_pair_ab_legend_and_caption([axA, axB], 0.260, 0.255);

save_publication_figure(fig, outDir, baseName);
end

function plot_complexity_heatmap(ax, xs, ys, Ctop, buildings, profile, params, titleText)
hide_axes_toolbar(ax);
imagesc(ax, xs * params.resolution, ys * params.resolution, Ctop);
set(ax, 'YDir', 'normal');
style_axes(ax, true);
colormap(ax, turbo);
cb = colorbar(ax);
cb.Label.String = 'Local complexity C';
cb.Label.FontName = 'Times New Roman';
cb.FontName = 'Times New Roman';
cb.FontSize = submission_font_size();
cb.Label.FontSize = submission_font_size();
hold(ax, 'on');

for i = 1:size(buildings, 1)
    draw_footprint(ax, buildings(i,:) * params.resolution, 0.48);
end

p = profile.pathMeters;
plot(ax, p(:,1), p(:,2), 'w-', 'LineWidth', 5.0, 'HandleVisibility', 'off');
hPath = plot(ax, p(:,1), p(:,2), '-', 'Color', submission_path_color(), ...
    'LineWidth', 3.2, 'DisplayName', 'SA-CRP-A* path');
hStart = scatter(ax, p(1,1), p(1,2), 75, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Start');
hGoal = scatter(ax, p(end,1), p(end,2), 75, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Goal');

xlabel(ax, 'X (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
ylabel(ax, 'Y (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
set_map_xy_limits(ax, params);
lgd = legend(ax, [hPath hStart hGoal], {'SA-CRP-A* path','Start','Goal'}, ...
    'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 3, 'FontName', 'Times New Roman', ...
    'FontSize', submission_font_size(), 'Box', 'off');
lgd.ItemTokenSize = [16, 8];
setappdata(ax, 'PanelLegendBelow', lgd);
place_panel_title_below(ax, titleText, -0.30);
hold(ax, 'off');
end

function plot_risk_preference_profile(ax, profile, titleText)
hide_axes_toolbar(ax);
x = profile.cumulativeDistance;
hold(ax, 'on');
patch(ax, [x; flipud(x)], [profile.TL; flipud(profile.TH)], [0.76 0.76 0.76], ...
    'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
hC = plot(ax, x, profile.complexity, '-', 'LineWidth', 2.0, ...
    'Color', [0.10 0.10 0.10], 'DisplayName', 'C');
hNom = plot(ax, x, profile.wrLogistic, '--', 'LineWidth', 2.0, ...
    'Color', [0.06 0.34 0.78], 'DisplayName', 'w_{nom}');
hFinal = plot(ax, x, profile.wrFinal, '-', 'LineWidth', 2.5, ...
    'Color', submission_path_color(), 'DisplayName', 'w_{final}');
hTL = plot(ax, x, profile.TL, ':', 'LineWidth', 1.8, ...
    'Color', [0.10 0.55 0.22], 'DisplayName', 'T_L');
hTH = plot(ax, x, profile.TH, ':', 'LineWidth', 1.8, ...
    'Color', [0.48 0.18 0.70], 'DisplayName', 'T_H');

style_axes(ax, false);
xlim(ax, padded_limits(x, 0.03, 1));
ylim(ax, [0, max(1.0, 1.05 * max([profile.complexity; profile.wrLogistic; profile.wrFinal; profile.TH]))]);
xlabel(ax, 'Cumulative raw-path distance (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
ylabel(ax, 'Complexity score and risk-preference weight', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
lgd = legend(ax, [hC hNom hFinal hTL hTH], ...
    {'C','w_{nom}','w_{final}','T_L','T_H'}, ...
    'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 5, ...
    'FontName', 'Times New Roman', 'FontSize', max(submission_font_size() - 2, 8), ...
    'Box', 'off');
lgd.ItemTokenSize = [11, 6];
setappdata(ax, 'PanelLegendBelow', lgd);
place_panel_title_below(ax, titleText, -0.42);
hold(ax, 'off');
end

function style_axes(ax, makeEqual)
grid(ax, 'on');
box(ax, 'on');
if makeEqual
    axis(ax, 'equal');
end
set(ax, 'FontName', 'Times New Roman', 'FontSize', submission_font_size(), ...
    'LineWidth', 0.85, 'GridAlpha', 0.10, 'MinorGridAlpha', 0.05, ...
    'Layer', 'top');
end

function set_map_xy_limits(ax, params)
mapXmax = params.mapSize(1) * params.resolution;
mapYmax = params.mapSize(2) * params.resolution;
xlim(ax, [0, mapXmax]);
ylim(ax, [0, mapYmax]);
xticks(ax, 0:200:mapXmax);
yticks(ax, 0:200:mapYmax);
pbaspect(ax, [1 1 1]);
end

function draw_footprint(ax, b, faceAlpha)
faceColor = [0.73 0.80 0.85];
edgeColor = [0.52 0.59 0.64];
x = b(1); y = b(2);
dx = b(4); dy = b(5);
patch(ax, [x x+dx x+dx x], [y y y+dy y+dy], faceColor, ...
    'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end

function position_pair_ab_legend_and_caption(axList, legendY, captionY)
drawnow;
for i = 1:numel(axList)
    ax = axList(i);
    if isappdata(ax, 'PanelLegendBelow')
        lgd = getappdata(ax, 'PanelLegendBelow');
        if isvalid(lgd)
            axPos = get_axes_position_normalized(ax);
            oldLegendUnits = lgd.Units;
            lgd.Units = 'normalized';
            legendPos = lgd.Position;
            legendPos(1) = axPos(1) + 0.5 * (axPos(3) - legendPos(3));
            legendPos(2) = legendY;
            lgd.Position = legendPos;
            lgd.Units = oldLegendUnits;
        end
    end

    caption = findobj(ax, 'Type', 'text', 'Tag', 'PanelCaptionBelow');
    if isempty(caption)
        continue;
    end
    caption = caption(1);
    oldCaptionUnits = caption.Units;
    caption.Units = 'normalized';
    captionPos = caption.Position;
    axPos = get_axes_position_normalized(ax);
    captionPos(2) = (captionY - axPos(2)) / axPos(4);
    caption.Position = captionPos;
    caption.Units = oldCaptionUnits;
end
end

function h = place_panel_title_below(ax, titleText, yOffset)
h = text(ax, 0.5, yOffset, titleText, ...
    'Units', 'normalized', 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'top', 'FontName', 'Times New Roman', ...
    'FontSize', submission_font_size(), 'FontWeight', 'normal', ...
    'Color', [0.10 0.10 0.10], 'Tag', 'PanelCaptionBelow', ...
    'Clipping', 'off');
end

function set_axes_position_normalized(ax, pos)
oldUnits = ax.Units;
ax.Units = 'normalized';
ax.Position = pos;
ax.Units = oldUnits;
end

function set_latest_colorbar_position(fig, pos)
drawnow;
cb = findall(fig, 'Type', 'ColorBar');
if isempty(cb)
    return;
end
oldUnits = cb(1).Units;
cb(1).Units = 'normalized';
cb(1).Position = pos;
cb(1).Units = oldUnits;
end

function pos = get_axes_position_normalized(ax)
oldUnits = ax.Units;
ax.Units = 'normalized';
pos = ax.Position;
ax.Units = oldUnits;
end

function d = cumulative_distance_at_segment_start(pathRaw, params)
seg = params.resolution * sqrt(sum(diff(double(pathRaw), 1, 1).^2, 2));
d = [0; cumsum(seg)];
d = d(1:end-1);
end

function actualMode = classify_actual_mode(wr, params)
tol = max(1e-6, 1e-4 * max(abs(params.wrHigh - params.wrLow), 1));
if abs(wr - params.wrHigh) <= tol
    actualMode = "safety-oriented";
elseif abs(wr - params.wrLow) <= tol
    actualMode = "efficiency-oriented";
elseif wr >= 0.5 * (params.wrLow + params.wrHigh)
    actualMode = "safety-oriented";
else
    actualMode = "efficiency-oriented";
end
end

function Ctop = max_omitnan(Ccube, dim)
Ctmp = Ccube;
Ctmp(isnan(Ctmp)) = -inf;
Ctop = max(Ctmp, [], dim);
Ctop(isinf(Ctop)) = NaN;
end

function lim = padded_limits(vals, frac, minPad)
vals = vals(isfinite(vals));
vmin = min(vals);
vmax = max(vals);
span = max(vmax - vmin, 1);
pad = max(minPad, frac * span);
lim = [vmin - pad, vmax + pad];
end

function c = submission_path_color()
c = [0.92 0.22 0.10];
end

function c = submission_start_color()
c = [0.12 0.86 0.18];
end

function c = submission_goal_color()
c = [0.88 0.18 0.88];
end

function set_submission_defaults()
fs = submission_font_size();
set(groot, 'defaultAxesFontName', 'Times New Roman');
set(groot, 'defaultTextFontName', 'Times New Roman');
set(groot, 'defaultLegendFontName', 'Times New Roman');
set(groot, 'defaultAxesFontSize', fs);
set(groot, 'defaultTextFontSize', fs);
set(groot, 'defaultLegendFontSize', fs);
end

function fs = submission_font_size()
fs = 16;
end

function save_publication_figure(fig, outDir, baseName)
hide_all_axes_toolbars(fig);
pngFile = fullfile(outDir, [baseName '.png']);
pdfFile = fullfile(outDir, [baseName '.pdf']);
try
    exportgraphics(fig, pngFile, 'Resolution', 400, 'BackgroundColor', 'white');
catch
    print(fig, pngFile, '-dpng', '-r400');
end
try
    exportgraphics(fig, pdfFile, 'ContentType', 'image', 'Resolution', 400, ...
        'BackgroundColor', 'white');
catch
    try
        print(fig, pdfFile, '-dpdf', '-bestfit');
    catch ME
        warning('Could not save PDF file %s: %s', pdfFile, ME.message);
    end
end
close(fig);
end

function hide_all_axes_toolbars(fig)
axesList = findall(fig, 'Type', 'axes');
for i = 1:numel(axesList)
    hide_axes_toolbar(axesList(i));
end
end

function hide_axes_toolbar(ax)
try
    disableDefaultInteractivity(ax);
catch
end
try
    if isprop(ax, 'Toolbar') && ~isempty(ax.Toolbar)
        ax.Toolbar.Visible = 'off';
    end
catch
end
end

function v = get_field_or(s, name, defaultVal)
if isstruct(s) && isfield(s, name)
    v = s.(name);
else
    v = defaultVal;
end
end

function txt = numeric_to_text(v)
if isnumeric(v) && isscalar(v) && isfinite(v)
    txt = sprintf('%.0f', v);
else
    txt = 'NaN';
end
end
