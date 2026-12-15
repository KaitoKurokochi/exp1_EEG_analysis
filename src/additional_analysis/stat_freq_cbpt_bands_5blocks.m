% stat_freq_cbpt_bands_5blocks.m
% Band-specific spatio-temporal CBPT (supplementary multi-band analysis) on the epochs of
% -1000 to 1000 ms cleaned with the 5-block ICA (prepro_ep1000_5blocks.m).
% Same procedure as erp_to_freq_bands.m and stat_freq_cbpt.m of the main analysis, except
%   - input: result/additional_analysis/erp_group_cond_5blocks_ep1000/ (made by stat_freq_cbpt_alpha_5blocks.m)
%   - the dB baseline window is -200 to 0 ms (main: -100 to 0 ms), the same as stat_freq_cbpt_alpha_5blocks.m
%   - bands: theta, beta, low-gamma, high-gamma (alpha is done by stat_freq_cbpt_alpha_5blocks.m;
%     delta is not reported in the manuscript)
%
% Output: result/additional_analysis/freq_group_cond_{band}_5blocks_ep1000/{group}_{cond}.mat  (variable: freq)
%         result/additional_analysis/stat_freq_cbpt_bands_5blocks_ep1000/{cond}_{band_name}.mat  (variable: stat)
% Existing files are skipped (re-run resumes).

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

add_dir  = fullfile(prj_dir, 'result', 'additional_analysis');
erp_dir  = fullfile(add_dir, 'erp_group_cond_5blocks_ep1000');
stat_dir = fullfile(add_dir, 'stat_freq_cbpt_bands_5blocks_ep1000');
if ~exist(stat_dir, 'dir'), mkdir(stat_dir); end
load(fullfile(prj_dir, 'src', 'neighbours.mat'));

% Bands: {[f_lo f_hi], band_name (same as stat_freq_cbpt.m), data directory}
bands = { ...
    [4  7],  'Theta',      'freq_group_cond_theta_5blocks_ep1000'; ...
    [13 30], 'beta',       'freq_group_cond_beta_5blocks_ep1000'; ...
    [30 45], 'Low_gamma',  'freq_group_cond_lowgamma_5blocks_ep1000'; ...
    [60 95], 'High_gamma', 'freq_group_cond_highgamma_5blocks_ep1000'};
n_bands  = size(bands, 1);
baseline = [-0.2 0.0];

%% wavelet transform and baseline correction
for bi = 1:n_bands
    band_freq = bands{bi, 1};
    band_name = bands{bi, 2};
    freq_dir  = fullfile(add_dir, bands{bi, 3});
    if ~exist(freq_dir, 'dir'), mkdir(freq_dir); end

    % 5 log-spaced frequency points within the band (Minami et al., 2024)
    foi   = logspace(log10(band_freq(1)), log10(band_freq(2)), 5);
    width = 3 * (foi / 3) .^ (log(12/3) / log(40/3)); % Minami & Amano (2017)
    fprintf('=== %s (%.0f-%.0f Hz) ===\n', band_name, band_freq(1), band_freq(2));

    for gi = 1:length(groups)
        for ci = 1:length(conditions)
            fname_freq = fullfile(freq_dir, [groups{gi}, '_', conditions{ci}, '.mat']);
            if exist(fname_freq, 'file'), continue; end

            fprintf('  loading: %s_%s ...\n', groups{gi}, conditions{ci});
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
            fprintf('  [%s_%s_%s] NaN fraction in baseline window: %.3f\n', band_name, groups{gi}, conditions{ci}, ...
                    mean(isnan(freq.powspctrm(1:min(50, end), :, :, sel)), 'all'));

            cfg              = [];
            cfg.baseline     = baseline;
            cfg.baselinetype = 'db';
            freq = ft_freqbaseline(cfg, freq);

            save(fname_freq, 'freq', '-v7.3');
            fprintf('  saved: %s\n', fname_freq);
            clear freq;
        end
    end
end

%% statistics (same as stat_freq_cbpt.m)
for bi = 1:n_bands
    band_freq = bands{bi, 1};
    band_name = bands{bi, 2};
    freq_dir  = fullfile(add_dir, bands{bi, 3});

    for ci = 1:length(conditions)
        fname_stat = fullfile(stat_dir, [conditions{ci}, '_', band_name, '.mat']);
        if exist(fname_stat, 'file'), continue; end

        fprintf('--- loading freq data: %s, %s ---\n', band_name, conditions{ci});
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
end
disp('All done.');
