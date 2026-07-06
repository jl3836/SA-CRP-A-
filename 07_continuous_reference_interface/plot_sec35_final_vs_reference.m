function plot_sec35_final_vs_reference(figFile, buildings, finalPath, ref, params, density, mapId)
% Smaller paper-style figure with bottom subtitle.
fig = figure('Color', 'w', 'Position', [100 80 980 560]);

% Centered and slightly smaller overall.
ax = axes('Parent', fig, 'Position', [0.17 0.20 0.46 0.58]);
hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');

fontName = 'Times New Roman';
fontSize = 16;
set(ax, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);

coordScale = params.resolution;

% ---------------- obstacles ----------------
for i = 1:size(buildings,1)
    draw_cuboid_sec35(ax, buildings(i,:) * coordScale, ...
        [0.75 0.82 0.86], [0.60 0.68 0.74], 0.35);
end

% ---------------- paths ----------------
pf = finalPath * coordScale;

h1 = plot3(ax, pf(:,1), pf(:,2), pf(:,3), '--', ...
    'LineWidth', 2.0, ...
    'Color', [0.55 0.55 0.55], ...
    'DisplayName', 'final path');

h2 = plot3(ax, ref.pos(:,1), ref.pos(:,2), ref.pos(:,3), '-', ...
    'LineWidth', 2.8, ...
    'Color', [0.15 0.45 0.90], ...
    'DisplayName', 'continuous reference trajectory');

h3 = scatter3(ax, pf(1,1), pf(1,2), pf(1,3), 90, 'filled', ...
    'MarkerFaceColor', [0.10 0.85 0.10], ...
    'MarkerEdgeColor', 'k', ...
    'DisplayName', 'start');

h4 = scatter3(ax, pf(end,1), pf(end,2), pf(end,3), 90, 'filled', ...
    'MarkerFaceColor', [0.95 0.10 0.85], ...
    'MarkerEdgeColor', 'k', ...
    'DisplayName', 'goal');

% ---------------- labels ----------------
xlabel(ax, 'X (m)', 'FontName', fontName, 'FontSize', fontSize);
ylabel(ax, 'Y (m)', 'FontName', fontName, 'FontSize', fontSize);
hz = zlabel(ax, 'Z (m)', 'FontName', fontName, 'FontSize', fontSize);
title(ax, '');

% ---------------- axis range ----------------
xlim(ax, [0, params.mapSizeMeters(1)]);
ylim(ax, [0, params.mapSizeMeters(2)]);
zlim(ax, [0, params.mapSizeMeters(3)]);

axis(ax, 'equal');
daspect(ax, [1 1 1]);
pbaspect(ax, [1 1 0.42]);
view(ax, 37, 24);
camproj(ax, 'orthographic');

% Move the native Z-axis label outward without changing the axes size.
drawnow;
hz.Units = 'normalized';
hz.Position = [-0.10, 0.52, 0];
hz.Rotation = 90;

% ---------------- legend on top ----------------
lgd = legend(ax, [h1, h2, h3, h4], ...
    {'final path', 'continuous reference trajectory', 'start', 'goal'}, ...
    'Location', 'northoutside', ...
    'Orientation', 'horizontal');
lgd.FontName = fontName;
lgd.FontSize = fontSize;
lgd.Box = 'on';
lgd.NumColumns = 4;

% Automatically center and move slightly downward.
drawnow;
lgd.Units = 'normalized';
pos = lgd.Position;
pos(1) = 0.5 - pos(3)/2 - 0.04;
pos(2) = pos(2) - 0.012;
lgd.Position = pos;

% ---------------- bottom subtitle ----------------
switch lower(string(density))
    case "low"
        sub = '(a) Low-density scenario';
    case "medium"
        sub = '(b) Medium-density scenario';
    case "high"
        sub = '(c) High-density scenario';
    otherwise
        sub = '(a) Scenario';
end

annotation(fig, 'textbox', [0.17, 0.06, 0.46, 0.05], ...
    'String', sub, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');

export_sec35_final_vs_reference(fig, figFile);
close(fig);
end

function export_sec35_final_vs_reference(fig, figFile)
[~,~,ext] = fileparts(figFile);
if strcmpi(ext, '.pdf')
    exportgraphics(fig, figFile, 'ContentType', 'image', 'Resolution', 300);
else
    exportgraphics(fig, figFile, 'Resolution', 300);
end
end

function draw_cuboid_sec35(ax, b, faceColor, edgeColor, faceAlpha)
x = b(1); y = b(2); z = b(3); dx = b(4); dy = b(5); dz = b(6);
V = [x y z;
     x+dx y z;
     x+dx y+dy z;
     x y+dy z;
     x y z+dz;
     x+dx y z+dz;
     x+dx y+dy z+dz;
     x y+dy z+dz];
F = [1 2 3 4;
     5 6 7 8;
     1 2 6 5;
     2 3 7 6;
     3 4 8 7;
     4 1 5 8];

h = patch(ax, 'Vertices', V, 'Faces', F, ...
    'FaceColor', faceColor, ...
    'EdgeColor', edgeColor, ...
    'FaceAlpha', faceAlpha);

set(h, 'HandleVisibility', 'off');
if isprop(h, 'Annotation') && isprop(h.Annotation, 'LegendInformation')
    h.Annotation.LegendInformation.IconDisplayStyle = 'off';
end
end
