% sa_baseline2_cbpt: alpha CBPT between groups for each dB baseline (sensitivity analysis #6)
% Same test as tfr2_cbpt (participants as observations, 12 vs 12; alpha points averaged; 0 to 500 ms).
% read : result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{bl_name}/{group}_{condition}.mat (sa_baseline1_tfr)
%        src/utils/neighbours.mat (restricted to the channels of the data)
% save : result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{bl_name}/stat_{condition}.mat
%          stat (ft_freqstatistics; group 1 = experienced, positive t = experienced > novice)
%        result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/baseline_cbpt_clusters.csv (all clusters, all baselines)
%        result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{bl_name}/figure/alpha_{condition}.png
%          same layout as the tfr2_cbpt figure (3 rows x 11 time points; asterisks: cluster channels)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing'; % main analysis (63 ch ICA)
bl_set          = 'pre_s1';        % 'position', 'length' or 'pre_s1' (as in sa_baseline1_tfr)
band_alpha      = [7, 13];         % Hz, alpha band (5 frequency points)
n_randomization = 10000;
alpha_cluster   = 0.025;           % significance threshold of the cluster p-value (two-sided)
run_stat        = true;            % false: only remake the table from the saved stat

res_root = fullfile(prj_dir, 'result', 'sensitivity_analysis', prepro_root, 'baseline', bl_set);
bl_list  = dir(fullfile(res_root, 'w*'));
bl_names = {bl_list([bl_list.isdir]).name}; % baselines made by sa_baseline1_tfr
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');

%% cluster-based permutation test for each baseline
for b = 1:numel(bl_names)
    if ~run_stat
        break;
    end
    bl_dir = fullfile(res_root, bl_names{b});
    for ci = 1:length(conditions)
        disp(['--- ', bl_names{b}, ', ', conditions{ci}, ' ---']);
        loaded_exp = load(fullfile(bl_dir, ['exp_', conditions{ci}, '.mat']), 'freq');
        loaded_nov = load(fullfile(bl_dir, ['nov_', conditions{ci}, '.mat']), 'freq');
        freq_exp = loaded_exp.freq;
        freq_nov = loaded_nov.freq;
        nb = restrict_neighbours(neighbours, freq_exp{1}.label);

        cfg_stat = [];
        cfg_stat.parameter        = 'powspctrm';
        cfg_stat.frequency        = band_alpha;
        cfg_stat.avgoverfreq      = 'yes';
        cfg_stat.latency          = [0.0 0.5];
        cfg_stat.method           = 'ft_statistics_montecarlo';
        cfg_stat.statistic        = 'ft_statfun_indepsamplesT';
        cfg_stat.correctm         = 'cluster';
        cfg_stat.clusteralpha     = 0.05;
        cfg_stat.clustertail      = 0;
        cfg_stat.clusterstatistic = 'maxsum';
        cfg_stat.clusterthreshold = 'nonparametric_common';
        cfg_stat.minnbchan        = 3;
        cfg_stat.tail             = 0;
        cfg_stat.alpha            = 0.025;
        cfg_stat.numrandomization = n_randomization;
        cfg_stat.neighbours       = nb;
        cfg_stat.computeprob      = 'yes';
        cfg_stat.design = [ones(1, numel(freq_exp)), 2 * ones(1, numel(freq_nov))]; % 1 = experienced, 2 = novice
        cfg_stat.ivar   = 1;
        stat = ft_freqstatistics(cfg_stat, freq_exp{:}, freq_nov{:});
        save(fullfile(bl_dir, ['stat_', conditions{ci}, '.mat']), 'stat', '-v7.3');
    end
end

%% clusters: table of all baselines
polarities = {'pos', 'neg'};
cluster_rows = {};
for b = 1:numel(bl_names)
    for ci = 1:length(conditions)
        loaded = load(fullfile(res_root, bl_names{b}, ['stat_', conditions{ci}, '.mat']), 'stat');
        stat = loaded.stat;
        for pol_i = 1:length(polarities)
            pol = polarities{pol_i};
            if ~isfield(stat, [pol, 'clusters']) % no cluster in the observed data
                continue;
            end
            clusters = stat.([pol, 'clusters']);
            label_mat = stat.([pol, 'clusterslabelmat']);
            for cli = 1:length(clusters)
                cluster_mask = reshape(label_mat == cli, numel(stat.label), []); % channel x time
                chan_idx = find(any(cluster_mask, 2));
                time_idx = find(any(cluster_mask, 1));
                t_start = NaN;
                t_end = NaN;
                if ~isempty(time_idx)
                    t_start = stat.time(time_idx(1)) * 1000; % ms
                    t_end = stat.time(time_idx(end)) * 1000; % ms
                end
                cluster_rows(end+1, :) = {bl_names{b}, conditions{ci}, pol, cli, clusters(cli).prob, ...
                    clusters(cli).clusterstat, t_start, t_end, t_end - t_start, length(chan_idx), ...
                    strjoin(stat.label(chan_idx)', ';'), clusters(cli).prob < alpha_cluster}; %#ok<SAGROW>
            end
        end
    end
end
cluster_table = cell2table(cluster_rows, 'VariableNames', {'baseline', 'condition', 'polarity', 'cluster', ...
    'p_value', 'cluster_stat', 't_start_ms', 't_end_ms', 'duration_ms', 'n_channels', 'channels', 'significant'});
writetable(cluster_table, fullfile(res_root, 'baseline_cbpt_clusters.csv'));
disp(cluster_table(:, {'baseline', 'condition', 'polarity', 'p_value', 't_start_ms', 't_end_ms', 'n_channels', 'significant'}));

%% figure: alpha power topographies of each group and the difference (same layout as tfr2_cbpt)
% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 500; % dpi
row_titles = {'Experienced', 'Novice', 'Experienced - Novice'};
cond_titles = {'Go trials', 'No-Go trials'}; % same order as conditions
pos_left = 0.01; % normalized left edge of the first column
map_w = 0.074; % normalized width of a topography axes
map_h = 0.19; % normalized height of a topography axes
row_step = 0.27; % normalized distance between the rows
row_bottom0 = 0.06; % normalized bottom of the last row
cb_x = 0.855; % normalized left edge of the color bars
cb_w = 0.008; % normalized width of the color bars
cb_label_x = 0.93; % normalized x of the color bar labels
cb_labels = {'Power (dB)', 'Power (dB)', '\Delta{}Power (dB)'};
star_size = 6; % pt, asterisks of the significant electrodes

for b = 1:numel(bl_names)
    bl_dir  = fullfile(res_root, bl_names{b});
    fig_dir = fullfile(bl_dir, 'figure');
    if ~exist(fig_dir, 'dir')
        mkdir(fig_dir);
    end
    bl_ms = sscanf(bl_names{b}, 'w%d_%d'); % baseline window (ms before 0)

    % group mean of the alpha power (dB) of each condition
    ga = struct();
    for ci = 1:length(conditions)
        for g = {'exp', 'nov'}
            loaded = load(fullfile(bl_dir, [g{1}, '_', conditions{ci}, '.mat']), 'freq');
            freq_sel = cell(size(loaded.freq));
            for j = 1:length(loaded.freq)
                cfg_sel = [];
                cfg_sel.frequency   = band_alpha;
                cfg_sel.avgoverfreq = 'yes';
                cfg_sel.latency     = [0.0 0.5];
                freq_sel{j} = ft_selectdata(cfg_sel, loaded.freq{j});
            end
            cfg_ga = [];
            cfg_ga.parameter      = 'powspctrm';
            cfg_ga.keepindividual = 'no';
            ga.(conditions{ci}).(g{1}) = ft_freqgrandaverage(cfg_ga, freq_sel{:});
        end
        cfg_math = [];
        cfg_math.parameter = 'powspctrm';
        cfg_math.operation = 'x1 - x2';
        ga.(conditions{ci}).diff = ft_math(cfg_math, ga.(conditions{ci}).exp, ga.(conditions{ci}).nov);
        for g = {'exp', 'nov', 'diff'}
            ga.(conditions{ci}).(g{1}) = rmfield(ga.(conditions{ci}).(g{1}), 'cfg');
        end
    end

    % color limits: symmetric, the same for both conditions of this baseline
    z_grp = 0;
    z_diff = 0;
    for ci = 1:length(conditions)
        z_grp = max([z_grp, max(abs(ga.(conditions{ci}).exp.powspctrm(:))), max(abs(ga.(conditions{ci}).nov.powspctrm(:)))]);
        z_diff = max(z_diff, max(abs(ga.(conditions{ci}).diff.powspctrm(:))));
    end
    z_rows = [z_grp, z_grp, z_diff];

    for ci = 1:length(conditions)
        loaded = load(fullfile(bl_dir, ['stat_', conditions{ci}, '.mat']), 'stat');
        stat = loaded.stat;
        mask = reshape(stat.mask, numel(stat.label), []); % channel x time, true in significant clusters
        data_rows = {ga.(conditions{ci}).exp, ga.(conditions{ci}).nov, ga.(conditions{ci}).diff};
        times = data_rows{1}.time;
        n_times = length(times);

        fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
        for ri = 1:length(data_rows)
            row_bottom = row_bottom0 + (length(data_rows) - ri) * row_step;
            for ti = 1:n_times
                ax = axes(fig, 'Position', [pos_left + (ti - 1) * map_w, row_bottom, map_w, map_h]);

                cfg_topo = [];
                cfg_topo.parameter    = 'powspctrm';
                cfg_topo.layout       = 'standard_waveguard64_1005_rotated.elc';
                cfg_topo.xlim         = [times(ti), times(ti)];
                cfg_topo.zlim         = [-z_rows(ri), z_rows(ri)];
                cfg_topo.colormap     = 'jet';
                cfg_topo.comment      = 'no';
                cfg_topo.title        = ' ';
                cfg_topo.colorbar     = 'no';
                cfg_topo.figure       = 'gca';
                cfg_topo.markersymbol = '.';
                cfg_topo.markersize   = 4;
                cfg_topo.interactive  = 'no';
                if ri == length(data_rows) && any(mask(:, ti))
                    cfg_topo.highlight        = 'on';
                    cfg_topo.highlightchannel = stat.label(mask(:, ti));
                    cfg_topo.highlightsymbol  = '*';
                    cfg_topo.highlightcolor   = [0 0 0];
                    cfg_topo.highlightsize    = star_size;
                else
                    cfg_topo.highlight = 'off';
                end
                ft_topoplotTFR(cfg_topo, data_rows{ri});
                set(findobj(ax, 'Type', 'line', 'Marker', '*'), 'LineWidth', 0.75);
            end

            % color bar of the row
            ax_cb = axes(fig, 'Position', [cb_x, row_bottom, cb_w, map_h], 'Visible', 'off');
            colormap(ax_cb, jet(256));
            clim(ax_cb, [-z_rows(ri), z_rows(ri)]);
            cb = colorbar(ax_cb, 'Position', [cb_x, row_bottom + 0.02, cb_w, map_h - 0.04]);
            cb.Ticks = [-z_rows(ri), 0, z_rows(ri)];
            cb.TickLabels = {sprintf('%.2f', -z_rows(ri)), '0', sprintf('%.2f', z_rows(ri))};
            cb.FontSize = font_size;
        end

        % texts: condition title with the baseline, time labels and row titles
        ax_txt = axes(fig, 'Position', [0, 0, 1, 1], 'Visible', 'off', 'XLim', [0, 1], 'YLim', [0, 1]);
        text(ax_txt, 0.5, 0.96, sprintf('%s (baseline %d to %d ms)', cond_titles{ci}, -bl_ms(1), -bl_ms(2)), ...
            'FontSize', font_size, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
        for ti = 1:n_times
            text(ax_txt, pos_left + (ti - 0.5) * map_w, 0.89, sprintf('%d ms', 50 * round(times(ti) * 1000 / 50)), ...
                'FontSize', font_size, 'HorizontalAlignment', 'center');
        end
        for ri = 1:length(data_rows)
            row_top = row_bottom0 + (length(data_rows) - ri) * row_step + map_h;
            text(ax_txt, pos_left, row_top + 0.03, row_titles{ri}, 'FontSize', font_size, 'FontWeight', 'bold', 'HorizontalAlignment', 'left');
            text(ax_txt, cb_label_x, row_top - map_h / 2, cb_labels{ri}, 'FontSize', font_size, 'Rotation', 90, ...
                'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle');
        end

        exportgraphics(fig, fullfile(fig_dir, ['alpha_', conditions{ci}, '.png']), 'Resolution', fig_resolution);
        close(fig);
    end
    disp(['--- ', bl_names{b}, ': figures saved ---']);
end
