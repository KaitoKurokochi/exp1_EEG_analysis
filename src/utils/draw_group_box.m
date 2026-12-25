function h = draw_group_box(ax, x, y, color, box_width, dot_jitter)
% draw_group_box: one box (no outlier marks) with every value overlaid as a dot
% ax: axes, x: box center, y: values (one per participant), color: RGB,
% box_width: box width (x units), dot_jitter: half-width of the dot spread (x units)
% h: the boxchart object (for the legend)
y = y(:);
h = boxchart(ax, x * ones(size(y)), y, 'BoxWidth', box_width, 'BoxFaceColor', color, ...
             'MarkerStyle', 'none', 'LineWidth', 1.5);
scatter(ax, x + linspace(-dot_jitter, dot_jitter, numel(y))', y, 60, color, 'filled', 'MarkerEdgeColor', 'k');
end
