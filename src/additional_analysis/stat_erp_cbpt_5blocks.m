% stat_erp_cbpt_5blocks.m
% ERP spatio-temporal CBPT (experienced vs novice) on the data cleaned with the 5-block ICA.
% Same procedure as stat_erp_cbpt.m of the main analysis, except
%   - input: result/additional_analysis/erp_group_cond_5blocks_ep1000/{group}_{cond}.mat
%     (made by stat_freq_cbpt_alpha_5blocks.m; epoch -1000 to 1000 ms, prepro1 baseline -100 to 0 ms,
%      correct Go/No-Go trials; the CBPT window is 0 to 0.5 s as in the main analysis)
%
% Output: result/additional_analysis/stat_erp_cbpt_5blocks_ep1000/{cond}.mat  (variable: stat)
% Existing files are skipped (re-run resumes).

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'erp_group_cond_5blocks_ep1000');
res_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'stat_erp_cbpt_5blocks_ep1000');
if ~exist(res_dir, 'dir'), mkdir(res_dir); end
load(fullfile(prj_dir, 'src', 'neighbours.mat'));

for ci = 1:length(conditions)
    fname_stat = fullfile(res_dir, [conditions{ci}, '.mat']);
    if exist(fname_stat, 'file'), continue; end

    disp(['--- loading ERP data: ', conditions{ci}, ' ---']);
    load(fullfile(data_dir, ['exp_', conditions{ci}, '.mat'])); % data
    data_exp = data; clear data;
    load(fullfile(data_dir, ['nov_', conditions{ci}, '.mat'])); % data
    data_nov = data; clear data;

    cfg                  = [];
    cfg.latency          = [0.0 0.5];
    cfg.method           = 'ft_statistics_montecarlo';
    cfg.statistic        = 'ft_statfun_indepsamplesT';
    cfg.correctm         = 'cluster';
    cfg.clusteralpha     = 0.001;
    cfg.clustertail      = 0;
    cfg.clusterstatistic = 'maxsum';
    cfg.clusterthreshold = 'nonparametric_common';
    cfg.minnbchan        = 3;
    cfg.tail             = 0;
    cfg.alpha            = 0.025;
    cfg.numrandomization = 10000;
    cfg.neighbours       = neighbours;
    cfg.computeprob      = 'yes';

    n_trl_exp  = size(data_exp.trial, 2);
    n_trl_nov  = size(data_nov.trial, 2);
    cfg.design = [ones(1, n_trl_exp), 2*ones(1, n_trl_nov)];
    cfg.ivar   = 1;

    stat = ft_timelockstatistics(cfg, data_exp, data_nov);

    save(fname_stat, 'stat', '-v7.3');
    fprintf('saved: %s\n', fname_stat);
    clear data_exp data_nov stat;
end
disp('All done.');
