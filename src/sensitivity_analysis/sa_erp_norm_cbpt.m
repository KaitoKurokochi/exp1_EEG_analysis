% sa_erp_norm_cbpt: ERP CBPT between groups after amplitude normalization of each participant (sensitivity analysis #7)
% Each participant x trial type ERP is divided by one scale value from the analysis window (0 to 500 ms),
% so that the overall amplitude is removed and the shape (time course and topography) is compared.
% Same test as erp2_cbpt (participants as observations, 12 vs 12).
% read : result/analysis/{prepro_root}/erp1/{variant}/{group}_{condition}.mat (erp1_participant_avg)
%        src/utils/neighbours.mat (restricted to the channels of the data)
% save : result/sensitivity_analysis/{prepro_root}/erp_norm/{method}/stat_{condition}.mat
%          stat (ft_timelockstatistics; group 1 = experienced, positive t = experienced > novice)
%        result/sensitivity_analysis/{prepro_root}/erp_norm/scale_factors.csv (scale of each participant x condition x method)
%        result/sensitivity_analysis/{prepro_root}/erp_norm/erp_norm_cbpt_clusters.csv (all clusters, all methods)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing'; % main analysis (63 ch ICA)
variant         = 'base100';       % erp1 folder (baseline)
methods         = {'none', 'gfp', 'vector', 'z'};
% none  : no normalization (same as erp2_cbpt)
% gfp   : divided by the mean GFP (SD over channels at each time point; Lehmann & Skrandies, 1980)
% vector: divided by the vector length over channels and time points (vector scaling; McCarthy & Wood, 1985)
% z     : mean subtracted and divided by the SD over channels and time points
norm_win        = [0.0, 0.5];      % s, window of the scale value (= window of the test)
n_randomization = 10000;
alpha_cluster   = 0.025;           % significance threshold of the cluster p-value (two-sided)
run_stat        = true;            % false: only remake the table from the saved stat

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'erp1', variant);
res_root = fullfile(prj_dir, 'result', 'sensitivity_analysis', prepro_root, 'erp_norm');
for m = 1:numel(methods)
    if ~exist(fullfile(res_root, methods{m}), 'dir')
        mkdir(fullfile(res_root, methods{m}));
    end
end
load(fullfile(src_dir, 'utils', 'neighbours.mat'), 'neighbours');

%% normalization and cluster-based permutation test
scale_rows = {};
for ci = 1:length(conditions)
    if ~run_stat
        break;
    end
    erp_grp = struct();
    for g = 1:length(groups)
        loaded = load(fullfile(data_dir, [groups{g}, '_', conditions{ci}, '.mat']), 'erp', 'pnames');
        erp_grp.(groups{g}) = loaded.erp;
        pnames.(groups{g})  = loaded.pnames;
    end
    nb = restrict_neighbours(neighbours, erp_grp.(groups{1}){1}.label);

    for m = 1:numel(methods)
        disp(['--- ', conditions{ci}, ', ', methods{m}, ' ---']);
        erp_norm = struct();
        for g = 1:length(groups)
            erps = erp_grp.(groups{g});
            for j = 1:numel(erps)
                t_idx = erps{j}.time >= norm_win(1) & erps{j}.time <= norm_win(2);
                x = erps{j}.avg(:, t_idx); % channel x time (uV)
                offset = 0;
                switch methods{m}
                    case 'none'
                        scale = 1;
                    case 'gfp'
                        scale = mean(std(x, 1, 1));
                    case 'vector'
                        scale = sqrt(sum(x(:) .^ 2));
                    case 'z'
                        offset = mean(x(:));
                        scale  = std(x(:));
                end
                erps{j}.avg = (erps{j}.avg - offset) / scale;
                erps{j} = rmfield(erps{j}, intersect(fieldnames(erps{j}), {'var', 'dof'}));
                scale_rows(end+1, :) = {methods{m}, conditions{ci}, groups{g}, pnames.(groups{g}){j}, offset, scale}; %#ok<SAGROW>
            end
            erp_norm.(groups{g}) = erps;
        end

        cfg_stat = [];
        cfg_stat.latency          = norm_win;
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
        cfg_stat.design = [ones(1, numel(erp_norm.exp)), 2 * ones(1, numel(erp_norm.nov))]; % 1 = experienced, 2 = novice
        cfg_stat.ivar   = 1;
        stat = ft_timelockstatistics(cfg_stat, erp_norm.exp{:}, erp_norm.nov{:});
        save(fullfile(res_root, methods{m}, ['stat_', conditions{ci}, '.mat']), 'stat', '-v7.3');
    end
end
if run_stat
    scale_table = cell2table(scale_rows, 'VariableNames', {'method', 'condition', 'group', 'participant', 'offset', 'scale'});
    writetable(scale_table, fullfile(res_root, 'scale_factors.csv'));
end

%% clusters: table of all methods
polarities = {'pos', 'neg'};
cluster_rows = {};
for m = 1:numel(methods)
    for ci = 1:length(conditions)
        loaded = load(fullfile(res_root, methods{m}, ['stat_', conditions{ci}, '.mat']), 'stat');
        stat = loaded.stat;
        for pol_i = 1:length(polarities)
            pol = polarities{pol_i};
            if ~isfield(stat, [pol, 'clusters']) % no cluster in the observed data
                continue;
            end
            clusters = stat.([pol, 'clusters']);
            label_mat = stat.([pol, 'clusterslabelmat']);
            for cli = 1:length(clusters)
                chan_idx = find(any(label_mat == cli, 2));
                time_idx = find(any(label_mat == cli, 1));
                t_start = NaN;
                t_end = NaN;
                if ~isempty(time_idx)
                    t_start = stat.time(time_idx(1)) * 1000; % ms
                    t_end = stat.time(time_idx(end)) * 1000; % ms
                end
                cluster_rows(end+1, :) = {methods{m}, conditions{ci}, pol, cli, clusters(cli).prob, ...
                    clusters(cli).clusterstat, t_start, t_end, t_end - t_start, length(chan_idx), ...
                    strjoin(stat.label(chan_idx)', ';'), clusters(cli).prob < alpha_cluster}; %#ok<SAGROW>
            end
        end
    end
end
cluster_table = cell2table(cluster_rows, 'VariableNames', {'method', 'condition', 'polarity', 'cluster', ...
    'p_value', 'cluster_stat', 't_start_ms', 't_end_ms', 'duration_ms', 'n_channels', 'channels', 'significant'});
writetable(cluster_table, fullfile(res_root, 'erp_norm_cbpt_clusters.csv'));
disp(cluster_table(:, {'method', 'condition', 'polarity', 'p_value', 't_start_ms', 't_end_ms', 'n_channels', 'significant'}));
