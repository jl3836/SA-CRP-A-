function figurePaths = plot_semireal_case_figures()
%PLOT_SEMIREAL_CASE_FIGURES Export semireal urban case study figures.

projectRoot = semireal_project_root();
addpath(fullfile(projectRoot, '02_cross_family_comparison'));
addpath(fileparts(mfilename('fullpath')));

resultsDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'results');
pathsFile = fullfile(resultsDir, 'semireal_case_paths.mat');
if ~exist(pathsFile, 'file')
    run_semireal_case(false);
end

S = load(pathsFile, 'occ', 'buildingFootprints', 'buildingHeights', ...
    'startPt', 'goalPt', 'params', 'methodList', 'pathStore', ...
    'rawPathStore', 'statsStore', 'metricsTable');

figDir = fullfile(projectRoot, '03_semireal_city_cases', 'workspace', 'figures');
if ~exist(figDir, 'dir'), mkdir(figDir); end

set_semireal_plot_defaults();
makeSearchModeSequenceFigure = false;

proposedPath = get_path_from_store(S.pathStore, 'SA_CRP_Astar');
if isempty(proposedPath)
    error('No successful proposed path found in %s. Run run_semireal_case first.', pathsFile);
end
profile = compute_semireal_decision_profile(S.occ, proposedPath, S.params);

figurePaths = {};
figurePaths = [figurePaths; make_path_comparison_ab_figure(figDir, S)]; %#ok<AGROW>
figurePaths = [figurePaths; make_adaptation_diagnostics_abc_figure(figDir, S, profile)]; %#ok<AGROW>
if makeSearchModeSequenceFigure
    searchProfile = compute_semireal_search_mode_profile(S, 'SA_CRP_Astar');
    if ~isempty(searchProfile.modeNumeric)
        figurePaths = [figurePaths; make_search_mode_sequence_figure(figDir, searchProfile)]; %#ok<AGROW>
    end
end

fprintf('Semireal figures use saved riskSearchRadiusMeters=%.1f m, maxSenseDist=%.1f m.\n', ...
    S.params.riskSearchRadiusMeters, S.params.maxSenseDist);
fprintf('Saved semireal figures under: %s\n', figDir);
for i = 1:numel(figurePaths)
    fprintf('  %s\n', figurePaths{i});
end
end

function paths = make_3d_scene_figure(figDir, S)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 14], ...
    'Renderer', 'opengl', 'Visible', 'off');
ax = axes(fig);
hold(ax, 'on');
for i = 1:numel(S.buildingFootprints)
    h = S.buildingHeights(i);
    col = height_color(h);
    draw_extruded_footprint(ax, S.buildingFootprints{i}, h, col, 0.72);
end

plot_method_paths_3d(ax, S);
draw_endpoint_markers_3d(ax, S.startPt, S.goalPt, S.params);

axis(ax, [0 1000 0 1000 0 300]);
daspect(ax, [1 1 0.55]);
view(ax, 42, 28);
grid(ax, 'on');
box(ax, 'on');
xlabel(ax, 'X (m)');
ylabel(ax, 'Y (m)');
zlabel(ax, 'Z (m)');
title(ax, 'Semireal Urban Scene and Planner Paths');
lgd = legend(ax, 'Location', 'northeast', 'Box', 'off');
lgd.ItemTokenSize = [14 6];
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_3d_scene_proposed_path');
close(fig);
end

function paths = make_top_view_comparison_figure(figDir, S)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 15], ...
    'Renderer', 'painters', 'Visible', 'off');
ax = axes(fig);
hold(ax, 'on');
draw_footprint_layer(ax, S.buildingFootprints, [0.82 0.82 0.82], 0.78);

plot_method_paths_2d(ax, S, false);
draw_endpoint_markers_2d(ax, S.startPt, S.goalPt, S.params);

axis(ax, 'equal');
axis(ax, [0 1000 0 1000]);
grid(ax, 'on');
box(ax, 'on');
xlabel(ax, 'X (m)');
ylabel(ax, 'Y (m)');
title(ax, 'Top-View Path Comparison');
lgd = legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 4, 'Box', 'off');
lgd.ItemTokenSize = [14 6];
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_top_view_path_comparison');
close(fig);
end

function paths = make_path_comparison_ab_figure(figDir, S)
figW = 36;
figH = 18;
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 figW figH], ...
    'Renderer', 'opengl', 'Visible', 'off');

ax3d = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [2.6 2.8 15.2 11.4]);
hold(ax3d, 'on');
grid(ax3d, 'on');
box(ax3d, 'on');
axis(ax3d, 'equal');
view(ax3d, 42, 24);
camproj(ax3d, 'perspective');
xlim(ax3d, [0 1000]);
ylim(ax3d, [0 1000]);
zlim(ax3d, [0 300]);
daspect(ax3d, [1 1 0.55]);
xlabel(ax3d, 'X (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
ylabel(ax3d, 'Y (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
zlabel(ax3d, 'Z (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
style_paper_axes(ax3d, 16);

axTop = axes('Parent', fig, 'Units', 'centimeters', ...
    'Position', [22.1 3.8 10.8 10.8]);
hold(axTop, 'on');
grid(axTop, 'on');
box(axTop, 'on');
axis(axTop, 'equal');
view(axTop, 2);
xlim(axTop, [0 1000]);
ylim(axTop, [0 1000]);
xlabel(axTop, 'X (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
ylabel(axTop, 'Y (m)', 'FontSize', 16, 'FontName', 'Times New Roman');
style_paper_axes(axTop, 16);

for i = 1:numel(S.buildingFootprints)
    h = S.buildingHeights(i);
    col = height_color(h);
    draw_extruded_footprint(ax3d, S.buildingFootprints{i}, h, col, 0.36);
end
draw_footprint_layer(axTop, S.buildingFootprints, [0.82 0.86 0.88], 0.52);

order = method_plot_order(S.methodList);
for ii = 1:numel(order)
    methodName = order{ii};
    path = get_path_from_store(S.pathStore, methodName);
    if isempty(path)
        continue;
    end
    p = path_to_meters(path, S.params);
    [col, ls, lw] = method_style(methodName);
    if is_proposed_method(methodName)
        lw = max(lw, 3.2);
    else
        lw = max(lw, 1.9);
    end

    plot3(ax3d, p(:,1), p(:,2), p(:,3), 'LineStyle', ls, ...
        'Color', col, 'LineWidth', lw);
    plot(axTop, p(:,1), p(:,2), 'LineStyle', ls, ...
        'Color', col, 'LineWidth', lw);
end

s = S.startPt .* S.params.resolution;
g = S.goalPt .* S.params.resolution;
scatter3(ax3d, s(1), s(2), s(3), 78, 'filled', ...
    'MarkerFaceColor', start_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
scatter3(ax3d, g(1), g(2), g(3), 78, 'filled', ...
    'MarkerFaceColor', goal_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
scatter(axTop, s(1), s(2), 70, 'filled', ...
    'MarkerFaceColor', start_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);
scatter(axTop, g(1), g(2), 70, 'filled', ...
    'MarkerFaceColor', goal_color(), 'MarkerEdgeColor', 'k', 'LineWidth', 0.7);

draw_path_comparison_ab_legend(fig, figW, figH, order);

sceneName = semireal_scene_name(S);
[leftPanel, rightPanel] = path_comparison_panel_letters(sceneName);
annotation(fig, 'textbox', [0.08, 0.06, 0.38, 0.05], ...
    'String', sprintf('(%s) %s (3D view)', leftPanel, sceneName), ...
    'LineStyle', 'none', 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', 'FontName', 'Times New Roman', ...
    'FontSize', 16, 'FontWeight', 'normal', 'Interpreter', 'none');
annotation(fig, 'textbox', [0.60, 0.06, 0.30, 0.05], ...
    'String', sprintf('(%s) %s (top view)', rightPanel, sceneName), ...
    'LineStyle', 'none', 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', 'FontName', 'Times New Roman', ...
    'FontSize', 16, 'FontWeight', 'normal', 'Interpreter', 'none');

hold(ax3d, 'off');
hold(axTop, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_path_comparison_ab');
close(fig);
end

function paths = make_adaptation_diagnostics_abc_figure(figDir, S, profile)
figW = 9.0;
figH = 25.0;
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 figW figH], ...
    'Renderer', 'painters', 'Visible', 'off');

% (a) Local complexity map with the proposed path.
[xMeters, yMeters, Ctop] = compute_complexity_projection(S.occ, S.params);
axA = axes('Parent', fig, 'Units', 'centimeters', 'Position', [1.25 18.45 5.95 5.95]);
imagesc(axA, xMeters, yMeters, Ctop');
set(axA, 'YDir', 'normal');
colormap(axA, turbo);
caxis(axA, [0 0.7]);
hold(axA, 'on');
draw_footprint_layer(axA, S.buildingFootprints, [0.22 0.22 0.22], 0.14);
plot_proposed_path_2d(axA, S, true, 1.55);
draw_endpoint_markers_2d_compact(axA, S.startPt, S.goalPt, S.params);
axis(axA, 'equal');
axis(axA, [0 1000 0 1000]);
xlabel(axA, 'X (m)', 'FontSize', 8.5, 'FontName', 'Times New Roman');
ylabel(axA, 'Y (m)', 'FontSize', 8.5, 'FontName', 'Times New Roman');
style_single_column_axes(axA, 8.5);
cb = colorbar(axA);
cb.Units = 'centimeters';
cb.Position = [7.45 18.45 0.23 5.95];
cb.Label.String = 'Local complexity';
cb.Label.FontName = 'Times New Roman';
cb.Label.FontSize = 8.5;
cb.FontName = 'Times New Roman';
cb.FontSize = 8.5;
lgdA = legend(axA, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 3, 'Box', 'off', 'FontName', 'Times New Roman', 'FontSize', 8.5);
lgdA.ItemTokenSize = [9 4];
lgdA.Units = 'centimeters';
lgdA.Position = [1.75 16.88 6.20 0.62];
hold(axA, 'off');
add_panel_caption(fig, figW, figH, [0.75 16.50 7.50 0.38], ...
    '(a) Local complexity heatmap', 8.5);

% (b) Risk-preference adaptation.
axB = axes('Parent', fig, 'Units', 'centimeters', 'Position', [1.45 11.85 6.65 4.45]);
hold(axB, 'on');
x = profile.segmentDistance(:);
finalX = profile.finalDistance;
plot(axB, x, profile.complexity, '-', 'Color', [0.08 0.08 0.08], ...
    'LineWidth', 1.05, 'DisplayName', 'Local complexity');
plot(axB, x, profile.wrNominal, '--', 'Color', [0.05 0.34 0.80], ...
    'LineWidth', 1.05, 'DisplayName', 'Nominal risk weight');
stairs(axB, x, profile.wrActual, '-', ...
    'Color', proposed_color(), 'LineWidth', 1.30, 'DisplayName', 'Actual risk weight');
plot(axB, [0 finalX], [S.params.TL S.params.TL], ':', 'Color', [0.08 0.55 0.18], ...
    'LineWidth', 1.00, 'DisplayName', '{\it T}_L');
plot(axB, [0 finalX], [S.params.TH S.params.TH], ':', 'Color', [0.46 0.15 0.72], ...
    'LineWidth', 1.00, 'DisplayName', '{\it T}_H');
grid(axB, 'on');
box(axB, 'on');
xlim(axB, [0 finalX]);
ylim(axB, [0 1]);
xlabel(axB, 'Cumulative path distance (m)', 'FontSize', 8.5, 'FontName', 'Times New Roman');
ylabel(axB, 'Score / weight', 'FontSize', 8.5, 'FontName', 'Times New Roman');
draw_risk_preference_legend_two_rows(fig, figW, figH);
style_single_column_axes(axB, 8.5);
hold(axB, 'off');
add_panel_caption(fig, figW, figH, [0.75 9.35 7.50 0.38], ...
    '(b) Risk-preference adaptation along proposed path', 8.5);

% (c) Mode sequence.
axC = axes('Parent', fig, 'Units', 'centimeters', 'Position', [1.75 5.65 6.35 3.55]);
hold(axC, 'on');
xNodes = profile.segmentDistance(:);
for i = 1:max(numel(profile.inherited) - 1, 0)
    if profile.inherited(i)
        patch(axC, [xNodes(i) xNodes(i+1) xNodes(i+1) xNodes(i)], ...
            [-0.12 -0.12 1.12 1.12], [0.72 0.72 0.72], ...
            'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    end
end
stairs(axC, xNodes, profile.modeNumeric, '-', ...
    'Color', [0.10 0.10 0.10], 'LineWidth', 1.25, 'DisplayName', 'Mode');
plot(axC, NaN, NaN, '-', 'Color', [0.72 0.72 0.72], 'LineWidth', 4, ...
    'DisplayName', 'Hysteresis band');
grid(axC, 'on');
box(axC, 'on');
xlim(axC, [0 profile.finalDistance]);
ylim(axC, [-0.12 1.12]);
yticks(axC, [0 0.5 1]);
yticklabels(axC, {'Efficiency', 'Initial', 'Safety'});
xlabel(axC, 'Cumulative path distance (m)', 'FontSize', 8.5, 'FontName', 'Times New Roman');
ylabel(axC, 'Mode', 'FontSize', 8.5, 'FontName', 'Times New Roman');
lgdC = legend(axC, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 2, 'Box', 'off', 'FontName', 'Times New Roman', 'FontSize', 8.5);
lgdC.ItemTokenSize = [9 4];
lgdC.Units = 'centimeters';
lgdC.Position = [2.75 4.20 4.90 0.62];
style_single_column_axes(axC, 8.5);
hold(axC, 'off');
add_panel_caption(fig, figW, figH, [0.75 3.95 7.50 0.38], ...
    '(c) Mode sequence along proposed path', 8.5);

paths = save_semireal_figure(fig, figDir, 'semireal_adaptation_diagnostics_abc');
close(fig);
end

function paths = make_complexity_heatmap_figure(figDir, S)
[xMeters, yMeters, Ctop] = compute_complexity_projection(S.occ, S.params);

fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 15], ...
    'Renderer', 'painters', 'Visible', 'off');
ax = axes(fig);
imagesc(ax, xMeters, yMeters, Ctop');
set(ax, 'YDir', 'normal');
colormap(ax, turbo);
caxis(ax, [0 0.7]);
hold(ax, 'on');
draw_footprint_layer(ax, S.buildingFootprints, [0.22 0.22 0.22], 0.18);
plot_method_paths_2d(ax, S, true);
draw_endpoint_markers_2d(ax, S.startPt, S.goalPt, S.params);

axis(ax, 'equal');
axis(ax, [0 1000 0 1000]);
xlabel(ax, 'X (m)');
ylabel(ax, 'Y (m)');
title(ax, 'Local Complexity Projection with Planner Paths');
cb = colorbar(ax);
cb.Label.String = 'Local complexity';
cb.FontName = 'Times New Roman';
cb.FontSize = 9;
legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 3, 'Box', 'off');
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_complexity_heatmap_proposed_path');
close(fig);
end

function paths = make_risk_preference_figure(figDir, profile, params)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 9], ...
    'Renderer', 'painters', 'Visible', 'off');
ax = axes(fig);
hold(ax, 'on');
x = profile.segmentDistance(:);
finalX = profile.finalDistance;
plot(ax, x, profile.complexity, '-', 'Color', [0.08 0.08 0.08], ...
    'LineWidth', 1.25, 'DisplayName', 'Local complexity');
plot(ax, x, profile.wrNominal, '--', 'Color', [0.05 0.34 0.80], ...
    'LineWidth', 1.25, 'DisplayName', 'Nominal risk weight');
stairs(ax, x, profile.wrActual, '-', ...
    'Color', proposed_color(), 'LineWidth', 1.65, 'DisplayName', 'Actual risk weight');
plot(ax, [0 finalX], [params.TL params.TL], ':', 'Color', [0.08 0.55 0.18], ...
    'LineWidth', 1.15, 'DisplayName', '{\it T}_L');
plot(ax, [0 finalX], [params.TH params.TH], ':', 'Color', [0.46 0.15 0.72], ...
    'LineWidth', 1.15, 'DisplayName', '{\it T}_H');
grid(ax, 'on');
box(ax, 'on');
xlim(ax, [0 finalX]);
ylim(ax, [0 1]);
xlabel(ax, 'Cumulative path distance (m)');
ylabel(ax, 'Score / weight');
title(ax, 'Risk-Preference Adaptation Along Proposed Path');
lgd = legend(ax, 'Location', 'northoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 5, 'Box', 'off');
lgd.ItemTokenSize = [13 6];
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_risk_preference_curve');
close(fig);
end

function paths = make_mode_sequence_figure(figDir, profile)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 7.5], ...
    'Renderer', 'painters', 'Visible', 'off');
ax = axes(fig);
hold(ax, 'on');
xNodes = profile.segmentDistance(:);
for i = 1:max(numel(profile.inherited) - 1, 0)
    if profile.inherited(i)
        patch(ax, [xNodes(i) xNodes(i+1) xNodes(i+1) xNodes(i)], ...
            [-0.12 -0.12 1.12 1.12], [0.72 0.72 0.72], ...
            'FaceAlpha', 0.18, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    end
end
stairs(ax, xNodes, profile.modeNumeric, '-', ...
    'Color', [0.10 0.10 0.10], 'LineWidth', 1.55, 'DisplayName', 'Mode');
plot(ax, NaN, NaN, '-', 'Color', [0.72 0.72 0.72], 'LineWidth', 5, ...
    'DisplayName', 'Hysteresis band');
grid(ax, 'on');
box(ax, 'on');
xlim(ax, [0 profile.finalDistance]);
ylim(ax, [-0.12 1.12]);
yticks(ax, [0 0.5 1]);
yticklabels(ax, {'Efficiency', 'Initial', 'Safety'});
xlabel(ax, 'Cumulative path distance (m)');
ylabel(ax, 'Mode');
title(ax, 'Mode Sequence Along Proposed Path');
legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 2, 'Box', 'off');
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_mode_sequence');
close(fig);
end

function paths = make_search_mode_sequence_figure(figDir, profile)
fig = figure('Color', 'w', 'Units', 'centimeters', 'Position', [2 2 18 7.5], ...
    'Renderer', 'painters', 'Visible', 'off');
ax = axes(fig);
hold(ax, 'on');
xNodes = profile.nodeDistance(:);
stairs(ax, xNodes, profile.modeNumeric, '-', ...
    'Color', [0.10 0.10 0.10], 'LineWidth', 1.55, 'DisplayName', 'Search mode');
grid(ax, 'on');
box(ax, 'on');
xlim(ax, [0 profile.finalDistance]);
ylim(ax, [-0.12 1.12]);
yticks(ax, [0 0.5 1]);
yticklabels(ax, {'Efficiency', 'Initial', 'Safety'});
xlabel(ax, 'Cumulative raw path distance (m)');
ylabel(ax, 'Mode');
title(ax, 'Search Mode Sequence Along Proposed Raw Path');
legend(ax, 'Location', 'southoutside', 'Orientation', 'horizontal', ...
    'NumColumns', 1, 'Box', 'off');
style_axes(ax);
hold(ax, 'off');
paths = save_semireal_figure(fig, figDir, 'semireal_search_mode_sequence');
close(fig);
end

function profile = compute_semireal_search_mode_profile(S, methodName)
profile = struct('rawPath', [], 'nodeDistance', [], 'modeNumeric', [], ...
    'modeName', {{}}, 'finalDistance', 0, 'switchCount', 0);
if ~isfield(S, 'rawPathStore') || ~isfield(S, 'statsStore')
    return;
end
rawPath = get_path_from_store(S.rawPathStore, methodName);
if isempty(rawPath)
    return;
end
fieldName = sanitize_method_name(methodName);
if ~isfield(S.statsStore, fieldName) || ~isfield(S.statsStore.(fieldName), 'pathModes')
    return;
end
modeName = S.statsStore.(fieldName).pathModes;
if isempty(modeName)
    return;
end
modeName = modeName(:);
n = min(size(rawPath, 1), numel(modeName));
rawPath = rawPath(1:n,:);
modeName = modeName(1:n);
pathMeters = path_to_meters(rawPath, S.params);
nodeDistance = [0; cumsum(sqrt(sum(diff(pathMeters, 1, 1).^2, 2)))];
modeNumeric = nan(n, 1);
for i = 1:n
    modeNumeric(i) = mode_name_to_numeric(modeName{i});
end
profile.rawPath = rawPath;
profile.nodeDistance = nodeDistance;
profile.modeNumeric = modeNumeric;
profile.modeName = modeName;
profile.finalDistance = nodeDistance(end);
profile.switchCount = sum(abs(diff(modeNumeric)) > S.params.switchTol);
end

function v = mode_name_to_numeric(modeName)
if strcmpi(modeName, 'high') || strcmpi(modeName, 'safety')
    v = 1;
elseif strcmpi(modeName, 'low') || strcmpi(modeName, 'efficiency')
    v = 0;
else
    v = 0.5;
end
end

function profile = compute_semireal_decision_profile(occ, path, params)
pathMeters = path_to_meters(path, params);
nodeDistance = [0; cumsum(sqrt(sum(diff(pathMeters, 1, 1).^2, 2)))];
sampleStepMeters = max(params.resolution, 5.0);
[samplePath, sampleDistance] = densify_profile_path(path, params, sampleStepMeters);
nSample = size(samplePath, 1);

complexity = nan(nSample, 1);
wrNominal = nan(nSample, 1);
wrActual = nan(nSample, 1);
modeNumeric = nan(nSample, 1);
inherited = false(nSample, 1);
modeName = strings(nSample, 1);

lastWr = params.wrInit;
for i = 1:nSample
    pt = samplePath(i,:);
    [comp, ~] = local_env_complexity_cmp(occ, pt, params);
    wrNom = params.wrLow + (params.wrHigh - params.wrLow) ./ ...
        (1 + exp(-params.kLogistic * (comp - params.Cmid)));
    [wr, ~] = get_adaptive_weights_cmp(comp, lastWr, params);
    inherited(i) = wrNom < params.TH && wrNom > params.TL;
    if abs(wr - params.wrHigh) <= params.switchTol
        modeNumeric(i) = 1;
        modeName(i) = "Safety";
    elseif abs(wr - params.wrLow) <= params.switchTol
        modeNumeric(i) = 0;
        modeName(i) = "Efficiency";
    else
        modeNumeric(i) = 0.5;
        modeName(i) = "Initial";
    end
    complexity(i) = comp;
    wrNominal(i) = wrNom;
    wrActual(i) = wr;
    lastWr = wr;
end

profile = struct();
profile.path = path;
profile.pathMeters = pathMeters;
profile.nodeDistance = nodeDistance;
profile.samplePath = samplePath;
profile.sampleDistance = sampleDistance;
profile.segmentDistance = sampleDistance;
profile.finalDistance = nodeDistance(end);
profile.complexity = complexity;
profile.wrNominal = wrNominal;
profile.wrActual = wrActual;
profile.modeNumeric = modeNumeric;
profile.modeName = modeName;
profile.inherited = inherited;
end

function [samplePath, sampleDistance] = densify_profile_path(path, params, stepMeters)
if isempty(path)
    samplePath = zeros(0, 3);
    sampleDistance = zeros(0, 1);
    return;
end

samplePath = path(1,:);
sampleDistance = 0;
totalDistance = 0;

for i = 1:(size(path, 1) - 1)
    p0 = double(path(i,:));
    p1 = double(path(i+1,:));
    segDistance = norm((p1 - p0) .* params.resolution);
    if segDistance <= 0
        continue;
    end

    nStep = max(1, ceil(segDistance / stepMeters));
    for k = 1:nStep
        t = k / nStep;
        pt = round(p0 + (p1 - p0) .* t);
        pt = max([1 1 1], min(params.mapSize, pt));
        samplePath(end+1,:) = pt; %#ok<AGROW>
        sampleDistance(end+1,1) = totalDistance + segDistance * t; %#ok<AGROW>
    end
    totalDistance = totalDistance + segDistance;
end
end

function [xMeters, yMeters, Ctop] = compute_complexity_projection(occ, params)
xyStride = 4;
zLevels = unique(round(linspace(4, params.mapSize(3), 9)));
xs = 1:xyStride:params.mapSize(1);
ys = 1:xyStride:params.mapSize(2);
xMeters = xs * params.resolution;
yMeters = ys * params.resolution;
Ccube = nan(numel(xs), numel(ys), numel(zLevels));
for ix = 1:numel(xs)
    for iy = 1:numel(ys)
        for iz = 1:numel(zLevels)
            pt = [xs(ix), ys(iy), zLevels(iz)];
            if ~occ(pt(1), pt(2), pt(3))
                Ccube(ix,iy,iz) = local_env_complexity_cmp(occ, pt, params);
            end
        end
    end
end
Ctop = max_omitnan(Ccube, 3);
Ctop(~isfinite(Ctop)) = 0;
end

function draw_extruded_footprint(ax, xy, heightMeters, faceColor, alphaVal)
xy = close_polygon(xy);
z0 = zeros(size(xy,1), 1);
zt = min(300, heightMeters) * ones(size(xy,1), 1);
patch(ax, xy(:,1), xy(:,2), zt, faceColor, 'FaceAlpha', min(0.90, alphaVal + 0.10), ...
    'EdgeColor', [0.45 0.45 0.45], 'LineWidth', 0.25, 'HandleVisibility', 'off');
for i = 1:(size(xy,1)-1)
    xs = [xy(i,1) xy(i+1,1) xy(i+1,1) xy(i,1)];
    ys = [xy(i,2) xy(i+1,2) xy(i+1,2) xy(i,2)];
    zs = [0 0 min(300, heightMeters) min(300, heightMeters)];
    patch(ax, xs, ys, zs, faceColor, 'FaceAlpha', alphaVal, ...
        'EdgeColor', 'none', 'HandleVisibility', 'off');
end
patch(ax, xy(:,1), xy(:,2), z0, [0.78 0.78 0.78], 'FaceAlpha', 0.20, ...
    'EdgeColor', 'none', 'HandleVisibility', 'off');
end

function draw_footprint_layer(ax, footprints, color, alphaVal)
for i = 1:numel(footprints)
    xy = close_polygon(footprints{i});
    patch(ax, xy(:,1), xy(:,2), color, 'FaceAlpha', alphaVal, ...
        'EdgeColor', [0.55 0.55 0.55], 'LineWidth', 0.25, ...
        'HandleVisibility', 'off');
end
end

function xy = close_polygon(xy)
if isempty(xy)
    return;
end
if norm(xy(1,:) - xy(end,:)) > 1e-9
    xy = [xy; xy(1,:)];
end
end

function draw_endpoint_markers_2d(ax, startPt, goalPt, params)
s = startPt .* params.resolution;
g = goalPt .* params.resolution;
scatter(ax, s(1), s(2), 46, 'filled', 'MarkerFaceColor', start_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.6, 'DisplayName', 'Start');
scatter(ax, g(1), g(2), 56, 'filled', 'MarkerFaceColor', goal_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.6, 'DisplayName', 'Goal');
end

function draw_endpoint_markers_2d_compact(ax, startPt, goalPt, params)
s = startPt .* params.resolution;
g = goalPt .* params.resolution;
scatter(ax, s(1), s(2), 24, 'filled', 'MarkerFaceColor', start_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.45, 'DisplayName', 'Start');
scatter(ax, g(1), g(2), 28, 'filled', 'MarkerFaceColor', goal_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.45, 'DisplayName', 'Goal');
end

function draw_endpoint_markers_3d(ax, startPt, goalPt, params)
s = startPt .* params.resolution;
g = goalPt .* params.resolution;
scatter3(ax, s(1), s(2), s(3), 54, 'filled', 'MarkerFaceColor', start_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.6, 'DisplayName', 'Start');
scatter3(ax, g(1), g(2), g(3), 64, 'filled', 'MarkerFaceColor', goal_color(), ...
    'MarkerEdgeColor', 'k', 'LineWidth', 0.6, 'DisplayName', 'Goal');
end

function p = path_to_meters(path, params)
p = double(path) .* params.resolution;
end

function plot_method_paths_3d(ax, S)
order = method_plot_order(S.methodList);
for ii = 1:numel(order)
    methodName = order{ii};
    path = get_path_from_store(S.pathStore, methodName);
    if isempty(path)
        continue;
    end
    p = path_to_meters(path, S.params);
    [col, ls, lw] = method_style(methodName);
    if is_proposed_method(methodName)
        lw = max(lw, 2.25);
    else
        lw = max(lw, 1.20);
    end
    plot3(ax, p(:,1), p(:,2), p(:,3), 'LineStyle', ls, 'Color', col, ...
        'LineWidth', lw, 'DisplayName', method_display_name(methodName));
end
end

function plot_method_paths_2d(ax, S, proposedHalo)
order = method_plot_order(S.methodList);
for ii = 1:numel(order)
    methodName = order{ii};
    path = get_path_from_store(S.pathStore, methodName);
    if isempty(path)
        continue;
    end
    p = path_to_meters(path, S.params);
    [col, ls, lw] = method_style(methodName);
    if proposedHalo && is_proposed_method(methodName)
        plot(ax, p(:,1), p(:,2), 'w-', 'LineWidth', lw + 1.4, ...
            'HandleVisibility', 'off');
    end
    plot(ax, p(:,1), p(:,2), 'LineStyle', ls, 'Color', col, ...
        'LineWidth', lw, 'DisplayName', method_display_name(methodName));
end
end

function plot_proposed_path_2d(ax, S, proposedHalo, lineWidth)
path = get_path_from_store(S.pathStore, 'SA_CRP_Astar');
if isempty(path)
    return;
end
p = path_to_meters(path, S.params);
[col, ls, ~] = method_style('SA_CRP_Astar');
if proposedHalo
    plot(ax, p(:,1), p(:,2), 'w-', 'LineWidth', lineWidth + 0.9, ...
        'HandleVisibility', 'off');
end
plot(ax, p(:,1), p(:,2), 'LineStyle', ls, 'Color', col, ...
    'LineWidth', lineWidth, 'DisplayName', method_display_name('SA_CRP_Astar'));
end

function order = method_plot_order(methodList)
methodList = methodList(:)';
isProp = cellfun(@is_proposed_method, methodList);
order = [methodList(~isProp), methodList(isProp)];
end

function tf = is_proposed_method(methodName)
tf = strcmpi(methodName, 'SA_CRP_Astar');
end

function path = get_path_from_store(pathStore, methodName)
fieldName = sanitize_method_name(methodName);
if isfield(pathStore, fieldName)
    path = pathStore.(fieldName);
else
    path = [];
end
end

function [col, lineStyle, lineWidth] = method_style(methodName)
switch char(methodName)
    case 'SA_CRP_Astar'
        col = proposed_color(); lineStyle = '-'; lineWidth = 2.0;
    case 'ara_astar'
        col = [0.05 0.34 0.80]; lineStyle = '--'; lineWidth = 1.35;
    case 'chomp'
        col = [0.56 0.25 0.68]; lineStyle = ':'; lineWidth = 1.7;
    case 'aco'
        col = [0.88 0.55 0.08]; lineStyle = '--'; lineWidth = 1.35;
    case 'gwo'
        col = [0.18 0.18 0.18]; lineStyle = '-.'; lineWidth = 1.35;
    otherwise
        col = [0.35 0.35 0.35]; lineStyle = '-'; lineWidth = 1.2;
end
end

function name = method_display_name(methodName)
switch char(methodName)
    case 'SA_CRP_Astar'
        name = 'SA-CRP-A*';
    case 'ara_astar'
        name = 'ARA*';
    case 'chomp'
        name = 'CHOMP';
    case 'aco'
        name = 'ACO';
    case 'gwo'
        name = 'GWO';
    otherwise
        name = methodName;
end
end

function col = height_color(h)
t = min(max(h / 300, 0), 1);
low = [0.74 0.78 0.78];
high = [0.32 0.38 0.45];
col = (1 - t) * low + t * high;
end

function col = proposed_color()
col = [0.86 0.22 0.16];
end

function col = start_color()
col = [0.10 0.62 0.28];
end

function col = goal_color()
col = [0.88 0.18 0.88];
end

function paths = save_semireal_figure(fig, figDir, baseName)
pngFile = fullfile(figDir, [baseName '.png']);
pdfFile = fullfile(figDir, [baseName '.pdf']);
try
    exportgraphics(fig, pngFile, 'Resolution', 300);
    exportgraphics(fig, pdfFile, 'ContentType', 'vector');
catch
    saveas(fig, pngFile);
    print(fig, pdfFile, '-dpdf', '-r300');
end
paths = {pngFile; pdfFile};
end

function set_semireal_plot_defaults()
set(groot, 'defaultAxesFontName', 'Times New Roman');
set(groot, 'defaultTextFontName', 'Times New Roman');
set(groot, 'defaultAxesFontSize', 10);
set(groot, 'defaultLineLineWidth', 1.25);
end

function style_axes(ax)
set(ax, 'FontName', 'Times New Roman', 'FontSize', 10, ...
    'LineWidth', 0.85, 'TickDir', 'out');
end

function style_paper_axes(ax, fontSize)
set(ax, 'FontName', 'Times New Roman', 'FontSize', fontSize, ...
    'LineWidth', 0.8, 'TickDir', 'out', 'Layer', 'top');
ax.GridAlpha = 0.08;
ax.MinorGridAlpha = 0.04;
end

function style_single_column_axes(ax, fontSize)
set(ax, 'FontName', 'Times New Roman', 'FontSize', fontSize, ...
    'LineWidth', 0.72, 'TickDir', 'out', 'Layer', 'top');
ax.GridAlpha = 0.10;
ax.MinorGridAlpha = 0.05;
end

function add_panel_caption(fig, figW, figH, posCm, txt, fontSize)
annotation(fig, 'textbox', [posCm(1)/figW, posCm(2)/figH, posCm(3)/figW, posCm(4)/figH], ...
    'String', txt, 'LineStyle', 'none', 'HorizontalAlignment', 'center', ...
    'VerticalAlignment', 'middle', 'FontName', 'Times New Roman', ...
    'FontSize', fontSize, 'FontWeight', 'normal', 'Interpreter', 'none');
end

function draw_path_comparison_ab_legend(fig, figW, figH, methodOrder)
fontSize = 14;
sampleW = 0.55;
frame = [4.40 13.70 11.60 1.10];
row1Y = 14.46;
row2Y = 13.96;

annotation(fig, 'rectangle', [frame(1) / figW, frame(2) / figH, frame(3) / figW, frame(4) / figH], ...
    'FaceColor', [1 1 1], 'Color', [0.70 0.70 0.70], 'LineWidth', 0.55);
draw_path_method_legend_item(fig, figW, figH, methodOrder, 'ara_astar', ...
    5.05, row1Y, sampleW, fontSize, 1.25);
draw_path_method_legend_item(fig, figW, figH, methodOrder, 'aco', ...
    7.95, row1Y, sampleW, fontSize, 1.05);
draw_path_method_legend_item(fig, figW, figH, methodOrder, 'SA_CRP_Astar', ...
    10.55, row1Y, sampleW, fontSize, 3.20);
draw_path_method_legend_item(fig, figW, figH, methodOrder, 'chomp', ...
    5.05, row2Y, sampleW, fontSize, 1.55);
draw_path_method_legend_item(fig, figW, figH, methodOrder, 'gwo', ...
    7.95, row2Y, sampleW, fontSize, 1.10);
draw_path_marker_legend_item(fig, figW, figH, 10.55, row2Y, ...
    'Start', start_color(), fontSize, 1.00);
draw_path_marker_legend_item(fig, figW, figH, 12.85, row2Y, ...
    'Goal', goal_color(), fontSize, 1.00);
end

function draw_path_method_legend_item(fig, figW, figH, methodOrder, methodName, xCm, yCm, sampleW, fontSize, textW)
if ~any(strcmpi(methodOrder, methodName))
    return;
end
[col, lineStyle, lineWidth] = method_style(methodName);
if is_proposed_method(methodName)
    lineWidth = max(lineWidth, 3.2);
else
    lineWidth = max(lineWidth, 1.9);
end
annotation(fig, 'line', [xCm, xCm + sampleW] ./ figW, [yCm, yCm] ./ figH, ...
    'Color', col, 'LineStyle', lineStyle, 'LineWidth', lineWidth);
annotation(fig, 'textbox', [(xCm + sampleW + 0.12) / figW, (yCm - 0.25) / figH, textW / figW, 0.50 / figH], ...
    'String', method_display_name(methodName), 'LineStyle', 'none', ...
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', 'FontSize', fontSize, ...
    'FontWeight', 'normal', 'Interpreter', 'none');
end

function draw_path_marker_legend_item(fig, figW, figH, xCm, yCm, label, col, fontSize, textW)
markerD = 0.22;
annotation(fig, 'ellipse', [(xCm - markerD / 2) / figW, (yCm - markerD / 2) / figH, ...
    markerD / figW, markerD / figH], 'FaceColor', col, 'Color', 'k', 'LineWidth', 0.70);
annotation(fig, 'textbox', [(xCm + 0.28) / figW, (yCm - 0.25) / figH, textW / figW, 0.50 / figH], ...
    'String', label, 'LineStyle', 'none', ...
    'HorizontalAlignment', 'left', 'VerticalAlignment', 'middle', ...
    'FontName', 'Times New Roman', 'FontSize', fontSize, ...
    'FontWeight', 'normal', 'Interpreter', 'none');
end

function draw_risk_preference_legend_two_rows(fig, figW, figH)
fontSize = 8.5;
sampleW = 0.34;
row1Y = 10.60;
row2Y = 10.08;
add_manual_legend_item(fig, figW, figH, 1.50, row1Y, sampleW, ...
    'Local complexity', [0.08 0.08 0.08], '-', 1.05, fontSize, 3.00, 0.10);
add_manual_legend_item(fig, figW, figH, 4.70, row1Y, sampleW, ...
    'Nominal risk weight', [0.05 0.34 0.80], '--', 1.05, fontSize, 3.10, 0.10);
add_manual_legend_item(fig, figW, figH, 1.50, row2Y, sampleW, ...
    'Actual risk weight', proposed_color(), '-', 1.30, fontSize, 3.60, 0.10);
add_manual_legend_item(fig, figW, figH, 5.15, row2Y, sampleW, ...
    '{\it T}_L', [0.08 0.55 0.18], ':', 1.00, fontSize, 1.05, 0);
add_manual_legend_item(fig, figW, figH, 6.65, row2Y, sampleW, ...
    '{\it T}_H', [0.46 0.15 0.72], ':', 1.00, fontSize, 1.05, 0);
end

function add_manual_legend_item(fig, figW, figH, xCm, yCm, sampleW, label, col, lineStyle, lineWidth, fontSize, textW, textGap)
if nargin < 12
    textGap = 0;
end
annotation(fig, 'line', [xCm, xCm + sampleW] ./ figW, [yCm, yCm] ./ figH, ...
    'Color', col, 'LineStyle', lineStyle, 'LineWidth', lineWidth);
annotation(fig, 'textbox', [(xCm + sampleW + textGap) / figW, (yCm - 0.22) / figH, textW / figW, 0.44 / figH], ...
    'String', label, 'LineStyle', 'none', 'HorizontalAlignment', 'left', ...
    'VerticalAlignment', 'middle', 'FontName', 'Times New Roman', ...
    'FontSize', fontSize, 'FontWeight', 'normal', 'Interpreter', 'tex', ...
    'Margin', 0);
end

function name = semireal_scene_name(S)
name = 'Semireal urban scenario';
if isfield(S, 'metricsTable') && istable(S.metricsTable) && ...
        ismember('sceneName', S.metricsTable.Properties.VariableNames) && ...
        height(S.metricsTable) >= 1
    value = S.metricsTable.sceneName(1);
    if iscell(value)
        value = value{1};
    end
    value = char(string(value));
    if ~isempty(strtrim(value))
        name = value;
    end
end
end

function [leftPanel, rightPanel] = path_comparison_panel_letters(sceneName)
sceneKey = lower(char(string(sceneName)));
if contains(sceneKey, 'shenzhen')
    leftPanel = 'c';
    rightPanel = 'd';
elseif contains(sceneKey, 'suzhou')
    leftPanel = 'e';
    rightPanel = 'f';
else
    leftPanel = 'a';
    rightPanel = 'b';
end
end

function C = max_omitnan(A, dim)
mask = isfinite(A);
A(~mask) = -inf;
C = max(A, [], dim);
C(~isfinite(C)) = NaN;
end

function name = sanitize_method_name(methodName)
name = regexprep(char(methodName), '[^a-zA-Z0-9_]', '_');
end

function projectRoot = semireal_project_root()
scriptDir = fileparts(mfilename('fullpath'));
projectRoot = fileparts(fileparts(scriptDir));
end
