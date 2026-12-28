function fig = plot_topo_timecourse(tfr, z_max, title_str)
% plot_topo_timecourse: topographies of every time point of a single-frequency TFR (e.g. alpha-averaged),
% 7 columns per row, one common color bar (+-z_max, dB). Returns an invisible figure; the caller saves it.

% figure style (shared by the participant check and the group figures)
font_size = 18; % pt
fig_size = [34, 13]; % cm
n_cols = 7;
row_height = 0.29; % normalized figure height of a row
map_size = [0.127, 0.23]; % normalized width and height of a topography axes

n_t = numel(tfr.time);
n_rows = ceil(n_t / n_cols);
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

for ti = 1:n_t
    row = ceil(ti / n_cols);
    col = ti - (row - 1) * n_cols;
    pos = [0.01 + (col - 1) * map_size(1), 0.02 + (n_rows - row) * row_height, map_size];
    ax = axes(fig, 'Position', pos);

    cfg_topo = [];
    cfg_topo.parameter = 'powspctrm';
    cfg_topo.layout = 'standard_waveguard64_1005_rotated.elc';
    cfg_topo.xlim = [tfr.time(ti), tfr.time(ti)];
    cfg_topo.zlim = [-z_max, z_max];
    cfg_topo.colormap = 'jet';
    cfg_topo.style = 'straight';
    cfg_topo.marker = 'off';
    cfg_topo.comment = 'no';
    cfg_topo.colorbar = 'no';
    cfg_topo.figure = 'gca';
    cfg_topo.interactive = 'no';
    ft_topoplotTFR(cfg_topo, tfr);
    title(ax, sprintf('%d ms', round(tfr.time(ti) * 1000)), 'FontSize', font_size, 'FontWeight', 'normal');
end

% common color bar
ax_cb = axes(fig, 'Position', [0.93, 0.20, 0.01, 0.50], 'Visible', 'off');
colormap(ax_cb, jet(256));
clim(ax_cb, [-z_max, z_max]);
cb = colorbar(ax_cb, 'Position', [0.93, 0.20, 0.015, 0.50]);
cb.Label.String = 'Power change (dB)';
cb.FontSize = font_size;

sgtitle(fig, title_str, 'FontSize', font_size);
end
