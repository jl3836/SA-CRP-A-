function plot_sensitivity_curve_sec66(S, metricName, metricTitle, referenceMethod, xLabelText)
%PLOT_SENSITIVITY_CURVE_SEC66 Plot mean +/- CI curve for one sensitivity group.

if nargin < 4, referenceMethod = ''; end
if nargin < 5 || isempty(xLabelText), xLabelText = 'Parameter'; end

S = sortrows(S, 'parameterValue');
x = S.parameterValue;
y = S.([metricName '_mean']);
e = S.([metricName '_ci95']);

hold on; grid on; box on;
errorbar(x, y, e, '-o', 'LineWidth', 1.8, 'MarkerSize', 6);
xlabel(xLabelText);
ylabel(metricTitle);
title(sprintf('%s vs parameter', metricTitle), 'FontWeight', 'normal');

if ~isempty(referenceMethod) && ismember('method', S.Properties.VariableNames)
    idx = strcmp(S.method, referenceMethod);
    if any(idx)
        xRef = S.parameterValue(idx);
        xline(xRef(1), '--', 'Default', 'LineWidth', 1.2);
    end
end
hold off;
end
