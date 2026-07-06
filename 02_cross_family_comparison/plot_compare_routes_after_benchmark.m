function fig = plot_compare_routes_after_benchmark(densityLevel, runMode, seedBase, methodList)
%PLOT_COMPARE_ROUTES_AFTER_BENCHMARK Rebuild one benchmark map and overlay all methods.
% This is intended to be called at the end of main_benchmark_sec63_full.m so that
% a route-comparison figure pops up automatically after the benchmark finishes.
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
seed = seedBase + 1000 + 1;   % same seed rule as main_benchmark: first map of first density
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

fig = figure('Color','w','Name','Route comparison map','Position',[120 80 1450 820]);
ax = axes(fig);
hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on'); axis(ax, 'equal');
view(ax, 35, 24);

res = params.resolution;
mapSizeMeters = params.mapSize .* res;
xlim(ax, [1 mapSizeMeters(1)]);
ylim(ax, [1 mapSizeMeters(2)]);
zlim(ax, [1 mapSizeMeters(3)]);
xlabel(ax, 'X (m)');
ylabel(ax, 'Y (m)');
zlabel(ax, 'Z (m)');
title(ax, sprintf('Route comparison on %s density map (seed=%d)', densityLevel, seed), 'FontWeight','bold');

for i = 1:size(buildings,1)
    draw_cuboid(ax, buildings(i,:) * res, [0.78 0.84 0.88], [0.45 0.50 0.56], 0.14);
end

styles = get_method_styles();
legendHandles = gobjects(0);
legendLabels = {};

for i = 1:numel(methodList)
    if ~okList(i)
        continue;
    end
    path = paths{i} * res;
    [color, lineStyle, lineWidth, label] = style_for_method(methodList{i}, styles);
    h = plot3(ax, path(:,1), path(:,2), path(:,3), lineStyle, ...
        'Color', color, 'LineWidth', lineWidth);
    legendHandles(end+1) = h; %#ok<AGROW>
    legendLabels{end+1} = label; %#ok<AGROW>
end

s = startPt * res;
g = goalPt * res;
hStart = scatter3(ax, s(1), s(2), s(3), 120, 'filled', ...
    'MarkerFaceColor', [0.10 0.90 0.10], 'MarkerEdgeColor', 'k');
hGoal = scatter3(ax, g(1), g(2), g(3), 120, 'filled', ...
    'MarkerFaceColor', [0.90 0.10 0.90], 'MarkerEdgeColor', 'k');
legendHandles(end+1:end+2) = [hStart, hGoal];
legendLabels(end+1:end+2) = {'Start','Goal'};
legend(ax, legendHandles, legendLabels, 'Location', 'northeastoutside');
camproj(ax, 'perspective');

ann = compose_summary_text(methodList, okList, runStats);
annotation(fig, 'textbox', [0.73 0.02 0.25 0.12], 'String', ann, ...
    'FitBoxToText', 'on', 'BackgroundColor', 'w', 'EdgeColor', [0.7 0.7 0.7]);

figDir = fullfile(pwd, 'figs');
if ~exist(figDir, 'dir'), mkdir(figDir); end
saveas(fig, fullfile(figDir, sprintf('route_compare_%s_%s_seed%d.png', densityLevel, lower(runMode), seed)));
end

function txt = compose_summary_text(methodList, okList, runStats)
lines = {'Overlay summary:'};
for i = 1:numel(methodList)
    if okList(i)
        if isfield(runStats{i}, 'runtime')
            lines{end+1} = sprintf('%s: ok, %.3fs', methodList{i}, runStats{i}.runtime); %#ok<AGROW>
        else
            lines{end+1} = sprintf('%s: ok', methodList{i}); %#ok<AGROW>
        end
    else
        lines{end+1} = sprintf('%s: failed', methodList{i}); %#ok<AGROW>
    end
end
txt = strjoin(lines, newline);
end

function [color, lineStyle, lineWidth, label] = style_for_method(methodName, styles)
if isfield(styles, methodName)
    s = styles.(methodName);
else
    s = struct('color',[0 0 0], 'lineStyle','-', 'lineWidth',2.0, 'label',methodName);
end
color = s.color;
lineStyle = s.lineStyle;
lineWidth = s.lineWidth;
label = s.label;
end

function styles = get_method_styles()
styles.fixed_astar = struct('color',[0.00 0.45 0.85], 'lineStyle','-',  'lineWidth',2.2, 'label','Fixed A*');
styles.weighted_astar = struct('color',[0.00 0.70 0.90], 'lineStyle','-',  'lineWidth',2.2, 'label','Weighted A*');
styles.dynamic_weight_astar = struct('color',[0.15 0.70 0.45], 'lineStyle','-', 'lineWidth',2.2, 'label','Dynamic Weight A*');
styles.theta_astar = struct('color',[0.60 0.20 0.80], 'lineStyle','--', 'lineWidth',2.0, 'label','Theta*');
styles.esdf_astar = struct('color',[0.00 0.65 0.25], 'lineStyle','-',  'lineWidth',2.2, 'label','ESDF A*');
styles.ara_astar = struct('color',[0.95 0.55 0.10], 'lineStyle','-',  'lineWidth',2.2, 'label','ARA*');
styles.SA_CRP_Astar = struct('color',[0.90 0.15 0.10], 'lineStyle','-', 'lineWidth',2.8, 'label','SA-CRP-A*');
styles.chomp = struct('color',[0.92 0.35 0.70], 'lineStyle','--', 'lineWidth',2.2, 'label','CHOMP');
styles.aco = struct('color',[0.75 0.55 0.05], 'lineStyle','-.', 'lineWidth',2.1, 'label','ACO');
end

function draw_cuboid(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);
V = [x,y,z;
     x+dx,y,z;
     x+dx,y+dy,z;
     x,y+dy,z;
     x,y,z+dz;
     x+dx,y,z+dz;
     x+dx,y+dy,z+dz;
     x,y+dy,z+dz];
F = [1 2 3 4;
     5 6 7 8;
     1 2 6 5;
     2 3 7 6;
     3 4 8 7;
     4 1 5 8];
patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, 'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, 'LineWidth', 0.5, ...
    'HandleVisibility', 'off');
end
