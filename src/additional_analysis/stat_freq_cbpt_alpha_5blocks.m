% stat_freq_cbpt_alpha_5blocks.m
% Alpha-band (7-13 Hz) spatio-temporal CBPT on the epochs of -1000 to 1000 ms
% cleaned with the 5-block ICA (prepro_ep1000_5blocks.m). Same procedure as classification_by_label.m,
% erp_to_freq_alpha.m and stat_freq_cbpt_alpha.m of the main analysis, except
%   - input: result/additional_analysis/prepro3_5blocks_ep1000/ (epoch -1000 to 1000 ms)
%   - the dB baseline window is -200 to 0 ms (main: -100 to 0 ms)
% Time-domain baseline of prepro1 (-100 to 0 ms demean) is kept as is.
%
% Output: result/additional_analysis/erp_group_cond_5blocks_ep1000/{group}_{cond}.mat  (variable: data)
%         result/additional_analysis/freq_group_cond_alpha_5blocks_ep1000/{group}_{cond}.mat  (variable: freq)
%         result/additional_analysis/stat_freq_cbpt_alpha_5blocks_ep1000/{cond}_alpha.mat  (variable: stat)
% Existing files are skipped (re-run resumes).

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

add_dir  = fullfile(prj_dir, 'result', 'additional_analysis');
data_dir = fullfile(add_dir, 'prepro3_5blocks_ep1000');
erp_dir  = fullfile(add_dir, 'erp_group_cond_5blocks_ep1000');
freq_dir = fullfile(add_dir, 'freq_group_cond_alpha_5blocks_ep1000');
stat_dir = fullfile(add_dir, 'stat_freq_cbpt_alpha_5blocks_ep1000');
for d = {erp_dir, freq_dir, stat_dir}
    if ~exist(d{1}, 'dir'), mkdir(d{1}); end
end
load(fullfile(prj_dir, 'src', 'neighbours.mat'));

band_freq = [7 13];
band_name = 'alpha';
baseline  = [-0.2 0.0];

%% classification: collect trials of each condition and concat each group
for gi = 1:length(groups)
    for ci = 1:length(conditions)
        fname_erp = fullfile(erp_dir, [groups{gi}, '_', conditions{ci}, '.mat']);
        if exist(fname_erp, 'file'), continue; end

        data_all = [];
        for pi = 1:12 % participant index
            for bi = 1:5 % block index
                id = [groups{gi}, num2str(pi), '-', num2str(bi)];
                disp(['loading ', id, ' ...']);
                load(fullfile(data_dir, [id, '.mat'])); % data

                cfg = [];
                if strcmp(conditions{ci}, 'go')
                    cfg.trials = find(data.trialinfo == 1 | data.trialinfo == 4);
                elseif strcmp(conditions{ci}, 'nogo')
                    cfg.trials = find(data.trialinfo == 2 | data.trialinfo == 3);
                end
                data_tmp = ft_selectdata(cfg, data);

                if isempty(data_all)
                    data_all = data_tmp;
                else
                    cfg = [];
                    data_all = ft_appenddata(cfg, data_all, data_tmp);
                end
            end
        end
        data = data_all;
        save(fname_erp, 'data', '-v7.3');
        fprintf('saved: %s (%d trials)\n', fname_erp, numel(data.trial));
        clear data data_all data_tmp;
    end
end

%% wavelet transform and baseline correction (alpha)
% foi/width: same as erp_to_freq_alpha.m
foi   = logspace(log10(band_freq(1)), log10(band_freq(2)), 5);
width = 3 * (foi / 3) .^ (log(12/3) / log(40/3)); % Minami & Amano (2017)

for gi = 1:length(groups)
    for ci = 1:length(conditions)
        fname_freq = fullfile(freq_dir, [groups{gi}, '_', conditions{ci}, '.mat']);
        if exist(fname_freq, 'file'), continue; end

        disp('loading...');
        load(fullfile(erp_dir, [groups{gi}, '_', conditions{ci}, '.mat'])); % data

        cfg            = [];
        cfg.method     = 'wavelet';
        cfg.output     = 'pow';
        cfg.keeptrials = 'yes';
        cfg.foi        = foi;
        cfg.width      = width;
        cfg.toi        = round((data.time{1}(1) : 0.05 : data.time{1}(end)) * data.fsample) / data.fsample;
        freq = ft_freqanalysis(cfg, data);
        clear data;

        % diagnostic: NaN inside the baseline window (wavelet does not fit in the epoch)
        sel = freq.time >= baseline(1) & freq.time <= baseline(2);
        fprintf('[%s_%s] NaN fraction in baseline window: %.3f\n', groups{gi}, conditions{ci}, ...
                mean(isnan(freq.powspctrm(1:min(50, end), :, :, sel)), 'all'));

        cfg              = [];
        cfg.baseline     = baseline;
        cfg.baselinetype = 'db';
        freq = ft_freqbaseline(cfg, freq);

        save(fname_freq, 'freq', '-v7.3');
        fprintf('saved: %s_%s\n', groups{gi}, conditions{ci});
        clear freq;
    end
end

%% statistics (same as stat_freq_cbpt_alpha.m)
for ci = 1:length(conditions)
    fname_stat = fullfile(stat_dir, [conditions{ci}, '_', band_name, '.mat']);
    if exist(fname_stat, 'file'), continue; end

    disp(['--- loading freq data: ', conditions{ci}, ' ---']);
    load(fullfile(freq_dir, ['exp_', conditions{ci}, '.mat'])); freq_exp = freq; clear freq;
    load(fullfile(freq_dir, ['nov_', conditions{ci}, '.mat'])); freq_nov = freq; clear freq;

    cfg                  = [];
    cfg.channel          = {'all', '-EOG'};
    cfg.parameter        = 'powspctrm';
    cfg.frequency        = band_freq;
    cfg.avgoverfreq      = 'yes';
    cfg.latency          = [0.0, 0.5];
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

    n_trl_exp  = size(freq_exp.powspctrm, 1);
    n_trl_nov  = size(freq_nov.powspctrm, 1);
    cfg.design = [ones(1, n_trl_exp), 2*ones(1, n_trl_nov)];
    cfg.ivar   = 1;

    stat = ft_freqstatistics(cfg, freq_exp, freq_nov);

    save(fname_stat, 'stat', '-v7.3');
    fprintf('saved: %s\n', fname_stat);
    clear freq_exp freq_nov stat;
end
disp('All done.');
