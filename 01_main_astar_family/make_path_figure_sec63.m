function make_path_figure_sec63(fig, buildings, pathStore, successStore, startPt, goalPt, params, figTitle)
figure(fig);
clf(fig);
set(fig, 'Color', 'w');
set(groot, 'defaultAxesFontName', 'Times New Roman');
set(groot, 'defaultTextFontName', 'Times New Roman');
set(groot, 'defaultLegendFontName', 'Times New Roman');

coordScale = params.resolution;
axisSize   = params.mapSize .* coordScale;

% keep input for compatibility, but do not display a global title
if nargin < 8 %#ok<INUSD>
    figTitle = '';
end

% =========================
% Axes layout
% Left 3D panel lowered together with the legend
% Right top-view panel slightly smaller and moved further right
% Page margins enlarged by 1 cm
% =========================
set(fig, 'Units', 'centimeters');
figPos = get(fig, 'Position');
if figPos(3) < 36 || figPos(4) < 24
    figPos(3) = max(figPos(3), 36);
    figPos(4) = max(figPos(4), 24);
    set(fig, 'Position', figPos);
end

ax3d = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [2.9 1.8 13.8 13.8]);
hold(ax3d, 'on');
grid(ax3d, 'on');
box(ax3d, 'on');
axis(ax3d, 'equal');
view(ax3d, 40, 24);
camproj(ax3d, 'perspective');
ax3d.GridAlpha      = 0.08;
ax3d.MinorGridAlpha = 0.04;
ax3d.LineWidth      = 0.8;
ax3d.FontSize       = 16;
ax3d.FontName       = 'Times New Roman';
ax3d.Layer          = 'top';
xlim(ax3d, [1 axisSize(1)]);
ylim(ax3d, [1 axisSize(2)]);
zlim(ax3d, [1 axisSize(3)]);
xlabel(ax3d, 'X (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
ylabel(ax3d, 'Y (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
zlabel(ax3d, 'Z (m)', 'FontSize', 16, 'FontName', 'Times New Roman');

axTop = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [21 5.0 9.8 9.8]);
hold(axTop, 'on');
grid(axTop, 'on');
box(axTop, 'on');
axis(axTop, 'equal');
view(axTop, 2);
axTop.GridAlpha      = 0.08;
axTop.MinorGridAlpha = 0.04;
axTop.LineWidth      = 0.8;
axTop.FontSize       = 16;
axTop.FontName       = 'Times New Roman';
axTop.Layer          = 'top';
xlim(axTop, [1 axisSize(1)]);
ylim(axTop, [1 axisSize(2)]);
xlabel(axTop, 'X (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
ylabel(axTop, 'Y (m)', 'FontSize', 16, 'FontName', 'Times New Roman');

% Match top-view ticks/range to 3D panel x-y axes
axTop.XLim  = ax3d.XLim;
axTop.YLim  = ax3d.YLim;
axTop.XTick = ax3d.XTick;
axTop.YTick = ax3d.YTick;

% =========================
% Draw buildings
% =========================
buildingFace = [0.73 0.80 0.85];
buildingEdge = [0.52 0.59 0.64];
for i = 1:size(buildings, 1)
    b = buildings(i,:) * coordScale;
    draw_cuboid_local(ax3d, b, buildingFace, buildingEdge, 0.35);
    draw_footprint_local(axTop, b, buildingFace, buildingEdge, 0.5);
end

% =========================
% Draw paths
% =========================
styleMap    = get_method_style_map();
methodOrder = {'fixed_astar','weighted_astar','dynamic_weight_astar', ...
               'theta_astar','esdf_astar','ara_astar','SA_CRP_Astar'};

legendHandles = gobjects(0);
legendLabels  = {};

for i = 1:numel(methodOrder)
    fn = methodOrder{i};
    if isfield(pathStore, fn) && isfield(successStore, fn) && ...
            successStore.(fn) && ~isempty(pathStore.(fn))

        p  = pathStore.(fn) * coordScale;
        st = styleMap.(fn);

        h3 = plot3(ax3d, p(:,1), p(:,2), p(:,3), '-', ...
            'LineWidth', st.lineWidth, 'Color', st.color);

        plot(axTop, p(:,1), p(:,2), '-', ...
            'LineWidth', st.lineWidth, 'Color', st.color);

        legendHandles(end+1) = h3; %#ok<AGROW>
        legendLabels{end+1}  = st.label; %#ok<AGROW>
    end
end

% =========================
% Start / Goal
% =========================
s = startPt * coordScale;
g = goalPt  * coordScale;

hStart3 = scatter3(ax3d, s(1), s(2), s(3), 95, 'filled', ...
    'MarkerFaceColor', [0.12 0.86 0.18], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
hGoal3  = scatter3(ax3d, g(1), g(2), g(3), 95, 'filled', ...
    'MarkerFaceColor', [0.88 0.18 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);

scatter(axTop, s(1), s(2), 70, 'filled', ...
    'MarkerFaceColor', [0.12 0.86 0.18], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
scatter(axTop, g(1), g(2), 70, 'filled', ...
    'MarkerFaceColor', [0.88 0.18 0.88], 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);

legendHandles = [legendHandles, hStart3, hGoal3];
legendLabels  = [legendLabels, {'Start', 'Goal'}];

% Legend inside the 3D panel: 3 columns, centered near the top of the left panel
% moved downward by 1 cm
lgd = legend(ax3d, legendHandles, legendLabels, ...
    'Location', 'north', ...
    'NumColumns', 3, ...
    'FontSize', 16, ...
    'FontName', 'Times New Roman', ...
    'Box', 'on');
lgd.Color     = [1 1 1];
lgd.EdgeColor = [0.70 0.70 0.70];
lgd.ItemTokenSize = [18, 10];
lgd.Units = 'centimeters';
ax3dPos = get(ax3d, 'Position');   % [x y w h] in centimeters
lgd.Position = [ax3dPos(1) + 0.8, ax3dPos(2) + ax3dPos(4) - 2.8, ax3dPos(3) - 1.6, 2.2];


% Subtitles at the bottom center of each panel
figTitleLower = lower(figTitle);
if contains(figTitleLower, 'low-density')
    sub3d = '(a) Low-density scenario (3D view)';
    subTop = '(b) Low-density scenario (top view)';
elseif contains(figTitleLower, 'medium-density')
    sub3d = '(c) Medium-density scenario (3D view)';
    subTop = '(d) Medium-density scenario (top view)';
elseif contains(figTitleLower, 'high-density')
    sub3d = '(e) High-density scenario (3D view)';
    subTop = '(f) High-density scenario (top view)';
else
    sub3d = '(a) 3D view';
    subTop = '(b) Top view';
end

annotation(fig, 'textbox', [0.08, 0.1, 0.37, 0.04], ...
    'String', sub3d, ...
    'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', ...
    'FontSize', 16, ...
    'FontWeight', 'normal', ...
    'Interpreter', 'none');

annotation(fig, 'textbox', [0.58, 0.1, 0.29, 0.04], ...
    'String', subTop, ...
    'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', ...
    'FontSize', 16, ...
    'FontWeight', 'normal', ...
    'Interpreter', 'none');

hold(ax3d, 'off');
hold(axTop, 'off');
end

function styleMap = get_method_style_map()
styleMap = struct();

styleMap.fixed_astar.label = 'Fixed A*';
styleMap.fixed_astar.color = [0.10 0.45 0.82];
styleMap.fixed_astar.lineWidth = 1.5;

styleMap.weighted_astar.label = 'Weighted A*';
styleMap.weighted_astar.color = [0.15 0.68 0.88];
styleMap.weighted_astar.lineWidth = 1.5;

styleMap.dynamic_weight_astar.label = 'Dynamic Weight A*';
styleMap.dynamic_weight_astar.color = [0.24 0.68 0.46];
styleMap.dynamic_weight_astar.lineWidth = 1.5;

styleMap.theta_astar.label = 'Theta*';
styleMap.theta_astar.color = [0.46 0.24 0.76];
styleMap.theta_astar.lineWidth = 2.2;

styleMap.esdf_astar.label = 'ESDF-A*';
styleMap.esdf_astar.color = [0.00 0.62 0.28];
styleMap.esdf_astar.lineWidth = 1.6;

styleMap.ara_astar.label = 'ARA*';
styleMap.ara_astar.color = [0.86 0.56 0.12];
styleMap.ara_astar.lineWidth = 2.2;

styleMap.SA_CRP_Astar.label = 'SA-CRP-A*';
styleMap.SA_CRP_Astar.color = [0.92 0.22 0.10];
styleMap.SA_CRP_Astar.lineWidth = 3.2;
end

function draw_cuboid_local(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3);
dx = b(4); dy = b(5); dz = b(6);

V = [ ...
    x,     y,     z;
    x+dx,  y,     z;
    x+dx,  y+dy,  z;
    x,     y+dy,  z;
    x,     y,     z+dz;
    x+dx,  y,     z+dz;
    x+dx,  y+dy,  z+dz;
    x,     y+dy,  z+dz];

F = [ ...
    1 2 3 4;
    5 6 7 8;
    1 2 6 5;
    2 3 7 6;
    3 4 8 7;
    4 1 5 8];

patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, ...
    'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha, ...
    'LineWidth', 0.5, ...
    'HandleVisibility', 'off');
end

function draw_footprint_local(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2);
dx = b(4); dy = b(5);
patch(ax, [x x+dx x+dx x], [y y y+dy y+dy], faceColor, ...
    'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, 'LineWidth', 0.35, ...
    'HandleVisibility', 'off');
end
