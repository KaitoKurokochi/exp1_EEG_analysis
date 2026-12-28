% baseline_alpha_power: absolute alpha power in the dB baseline window, per participant and trial type
% Checks that the group difference of the dB alpha power is not carried by the baseline itself:
%   (1) group difference of the baseline power (exp vs nov), per trial type
%   (2) trial-type difference of the baseline power (Go vs No-Go; the trial type is unknown before release)
%   (3) pre-release (-300 to 0 ms) dB alpha at left parieto-occipital channels, per participant
% Baseline power: same wavelets (alpha points) and window as tfr1 {variant}, trial-averaged, then
% averaged over the window samples and the alpha points; 10*log10 (dB re 1 uV^2).
% read : result/{prepro_root}/prepro7/{pname}.mat (data)
%        result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (tfr_params, dB freq for (3))
%        src/utils/neighbours.mat
% save : result/additional_analysis/baseline_alpha_power/{prepro_root}/{variant}/
%          baseline_power_participant.csv (all-channel mean, one row per participant x trial type)
%          baseline_power.mat (chan x participant power, both groups and trial types)
%          baseline_power_tests.csv (t-tests of the all-channel mean)
%          stat_group_{condition}.mat, stat_trialtype_{all|exp|nov}.mat (channel CBPT)
%          baseline_power_clusters.csv (all clusters of the CBPTs)
%          left_po_prerelease.csv (3)
%          baseline_power_box.{fig,png,tiff,svg}

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing';
variant         = 'minami_bl464';
n_participants  = 12;
band_alpha      = [7, 13];                          % Hz
left_po_chan    = {'P5', 'P7', 'PO5', 'PO7', 'O1'}; % (3), left parieto-occipital
prerelease_win  = [-0.3, 0.0];                      % s, (3)
n_randomization = 10000;
alpha_cluster   = 0.025;                            % significance threshold of the cluster p-value

% figure style
font_size      = 18;                               % pt
box_fig_size   = [22, 13];                         % cm
fig_resolution = 500;                              % dpi
grp_order      = {'exp', 'nov'};
grp_labels     = {'Experienced', 'Novice'};
grp_colors     = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as the ERP figures)
cond_labels    = {'Go', 'No-Go'};                  % same order as conditions
box_width      = 0.3;
grp_offset     = [-0.2, 0.2];
dot_jitter     = 0.08;

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
tfr_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
res_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'baseline_alpha_power', prepro_root, variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
loaded = load(fullfile(tfr_dir, 'exp_go.mat'), 'tfr_params');
tfr_params = loaded.tfr_params;
alpha_idx  = tfr_params.foi >= band_alpha(1) & tfr_params.foi <= band_alpha(2);
toi_base   = tfr_params.baseline(1):0.002:tfr_params.baseline(2);
fprintf('baseline %d to %d ms, %d samples, alpha points: %s Hz\n', round(tfr_params.baseline * 1000), ...
        numel(toi_base), mat2str(round(tfr_params.foi(alpha_idx), 2)));

%% baseline power of each participant and trial type
pow = struct(); % pow.(group).(condition): chan x participant, dB re 1 uV^2
labels = {};
for gi = 1:numel(grp_order)
    for j = 1:n_participants
        pname = [grp_order{gi}, num2str(j)];
        load(fullfile(data_dir, [pname, '.mat']), 'data');
        ti = data.trialinfo;
        for ci = 1:length(conditions)
            cfg_freq            = [];
            cfg_freq.trials     = find(ti.go == strcmp(conditions{ci}, 'go') & ti.correct);
            cfg_freq.method     = 'wavelet';
            cfg_freq.output     = 'pow';
            cfg_freq.keeptrials = 'no';
            cfg_freq.foi        = tfr_params.foi(alpha_idx);
            cfg_freq.width      = tfr_params.width(alpha_idx);
            cfg_freq.toi        = toi_base;
            freq_base = ft_freqanalysis(cfg_freq, data);
            if any(isnan(freq_base.powspctrm(:)))
                error('%s %s: NaN in the baseline power', pname, conditions{ci});
            end
            pow.(grp_order{gi}).(conditions{ci})(:, j) = 10 * log10(mean(freq_base.powspctrm, [2, 3]));
            labels = freq_base.label;
        end
        clear data freq_base;
    end
end
save(fullfile(res_dir, 'baseline_power.mat'), 'pow', 'labels', 'tfr_params', '-v7.3');

% all-channel mean per participant
tbl = table();
for gi = 1:numel(grp_order)
    for ci = 1:length(conditions)
        pnames = arrayfun(@(j) sprintf('%s%d', grp_order{gi}, j), (1:n_participants)', 'UniformOutput', false);
        tbl = [tbl; table(string(pnames), repmat(string(grp_order{gi}), n_participants, 1), ...
                          repmat(string(cond_labels{ci}), n_participants, 1), ...
                          mean(pow.(grp_order{gi}).(conditions{ci}), 1)', ...
                          'VariableNames', {'participant', 'group', 'trial_type', 'baseline_db'})]; %#ok<AGROW>
    end
end
writetable(tbl, fullfile(res_dir, 'baseline_power_participant.csv'));

%% t-tests of the all-channel mean
tests = table();
for ci = 1:length(conditions) % (1) group difference
    x1 = mean(pow.exp.(conditions{ci}), 1)';
    x2 = mean(pow.nov.(conditions{ci}), 1)';
    [~, p, ~, st] = ttest2(x1, x2);
    d = (mean(x1) - mean(x2)) / sqrt((var(x1) + var(x2)) / 2);
    tests = [tests; table("group exp - nov", string(cond_labels{ci}), mean(x1) - mean(x2), st.tstat, st.df, p, d, ...
                          'VariableNames', {'test', 'subset', 'mean_diff_db', 't', 'df', 'p', 'cohen_d'})]; %#ok<AGROW>
end
subsets = {'all', 'exp', 'nov'};
for si = 1:numel(subsets) % (2) trial-type difference (paired)
    if strcmp(subsets{si}, 'all')
        x_go = [mean(pow.exp.go, 1), mean(pow.nov.go, 1)]';
        x_ng = [mean(pow.exp.nogo, 1), mean(pow.nov.nogo, 1)]';
    else
        x_go = mean(pow.(subsets{si}).go, 1)';
        x_ng = mean(pow.(subsets{si}).nogo, 1)';
    end
    [~, p, ~, st] = ttest(x_go, x_ng);
    d = mean(x_go - x_ng) / std(x_go - x_ng); % d_z
    tests = [tests; table("trial type Go - No-Go", string(subsets{si}), mean(x_go - x_ng), st.tstat, st.df, p, d, ...
                          'VariableNames', {'test', 'subset', 'mean_diff_db', 't', 'df', 'p', 'cohen_d'})]; %#ok<AGROW>
end
writetable(tests, fullfile(res_dir, 'baseline_power_tests.csv'));
disp(tests);

%% channel CBPT (same cluster settings as tfr2_cbpt)
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');
nb = restrict_neighbours(neighbours, labels);
to_tl = @(v) struct('label', {labels}, 'time', 0, 'avg', v, 'dimord', 'chan_time');

cfg_clu = [];
cfg_clu.parameter        = 'avg';
cfg_clu.method           = 'ft_statistics_montecarlo';
cfg_clu.correctm         = 'cluster';
cfg_clu.clusteralpha     = 0.05;
cfg_clu.clustertail      = 0;
cfg_clu.clusterstatistic = 'maxsum';
cfg_clu.clusterthreshold = 'nonparametric_common';
cfg_clu.minnbchan        = 3;
cfg_clu.tail             = 0;
cfg_clu.alpha            = 0.025;
cfg_clu.numrandomization = n_randomization;
cfg_clu.neighbours       = nb;
cfg_clu.computeprob      = 'yes';

stat_names = {};
for ci = 1:length(conditions) % (1) group difference
    tl_exp = arrayfun(@(j) to_tl(pow.exp.(conditions{ci})(:, j)), 1:n_participants, 'UniformOutput', false);
    tl_nov = arrayfun(@(j) to_tl(pow.nov.(conditions{ci})(:, j)), 1:n_participants, 'UniformOutput', false);
    cfg_stat = cfg_clu;
    cfg_stat.statistic = 'ft_statfun_indepsamplesT';
    cfg_stat.design    = [ones(1, n_participants), 2 * ones(1, n_participants)];
    cfg_stat.ivar      = 1;
    stat = ft_timelockstatistics(cfg_stat, tl_exp{:}, tl_nov{:});
    stat_names{end+1} = ['stat_group_', conditions{ci}]; %#ok<SAGROW>
    save(fullfile(res_dir, [stat_names{end}, '.mat']), 'stat', '-v7.3');
end
for si = 1:numel(subsets) % (2) trial-type difference
    if strcmp(subsets{si}, 'all')
        p_go = [pow.exp.go, pow.nov.go];
        p_ng = [pow.exp.nogo, pow.nov.nogo];
    else
        p_go = pow.(subsets{si}).go;
        p_ng = pow.(subsets{si}).nogo;
    end
    n_sub = size(p_go, 2);
    tl_go = arrayfun(@(j) to_tl(p_go(:, j)), 1:n_sub, 'UniformOutput', false);
    tl_ng = arrayfun(@(j) to_tl(p_ng(:, j)), 1:n_sub, 'UniformOutput', false);
    cfg_stat = cfg_clu;
    cfg_stat.statistic = 'ft_statfun_depsamplesT';
    cfg_stat.design    = [1:n_sub, 1:n_sub; ones(1, n_sub), 2 * ones(1, n_sub)];
    cfg_stat.uvar      = 1;
    cfg_stat.ivar      = 2;
    stat = ft_timelockstatistics(cfg_stat, tl_go{:}, tl_ng{:});
    stat_names{end+1} = ['stat_trialtype_', subsets{si}]; %#ok<SAGROW>
    save(fullfile(res_dir, [stat_names{end}, '.mat']), 'stat', '-v7.3');
end

% clusters of all CBPTs
rows = {};
for k = 1:numel(stat_names)
    loaded = load(fullfile(res_dir, [stat_names{k}, '.mat']), 'stat');
    stat = loaded.stat;
    for pol = {'pos', 'neg'}
        if ~isfield(stat, [pol{1}, 'clusters']) || isempty(stat.([pol{1}, 'clusters']))
            rows(end+1, :) = {stat_names{k}, pol{1}, 0, NaN, NaN, 0, '', false}; %#ok<SAGROW>
            continue;
        end
        clusters = stat.([pol{1}, 'clusters']);
        for cli = 1:numel(clusters)
            chan = stat.label(stat.([pol{1}, 'clusterslabelmat']) == cli);
            rows(end+1, :) = {stat_names{k}, pol{1}, cli, clusters(cli).prob, clusters(cli).clusterstat, ...
                numel(chan), strjoin(chan', ';'), clusters(cli).prob < alpha_cluster}; %#ok<SAGROW>
        end
    end
end
clu_table = cell2table(rows, 'VariableNames', {'test', 'polarity', 'cluster', 'p_value', 'cluster_stat', ...
    'n_channels', 'channels', 'significant'});
writetable(clu_table, fullfile(res_dir, 'baseline_power_clusters.csv'));
disp(clu_table(:, {'test', 'polarity', 'cluster', 'p_value', 'n_channels', 'significant'}));

%% (3) pre-release dB alpha at the left parieto-occipital channels
po_rows = table();
for gi = 1:numel(grp_order)
    for ci = 1:length(conditions)
        loaded = load(fullfile(tfr_dir, [grp_order{gi}, '_', conditions{ci}, '.mat']), 'freq', 'pnames');
        for j = 1:numel(loaded.freq)
            fq = loaded.freq{j};
            c_idx = ismember(fq.label, left_po_chan);
            f_idx = fq.freq >= band_alpha(1) & fq.freq <= band_alpha(2);
            t_idx = fq.time >= prerelease_win(1) - 1e-6 & fq.time <= prerelease_win(2) + 1e-6;
            v = mean(fq.powspctrm(c_idx, f_idx, t_idx), 'all', 'omitnan');
            po_rows = [po_rows; table(string(loaded.pnames{j}), string(grp_order{gi}), string(cond_labels{ci}), v, ...
                sum(c_idx), 'VariableNames', {'participant', 'group', 'trial_type', 'left_po_db', 'n_channels'})]; %#ok<AGROW>
        end
    end
end
writetable(po_rows, fullfile(res_dir, 'left_po_prerelease.csv'));
fprintf('left parieto-occipital channels found: %s\n', strjoin(intersect(left_po_chan, labels), ', '));

%% figure: all-channel mean baseline power per group and trial type (dots = participants)
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, box_fig_size]);
ax = axes(fig);
hold(ax, 'on');
h_grp = gobjects(1, numel(grp_order));
for ci = 1:length(conditions)
    for gi = 1:numel(grp_order)
        y = tbl.baseline_db(tbl.group == grp_order{gi} & tbl.trial_type == cond_labels{ci});
        h_grp(gi) = draw_group_box(ax, ci + grp_offset(gi), y, grp_colors(gi, :), box_width, dot_jitter);
    end
end
set(ax, 'XTick', 1:length(conditions), 'XTickLabel', cond_labels, 'FontSize', font_size, 'Box', 'off', ...
        'XLim', [0.4, length(conditions) + 0.6]);
xlabel(ax, 'Trial type');
ylabel(ax, 'Baseline alpha power (dB re 1 \muV^2)');
legend(ax, h_grp, grp_labels, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');

fname = fullfile(res_dir, 'baseline_power_box');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);
