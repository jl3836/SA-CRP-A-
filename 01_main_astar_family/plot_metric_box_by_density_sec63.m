function plot_metric_box_by_density_sec63(T, metricName, methodOrder, metricTitle, targetDensity)
%PLOT_METRIC_BOX_BY_DENSITY_SEC63 Draw one density boxplot with easy switching.
% targetDensity can be 'low', 'medium', 'high', or 'auto'.

if nargin < 3 || isempty(methodOrder)
    methodOrder = unique(T.method, 'stable');
end
if nargin < 4 || isempty(metricTitle)
    metricTitle = metricName;
end
if nargin < 5 || isempty(targetDensity)
    targetDensity = 'auto';
end

available = unique(T.density, 'stable');
if isempty(available)
    cla;
    text(0.5, 0.5, 'No valid density data', 'HorizontalAlignment', 'center');
    axis off;
    return;
end

if strcmpi(targetDensity, 'auto')
    preferred = {'high','medium','low'};
    pick = '';
    for i = 1:numel(preferred)
        if any(strcmp(available, preferred{i}))
            pick = preferred{i};
            break;
        end
    end
    if isempty(pick)
        pick = available{1};
    end
else
    if any(strcmp(available, targetDensity))
        pick = targetDensity;
    else
        warning('Requested density "%s" not found. Falling back to "%s".', targetDensity, available{1});
        pick = available{1};
    end
end

idx = strcmp(T.density, pick) & T.success == 1 & isfinite(T.(metricName));
sub = T(idx,:);

if isempty(sub)
    cla;
    text(0.5, 0.5, 'No valid data', 'HorizontalAlignment', 'center');
    axis off;
    return;
end

grp = categorical(sub.method, methodOrder, methodOrder);
boxplot(sub.(metricName), grp, 'Symbol', '');
grid on;
title(sprintf('%s density | success-only | official post-smoothed metrics', pick));
xtickangle(25);
ylabel(metricTitle, 'Interpreter', 'none');

ax = gca;
ax.Position = [0.13 0.18 0.82 0.72];
end
