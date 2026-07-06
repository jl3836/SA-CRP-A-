function fig = plot_sec35_final_vs_reference_combined(figFile, resultList)
% Plot low/medium/high-density final-vs-reference scenes in one figure.
% A shared legend is placed at the bottom center.
% The figure is kept open so it is shown in the MATLAB window.
%
% resultList should be a 1x3 cell array, each element containing a struct
% with fields: buildings, pathFinal, ref, params, density, mapId.

if nargin < 1
    figFile = '';
end
if nargin < 2 || isempty(resultList)
    error('resultList is required.');
end

fontName = 'Times New Roman';
fontSize = 16;   % enlarged by 2 pt relative to the previous 14-pt version

fig = figure('Color', 'w', 'Position', [120 5 1040 2400], 'Visible', 'on');
tl = tiledlayout(fig, 3, 1, 'TileSpacing', 'loose', 'Padding', 'loose');

allAxes = gobjects(1, numel(resultList));
legendHandles = gobjects(1, 4);

for k = 1:numel(resultList)
    s = resultList{k};
    ax = nexttile(tl, k);
    allAxes(k) = ax;
    hold(ax, 'on'); grid(ax, 'on'); box(ax, 'on');
    set(ax, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);

    coordScale = s.params.resolution;

    % obstacles
    for i = 1:size(s.buildings,1)
        draw_cuboid_sec35_combined(ax, s.buildings(i,:) * coordScale, ...
            [0.75 0.82 0.86], [0.60 0.68 0.74], 0.35);
    end

    % paths
    pf = s.pathFinal * coordScale;
    h1 = plot3(ax, pf(:,1), pf(:,2), pf(:,3), '--', ...
        'LineWidth', 2.0, 'Color', [0.55 0.55 0.55], 'DisplayName', 'final path');
    h2 = plot3(ax, s.ref.pos(:,1), s.ref.pos(:,2), s.ref.pos(:,3), '-', ...
        'LineWidth', 2.8, 'Color', [0.15 0.45 0.90], 'DisplayName', 'continuous reference trajectory');
    h3 = scatter3(ax, pf(1,1), pf(1,2), pf(1,3), 100, 'filled', ...
        'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k', 'DisplayName', 'start');
    h4 = scatter3(ax, pf(end,1), pf(end,2), pf(end,3), 100, 'filled', ...
        'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k', 'DisplayName', 'goal');

    if k == 1
        legendHandles = [h1 h2 h3 h4];
    end

    maxX = s.params.mapSizeMeters(1);
    maxY = s.params.mapSizeMeters(2);
    maxZ = s.params.mapSizeMeters(3);

    xlim(ax, [0, maxX]);
    ylim(ax, [0, maxY]);
    zlim(ax, [0, maxZ]);

    axis(ax, 'equal');
    daspect(ax, [1 1 1]);
    pbaspect(ax, [1 1 0.36]);
    view(ax, 37, 24);
    camproj(ax, 'orthographic');

    % Remove the default axis labels and replace them with manually placed labels
    % so they visually follow the axis directions better in the fixed 3D view.
    xlabel(ax, '');
    ylabel(ax, '');
    zlabel(ax, '');

    text(ax, 0.52 * maxX, -0.36 * maxY, 0, 'X (m)', ...
        'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'Rotation', -8, 'Clipping', 'off');

    text(ax, 1.32 * maxX, 0.52 * maxY, 0, 'Y (m)', ...
        'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'Rotation', 27, 'Clipping', 'off');

    text(ax, -0.20 * maxX, 0.03 * maxY, 0.55 * maxZ, 'Z (m)', ...
        'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'Rotation', 90, 'Clipping', 'off');

    switch lower(char(s.density))
        case 'low'
            sub = '(a) Low-density scenario';
        case 'medium'
            sub = '(b) Medium-density scenario';
        case 'high'
            sub = '(c) High-density scenario';
        otherwise
            sub = sprintf('(%c) Scenario', char('a' + k - 1));
    end
    text(ax, 0.5, -0.18, sub, 'Units', 'normalized', ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
        'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');
end

% shared legend at bottom center using two centered rows
% Row 1: final path / continuous reference trajectory
axL1 = axes('Parent', fig, 'Position', [0.18 0.018 0.64 0.028], 'Visible', 'off');
hold(axL1, 'on');
lh1 = plot(axL1, nan, nan, '--', 'LineWidth', 2.0, 'Color', [0.55 0.55 0.55]);
lh2 = plot(axL1, nan, nan, '-',  'LineWidth', 2.8, 'Color', [0.15 0.45 0.90]);
lgd1 = legend(axL1, [lh1, lh2], ...
    {'final path', 'continuous reference trajectory'}, ...
    'Orientation', 'horizontal', 'NumColumns', 2, 'Location', 'none', 'Box', 'off');
lgd1.FontName = fontName;
lgd1.FontSize = fontSize;
lgd1.Units = 'normalized';
lgd1.Position = [0.24 0.018 0.64 0.028];

% Row 2: start / goal, centered independently
axL2 = axes('Parent', fig, 'Position', [0.36 -0.005 0.28 0.028], 'Visible', 'off');
hold(axL2, 'on');
lh3 = plot(axL2, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 7, ...
    'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k');
lh4 = plot(axL2, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 7, ...
    'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k');
lgd2 = legend(axL2, [lh3, lh4], {'start', 'goal'}, ...
    'Orientation', 'horizontal', 'NumColumns', 2, 'Location', 'none', 'Box', 'off');
lgd2.FontName = fontName;
lgd2.FontSize = fontSize;
lgd2.Units = 'normalized';
lgd2.Position = [0.42 -0.005 0.28 0.028];

if nargin >= 1 && ~isempty(figFile)
    export_sec35_final_vs_reference_combined(fig, figFile);
end
end

function export_sec35_final_vs_reference_combined(fig, figFile)
[~,~,ext] = fileparts(figFile);
if strcmpi(ext, '.pdf')
    exportgraphics(fig, figFile, 'ContentType', 'image', 'Resolution', 300);
else
    exportgraphics(fig, figFile, 'Resolution', 300);
end
end

function draw_cuboid_sec35_combined(ax, b, faceColor, edgeColor, faceAlpha)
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
    'FaceColor', faceColor, 'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha);
set(h, 'HandleVisibility', 'off');
if isprop(h, 'Annotation') && isprop(h.Annotation, 'LegendInformation')
    h.Annotation.LegendInformation.IconDisplayStyle = 'off';
end
end
