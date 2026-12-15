% fig_freq_bands_topo_5blocks.m
% Group-difference topomaps (Exp - Nov) of five frequency bands for the 5-block ICA analysis.
% Same as section 3 of stat_freq_cbpt.m, but reads the 5-block results:
%   theta / beta / low-gamma / high-gamma : stat_freq_cbpt_bands_5blocks.m
%   alpha                                 : stat_freq_cbpt_alpha_5blocks.m
% CBPT significant channels are marked (*). One vector PDF per band x time point and per-band
% colorbar PDFs are saved for Illustrator layout (arrange_supp_go_5blocks.jsx / arrange_supp_nogo_5blocks.jsx).
% Input : result/additional_analysis/freq_group_cond_{band}_5blocks_ep1000/, stat_freq_cbpt_{bands|alpha}_5blocks_ep1000/
% Output: result/additional_analysis/fig_freq_bands_topo_5blocks_ep1000/{cond}_individual/
%           {band}_{ms}ms.pdf, colorbar_{band}.pdf

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

add_dir = fullfile(prj_dir, 'result', 'additional_analysis');
out_dir = fullfile(add_dir, 'fig_freq_bands_topo_5blocks_ep1000');

% Bands: {[f_lo f_hi], band name (file/label), freq data dir, stat data dir}
bands_def = { ...
    [4  7],  'Theta',      'freq_group_cond_theta_5blocks_ep1000',      'stat_freq_cbpt_bands_5blocks_ep1000'; ...
    [7  13], 'alpha',      'freq_group_cond_alpha_5blocks_ep1000',      'stat_freq_cbpt_alpha_5blocks_ep1000'; ...
    [13 30], 'beta',       'freq_group_cond_beta_5blocks_ep1000',       'stat_freq_cbpt_bands_5blocks_ep1000'; ...
    [30 45], 'Low_gamma',  'freq_group_cond_lowgamma_5blocks_ep1000',   'stat_freq_cbpt_bands_5blocks_ep1000'; ...
    [60 95], 'High_gamma', 'freq_group_cond_highgamma_5blocks_ep1000',  'stat_freq_cbpt_bands_5blocks_ep1000'};
n_bands = size(bands_def, 1);

times   = 0:0.05:0.5;
n_times = length(times);
topo_sz = 400;
topo_cmap = 'jet';

% colorbar layout constants (same as stat_freq_cbpt.m section 3)
cb_font_sz   = 18;
cb_label     = '\DeltaPower (dB)';
topo_cm_cb   = 2.96;
cb_w_cm      = 0.40;
tick_cm      = 1.00;
label_w_cm   = 0.70;
pad_l_cm     = 0.20;
pad_r_cm     = 0.20;
pad_v_cm     = 0.30;
fig_cb_w     = pad_l_cm + cb_w_cm + tick_cm + label_w_cm + pad_r_cm;
char_w_cm    = cb_font_sz * 0.60 / 28.3465;
lbl_half_cm  = numel(cb_label) * char_w_cm / 2;
eff_pad_v_cm = max(pad_v_cm, lbl_half_cm - topo_cm_cb / 2);
fig_cb_h     = eff_pad_v_cm + topo_cm_cb / 2 + lbl_half_cm + pad_v_cm;
cb_x  = pad_l_cm     / fig_cb_w;
cb_wn = cb_w_cm      / fig_cb_w;
cb_y  = eff_pad_v_cm / fig_cb_h;
cb_hn = topo_cm_cb   / fig_cb_h;

%% color limits: max abs group difference per band (pooled over Go / No-Go)
disp('--- computing color limits ---');
mx_abs_diff = zeros(1, n_bands);
for bi = 1:n_bands
    band_freq = bands_def{bi, 1};
    band_name = bands_def{bi, 2};
    band_dir  = fullfile(add_dir, bands_def{bi, 3});
    for ci = 1:length(conditions)
        tmp_exp = load(fullfile(band_dir, ['exp_', conditions{ci}, '.mat']));
        tmp_nov = load(fullfile(band_dir, ['nov_', conditions{ci}, '.mat']));
        for t = times
            cfg_sel = []; cfg_sel.frequency = band_freq; cfg_sel.latency = [t - 0.001, t + 0.001];
            cfg_avg = []; cfg_avg.keeptrials = 'no';
            avg_exp = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, tmp_exp.freq));
            avg_nov = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, tmp_nov.freq));
            cfg_math = []; cfg_math.operation = 'x1 - x2'; cfg_math.parameter = 'powspctrm';
            d = ft_math(cfg_math, avg_exp, avg_nov);
            mx_abs_diff(bi) = max(mx_abs_diff(bi), max(abs(d.powspctrm(:))));
        end
    end
    fprintf('  %s zlim diff: [%.4f, %.4f]\n', band_name, -mx_abs_diff(bi), mx_abs_diff(bi));
end

%% individual topomap PDFs and colorbar PDFs per condition x band
for ci = 1:length(conditions)
    cond    = conditions{ci};
    ind_dir = fullfile(out_dir, [cond, '_individual']);
    if ~exist(ind_dir, 'dir'), mkdir(ind_dir); end

    for bi = 1:n_bands
        band_freq = bands_def{bi, 1};
        band_name = bands_def{bi, 2};
        band_dir  = fullfile(add_dir, bands_def{bi, 3});
        zlim_diff = [-mx_abs_diff(bi), mx_abs_diff(bi)];

        tmp_exp = load(fullfile(band_dir, ['exp_', cond, '.mat']));
        tmp_nov = load(fullfile(band_dir, ['nov_', cond, '.mat']));
        s = load(fullfile(add_dir, bands_def{bi, 4}, [cond, '_', band_name, '.mat']));

        for ti = 1:n_times
            t = times(ti);
            cfg_sel = []; cfg_sel.frequency = band_freq; cfg_sel.latency = [t - 0.001, t + 0.001];
            cfg_avg = []; cfg_avg.keeptrials = 'no';
            avg_exp = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, tmp_exp.freq));
            avg_nov = ft_freqdescriptives(cfg_avg, ft_selectdata(cfg_sel, tmp_nov.freq));
            cfg_math = []; cfg_math.operation = 'x1 - x2'; cfg_math.parameter = 'powspctrm';
            freq_diff = ft_math(cfg_math, avg_exp, avg_nov);

            [~, t_idx] = min(abs(s.stat.time - t));
            mask_t = s.stat.mask(:, t_idx);

            fig_tmp = figure('Visible', 'off', 'Units', 'pixels', 'Position', [0 0 topo_sz topo_sz]);
            cfg_t = [];
            cfg_t.colorbar = 'no';
            cfg_t.layout   = 'standard_waveguard64_1005_rotated.elc';
            cfg_t.colormap = topo_cmap;
            cfg_t.zlim     = zlim_diff;
            cfg_t.comment  = 'no';
            cfg_t.title    = ' ';
            if any(mask_t)
                cfg_t.highlight        = 'on';
                cfg_t.highlightchannel = find(mask_t);
                cfg_t.highlightsymbol  = '*';
                cfg_t.highlightcolor   = [0 0 0];
                cfg_t.highlightsize    = 12;
            else
                cfg_t.highlight = 'off';
            end
            ft_topoplotTFR(cfg_t, freq_diff);
            if any(mask_t)
                set(findobj(gca, 'Type', 'line', 'Marker', '*'), 'LineWidth', 1.0);
            end

            fname_pdf = fullfile(ind_dir, sprintf('%s_%03dms.pdf', band_name, round(t * 1000)));
            exportgraphics(fig_tmp, fname_pdf, 'ContentType', 'vector');
            close(fig_tmp);
        end
        fprintf('  [%s] %s: topo PDFs saved\n', cond, band_name);

        % colorbar PDF for this band
        fig_cb = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [0, 0, fig_cb_w, fig_cb_h]);
        ax_tmp = axes('Position', [cb_x - 0.001, cb_y, cb_wn, cb_hn], 'Visible', 'off'); %#ok<LAXES>
        colormap(ax_tmp, jet(256));
        set(ax_tmp, 'CLim', zlim_diff, 'CLimMode', 'manual');
        cb2                   = colorbar(ax_tmp, 'Location', 'eastoutside');
        cb2.Position          = [cb_x, cb_y, cb_wn, cb_hn];
        cb2.FontSize          = cb_font_sz;
        cb2.Ticks             = [zlim_diff(1), 0, zlim_diff(2)];
        cb2.TickLabels        = {sprintf('%.1f', zlim_diff(1)), '0', sprintf('%.1f', zlim_diff(2))};
        cb2.Label.String      = cb_label;
        cb2.Label.Interpreter = 'tex';
        cb2.Label.FontSize    = cb_font_sz;
        cb2.Label.Rotation    = 270;
        drawnow;
        exportgraphics(fig_cb, fullfile(ind_dir, sprintf('colorbar_%s.pdf', band_name)), 'ContentType', 'vector');
        close(fig_cb);
    end
    fprintf('[%s] %d topo PDFs + %d colorbars -> %s\n', cond, n_bands * n_times, n_bands, ind_dir);
end
