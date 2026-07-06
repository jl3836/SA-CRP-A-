clc; clear; close all;
%PLOT_DECISION_BEHAVIOR_THREE_DENSITY_MODE_3D_SUBMISSION_STYLE
% Export three separate mode-sequence/3D path-view pair figures:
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

caseList = [
    struct('density', 'low',    'mapId', 5, 'seed', 2005)
    struct('density', 'medium', 'mapId', 4, 'seed', 3004)
    struct('density', 'high',   'mapId', 3, 'seed', 4003)
    ];

fprintf('=== Export separate low/medium/high mode-3D figures ===\n');
for i = 1:numel(caseList)
    spec = caseList(i);
    fprintf('\n--- %s density: map%03d seed%d ---\n', ...
        spec.density, spec.mapId, spec.seed);

    caseData = recover_decision_case(spec.density, runMode, ...
        spec.mapId, spec.seed, methodName);
    baseName = sprintf( ...
        'decision_behavior_pair_cd_mode_3d_%s_map%03d_seed%d_submission_style', ...
        spec.density, spec.mapId, spec.seed);
    plot_mode_3d_pair(outDir, baseName, caseData);
end

fprintf('\nSaved three separate mode-3D figures under:\n%s\n', outDir);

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
profile.inherited = false(n, 1);

lastWr = params.wrInit;
for i = 1:n
    pt = pathRaw(i,:);
    [comp, ~] = local_env_complexity_cmp(occ, pt, params);
    wrLog = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
        (1 + exp(-params.kLogistic * (comp - params.Cmid)));

    if wrLog >= params.TH
        wrFinal = params.wrHigh;
        updateMode = "direct safety";
        inherited = false;
    elseif wrLog <= params.TL
        wrFinal = params.wrLow;
        updateMode = "direct efficiency";
        inherited = false;
    else
        wrFinal = lastWr;
        inherited = true;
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
    profile.inherited(i) = inherited;
    lastWr = wrFinal;
end
end

function plot_mode_3d_pair(outDir, baseName, caseData)
fig = figure('Color','w', 'Name', baseName, ...
    'Position',[80 80 1680 760], 'Renderer', 'opengl');

leftAxesPos = [0.055 0.255 0.330 0.665];
rightAxesPos = [0.500 0.255 0.420 0.665];

axC = axes('Parent', fig, 'Units', 'normalized', 'Position', leftAxesPos);
plot_mode_sequence(axC, caseData.buildings, caseData.profile, caseData.params, ...
    '(c) Mode sequence along the path');
set_axes_position_normalized(axC, leftAxesPos);

axD = axes('Parent', fig, 'Units', 'normalized', 'Position', rightAxesPos);
plot_3d_path_view(axD, caseData.buildings, caseData.profile, caseData.params, ...
    '(d) 3D path view in the obstacle field');
set_axes_position_normalized(axD, rightAxesPos);

position_pair_legend_and_caption([axC, axD], 0.112, 0.058);
save_publication_figure(fig, outDir, baseName);
end

function plot_mode_sequence(ax, buildings, profile, params, titleText)
hide_axes_toolbar(ax);
hold(ax, 'on');
for i = 1:size(buildings, 1)
    draw_footprint(ax, buildings(i,:) * params.resolution, 0.48);
end
draw_mode_segments(ax, profile);
add_mode_legend_handles(ax);

p = profile.pathMeters;
scatter(ax, p(1,1), p(1,2), 78, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Start');
scatter(ax, p(end,1), p(end,2), 78, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Goal');

style_axes(ax, true);
set_map_xy_limits(ax, params);
xlabel(ax, 'X (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
ylabel(ax, 'Y (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
lgd = legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 4, ...
    'FontName', 'Times New Roman', 'FontSize', submission_font_size(), 'Box', 'off');
lgd.ItemTokenSize = [14, 7];
setappdata(ax, 'PanelLegendBelow', lgd);
place_panel_title_below(ax, titleText, -0.27);
hold(ax, 'off');
end

function plot_3d_path_view(ax, buildings, profile, params, titleText)
hide_axes_toolbar(ax);
hold(ax, 'on');
for i = 1:size(buildings, 1)
    draw_cuboid(ax, buildings(i,:) * params.resolution, 0.35);
end

p = profile.pathMeters;
draw_mode_segments_3d(ax, profile);
add_mode_legend_handles_3d(ax);
scatter3(ax, p(1,1), p(1,2), p(1,3), 90, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Start');
scatter3(ax, p(end,1), p(end,2), p(end,3), 90, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', ...
    'LineWidth', 0.7, 'DisplayName', 'Goal');

style_axes(ax, true);
axis(ax, 'equal');
xlim(ax, [0, params.mapSize(1) * params.resolution]);
ylim(ax, [0, params.mapSize(2) * params.resolution]);
zlim(ax, [0, params.mapSize(3) * params.resolution]);
view(ax, 40, 24);
camproj(ax, 'perspective');
xlabel(ax, 'X (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
ylabel(ax, 'Y (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
zlabel(ax, 'Z (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
lgd = legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 4, ...
    'FontName', 'Times New Roman', 'FontSize', submission_font_size(), 'Box', 'off');
lgd.ItemTokenSize = [14, 7];
setappdata(ax, 'PanelLegendBelow', lgd);
place_panel_title_below(ax, titleText, -0.34);
hold(ax, 'off');
end

function draw_mode_segments(ax, profile)
p = profile.pathMeters;
style = mode_style();
for i = 1:size(p, 1)-1
    idx = min(i, numel(profile.actualMode));
    key = style_key(profile.actualMode(idx), profile.inherited(idx));
    plot(ax, p(i:i+1,1), p(i:i+1,2), ...
        'LineStyle', style(key).lineStyle, 'Color', style(key).color, ...
        'LineWidth', 3.0, 'HandleVisibility', 'off');
end
end

function draw_mode_segments_3d(ax, profile)
p = profile.pathMeters;
style = mode_style();
for i = 1:size(p, 1)-1
    idx = min(i, numel(profile.actualMode));
    key = style_key(profile.actualMode(idx), profile.inherited(idx));
    plot3(ax, p(i:i+1,1), p(i:i+1,2), p(i:i+1,3), ...
        'LineStyle', style(key).lineStyle, 'Color', style(key).color, ...
        'LineWidth', 3.2, 'HandleVisibility', 'off');
end
end

function add_mode_legend_handles(ax)
style = mode_style();
for k = 1:2
    plot(ax, NaN, NaN, 'LineStyle', style(k).lineStyle, ...
        'Color', style(k).color, 'LineWidth', 3.0, 'DisplayName', style(k).label);
end
end

function add_mode_legend_handles_3d(ax)
style = mode_style();
for k = 1:2
    plot3(ax, NaN, NaN, NaN, 'LineStyle', style(k).lineStyle, ...
        'Color', style(k).color, 'LineWidth', 3.2, 'DisplayName', style(k).label);
end
end

function style = mode_style()
blue = [0.05 0.32 0.82];
red = submission_path_color();
style = repmat(struct('color', blue, 'lineStyle', '-', 'label', ''), 4, 1);
style(1) = struct('color', blue, 'lineStyle', '-',  'label', 'Efficiency-oriented');
style(2) = struct('color', red,  'lineStyle', '-',  'label', 'Safety-oriented');
style(3) = struct('color', blue, 'lineStyle', '--', 'label', 'Hysteresis-inherited efficiency');
style(4) = struct('color', red,  'lineStyle', '--', 'label', 'Hysteresis-inherited safety');
end

function key = style_key(actualMode, inherited)
if strcmp(actualMode, "safety-oriented")
    if inherited
        key = 4;
    else
        key = 2;
    end
else
    if inherited
        key = 3;
    else
        key = 1;
    end
end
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

function draw_cuboid(ax, b, faceAlpha)
faceColor = [0.73 0.80 0.85];
edgeColor = [0.52 0.59 0.64];
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);
V = [
    x,    y,    z
    x+dx, y,    z
    x+dx, y+dy, z
    x,    y+dy, z
    x,    y,    z+dz
    x+dx, y,    z+dz
    x+dx, y+dy, z+dz
    x,    y+dy, z+dz];
F = [
    1 2 3 4
    5 6 7 8
    1 2 6 5
    2 3 7 6
    3 4 8 7
    4 1 5 8];
patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, 'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, 'LineWidth', 0.5, ...
    'HandleVisibility', 'off');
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

function position_pair_legend_and_caption(axList, legendY, captionY)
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

function c = submission_path_color()
c = [0.92 0.22 0.10];
end

function c = submission_start_color()
c = [0.12 0.86 0.18];
end

function c = submission_goal_color()
c = [0.88 0.18 0.88];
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
