% fig_freq_alpha_topo_5blocks.m
% Alpha-band (7-13 Hz) topomaps of the 5-block ICA analysis (stat_freq_cbpt_alpha_5blocks.m).
% Same as the figure sections of stat_freq_cbpt_alpha.m: 6 rows [Go exp / nov / diff,
% NoGo exp / nov / diff] x 11 time points (0-500 ms), CBPT significant channels marked (*)
% in the diff rows, plus colorbar PDFs (individual vector PDFs -> Illustrator).
% Input : result/additional_analysis/freq_group_cond_alpha_5blocks_ep1000/, stat_freq_cbpt_alpha_5blocks_ep1000/
% Output: result/additional_analysis/fig_freq_alpha_topo_5blocks_ep1000/individual/
%           {cond}_{exp|nov|diff}_{ms}ms.pdf, colorbar_{grp|diff}.pdf

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

add_dir       = fullfile(prj_dir, 'result', 'additional_analysis');
freq_data_dir = fullfile(add_dir, 'freq_group_cond_alpha_5blocks_ep1000');
stat_data_dir = fullfile(add_dir, 'stat_freq_cbpt_alpha_5blocks_ep1000');
ind_dir       = fullfile(add_dir, 'fig_freq_alpha_topo_5blocks_ep1000', 'individual');
if ~exist(ind_dir, 'dir'), mkdir(ind_dir); end

band_freq = [7 13];
band_name = 'alpha';
times     = 0:0.05:0.5;
n_times   = length(times);
topo_sz   = 400;

row_cfg(1) = struct('cond', 'go',   'group', 'exp');
row_cfg(2) = struct('cond', 'go',   'group', 'nov');
row_cfg(3) = struct('cond', 'go',   'group', 'diff');
row_cfg(4) = struct('cond', 'nogo', 'group', 'exp');
row_cfg(5) = struct('cond', 'nogo', 'group', 'nov');
row_cfg(6) = struct('cond', 'nogo', 'group', 'diff');
n_rows = length(row_cfg);

%% load freq / stat data and compute color limits
disp('--- loading freq/stat data ---');
freq_data = struct();
stat_data = struct();
mx_abs_grp  = 0;
mx_abs_diff = 0;
for ci = 1:length(conditions)
    cond = conditions{ci};
    tmp_exp = load(fullfile(freq_data_dir, ['exp_', cond, '.mat']));
    tmp_nov = load(fullfile(freq_data_dir, ['nov_', cond, '.mat']));
    freq_data.(cond).exp = tmp_exp.freq;
    freq_data.(cond).nov = tmp_nov.freq;
    stat_data.(cond) = load(fullfile(stat_data_dir, [cond, '_', band_name, '.mat']));

    for ti = 1:n_times
        t = times(ti);
        cfg_sel = []; cfg_sel.frequency = band_freq; cfg_sel.latency = [t-0.001, t+0.001];
        cfg_avg = []; cfg_avg.keeptrials = 'no';
        avg_exp = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, freq_data.(cond).exp));
        avg_nov = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, freq_data.(cond).nov));
        mx_abs_grp = max(mx_abs_grp, max(abs(avg_exp.powspctrm(:))));
        mx_abs_grp = max(mx_abs_grp, max(abs(avg_nov.powspctrm(:))));
        cfg_math = []; cfg_math.operation = 'x1 - x2'; cfg_math.parameter = 'powspctrm';
        d = ft_math(cfg_math, avg_exp, avg_nov);
        mx_abs_diff = max(mx_abs_diff, max(abs(d.powspctrm(:))));
    end
end
zlim_grp  = [-mx_abs_grp,  mx_abs_grp];
zlim_diff = [-mx_abs_diff, mx_abs_diff];
fprintf('zlim Exp/Nov: [%.4f, %.4f]\n', zlim_grp(1),  zlim_grp(2));
fprintf('zlim Diff:    [%.4f, %.4f]\n', zlim_diff(1), zlim_diff(2));

%% individual topomap PDFs (vector)
disp('--- saving individual topomap PDFs ---');
for ri = 1:n_rows
    cond  = row_cfg(ri).cond;
    group = row_cfg(ri).group;
    freq_exp = freq_data.(cond).exp;
    freq_nov = freq_data.(cond).nov;
    s        = stat_data.(cond);
    if strcmp(group, 'diff'), zlim_row = zlim_diff; else, zlim_row = zlim_grp; end

    for ti = 1:n_times
        t = times(ti);
        cfg_sel = []; cfg_sel.frequency = band_freq; cfg_sel.latency = [t-0.001, t+0.001];
        cfg_avg = []; cfg_avg.keeptrials = 'no';
        avg_exp  = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, freq_exp));
        avg_nov  = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, freq_nov));
        cfg_math = []; cfg_math.operation = 'x1 - x2'; cfg_math.parameter = 'powspctrm';
        avg_diff = ft_math(cfg_math, avg_exp, avg_nov);

        switch group
            case 'exp',  plot_data = avg_exp;
            case 'nov',  plot_data = avg_nov;
            case 'diff', plot_data = avg_diff;
        end

        [~, t_idx] = min(abs(s.stat.time - t));
        mask_t = s.stat.mask(:, t_idx);

        fig_tmp = figure('Visible', 'off', 'Units', 'pixels', 'Position', [0 0 topo_sz topo_sz]);
        cfg_t = []; cfg_t.colorbar = 'no'; cfg_t.layout = 'standard_waveguard64_1005_rotated.elc';
        cfg_t.colormap = 'jet'; cfg_t.zlim = zlim_row;
        cfg_t.comment = 'no'; cfg_t.title = ' ';
        if strcmp(group, 'diff') && any(mask_t)
            cfg_t.highlight        = 'on';
            cfg_t.highlightchannel = find(mask_t);
            cfg_t.highlightsymbol  = '*';
            cfg_t.highlightcolor   = [0 0 0];
            cfg_t.highlightsize    = 12;
        else
            cfg_t.highlight = 'off';
        end
        ft_topoplotTFR(cfg_t, plot_data);
        if strcmp(group, 'diff') && any(mask_t)
            set(findobj(gca, 'Type', 'line', 'Marker', '*'), 'LineWidth', 1.0);
        end

        fname_pdf = fullfile(ind_dir, sprintf('%s_%s_%03dms.pdf', cond, group, round(t * 1000)));
        exportgraphics(fig_tmp, fname_pdf, 'ContentType', 'vector');
        close(fig_tmp);
    end
    fprintf('  row %d (%s %s) saved\n', ri, cond, group);
end

%% colorbar PDFs (vector); layout parameters as stat_freq_cbpt_alpha.m
cb_font_sz    = 18;
cb_tags       = {'grp',        'diff'};
cb_labels     = {'Power (dB)', '\DeltaPower (dB)'};
cb_label_lens = {10,           11};
zlims_cb      = {zlim_grp,     zlim_diff};
topo_cm_cb = 2.96;
cb_w_cm    = 0.40;
tick_cm    = 1.00;
label_w_cm = 0.70;
pad_l_cm   = 0.20;
pad_r_cm   = 0.20;
pad_v_cm   = 0.30;
fig_cb_w   = pad_l_cm + cb_w_cm + tick_cm + label_w_cm + pad_r_cm;
char_w_cm  = cb_font_sz * 0.60 / 28.3465;
cb_x  = pad_l_cm / fig_cb_w;
cb_wn = cb_w_cm  / fig_cb_w;

disp('--- saving colorbar PDFs ---');
for k = 1:2
    lbl_half_cm  = cb_label_lens{k} * char_w_cm / 2;
    eff_pad_v_cm = max(pad_v_cm, lbl_half_cm - topo_cm_cb/2);
    fig_cb_h_k   = eff_pad_v_cm + topo_cm_cb/2 + lbl_half_cm + pad_v_cm;
    cb_y_k  = eff_pad_v_cm / fig_cb_h_k;
    cb_hn_k = topo_cm_cb   / fig_cb_h_k;

    fig_cb = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [0, 0, fig_cb_w, fig_cb_h_k]);
    ax_tmp = axes('Position', [cb_x - 0.001, cb_y_k, cb_wn, cb_hn_k], 'Visible', 'off'); %#ok<LAXES>
    colormap(ax_tmp, jet(256));
    set(ax_tmp, 'CLim', zlims_cb{k}, 'CLimMode', 'manual');
    cb2                   = colorbar(ax_tmp, 'Location', 'eastoutside');
    cb2.Position          = [cb_x, cb_y_k, cb_wn, cb_hn_k];
    cb2.FontSize          = cb_font_sz;
    cb2.Ticks             = [zlims_cb{k}(1), 0, zlims_cb{k}(2)];
    cb2.TickLabels        = {sprintf('%.1f', zlims_cb{k}(1)), '0', sprintf('%.1f', zlims_cb{k}(2))};
    cb2.Label.String      = cb_labels{k};
    cb2.Label.Interpreter = 'tex';
    cb2.Label.FontSize    = cb_font_sz;
    cb2.Label.Rotation    = 270;
    drawnow;
    exportgraphics(fig_cb, fullfile(ind_dir, sprintf('colorbar_%s.pdf', cb_tags{k})), 'ContentType', 'vector');
    close(fig_cb);
end
fprintf('Saved to:\n  %s\n', ind_dir);
