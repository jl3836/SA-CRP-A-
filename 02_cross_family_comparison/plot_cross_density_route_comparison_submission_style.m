clc; clear; close all;
%PLOT_CROSS_DENSITY_ROUTE_COMPARISON_SUBMISSION_STYLE
% Build low/medium/high representative route-comparison figures.
%
% This script rebuilds only one selected case per density:
%   low    map005 seed2005
%   medium map004 seed3004
%   high   map003 seed4003
% It does not run the full benchmark and does not modify benchmark CSV files.

set_submission_defaults();

scriptDir = fileparts(mfilename('fullpath'));
addpath(scriptDir);
outDir = fullfile(scriptDir, 'figures_decision_behavior');
if ~exist(outDir, 'dir'), mkdir(outDir); end

runMode = 'full';
seedBase = 1000;
randomRunId = 2;
generateCombinedFigure = false;  % false: export low/medium/high as separate figures
densityList = {'low', 'medium', 'high'}; %
mapIdList = [5, 4, 3];  % match selected decision-behavior visualization cases
panelLabels3d = {'(a) Low-density scenario (3D view)', ...
                 '(c) Medium-density scenario (3D view)', ...
                 '(e) High-density scenario (3D view)'};
panelLabelsTop = {'(b) Low-density scenario (top view)', ...
                  '(d) Medium-density scenario (top view)', ...
                  '(f) High-density scenario (top view)'};

cases = [];
for d = 1:numel(densityList)
    density = densityList{d};
    mapId = mapIdList(d);
    seed = seedBase + d * 1000 + mapId;
    fprintf('\n=== Build %s map%03d seed%d route comparison ===\n', density, mapId, seed);
    caseData = recover_route_case(density, runMode, mapId, seed, randomRunId);
    if d == 1
        cases = caseData;
    else
        cases(d) = caseData;
    end
end

if generateCombinedFigure
    plot_combined_cross_density_figure(cases, panelLabels3d, panelLabelsTop, outDir);
end
for d = 1:numel(cases)
    plot_single_density_pair(cases(d), panelLabels3d{d}, panelLabelsTop{d}, outDir);
end

fprintf('\nSaved low/medium/high route comparison figures under:\n%s\n', outDir);

function caseData = recover_route_case(density, runMode, mapId, seed, randomRunId)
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
params.randomRunId = randomRunId;

pathStore = struct();
successStore = struct();
for m = 1:numel(params.methodList)
    methodName = params.methodList{m};
    safeName = sanitize_field_name(methodName);
    paramsRun = params;
    paramsRun.randomRunId = randomRunId;

    try
        if is_stochastic_method(methodName)
            rng(seed + 100000 * randomRunId + 997 * m, 'twister');
        else
            rng(seed + 997 * m, 'twister');
        end

        [pathRaw, ok] = run_one_method_sec63(methodName, occ, startPt, goalPt, paramsRun);
        [displayPath, displayOk, displayStage] = make_display_path_for_overlay(pathRaw, ok, occ, paramsRun);
        pathStore.(safeName) = displayPath;
        successStore.(safeName) = displayOk;

        if displayOk
            fprintf('  %-18s ok (%s path, %d nodes)\n', methodName, displayStage, size(displayPath, 1));
        else
            fprintf('  %-18s skipped (failed or invalid path)\n', methodName);
        end
    catch ME
        pathStore.(safeName) = [];
        successStore.(safeName) = false;
        warning('Route comparison failed for %s/%s: %s', density, methodName, ME.message);
    end
end

caseData = struct('density', density, 'runMode', runMode, 'mapId', mapId, ...
    'seed', seed, 'randomRunId', randomRunId, 'params', params, ...
    'buildings', buildings, 'startPt', startPt, 'goalPt', goalPt, ...
    'pathStore', pathStore, 'successStore', successStore);
end

function [displayPath, displayOk, displayStage] = make_display_path_for_overlay(rawPath, ok, occ, params)
displayPath = [];
displayOk = false;
displayStage = 'none';
if ~ok || isempty(rawPath) || size(rawPath, 1) < 2
    return;
end

pathPost = smooth_and_validate_path_cmp(rawPath, occ, params);
if ~isempty(pathPost) && validate_path_constraints_cmp(pathPost, occ, params)
    displayPath = pathPost;
    displayOk = true;
    displayStage = 'post';
    return;
end

if validate_path_constraints_cmp(rawPath, occ, params)
    displayPath = rawPath;
    displayOk = true;
    displayStage = 'raw';
end
end

function plot_combined_cross_density_figure(cases, labels3d, labelsTop, outDir)
fig = figure('Color', 'w', 'Units', 'centimeters', ...
    'Position', [2 1 36 42], 'Renderer', 'opengl');
figSize = get(fig, 'Position');
figW = figSize(3);
figH = figSize(4);

leftX = 2.8;
rightX = 21.2;
rowY = [28.0, 15.0, 2.0];
ax3dW = 13.8;
ax3dH = 9.8;
axTopW = 9.8;
axTopH = 9.8;

firstAx = [];
for i = 1:numel(cases)
    ax3d = axes('Parent', fig, 'Units', 'centimeters', ...
        'Position', [leftX rowY(i) ax3dW ax3dH]);
    axTop = axes('Parent', fig, 'Units', 'centimeters', ...
        'Position', [rightX rowY(i) + 0.4 axTopW axTopH]);
    draw_route_pair_axes(ax3d, axTop, cases(i), false);
    if i == 1
        firstAx = ax3d;
    end
    add_caption_cm(fig, figW, figH, [leftX - 0.1, rowY(i) - 1.15, ax3dW, 0.55], labels3d{i});
    add_caption_cm(fig, figW, figH, [rightX - 0.2, rowY(i) - 1.15, axTopW + 0.4, 0.55], labelsTop{i});
end

if ~isempty(firstAx)
    add_shared_legend(firstAx, cases, [leftX + 0.4, 39.1, ax3dW - 0.8, 2.1]);
end

save_publication_figure(fig, outDir, 'route_compare_low_medium_high_map003_submission_style');
end

function plot_single_density_pair(caseData, label3d, labelTop, outDir)
fig = figure('Color', 'w', 'Units', 'centimeters', ...
    'Position', [2 2 36 18], 'Renderer', 'opengl');

ax3d = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [2.9 1.9 13.8 11.8]);
axTop = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [21.6 4.2 9.8 9.8]);
draw_route_pair_axes(ax3d, axTop, caseData, true);

annotation(fig, 'textbox', [0.1, 0.082, 0.340, 0.04], ...
    'String', label3d, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', 'FontSize', submission_font_size(), ...
    'FontWeight', 'normal', 'Interpreter', 'none');
annotation(fig, 'textbox', [0.586, 0.082, 0.285, 0.04], ...
    'String', labelTop, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', 'FontSize', submission_font_size(), ...
    'FontWeight', 'normal', 'Interpreter', 'none');

baseName = sprintf('route_compare_%s_map%03d_seed%d_submission_style', ...
    lower(caseData.density), caseData.mapId, caseData.seed);
save_publication_figure(fig, outDir, baseName);
end

function draw_route_pair_axes(ax3d, axTop, caseData, showLegend)
params = caseData.params;
res = params.resolution;
axisSize = params.mapSize .* res;

hold(ax3d, 'on'); hold(axTop, 'on');
grid(ax3d, 'on'); grid(axTop, 'on');
box(ax3d, 'on'); box(axTop, 'on');
axis(ax3d, 'equal'); axis(axTop, 'equal');
view(ax3d, 40, 24);
camproj(ax3d, 'perspective');
view(axTop, 2);
style_route_axes_like_submission(ax3d, axisSize, true);
style_route_axes_like_submission(axTop, axisSize, false);

for i = 1:size(caseData.buildings, 1)
    b = caseData.buildings(i,:) * res;
    draw_cuboid_local(ax3d, b, 0.35);
    draw_footprint_local(axTop, b, 0.50);
end

[legendHandles, legendLabels] = draw_method_paths_3d(ax3d, caseData.pathStore, caseData.successStore, params);
draw_method_paths_2d(axTop, caseData.pathStore, caseData.successStore, params);

s = caseData.startPt * res;
g = caseData.goalPt * res;
hStart3 = scatter3(ax3d, s(1), s(2), s(3), 90, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
hGoal3 = scatter3(ax3d, g(1), g(2), g(3), 90, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
scatter(axTop, s(1), s(2), 70, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
scatter(axTop, g(1), g(2), 70, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);

if showLegend
    legendHandles = [legendHandles, hStart3, hGoal3];
    legendLabels = [legendLabels, {'Start', 'Goal'}];
    lgd = legend(ax3d, legendHandles, legendLabels, ...
        'Location', 'north', 'NumColumns', 3, ...
        'FontSize', submission_font_size(), 'FontName', 'Times New Roman', 'Box', 'on');
    lgd.Color = [1 1 1];
    lgd.EdgeColor = [0.70 0.70 0.70];
    lgd.ItemTokenSize = [18, 10];
    lgd.Units = 'centimeters';
    ax3dPos = get(ax3d, 'Position');
    lgd.Position = [ax3dPos(1) + 1.1, ax3dPos(2) + ax3dPos(4) - 1.8, ...
        ax3dPos(3) - 2.2, 2.0];
end

hold(ax3d, 'off'); hold(axTop, 'off');
end

function add_shared_legend(ax, cases, legendPosCm)
styleMap = get_method_style_map_for_overlay();
methodOrder = cases(1).params.methodList;
legendHandles = gobjects(0);
legendLabels = {};
for i = 1:numel(methodOrder)
    methodName = methodOrder{i};
    safeName = sanitize_field_name(methodName);
    if ~any_success(cases, safeName)
        continue;
    end
    st = style_for_overlay_method(methodName, styleMap);
    h = plot3(ax, NaN, NaN, NaN, '-', ...
        'Color', st.color, 'LineWidth', st.lineWidth, 'DisplayName', st.label);
    legendHandles(end+1) = h; %#ok<AGROW>
    legendLabels{end+1} = st.label; %#ok<AGROW>
end
hStart = scatter3(ax, NaN, NaN, NaN, 90, 'filled', ...
    'MarkerFaceColor', submission_start_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
hGoal = scatter3(ax, NaN, NaN, NaN, 90, 'filled', ...
    'MarkerFaceColor', submission_goal_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
legendHandles = [legendHandles, hStart, hGoal];
legendLabels = [legendLabels, {'Start', 'Goal'}];

lgd = legend(ax, legendHandles, legendLabels, ...
    'Location', 'north', 'NumColumns', 3, ...
    'FontSize', submission_font_size(), 'FontName', 'Times New Roman', 'Box', 'on');
lgd.Color = [1 1 1];
lgd.EdgeColor = [0.70 0.70 0.70];
lgd.ItemTokenSize = [18, 10];
lgd.Units = 'centimeters';
lgd.Position = legendPosCm;
end

function tf = any_success(cases, safeName)
tf = false;
for i = 1:numel(cases)
    if isfield(cases(i).successStore, safeName) && cases(i).successStore.(safeName)
        tf = true;
        return;
    end
end
end

function [legendHandles, legendLabels] = draw_method_paths_2d(ax, pathStore, successStore, params)
styleMap = get_method_style_map_for_overlay();
methodOrder = get_overlay_method_order(params, pathStore);
legendHandles = gobjects(0);
legendLabels = {};
for i = 1:numel(methodOrder)
    methodName = methodOrder{i};
    safeName = sanitize_field_name(methodName);
    if ~isfield(pathStore, safeName) || isempty(pathStore.(safeName)) || ...
            (isfield(successStore, safeName) && ~successStore.(safeName))
        continue;
    end
    st = style_for_overlay_method(methodName, styleMap);
    p = pathStore.(safeName) * params.resolution;
    h = plot(ax, p(:,1), p(:,2), '-', ...
        'Color', st.color, 'LineWidth', st.lineWidth, 'DisplayName', st.label);
    legendHandles(end+1) = h; %#ok<AGROW>
    legendLabels{end+1} = st.label; %#ok<AGROW>
end
end

function [legendHandles, legendLabels] = draw_method_paths_3d(ax, pathStore, successStore, params)
styleMap = get_method_style_map_for_overlay();
methodOrder = get_overlay_method_order(params, pathStore);
legendHandles = gobjects(0);
legendLabels = {};
for i = 1:numel(methodOrder)
    methodName = methodOrder{i};
    safeName = sanitize_field_name(methodName);
    if ~isfield(pathStore, safeName) || isempty(pathStore.(safeName)) || ...
            (isfield(successStore, safeName) && ~successStore.(safeName))
        continue;
    end
    st = style_for_overlay_method(methodName, styleMap);
    p = pathStore.(safeName) * params.resolution;
    h = plot3(ax, p(:,1), p(:,2), p(:,3), '-', ...
        'Color', st.color, 'LineWidth', st.lineWidth, 'DisplayName', st.label);
    legendHandles(end+1) = h; %#ok<AGROW>
    legendLabels{end+1} = st.label; %#ok<AGROW>
end
end

function methodOrder = get_overlay_method_order(params, pathStore)
if isfield(params, 'methodList') && ~isempty(params.methodList)
    methodOrder = params.methodList;
else
    methodOrder = fieldnames(pathStore)';
end
end

function st = style_for_overlay_method(methodName, styleMap)
safeName = sanitize_field_name(methodName);
if isfield(styleMap, safeName)
    st = styleMap.(safeName);
else
    st = struct('label', methodName, 'color', [0 0 0], 'lineWidth', 1.8);
end
end

function styleMap = get_method_style_map_for_overlay()
styleMap = struct();
styleMap.SA_CRP_Astar = struct('label', 'SA-CRP-A*', ...
    'color', submission_path_color(), 'lineWidth', 3.2);
styleMap.chomp = struct('label', 'CHOMP', ...
    'color', [0.87 0.28 0.66], 'lineWidth', 2.2);
styleMap.aco = struct('label', 'ACO', ...
    'color', [0.78 0.58 0.06], 'lineWidth', 2.2);
styleMap.pso = struct('label', 'PSO', ...
    'color', [0.10 0.55 0.90], 'lineWidth', 2.0);
styleMap.de = struct('label', 'DE', ...
    'color', [0.20 0.65 0.35], 'lineWidth', 2.0);
styleMap.gwo = struct('label', 'GWO', ...
    'color', [0.45 0.45 0.45], 'lineWidth', 2.0);
end

function style_route_axes_like_submission(ax, axisSize, is3d)
set(ax, 'FontName', 'Times New Roman', ...
    'FontSize', submission_font_size(), ...
    'LineWidth', 0.8, ...
    'GridAlpha', 0.08, ...
    'MinorGridAlpha', 0.04, ...
    'Layer', 'top');
xlim(ax, [1 axisSize(1)]);
ylim(ax, [1 axisSize(2)]);
xticks(ax, 200:200:axisSize(1));
yticks(ax, 200:200:axisSize(2));
if is3d
    zlim(ax, [1 axisSize(3)]);
    zticks(ax, 100:100:axisSize(3));
end
xlabel(ax, 'X (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
ylabel(ax, 'Y (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
if is3d
    zlabel(ax, 'Z (m)', 'FontSize', submission_font_size(), 'FontName', 'Times New Roman');
end
end

function draw_cuboid_local(ax, b, faceAlpha)
faceColor = [0.73 0.80 0.85];
edgeColor = [0.52 0.59 0.64];
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);
V = [ ...
    x,    y,    z;
    x+dx, y,    z;
    x+dx, y+dy, z;
    x,    y+dy, z;
    x,    y,    z+dz;
    x+dx, y,    z+dz;
    x+dx, y+dy, z+dz;
    x,    y+dy, z+dz];
F = [1 2 3 4; 5 6 7 8; 1 2 6 5; 2 3 7 6; 3 4 8 7; 4 1 5 8];
patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, 'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, 'LineWidth', 0.5, 'HandleVisibility', 'off');
end

function draw_footprint_local(ax, b, faceAlpha)
faceColor = [0.73 0.80 0.85];
edgeColor = [0.52 0.59 0.64];
x = b(1); y = b(2);
dx = b(4); dy = b(5);
patch(ax, [x x+dx x+dx x], [y y y+dy y+dy], faceColor, ...
    'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end

function add_caption_cm(fig, figW, figH, posCm, txt)
annotation(fig, 'textbox', [posCm(1)/figW, posCm(2)/figH, posCm(3)/figW, posCm(4)/figH], ...
    'String', txt, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', 'FontSize', submission_font_size(), ...
    'FontWeight', 'normal', 'Interpreter', 'none');
end

function tf = is_stochastic_method(methodName)
tf = any(strcmpi(methodName, {'pso','de','gwo'}));
end

function name = sanitize_field_name(methodName)
name = regexprep(char(methodName), '[^a-zA-Z0-9_]', '_');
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
