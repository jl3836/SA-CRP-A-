function fig = plot_sec35_tracking_result_combined_scene(figFile, resultList)
% Combined Appendix E interface-checking figure.
% Left column: obstacle scene + final path + continuous reference + tracked trajectory.
% Right column: corresponding position error norm.
%
% resultList should be a 1x3 cell array, each element containing a struct
% with fields: buildings, pathFinal, ref, trk, params, density, mapId.

if nargin < 1
    figFile = '';
end
if nargin < 2 || isempty(resultList)
    error('resultList is required.');
end

fontName = 'Times New Roman';
fontSize = 12;

fig = figure('Color', 'w', 'Position', [80 40 1350 1780], 'Visible', 'on');
tl = tiledlayout(fig, 3, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

for k = 1:numel(resultList)
    s = resultList{k};
    coordScale = s.params.resolution;
    pf = s.pathFinal * coordScale;
    maxX = s.params.mapSizeMeters(1);
    maxY = s.params.mapSizeMeters(2);
    maxZ = s.params.mapSizeMeters(3);

    % ---- left column: scene + reference-tracking ----
    axL = nexttile(tl, 2*k-1);
    hold(axL, 'on'); grid(axL, 'on'); box(axL, 'on');
    set(axL, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);

    for i = 1:size(s.buildings, 1)
        draw_cuboid_sec35_tracking_combined(axL, s.buildings(i,:) * coordScale, ...
            [0.76 0.84 0.88], [0.62 0.70 0.76], 0.15);
    end

    hFinal = plot3(axL, pf(:,1), pf(:,2), pf(:,3), '--', 'LineWidth', 1.9, ...
        'Color', [0.55 0.55 0.55], 'DisplayName', 'final path');
    hRef = plot3(axL, s.ref.pos(:,1), s.ref.pos(:,2), s.ref.pos(:,3), '-', ...
        'LineWidth', 2.5, 'Color', [0.15 0.45 0.90], 'DisplayName', 'continuous reference trajectory');
    hTracked = plot3(axL, s.trk.pos(:,1), s.trk.pos(:,2), s.trk.pos(:,3), '-', ...
        'LineWidth', 2.1, 'Color', [0.85 0.20 0.10], 'DisplayName', 'tracked trajectory');
    hStart = scatter3(axL, pf(1,1), pf(1,2), pf(1,3), 58, 'filled', ...
        'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k', 'DisplayName', 'start');
    hGoal = scatter3(axL, pf(end,1), pf(end,2), pf(end,3), 58, 'filled', ...
        'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k', 'DisplayName', 'goal');

    xlim(axL, [0, maxX]);
    ylim(axL, [0, maxY]);
    zlim(axL, [0, maxZ]);
    axis(axL, 'equal');
    daspect(axL, [1 1 1]);
    pbaspect(axL, [1 1 0.42]);
    view(axL, 34, 24);
    camproj(axL, 'orthographic');
    xlabel(axL, 'X (m)', 'FontName', fontName, 'FontSize', fontSize);
    ylabel(axL, 'Y (m)', 'FontName', fontName, 'FontSize', fontSize);
    hz = zlabel(axL, 'Z (m)', 'FontName', fontName, 'FontSize', fontSize);
    hz.Units = 'normalized';
    hz.Position = hz.Position + [0.05, 0, 0];

    % ---- right column: position error ----
    axR = nexttile(tl, 2*k);
    hold(axR, 'on'); grid(axR, 'on'); box(axR, 'on');
    set(axR, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);
    [tErrPlot, errPlot] = make_error_plot_series_sec35_combined(s.trk.t, s.trk.errNorm);
    plot(axR, tErrPlot, errPlot, '-', 'LineWidth', 0.9, 'Color', [0.20 0.20 0.20]);
    xlabel(axR, 'Time (s)', 'FontName', fontName, 'FontSize', fontSize);
    ylabel(axR, 'Position error norm (m)', 'FontName', fontName, 'FontSize', fontSize);

    finiteT = tErrPlot(isfinite(tErrPlot));
    if isempty(finiteT)
        xlim(axR, [0, 1]);
    else
        xlim(axR, [0, max(finiteT)]);
    end
    [yMax, yTicks] = choose_error_y_axis_sec35_combined(s.trk.errNorm);
    ylim(axR, [0, yMax]);
    set(axR, 'YTick', yTicks);
    force_plain_y_axis_sec35_combined(axR);

    switch lower(char(s.density))
        case 'low'
            leftCaption = '(a) Low-density reference-tracking';
            rightCaption = '(b) Low-density position error';
        case 'medium'
            leftCaption = '(c) Medium-density reference-tracking';
            rightCaption = '(d) Medium-density position error';
        case 'high'
            leftCaption = '(e) High-density reference-tracking';
            rightCaption = '(f) High-density position error';
        otherwise
            leftCaption = sprintf('(%c) Reference-tracking', char('a' + 2*k - 2));
            rightCaption = sprintf('(%c) Position error', char('a' + 2*k - 1));
    end
    title(axL, leftCaption, 'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');
    title(axR, rightCaption, 'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');

    if k == 1
        legendHandles = [hFinal hRef hTracked hStart hGoal]; %#ok<NASGU>
    end
end

% Shared legend at the bottom. Use dummy objects to keep the legend stable.
axLeg = axes('Parent', fig, 'Position', [0.10 0.010 0.80 0.035], 'Visible', 'off');
hold(axLeg, 'on');
lg1 = plot(axLeg, nan, nan, '--', 'LineWidth', 1.9, 'Color', [0.55 0.55 0.55]);
lg2 = plot(axLeg, nan, nan, '-',  'LineWidth', 2.5, 'Color', [0.15 0.45 0.90]);
lg3 = plot(axLeg, nan, nan, '-',  'LineWidth', 2.1, 'Color', [0.85 0.20 0.10]);
lg4 = plot(axLeg, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 6, ...
    'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k');
lg5 = plot(axLeg, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 6, ...
    'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k');
lgd = legend(axLeg, [lg1 lg2 lg3 lg4 lg5], ...
    {'final path', 'continuous reference trajectory', 'tracked trajectory', 'start', 'goal'}, ...
    'Orientation', 'horizontal', 'NumColumns', 5, 'Location', 'none', 'Box', 'off');
lgd.FontName = fontName;
lgd.FontSize = 11;
lgd.Units = 'normalized';
lgd.Position = [0.12 0.010 0.78 0.035];

if nargin >= 1 && ~isempty(figFile)
    export_sec35_combined_scene(fig, figFile);
end
end

function export_sec35_combined_scene(fig, figFile)
[~,~,ext] = fileparts(figFile);
if strcmpi(ext, '.pdf')
    exportgraphics(fig, figFile, 'ContentType', 'image', 'Resolution', 300);
else
    exportgraphics(fig, figFile, 'Resolution', 300);
end
end

function [tPlot, yPlot] = make_error_plot_series_sec35_combined(t, y)
% Insert NaN breaks before non-increasing time samples so MATLAB does not
% connect separate or repeated-time segments with artificial vertical lines.
t = t(:);
y = y(:);
n = min(numel(t), numel(y));
t = t(1:n);
y = y(1:n);
tPlot = nan(0,1);
yPlot = nan(0,1);
for i = 1:n
    if i > 1 && (~isfinite(t(i)) || ~isfinite(t(i-1)) || t(i) <= t(i-1))
        tPlot(end+1,1) = NaN; %#ok<AGROW>
        yPlot(end+1,1) = NaN; %#ok<AGROW>
    end
    tPlot(end+1,1) = t(i); %#ok<AGROW>
    yPlot(end+1,1) = y(i); %#ok<AGROW>
end
end

function [yMax, yTicks] = choose_error_y_axis_sec35_combined(errNorm)
finiteErr = errNorm(isfinite(errNorm));
if isempty(finiteErr)
    maxErr = 0;
else
    maxErr = max(finiteErr);
end
rawMax = max(0.035, 1.10 * maxErr);
if rawMax <= 0.06
    roundStep = 0.005;
    tickStep = 0.005;
elseif rawMax <= 0.15
    roundStep = 0.01;
    tickStep = 0.02;
else
    roundStep = 0.01;
    tickStep = 0.05;
end
yMax = max(roundStep, ceil(rawMax / roundStep) * roundStep);
yTicks = 0:tickStep:yMax;
if yTicks(end) < yMax
    yTicks(end+1) = yMax;
end
end

function force_plain_y_axis_sec35_combined(ax)
% Force ordinary decimal tick labels and suppress scientific notation.
try
    ax.YAxis.Exponent = 0;
catch
end
try
    ax.YRuler.Exponent = 0;
catch
end
try
    ytickformat(ax, '%.3f');
catch
end
yt = get(ax, 'YTick');
labels = arrayfun(@(v) sprintf('%.3f', v), yt, 'UniformOutput', false);
set(ax, 'YTickLabelMode', 'manual', 'YTickLabel', labels);
end

function draw_cuboid_sec35_tracking_combined(ax, b, faceColor, edgeColor, faceAlpha)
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
    'FaceColor', faceColor, 'EdgeColor', edgeColor, 'FaceAlpha', faceAlpha, ...
    'LineWidth', 0.35);
set(h, 'HandleVisibility', 'off');
if isprop(h, 'Annotation') && isprop(h.Annotation, 'LegendInformation')
    h.Annotation.LegendInformation.IconDisplayStyle = 'off';
end
end
