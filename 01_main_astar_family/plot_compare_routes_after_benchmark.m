function fig = plot_compare_routes_after_benchmark(densityLevel, runMode, seedBase, methodList)
%PLOT_COMPARE_ROUTES_AFTER_BENCHMARK Rebuild one benchmark map and show all methods.
% Paper-oriented layout: left = 3D perspective view, right = top view.
% Auxiliary/debug script. This script is not the manuscript-facing entry point
% for the archived tables. Manuscript-facing results are provided by the
% finalized result CSV files and the documented reproduction scripts.

if nargin < 1 || isempty(densityLevel)
    densityLevel = 'low';
end
if nargin < 2 || isempty(runMode)
    runMode = 'quick';
end
if nargin < 3 || isempty(seedBase)
    seedBase = 6300;
end
if nargin < 4 || isempty(methodList)
    tmp = get_compare_params_sec63(densityLevel, runMode);
    methodList = tmp.methodList;
end

params = get_compare_params_sec63(densityLevel, runMode);
seed = seedBase + 1000 + 1;   % same seed rule as main benchmark: first map of first density
rng(seed, 'twister');
[occ, buildings, startPt, goalPt] = create_city_map_compare(params);

params.startPt = startPt;
params.goalPt = goalPt;
params.startPtMeters = params.resolution .* startPt;
params.goalPtMeters = params.resolution .* goalPt;
params.clearanceField = precompute_clearance_field_cmp(occ, params);

paths = cell(size(methodList));
okList = false(size(methodList));
runStats = cell(size(methodList));

for i = 1:numel(methodList)
    methodName = methodList{i};
    try
        [pathRaw, ok, stats] = run_one_method_sec63(methodName, occ, startPt, goalPt, params);
        if ok && ~isempty(pathRaw) && params.enablePostSmooth
            pathRaw = smooth_and_validate_path_cmp(pathRaw, occ, params);
        end
        paths{i} = pathRaw;
        okList(i) = ok && ~isempty(pathRaw);
        runStats{i} = stats;
    catch ME
        warning('plot_compare_routes_after_benchmark:%s', ...
            'Method %s failed during overlay plotting: %s', methodName, ME.message);
        paths{i} = [];
        okList(i) = false;
        runStats{i} = struct();
    end
end

fig = figure('Color','w', 'Name','Representative route comparison', ...
    'Position',[80 80 1680 760]);

tl = tiledlayout(fig, 1, 2, 'TileSpacing', 'compact', 'Padding', 'compact');
ax3d = nexttile(tl, 1);
axTop = nexttile(tl, 2);
hold(ax3d, 'on'); hold(axTop, 'on');
grid(ax3d, 'on'); grid(axTop, 'on');
box(ax3d, 'on'); box(axTop, 'on');
axis(ax3d, 'equal'); axis(axTop, 'equal');
view(ax3d, 38, 22);
view(axTop, 2);

res = params.resolution;
mapSizeMeters = params.mapSize .* res;
set_common_limits(ax3d, mapSizeMeters, true);
set_common_limits(axTop, mapSizeMeters, false);

xlabel(ax3d, 'X (m)');
ylabel(ax3d, 'Y (m)');
zlabel(ax3d, 'Z (m)');
xlabel(axTop, 'X (m)');
ylabel(axTop, 'Y (m)');

title(ax3d, '(a) 3D perspective view', 'FontWeight', 'bold');
title(axTop, '(b) Top view', 'FontWeight', 'bold');

mainTitle = sprintf('Representative path comparison in a %s urban obstacle scenario', density_label(densityLevel));
if exist('sgtitle', 'file') == 2 || exist('sgtitle', 'builtin') == 5
    sgtitle(tl, mainTitle, 'FontWeight', 'bold');
else
    annotation(fig, 'textbox', [0.22 0.95 0.56 0.04], 'String', mainTitle, ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'EdgeColor', 'none', 'FontWeight', 'bold', 'FontSize', 12);
end

for i = 1:size(buildings, 1)
    draw_cuboid(ax3d, buildings(i,:) * res, [0.84 0.89 0.93], [0.68 0.74 0.79], 0.08);
    draw_footprint(axTop, buildings(i,:) * res, [0.88 0.91 0.94], [0.78 0.82 0.86], 0.20);
end

styles = get_method_styles();
legendHandles = gobjects(0);
legendLabels = {};

for i = 1:numel(methodList)
    if ~okList(i)
        continue;
    end
    pathMeters = paths{i} * res;
    [color, lineStyle, lineWidth, label] = style_for_method(methodList{i}, styles);
    h3 = plot3(ax3d, pathMeters(:,1), pathMeters(:,2), pathMeters(:,3), lineStyle, ...
        'Color', color, 'LineWidth', lineWidth, 'DisplayName', label);
    plot(axTop, pathMeters(:,1), pathMeters(:,2), lineStyle, ...
        'Color', color, 'LineWidth', lineWidth);
    legendHandles(end+1) = h3; %#ok<AGROW>
    legendLabels{end+1} = label; %#ok<AGROW>
end

s = startPt * res;
g = goalPt * res;
hStart3 = scatter3(ax3d, s(1), s(2), s(3), 90, 'filled', ...
    'MarkerFaceColor', [0.12 0.82 0.12], 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
hGoal3 = scatter3(ax3d, g(1), g(2), g(3), 90, 'filled', ...
    'MarkerFaceColor', [0.88 0.10 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
scatter(axTop, s(1), s(2), 70, 'filled', ...
    'MarkerFaceColor', [0.12 0.82 0.12], 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
scatter(axTop, g(1), g(2), 70, 'filled', ...
    'MarkerFaceColor', [0.88 0.10 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.8);
legendHandles(end+1:end+2) = [hStart3, hGoal3];
legendLabels(end+1:end+2) = {'Start', 'Goal'};

lgd = legend(ax3d, legendHandles, legendLabels, 'Location', 'eastoutside');
set(lgd, 'Box', 'on');
camproj(ax3d, 'perspective');

beautify_axes(ax3d);
beautify_axes(axTop);

figDir = fullfile(pwd, 'figs');
if ~exist(figDir, 'dir'), mkdir(figDir); end
outName = sprintf('route_compare_%s_%s_seed%d_paper.png', densityLevel, lower(runMode), seed);
exportgraphics(fig, fullfile(figDir, outName), 'Resolution', 300);
end

function set_common_limits(ax, mapSizeMeters, is3d)
xlim(ax, [1 mapSizeMeters(1)]);
ylim(ax, [1 mapSizeMeters(2)]);
if is3d
    zlim(ax, [1 mapSizeMeters(3)]);
end
end

function beautify_axes(ax)
set(ax, 'FontName', 'Arial', 'FontSize', 11, 'LineWidth', 0.9, ...
    'GridAlpha', 0.14, 'MinorGridAlpha', 0.08);
end

function txt = density_label(densityLevel)
switch lower(string(densityLevel))
    case "low"
        txt = 'low-density';
    case "medium"
        txt = 'medium-density';
    case "high"
        txt = 'high-density';
    otherwise
        txt = char(densityLevel);
end
end

function [color, lineStyle, lineWidth, label] = style_for_method(methodName, styles)
if isfield(styles, methodName)
    s = styles.(methodName);
else
    s = struct('color', [0 0 0], 'lineStyle', '-', 'lineWidth', 1.6, 'label', methodName);
end
color = s.color;
lineStyle = s.lineStyle;
lineWidth = s.lineWidth;
label = s.label;
end

function styles = get_method_styles()
% Hierarchical styling: proposed method highlighted, strong baselines second,
% remaining methods lighter so all seven paths can stay in one figure.
styles.fixed_astar = struct('color', [0.16 0.46 0.82], 'lineStyle', '-',  'lineWidth', 1.6, 'label', 'Fixed A*');
styles.weighted_astar = struct('color', [0.10 0.67 0.88], 'lineStyle', '-',  'lineWidth', 1.6, 'label', 'Weighted A*');
styles.dynamic_weight_astar = struct('color', [0.18 0.72 0.43], 'lineStyle', '-', 'lineWidth', 1.6, 'label', 'Dynamic Weight A*');
styles.theta_astar = struct('color', [0.47 0.23 0.76], 'lineStyle', '-', 'lineWidth', 2.4, 'label', 'Theta*');
styles.esdf_astar = struct('color', [0.13 0.62 0.18], 'lineStyle', '-',  'lineWidth', 1.7, 'label', 'ESDF-A*');
styles.ara_astar = struct('color', [0.92 0.56 0.14], 'lineStyle', '-',  'lineWidth', 2.4, 'label', 'ARA*');
styles.SA_CRP_Astar = struct('color', [0.88 0.16 0.10], 'lineStyle', '-', 'lineWidth', 3.3, 'label', 'SA-CRP-A*');
end

function draw_cuboid(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);
V = [x, y, z;
     x+dx, y, z;
     x+dx, y+dy, z;
     x, y+dy, z;
     x, y, z+dz;
     x+dx, y, z+dz;
     x+dx, y+dy, z+dz;
     x, y+dy, z+dz];
F = [1 2 3 4;
     5 6 7 8;
     1 2 6 5;
     2 3 7 6;
     3 4 8 7;
     4 1 5 8];
patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, 'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end

function draw_footprint(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); dx = b(4); dy = b(5);
patch(ax, [x x+dx x+dx x], [y y y+dy y+dy], faceColor, ...
    'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end
