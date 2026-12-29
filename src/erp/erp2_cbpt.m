% erp2_cbpt: cluster-based permutation test of ERP between groups (experienced vs novice) per trial type
% Unit of observation: participant average ERP (12 vs 12); group labels are permuted.
% read : result/analysis/{prepro_root}/erp1/{variant}/{group}_{condition}.mat (erp1_participant_avg)
%        src/utils/neighbours.mat (restricted to the channels of the data)
% save : result/analysis/{prepro_root}/erp2_cbpt/{variant}/{condition}.mat
%          stat (ft_timelockstatistics; group 1 = experienced, positive t = experienced > novice)
%        result/analysis/{prepro_root}/erp2_cbpt/{variant}/erp_cbpt_clusters.csv (all clusters, no exclusion)
%        result/analysis/{prepro_root}/erp2_cbpt/{variant}/cluster_fig/cluster_{condition}_{pos|neg}_{i}.{fig,png,tiff,svg}
%          left: group mean ERP over the cluster channels (cluster time in gray); right: cluster channels

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
variant         = 'base200';       % erp1 folder (baseline)
n_randomization = 10000;

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'erp1', variant);
res_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'erp2_cbpt', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');

%% cluster-based permutation test
for ci = 1:length(conditions)
    disp(['--- condition: ', conditions{ci}, ', loading ERP data ---']);
    loaded_exp = load(fullfile(data_dir, ['exp_', conditions{ci}, '.mat']), 'erp');
    loaded_nov = load(fullfile(data_dir, ['nov_', conditions{ci}, '.mat']), 'erp');
    erp_exp = loaded_exp.erp;
    erp_nov = loaded_nov.erp;
    n_exp = length(erp_exp);
    n_nov = length(erp_nov);
    nb    = restrict_neighbours(neighbours, erp_exp{1}.label);

    % statistics (the participant averages are the observations)
    cfg_stat = [];
    cfg_stat.latency          = [0.0 0.5];
    cfg_stat.method           = 'ft_statistics_montecarlo';
    cfg_stat.statistic        = 'ft_statfun_indepsamplesT';
    cfg_stat.correctm         = 'cluster';
    cfg_stat.clusteralpha     = 0.05; % default of FieldTrip
    cfg_stat.clustertail      = 0; % plus and minus
    cfg_stat.clusterstatistic = 'maxsum'; % set sum
    cfg_stat.clusterthreshold = 'nonparametric_common';
    cfg_stat.minnbchan        = 3;
    cfg_stat.tail             = 0; % two-sided test
    cfg_stat.alpha            = 0.05;
    cfg_stat.correcttail      = 'prob'; % two-sided p-values (doubled), compared with alpha = 0.05
    cfg_stat.numrandomization = n_randomization;
    cfg_stat.neighbours       = nb;
    cfg_stat.computeprob      = 'yes';
    % design: group label of each participant (1 = Experienced, 2 = Novice)
    cfg_stat.design = [ones(1, n_exp), 2 * ones(1, n_nov)];
    cfg_stat.ivar   = 1;
    stat = ft_timelockstatistics(cfg_stat, erp_exp{:}, erp_nov{:});

    % number of clusters and the smallest cluster p-values (display only)
    for pol = {'pos', 'neg'}
        clusters = stat.([pol{1}, 'clusters']);
        if isempty(clusters)
            fprintf('%s %s: no cluster\n', conditions{ci}, pol{1});
        else
            fprintf('%s %s: %d clusters, smallest p = %.4f\n', conditions{ci}, pol{1}, length(clusters), min([clusters.prob]));
        end
    end

    % save data
    save(fullfile(res_dir, [conditions{ci}, '.mat']), 'stat', '-v7.3');
end

%% clusters: table and waveform figures
alpha_cluster = 0.05; % significance threshold of the two-sided cluster p-value (correcttail = 'prob')
fig_dir = fullfile(res_dir, 'cluster_fig');
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 500; % dpi
col_exp = [0.00, 0.45, 0.74]; % same as the ERP figures
col_nov = [0.85, 0.33, 0.10];
col_cluster = [0.85, 0.85, 0.85];
line_width = 1.5;
pos_wave = [0.07, 0.20, 0.58, 0.56]; % left axes (waveform), normalized position in the figure
pos_topo = [0.70, 0.08, 0.28, 0.70]; % right axes (electrode map)
group_names = {'Experienced', 'Novice'};
polarities = {'pos', 'neg'};

cluster_rows = {};
for ci = 1:length(conditions)
    loaded = load(fullfile(res_dir, [conditions{ci}, '.mat']), 'stat');
    stat = loaded.stat;
    erp_loaded = false;

    for pol_i = 1:length(polarities)
        pol = polarities{pol_i};
        clusters = stat.([pol, 'clusters']);
        label_mat = stat.([pol, 'clusterslabelmat']);

        for cli = 1:length(clusters)
            cluster_mask = (label_mat == cli); % channel x time
            chan_idx = find(any(cluster_mask, 2));
            time_idx = find(any(cluster_mask, 1));
            is_sig = clusters(cli).prob < alpha_cluster;

            % table row
            t_start = NaN;
            t_end = NaN;
            if ~isempty(time_idx)
                t_start = stat.time(time_idx(1)) * 1000; % ms
                t_end = stat.time(time_idx(end)) * 1000; % ms
            end
            cluster_rows(end+1, :) = {conditions{ci}, pol, cli, clusters(cli).prob, clusters(cli).clusterstat, ...
                t_start, t_end, t_end - t_start, length(chan_idx), strjoin(stat.label(chan_idx)', ';'), is_sig}; %#ok<SAGROW>

            % figure of the significant clusters
            if ~is_sig || isempty(time_idx)
                continue;
            end
            if ~erp_loaded
                loaded_exp = load(fullfile(data_dir, ['exp_', conditions{ci}, '.mat']), 'erp');
                loaded_nov = load(fullfile(data_dir, ['nov_', conditions{ci}, '.mat']), 'erp');
                cfg_ga = [];
                cfg_ga.keepindividual = 'no';
                ga_exp = ft_timelockgrandaverage(cfg_ga, loaded_exp.erp{:});
                ga_nov = ft_timelockgrandaverage(cfg_ga, loaded_nov.erp{:});
                erp_loaded = true;
            end

            % y-limits from the group mean over the cluster channels
            [~, ch_exp] = ismember(stat.label(chan_idx), ga_exp.label);
            [~, ch_nov] = ismember(stat.label(chan_idx), ga_nov.label);
            [~, t_exp] = min(abs(ga_exp.time - stat.time(1)));
            [~, t_nov] = min(abs(ga_nov.time - stat.time(1)));
            n_t = length(stat.time);
            curve_exp = mean(ga_exp.avg(ch_exp, t_exp:t_exp + n_t - 1), 1);
            curve_nov = mean(ga_nov.avg(ch_nov, t_nov:t_nov + n_t - 1), 1);
            y_all = [curve_exp, curve_nov];
            y_pad = 0.15 * range(y_all);
            y_lim = [min(y_all) - y_pad, max(y_all) + y_pad];

            fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

            % left: group mean waveform (channels in the cluster are averaged)
            ax = axes(fig, 'Position', pos_wave);
            cfg_plot = [];
            cfg_plot.channel = stat.label(chan_idx);
            cfg_plot.xlim = [stat.time(1), stat.time(end)];
            cfg_plot.ylim = y_lim;
            cfg_plot.linecolor = [col_exp; col_nov];
            cfg_plot.linewidth = line_width;
            cfg_plot.figure = 'gca';
            cfg_plot.interactive = 'no';
            ft_singleplotER(cfg_plot, ga_exp, ga_nov);

            ax = gca;
            hold(ax, 'on');

            % cluster time window in gray (continuous segments of the cluster)
            sig_t = any(cluster_mask, 1);
            d = diff([false, sig_t(:)', false]);
            ons = find(d == 1);
            offs = find(d == -1) - 1;
            for k = 1:length(ons)
                h_patch = patch(ax, [stat.time(ons(k)), stat.time(offs(k)), stat.time(offs(k)), stat.time(ons(k))], ...
                    [y_lim(1), y_lim(1), y_lim(2), y_lim(2)], col_cluster, 'EdgeColor', 'none', 'FaceAlpha', 0.6, ...
                    'HandleVisibility', 'off');
                uistack(h_patch, 'bottom');
            end
            xline(ax, 0, 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'HandleVisibility', 'off');
            yline(ax, 0, 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5, 'HandleVisibility', 'off');

            % legend (above the waveform, horizontal), labels
            h_leg = [plot(ax, NaN, NaN, 'Color', col_exp, 'LineWidth', line_width), ...
                plot(ax, NaN, NaN, 'Color', col_nov, 'LineWidth', line_width)];
            legend(ax, h_leg, group_names, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');
            xlabel(ax, 'Time (s)');
            ylabel(ax, 'Amplitude (\muV)');
            title(ax, '');
            set(ax, 'FontSize', font_size, 'Position', pos_wave);

            % right: cluster channels marked by red circles
            axes(fig, 'Position', pos_topo);
            stat_blank = stat;
            stat_blank.stat = zeros(size(stat.stat));
            cfg_topo = [];
            cfg_topo.parameter          = 'stat';
            cfg_topo.layout             = 'standard_waveguard64_1005_rotated.elc';
            cfg_topo.style              = 'blank';
            cfg_topo.comment            = 'no';
            cfg_topo.colorbar           = 'no';
            cfg_topo.marker             = 'on';
            cfg_topo.markersize         = 3;
            cfg_topo.highlight          = 'on';
            cfg_topo.highlightchannel   = stat.label(chan_idx);
            cfg_topo.highlightsymbol    = 'o';
            cfg_topo.highlightcolor     = [0.8 0 0];
            cfg_topo.highlightsize      = 8;
            cfg_topo.highlightlinewidth = 1.5;
            cfg_topo.figure             = 'gca';
            ft_topoplotER(cfg_topo, stat_blank);
            set(gca, 'Position', pos_topo);

            sgtitle(fig, sprintf('%s, %s cluster %d (p = %.4f)', conditions{ci}, pol, cli, clusters(cli).prob), ...
                'FontSize', font_size);

            fname = fullfile(fig_dir, sprintf('cluster_%s_%s_%d', conditions{ci}, pol, cli));
            savefig(fig, [fname, '.fig']);
            exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
            exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
            saveas(fig, [fname, '.svg']);
            close(fig);
        end
    end
end

% table of all clusters (time in ms, p-value as calculated)
cluster_table = cell2table(cluster_rows, 'VariableNames', {'condition', 'polarity', 'cluster', 'p_value', 'cluster_stat', ...
    't_start_ms', 't_end_ms', 'duration_ms', 'n_channels', 'channels', 'significant'});
writetable(cluster_table, fullfile(res_dir, 'erp_cbpt_clusters.csv'));
disp(cluster_table(:, {'condition', 'polarity', 'cluster', 'p_value', 't_start_ms', 't_end_ms', 'n_channels', 'significant'}));
