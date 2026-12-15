% fig_erp_cbpt_5blocks.m
% ERP CBPT figures (cluster waveforms + topomaps + legend) for the 5-block ICA data.
% Same procedure as the cluster extraction / figure sections of stat_erp_cbpt.m (main analysis), except
%   - ERP data: result/additional_analysis/erp_group_cond_5blocks_ep1000/{exp,nov}_{cond}.mat
%   - stats:    result/additional_analysis/stat_erp_cbpt_5blocks_ep1000/{cond}.mat
%   - output:   result/additional_analysis/fig_erp_cbpt_5blocks_ep1000/individual/
% RT markers use the main-analysis RT (stat_rt), which does not depend on ICA.
%
% Output (Illustrator-ready vector PDFs, laid out by src/utils/arrange_erp_5blocks.jsx):
%   {cond}_{pos|neg}_{n}_erp.pdf, {cond}_{pos|neg}_{n}_topo.pdf, legend.pdf

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

% paths
add_dir          = fullfile(prj_dir, 'result', 'additional_analysis');
data_erp_dir     = fullfile(add_dir, 'erp_group_cond_5blocks_ep1000');
data_stat_dir    = fullfile(add_dir, 'stat_erp_cbpt_5blocks_ep1000');
data_cluster_dir = fullfile(add_dir, 'stat_erp_clusters_5blocks_ep1000', 'qualified');
data_rt_dir      = fullfile(prj_dir, 'result', 'stat_rt');
ind_dir          = fullfile(add_dir, 'fig_erp_cbpt_5blocks_ep1000', 'individual');
if ~exist(data_cluster_dir, 'dir'), mkdir(data_cluster_dir); end
if ~exist(ind_dir, 'dir'), mkdir(ind_dir); end

% cluster selection (same criteria as the main analysis)
alpha_cl     = 0.05;   % cluster p-value
min_dur      = 0.05;   % minimum cluster duration (s)
% Clusters ending after this time are excluded as motor-related activity
% (fastest individual mean RT of the experienced group, Exp08: 327.0 ms).
RT_CUTOFF    = 0.327;  % s

% figure settings
erp_canvas_w = 10.0;   % cm, rendering canvas width (not the output size)
erp_canvas_h =  7.5;   % cm, rendering canvas height
topo_cm      =  4.5;   % cm, topomap output size (square)
font_sz      = 16;     % pt, must match FONT_SIZE_LABEL in arrange_erp_5blocks.jsx

col_exp = [0.00, 0.45, 0.74];
col_nov = [0.85, 0.33, 0.10];
col_sig = [0.85, 0.85, 0.85];

load(fullfile(data_rt_dir, 'stat.mat')); % stat (RT statistics)
mean_rt_exp = mean(stat.exp.m_rt);
mean_rt_nov = mean(stat.nov.m_rt);
clear stat;

%% extract qualified clusters and save the individual ERP / topomap PDFs
polarities = {'pos', 'neg'};
sgn_pol    = [1, -1];

for ci = 1:length(conditions)
    cond = conditions{ci};
    disp(['--- ', cond, ' ---']);

    load(fullfile(data_erp_dir, ['exp_', cond, '.mat'])); % data
    data_exp_all = data; clear data;
    load(fullfile(data_erp_dir, ['nov_', cond, '.mat'])); % data
    data_nov_all = data; clear data;
    load(fullfile(data_stat_dir, [cond, '.mat'])); % stat

    cfg_avg = [];
    cfg_avg.keeptrials = 'no';
    avg_exp_full = ft_timelockanalysis(cfg_avg, data_exp_all);
    avg_nov_full = ft_timelockanalysis(cfg_avg, data_nov_all);

    for pol_i = 1:2
        pol      = polarities{pol_i};
        clusters = stat.([pol, 'clusters']);
        labelmat = stat.([pol, 'clusterslabelmat']);

        for cli = 1:length(clusters)
            tag = sprintf('%s_%s_%d', cond, pol, cli);

            if isnan(clusters(cli).prob) || clusters(cli).prob >= alpha_cl
                continue
            end

            cluster_mask = (labelmat == cli);
            chan_idx     = find(any(cluster_mask, 2));
            chan_names   = stat.label(chan_idx);
            time_range   = stat.time(any(cluster_mask, 1));

            if isempty(time_range)
                fprintf('  skip %s: no time points\n', tag);
                continue
            end
            if time_range(end) - time_range(1) < min_dur
                fprintf('  skip %s: shorter than %.0f ms\n', tag, min_dur * 1000);
                continue
            end
            if time_range(end) > RT_CUTOFF
                fprintf('  skip %s: ends after RT cutoff\n', tag);
                continue
            end

            % cluster-channel ERPs of each group
            cfg_sel = [];
            cfg_sel.channel = chan_names;
            cfg_sel.latency = [0.0 0.5];
            data_exp = ft_timelockanalysis(cfg_sel, data_exp_all);
            data_nov = ft_timelockanalysis(cfg_sel, data_nov_all);

            % skip clusters where the ERP difference reverses its sign within the cluster
            [~, cl_t1] = min(abs(data_exp.time - time_range(1)));
            [~, cl_t2] = min(abs(data_exp.time - time_range(end)));
            erp_diff = mean(data_exp.avg, 1) - mean(data_nov.avg, 1);
            if any(sgn_pol(pol_i) * erp_diff(cl_t1:cl_t2) < 0)
                fprintf('  skip %s: ERP difference reverses\n', tag);
                continue
            end

            data = [];
            data.erp_exp = data_exp;
            data.erp_nov = data_nov;
            data.mask    = cluster_mask(chan_idx, :);
            save(fullfile(data_cluster_dir, [tag, '.mat']), 'data', '-v7.3');

            % ---- ERP waveform panel ---------------------------------------------
            cfg_sel = [];
            cfg_sel.channel = chan_names;
            cfg_sel.latency = [0.0 0.5];
            avg_exp_ch = ft_selectdata(cfg_sel, avg_exp_full);
            avg_nov_ch = ft_selectdata(cfg_sel, avg_nov_full);

            erp_e  = mean(avg_exp_ch.avg, 1);
            erp_n  = mean(avg_nov_ch.avg, 1);
            t_erp  = avg_exp_ch.time;
            sig_t  = any(data.mask, 1);
            t_stat = stat.time;

            y_all = [erp_e, erp_n];
            pad_y = 0.15 * range(y_all);
            y_lo  = min(y_all) - pad_y;
            y_hi  = max(y_all) + pad_y;

            fig_erp = figure('Visible', 'off', 'Units', 'centimeters', ...
                'Position', [0, 0, erp_canvas_w, erp_canvas_h]);
            ax_erp = axes(fig_erp); %#ok<LAXES>
            hold on;

            d    = diff([false, sig_t(:)', false]);
            ons  = find(d ==  1);
            offs = find(d == -1) - 1;
            for rii = 1:length(ons)
                fill([t_stat(ons(rii)) t_stat(offs(rii)) t_stat(offs(rii)) t_stat(ons(rii))], ...
                    [y_lo y_lo y_hi y_hi], col_sig, 'EdgeColor', 'none', 'FaceAlpha', 0.6);
            end

            xline(0, 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
            yline(0, 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
            plot(t_erp, erp_e, 'Color', col_exp, 'LineWidth', 1.5);
            plot(t_erp, erp_n, 'Color', col_nov, 'LineWidth', 1.5);

            if strcmp(cond, 'go')
                xline(mean_rt_exp, '--', 'Color', col_exp, 'LineWidth', 1.0, 'Alpha', 0.6);
                xline(mean_rt_nov, '--', 'Color', col_nov, 'LineWidth', 1.0, 'Alpha', 0.6);
            end

            xlim([t_erp(1), t_erp(end)]);
            ylim([y_lo, y_hi]);
            xlabel('Time (s)', 'FontSize', font_sz);
            ylabel('Amplitude (\muV)', 'FontSize', font_sz);
            set(ax_erp, 'FontSize', font_sz, 'TickDir', 'out', 'Box', 'off');

            % dynamic sizing: crop the figure to the tight content footprint
            drawnow;
            fig_erp.Units = 'centimeters';
            fig_w = fig_erp.Position(3);
            fig_h = fig_erp.Position(4);
            ax_erp.Units = 'normalized';
            ti = ax_erp.TightInset;   % [left, bottom, right, top]
            ap = ax_erp.Position;     % [left, bottom, width, height]

            left_cm   = ti(1) * fig_w;
            bottom_cm = ti(2) * fig_h;
            axes_w_cm = ap(3) * fig_w;
            axes_h_cm = ap(4) * fig_h;
            right_cm  = ti(3) * fig_w;
            top_cm    = ti(4) * fig_h;

            out_w = left_cm + axes_w_cm + right_cm;
            out_h = bottom_cm + axes_h_cm + top_cm;

            fig_erp.Position(3:4) = [out_w, out_h];
            ax_erp.ActivePositionProperty = 'position';
            ax_erp.Position = [left_cm/out_w, bottom_cm/out_h, ...
                               axes_w_cm/out_w, axes_h_cm/out_h];

            exportgraphics(fig_erp, fullfile(ind_dir, [tag, '_erp.pdf']), 'ContentType', 'vector');
            close(fig_erp);

            % ---- topomap panel (cluster electrodes marked) -----------------------
            tmp_stat      = stat;
            tmp_stat.stat = zeros(size(stat.stat));
            fig_topo = figure('Visible', 'off', 'Units', 'centimeters', ...
                'Position', [0, 0, topo_cm, topo_cm]);
            cfg_t = [];
            cfg_t.parameter          = 'stat';
            cfg_t.layout             = 'standard_waveguard64_1005_rotated.elc';
            cfg_t.style              = 'blank';
            cfg_t.comment            = 'no';
            cfg_t.colorbar           = 'no';
            cfg_t.markers            = 'on';
            cfg_t.markersize         = 3;
            cfg_t.highlight          = 'on';
            cfg_t.highlightchannel   = chan_names;
            cfg_t.highlightsymbol    = 'o';
            cfg_t.highlightcolor     = [0.8 0 0];
            cfg_t.highlightsize      = 8;
            cfg_t.highlightlinewidth = 1.5;
            ft_topoplotER(cfg_t, tmp_stat);
            set(gca, 'Position', [0.01, 0.01, 0.98, 0.98]);

            exportgraphics(fig_topo, fullfile(ind_dir, [tag, '_topo.pdf']), 'ContentType', 'vector');
            close(fig_topo);

            fprintf('  saved: %s (p = %.4f, %.0f-%.0f ms, %d ch)\n', tag, clusters(cli).prob, ...
                time_range(1) * 1000, time_range(end) * 1000, length(chan_names));
        end
    end
    clear data_exp_all data_nov_all avg_exp_full avg_nov_full stat;
end

%% legend PDF
fig_leg = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [0, 0, 20, 5]);
ax_leg = axes(fig_leg, 'Position', [0, 0, 1, 1], 'Visible', 'off');
hold(ax_leg, 'on');
h_e = plot(ax_leg, NaN, NaN, '-', 'Color', col_exp, 'LineWidth', 2.0);
h_n = plot(ax_leg, NaN, NaN, '-', 'Color', col_nov, 'LineWidth', 2.0);
lgd = legend(ax_leg, [h_e, h_n], {'Experienced', 'Novice'}, ...
    'Orientation', 'vertical', 'FontSize', font_sz, 'Box', 'off', 'Location', 'best');
drawnow;

% crop the figure to the legend and anchor the legend to the origin
lgd.Units     = 'centimeters';
lgd_pos       = lgd.Position;
fig_leg.Units = 'centimeters';
fig_leg.Position(3:4) = lgd_pos(3:4);
lgd.Position(1:2)     = [0, 0];

exportgraphics(fig_leg, fullfile(ind_dir, 'legend.pdf'), 'ContentType', 'vector');
close(fig_leg);

fprintf('Saved individual PDFs to:\n  %s\n', ind_dir);
