% sa_minnbchan_cbpt: ERP and alpha CBPT with different minnbchan values (sensitivity analysis #9)
% Same tests as erp2_cbpt and tfr2_cbpt except cfg.minnbchan (participants as observations, 12 vs 12).
% read : result/analysis/{prepro_root}/erp1/base200/{group}_{condition}.mat (erp1_participant_avg)
%        result/analysis/{prepro_root}/tfr1/minami_bl464/{group}_{condition}.mat (tfr1_participant_avg)
%        src/utils/neighbours.mat (restricted to the channels of the data)
% save : result/sensitivity_analysis/{prepro_root}/minnbchan/{erp|tfr}_n{minnbchan}/stat_{condition}.mat
%        result/sensitivity_analysis/{prepro_root}/minnbchan/minnbchan_cbpt_clusters.csv (all clusters)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing'; % main analysis (63 ch ICA)
minnbchan_list  = [0, 3];          % 0: FieldTrip default; 3: main analysis
band_alpha      = [7, 13];         % Hz, alpha band (7 frequency points)
test_win        = [0.0, 0.5];      % s
n_randomization = 10000;
alpha_cluster   = 0.05;            % significance threshold of the two-sided cluster p-value (correcttail = 'prob')

erp_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'erp1', 'base200');
tfr_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', 'minami_bl464');
res_root = fullfile(prj_dir, 'result', 'sensitivity_analysis', prepro_root, 'minnbchan');
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');
measures = {'erp', 'tfr'};

%% cluster-based permutation test for each measure and minnbchan
for mi = 1:numel(measures)
    for ci = 1:length(conditions)
        switch measures{mi}
            case 'erp'
                d_exp = load(fullfile(erp_dir, ['exp_', conditions{ci}, '.mat']), 'erp');
                d_nov = load(fullfile(erp_dir, ['nov_', conditions{ci}, '.mat']), 'erp');
                obs_exp = d_exp.erp;
                obs_nov = d_nov.erp;
            case 'tfr'
                d_exp = load(fullfile(tfr_dir, ['exp_', conditions{ci}, '.mat']), 'freq');
                d_nov = load(fullfile(tfr_dir, ['nov_', conditions{ci}, '.mat']), 'freq');
                obs_exp = d_exp.freq;
                obs_nov = d_nov.freq;
        end
        nb = restrict_neighbours(neighbours, obs_exp{1}.label);

        for k = 1:numel(minnbchan_list)
            out_dir = fullfile(res_root, sprintf('%s_n%d', measures{mi}, minnbchan_list(k)));
            if ~exist(out_dir, 'dir')
                mkdir(out_dir);
            end
            disp(['--- ', measures{mi}, ', ', conditions{ci}, ', minnbchan ', num2str(minnbchan_list(k)), ' ---']);

            cfg_stat = [];
            cfg_stat.latency          = test_win;
            cfg_stat.method           = 'ft_statistics_montecarlo';
            cfg_stat.statistic        = 'ft_statfun_indepsamplesT';
            cfg_stat.correctm         = 'cluster';
            cfg_stat.clusteralpha     = 0.05;
            cfg_stat.clustertail      = 0;
            cfg_stat.clusterstatistic = 'maxsum';
            cfg_stat.clusterthreshold = 'nonparametric_common';
            cfg_stat.minnbchan        = minnbchan_list(k);
            cfg_stat.tail             = 0;
            cfg_stat.alpha            = 0.05;
            cfg_stat.correcttail      = 'prob'; % two-sided p-values, as erp2_cbpt and tfr2_cbpt
            cfg_stat.numrandomization = n_randomization;
            cfg_stat.neighbours       = nb;
            cfg_stat.computeprob      = 'yes';
            cfg_stat.design = [ones(1, numel(obs_exp)), 2 * ones(1, numel(obs_nov))]; % 1 = experienced, 2 = novice
            cfg_stat.ivar   = 1;
            switch measures{mi}
                case 'erp'
                    stat = ft_timelockstatistics(cfg_stat, obs_exp{:}, obs_nov{:});
                case 'tfr'
                    cfg_stat.parameter   = 'powspctrm';
                    cfg_stat.frequency   = band_alpha;
                    cfg_stat.avgoverfreq = 'yes';
                    stat = ft_freqstatistics(cfg_stat, obs_exp{:}, obs_nov{:});
            end
            save(fullfile(out_dir, ['stat_', conditions{ci}, '.mat']), 'stat', '-v7.3');
        end
    end
end

%% clusters: table of all settings
polarities = {'pos', 'neg'};
cluster_rows = {};
for mi = 1:numel(measures)
    for k = 1:numel(minnbchan_list)
        for ci = 1:length(conditions)
            loaded = load(fullfile(res_root, sprintf('%s_n%d', measures{mi}, minnbchan_list(k)), ...
                                   ['stat_', conditions{ci}, '.mat']), 'stat');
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
                    cluster_rows(end+1, :) = {measures{mi}, minnbchan_list(k), conditions{ci}, pol, cli, ...
                        clusters(cli).prob, clusters(cli).clusterstat, t_start, t_end, t_end - t_start, ...
                        length(chan_idx), strjoin(stat.label(chan_idx)', ';'), clusters(cli).prob < alpha_cluster}; %#ok<SAGROW>
                end
            end
        end
    end
end
cluster_table = cell2table(cluster_rows, 'VariableNames', {'measure', 'minnbchan', 'condition', 'polarity', 'cluster', ...
    'p_value', 'cluster_stat', 't_start_ms', 't_end_ms', 'duration_ms', 'n_channels', 'channels', 'significant'});
writetable(cluster_table, fullfile(res_root, 'minnbchan_cbpt_clusters.csv'));
disp(cluster_table(cluster_table.p_value < 0.2, {'measure', 'minnbchan', 'condition', 'polarity', 'p_value', ...
    't_start_ms', 't_end_ms', 'n_channels', 'significant'}));
