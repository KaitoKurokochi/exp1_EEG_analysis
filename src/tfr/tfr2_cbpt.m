% tfr2_cbpt: cluster-based permutation test of alpha power (dB) between groups (experienced vs novice) per trial type
% Unit of observation: participant average power (12 vs 12); group labels are permuted.
% The frequency points of the alpha band are averaged; 0 to 500 ms.
% read : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (tfr1_participant_avg)
%        src/utils/neighbours.mat (restricted to the channels of the data)
% save : result/analysis/{prepro_root}/tfr2_cbpt/{variant}/{condition}.mat
%          stat (ft_freqstatistics; group 1 = experienced, positive t = experienced > novice)
%        result/analysis/{prepro_root}/tfr2_cbpt/{variant}/figure/alpha_{condition}.{fig,png,tiff,svg}
%          3 rows (experienced, novice, difference) x 11 time points (0 to 500 ms); asterisks: cluster channels
%        result/analysis/{prepro_root}/tfr2_cbpt/{variant}/tfr_cbpt_clusters.csv (all clusters, no exclusion)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
variant         = 'minami_bl464';  % tfr1 folder: 'f30_avg_db' or 'minami_bl464'
band_alpha      = [7, 13];         % Hz, alpha band (5 points in f30_avg_db, 7 in minami_bl464)
n_randomization = 10000;

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
res_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr2_cbpt', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');

%% cluster-based permutation test
for ci = 1:length(conditions)
    disp(['--- condition: ', conditions{ci}, ', loading power data ---']);
    loaded_exp = load(fullfile(data_dir, ['exp_', conditions{ci}, '.mat']), 'freq');
    loaded_nov = load(fullfile(data_dir, ['nov_', conditions{ci}, '.mat']), 'freq');
    freq_exp = loaded_exp.freq;
    freq_nov = loaded_nov.freq;
    n_exp = length(freq_exp);
    n_nov = length(freq_nov);
    nb    = restrict_neighbours(neighbours, freq_exp{1}.label);

    % statistics (the participant averages are the observations)
    cfg_stat = [];
    cfg_stat.parameter        = 'powspctrm';
    cfg_stat.frequency        = band_alpha;
    cfg_stat.avgoverfreq      = 'yes'; % average of the alpha frequency points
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
    stat = ft_freqstatistics(cfg_stat, freq_exp{:}, freq_nov{:});

    % number of clusters and the smallest cluster p-values (display only)
    for pol = {'pos', 'neg'}
        if ~isfield(stat, [pol{1}, 'clusters']) || isempty(stat.([pol{1}, 'clusters'])) % no cluster in the observed data
            fprintf('%s %s: no cluster\n', conditions{ci}, pol{1});
            continue;
        end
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

%% figure: alpha power topographies of each group and the difference
fig_dir = fullfile(res_dir, 'figure');
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end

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

% group mean of the alpha power (dB) of each condition
ga = struct();
for ci = 1:length(conditions)
    for g = {'exp', 'nov'}
        loaded = load(fullfile(data_dir, [g{1}, '_', conditions{ci}, '.mat']), 'freq');
        freq_sel = cell(size(loaded.freq));
        for j = 1:length(loaded.freq)
            cfg_sel = [];
            cfg_sel.frequency   = band_alpha;
            cfg_sel.avgoverfreq = 'yes'; % average of the alpha frequency points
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

    % remove the processing history (cfg), which is large and is attached to the figure by ft_topoplotTFR
    for g = {'exp', 'nov', 'diff'}
        ga.(conditions{ci}).(g{1}) = rmfield(ga.(conditions{ci}).(g{1}), 'cfg');
    end
end

% color limits: symmetric, the same for all conditions and time points (group rows and the difference row)
z_grp = 0;
z_diff = 0;
for ci = 1:length(conditions)
    z_grp = max([z_grp, max(abs(ga.(conditions{ci}).exp.powspctrm(:))), max(abs(ga.(conditions{ci}).nov.powspctrm(:)))]);
    z_diff = max(z_diff, max(abs(ga.(conditions{ci}).diff.powspctrm(:))));
end
z_rows = [z_grp, z_grp, z_diff];
fprintf('color limits: group rows +-%.2f dB, difference row +-%.2f dB\n', z_grp, z_diff);

for ci = 1:length(conditions)
    loaded = load(fullfile(res_dir, [conditions{ci}, '.mat']), 'stat');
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
            cfg_topo.parameter = 'powspctrm';
            cfg_topo.layout    = 'standard_waveguard64_1005_rotated.elc';
            cfg_topo.xlim      = [times(ti), times(ti)];
            cfg_topo.zlim      = [-z_rows(ri), z_rows(ri)];
            cfg_topo.colormap  = 'jet';
            cfg_topo.comment   = 'no';
            cfg_topo.title     = ' ';
            cfg_topo.colorbar  = 'no';
            cfg_topo.figure    = 'gca';
            cfg_topo.markersymbol = '.';
            cfg_topo.markersize   = 4;
            cfg_topo.interactive = 'no'; % do not attach the data to the figure (keeps the .fig small)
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

    % texts: condition title, time labels (nominal 50 ms steps) and row titles
    ax_txt = axes(fig, 'Position', [0, 0, 1, 1], 'Visible', 'off', 'XLim', [0, 1], 'YLim', [0, 1]);
    text(ax_txt, 0.5, 0.96, cond_titles{ci}, 'FontSize', font_size, 'FontWeight', 'bold', 'HorizontalAlignment', 'center');
    for ti = 1:n_times
        text(ax_txt, pos_left + (ti - 0.5) * map_w, 0.89, sprintf('%d ms', 50 * round(times(ti) * 1000 / 50)), ...
            'FontSize', font_size, 'HorizontalAlignment', 'center');
    end
    for ri = 1:length(data_rows)
        row_top = row_bottom0 + (length(data_rows) - ri) * row_step + map_h;
        text(ax_txt, pos_left, row_top + 0.03, row_titles{ri}, 'FontSize', font_size, 'FontWeight', 'bold', 'HorizontalAlignment', 'left');
        text(ax_txt, cb_label_x, row_top - map_h / 2, cb_labels{ri}, 'FontSize', font_size, 'Rotation', 90, ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle'); % color bar label
    end

    fname = fullfile(fig_dir, ['alpha_', conditions{ci}]);
    savefig(fig, [fname, '.fig']);
    exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
    exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
    saveas(fig, [fname, '.svg']);
    close(fig);
    fprintf('%s: saved (significant electrodes at each time point: %s)\n', conditions{ci}, mat2str(sum(mask, 1)));
end

%% clusters: table
alpha_cluster = 0.05; % significance threshold of the two-sided cluster p-value (correcttail = 'prob')
polarities = {'pos', 'neg'};

cluster_rows = {};
for ci = 1:length(conditions)
    loaded = load(fullfile(res_dir, [conditions{ci}, '.mat']), 'stat');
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
            cluster_rows(end+1, :) = {conditions{ci}, pol, cli, clusters(cli).prob, clusters(cli).clusterstat, ...
                t_start, t_end, t_end - t_start, length(chan_idx), strjoin(stat.label(chan_idx)', ';'), clusters(cli).prob < alpha_cluster}; %#ok<SAGROW>
        end
    end
end

% table of all clusters (time in ms, p-value as calculated)
cluster_table = cell2table(cluster_rows, 'VariableNames', {'condition', 'polarity', 'cluster', 'p_value', 'cluster_stat', ...
    't_start_ms', 't_end_ms', 'duration_ms', 'n_channels', 'channels', 'significant'});
writetable(cluster_table, fullfile(res_dir, 'tfr_cbpt_clusters.csv'));
disp(cluster_table(:, {'condition', 'polarity', 'cluster', 'p_value', 't_start_ms', 't_end_ms', 'n_channels', 'significant'}));
