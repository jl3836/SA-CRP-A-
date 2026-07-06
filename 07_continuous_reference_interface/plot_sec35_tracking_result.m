function plot_sec35_tracking_result(figFile, finalPath, ref, trk, params, density, mapId, buildings)
% Paper-style figure with aligned left/right panels.
% Updates:
% 1) left and right panels vertically aligned;
% 2) all three legend entries visible, arranged in two rows with the third centered;
% 3) legend boxes removed;
% 4) Z-axis label moved closer to the Z axis;
% 5) optional obstacle scene, start and goal markers are overlaid on the left panel.

fig = figure('Color','w', 'Position', [100 80 1120 560]);

% Left/right panels aligned vertically.
ax1 = axes('Parent', fig, 'Position', [0.06 0.13 0.39 0.60]);
ax2 = axes('Parent', fig, 'Position', [0.57 0.20 0.31 0.56]);

if nargin < 8
    buildings = [];
end

coordScale = params.resolution;
pf = finalPath * coordScale;

fontName = 'Times New Roman';
fontSize = 16;

% ---- left panel: obstacle scene + interface-checking trajectories ----
hold(ax1, 'on'); grid(ax1, 'on'); box(ax1, 'on');
set(ax1, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);

% Draw buildings first so trajectories remain visually dominant.
if ~isempty(buildings)
    for i = 1:size(buildings, 1)
        draw_cuboid_sec35_tracking(ax1, buildings(i,:) * coordScale, ...
            [0.76 0.84 0.88], [0.62 0.70 0.76], 0.16);
    end
end

hFinal = plot3(ax1, pf(:,1), pf(:,2), pf(:,3), '--', 'LineWidth', 2.0, ...
    'Color', [0.55 0.55 0.55]);
hRef = plot3(ax1, ref.pos(:,1), ref.pos(:,2), ref.pos(:,3), '-', 'LineWidth', 2.6, ...
    'Color', [0.15 0.45 0.90]);
hTracked = plot3(ax1, trk.pos(:,1), trk.pos(:,2), trk.pos(:,3), '-', 'LineWidth', 2.2, ...
    'Color', [0.85 0.20 0.10]);
hStart = scatter3(ax1, pf(1,1), pf(1,2), pf(1,3), 64, 'filled', ...
    'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k');
hGoal = scatter3(ax1, pf(end,1), pf(end,2), pf(end,3), 64, 'filled', ...
    'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k');

title(ax1, '');

maxX = params.mapSizeMeters(1);
maxY = params.mapSizeMeters(2);
maxZ = params.mapSizeMeters(3);

xlim(ax1, [0, maxX]);
ylim(ax1, [0, maxY]);
zlim(ax1, [0, maxZ]);

axis(ax1, 'equal');
daspect(ax1, [1 1 1]);
pbaspect(ax1, [1 1 0.50]);
view(ax1, 34, 24);
camproj(ax1, 'perspective');

% Manual X/Y labels plus native Z label.  The Z label is moved in
% normalized axes units so it remains visible and does not shrink the panel.
xlabel(ax1, '');
ylabel(ax1, '');
hz1 = zlabel(ax1, 'Z (m)', 'FontName', fontName, 'FontSize', fontSize);
text(ax1, 0.52 * maxX, -0.34 * maxY, 0, 'X (m)', ...
    'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'Rotation', -8, 'Clipping', 'off');
text(ax1, 1.26 * maxX, 0.52 * maxY, 0, 'Y (m)', ...
    'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'Rotation', 27, 'Clipping', 'off');
drawnow;
hz1.Units = 'normalized';
hz1.Position = [-0.105, 0.53, 0];
hz1.Rotation = 90;

% ---- right panel: tracking error ----
hold(ax2, 'on'); grid(ax2, 'on'); box(ax2, 'on');
set(ax2, 'FontName', fontName, 'FontSize', fontSize, 'LineWidth', 1.0);
[tErrPlot, errPlot] = make_error_plot_series_sec35(trk.t, trk.errNorm);
plot(ax2, tErrPlot, errPlot, '-', 'LineWidth', 0.9, 'Color', [0.20 0.20 0.20]);
xlabel(ax2, 'Time (s)', 'FontName', fontName, 'FontSize', fontSize);
ylabel(ax2, 'Position error norm (m)', 'FontName', fontName, 'FontSize', fontSize);
title(ax2, '');

finiteT = tErrPlot(isfinite(tErrPlot));
if isempty(finiteT)
    xlim(ax2, [0, 1]);
else
    xlim(ax2, [0, max(finiteT)]);
end
[yMax, yTicks] = choose_error_y_axis_sec35(trk.errNorm);
ylim(ax2, [0, yMax]);
set(ax2, 'YTick', yTicks);
force_plain_y_axis_sec35(ax2);

% ---- legend above left panel: shared symbols for the scene-tracking panel ----
% Use invisible helper axes so the legend does not overlap the 3-D panel.
axL1 = axes('Parent', fig, 'Position', [0.03 0.780 0.48 0.055], 'Visible', 'off');
hold(axL1, 'on');
lt0 = plot(axL1, nan, nan, '--', 'LineWidth', 2.0, 'Color', [0.55 0.55 0.55]);
lt1 = plot(axL1, nan, nan, '-',  'LineWidth', 2.6, 'Color', [0.15 0.45 0.90]);
lgdTop = legend(axL1, [lt0, lt1], {'final path', 'continuous reference trajectory'}, ...
    'Orientation', 'horizontal', 'NumColumns', 2, 'Location', 'none', 'Box', 'off');
lgdTop.FontName = fontName;
lgdTop.FontSize = fontSize;
lgdTop.Units = 'normalized';
lgdTop.Position = [0.04 0.720 0.45 0.05];

axL2 = axes('Parent', fig, 'Position', [0.02 0.710 0.46 0.05], 'Visible', 'off');
hold(axL2, 'on');
lt2 = plot(axL2, nan, nan, '-', 'LineWidth', 2.2, 'Color', [0.85 0.20 0.10]);
lt3 = plot(axL2, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 6, ...
    'MarkerFaceColor', [0.10 0.85 0.10], 'MarkerEdgeColor', 'k');
lt4 = plot(axL2, nan, nan, 'o', 'LineStyle', 'none', 'MarkerSize', 6, ...
    'MarkerFaceColor', [0.95 0.10 0.85], 'MarkerEdgeColor', 'k');
lgdBottom = legend(axL2, [lt2, lt3, lt4], {'tracked trajectory', 'start', 'goal'}, ...
    'Orientation', 'horizontal', 'NumColumns', 3, 'Location', 'none', 'Box', 'off');
lgdBottom.FontName = fontName;
lgdBottom.FontSize = fontSize;
lgdBottom.Units = 'normalized';
lgdBottom.Position = [0.070 0.670 0.36 0.04];

% ---- subtitles ----
switch lower(string(density))
    case "low"
        sub1 = '(a) Low-density reference-tracking';
        sub2 = '(b) Low-density position error';
    case "medium"
        sub1 = '(c) Medium-density reference-tracking';
        sub2 = '(d) Medium-density position error';
    case "high"
        sub1 = '(e) High-density reference-tracking';
        sub2 = '(f) High-density position error';
    otherwise
        sub1 = '(a) Reference-tracking';
        sub2 = '(b) Position error';
end

annotation(fig, 'textbox', [0.08, 0.06, 0.33, 0.05], ...
    'String', sub1, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');
annotation(fig, 'textbox', [0.57, 0.06, 0.31, 0.05], ...
    'String', sub2, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontName', fontName, 'FontSize', fontSize, 'FontWeight', 'normal');

export_sec35_tracking_figure(fig, figFile);
close(fig);
end


function export_sec35_tracking_figure(fig, figFile)
%EXPORT_SEC35_TRACKING_FIGURE Robust paper-quality export.
% If figFile ends with .pdf, this function exports a 300-dpi image-backed PDF
% to avoid slow vectorization warnings for dense 3-D scene content.
% If figFile ends with .png, it exports a 300-dpi PNG.
[~,~,ext] = fileparts(figFile);
ext = lower(ext);
set(fig, 'Color', 'w');
set(fig, 'PaperPositionMode', 'auto');
set(fig, 'InvertHardcopy', 'off');
drawnow;

switch ext
    case '.pdf'
        pngFile = replace_extension_sec35(figFile, '.png');
        export_png_sec35(fig, pngFile);
        export_pdf_sec35(fig, figFile);
    case '.png'
        export_png_sec35(fig, figFile);
    otherwise
        % Default to PDF if the caller forgets an extension.
        figFile = [figFile, '.pdf'];
        pngFile = replace_extension_sec35(figFile, '.png');
        export_png_sec35(fig, pngFile);
        export_pdf_sec35(fig, figFile);
end
end

function export_pdf_sec35(fig, figFile)
try
    exportgraphics(fig, figFile, 'ContentType', 'image', ...
        'Resolution', 300, 'BackgroundColor', 'white');
catch pdfErr
    try
        print(fig, figFile, '-dpdf', '-opengl', '-r300', '-bestfit');
    catch printErr
        warning('sec35:PdfExportFailed', ...
            'PDF export failed for %s: %s; fallback failed: %s', ...
            figFile, pdfErr.message, printErr.message);
    end
end
end

function export_png_sec35(fig, figFile)
try
    exportgraphics(fig, figFile, 'Resolution', 300, 'BackgroundColor', 'white');
catch
    print(fig, figFile, '-dpng', '-r300');
end
end

function outFile = replace_extension_sec35(inFile, newExt)
[folder, name] = fileparts(inFile);
outFile = fullfile(folder, [name, newExt]);
end

function [tPlot, yPlot] = make_error_plot_series_sec35(t, y)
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

function [yMax, yTicks] = choose_error_y_axis_sec35(errNorm)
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

function force_plain_y_axis_sec35(ax)
% Force ordinary decimal tick labels and suppress scientific notation.
% This is more robust than only setting ax.YAxis.Exponent = 0 because
% different MATLAB versions handle ruler exponents differently during saveas/export.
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

function draw_cuboid_sec35_tracking(ax, b, faceColor, edgeColor, faceAlpha)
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
