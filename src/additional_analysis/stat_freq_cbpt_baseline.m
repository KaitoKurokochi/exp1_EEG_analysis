% stat_freq_cbpt_baseline.m
% Sensitivity analysis of the dB baseline window for the spatio-temporal CBPT.
% Same procedure as erp_to_freq_bands.m + stat_freq_cbpt.m of the main analysis, except
%   - input: epochs of -1000 to 1000 ms (result/erp_group_cond_ep1000/; classify_ep1000.m)
%   - the dB baseline window is varied: -100 to 0 (main), -200 to 0, -300 to 0 ms
% Time-domain baseline of prepro1 (-100 to 0 ms demean) is kept as is.
%
% Per band: band-specific wavelet (5 log-spaced frequency points, width of
% Minami & Amano, 2017), single-trial power -> ft_freqbaseline (db) ->
% CBPT (exp vs nov, independent samples T, trials as observations) per condition.
%
% Bands (Minami et al., 2024): delta 1-4, theta 4-7, alpha 7-13, beta 13-30,
%   low gamma 30-45, high gamma 60-95 Hz
%
% Output: result/additional_analysis/stat_freq_cbpt_baseline/bl{100,200,300}/{cond}_{band}.mat
%         (variable: stat). Existing files are skipped (re-run resumes).

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir = fullfile(prj_dir, 'result', 'erp_group_cond_ep1000');
out_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'stat_freq_cbpt_baseline');
load(fullfile(prj_dir, 'src', 'neighbours.mat'));

% ---- Bands: {[f_lo f_hi], name} (same as stat_freq_cbpt.m) ----
bands = { ...
    [1  4],  'delta'; ...
    [4  7],  'Theta'; ...
    [7  13], 'alpha'; ...
    [13 30], 'beta'; ...
    [30 45], 'Low_gamma'; ...
    [60 95], 'High_gamma'};

% ---- dB baseline windows (s) and output tags ----
baselines = {[-0.1 0], [-0.2 0], [-0.3 0]};
bl_tags   = {'bl100', 'bl200', 'bl300'};
n_bl = numel(baselines);
for bi = 1:n_bl
    if ~exist(fullfile(out_dir, bl_tags{bi}), 'dir'), mkdir(fullfile(out_dir, bl_tags{bi})); end
end

for fi = 1:size(bands, 1)
    band_freq = bands{fi, 1};
    band_name = bands{fi, 2};
    foi   = logspace(log10(band_freq(1)), log10(band_freq(2)), 5);
    width = 3 * (foi / 3) .^ (log(12/3) / log(40/3));   % Minami & Amano (2017)
    fprintf('=== %s (%.0f-%.0f Hz) ===\n', band_name, band_freq(1), band_freq(2));

    for ci = 1:length(conditions)
        % skip if all baselines are done
        fnames = cellfun(@(t) fullfile(out_dir, t, [conditions{ci}, '_', band_name, '.mat']), bl_tags, 'UniformOutput', false);
        if all(cellfun(@(f) exist(f, 'file') == 2, fnames))
            fprintf('  %s: done already, skip\n', conditions{ci});
            continue;
        end

        % ---- single-trial wavelet power (no baseline) for both groups ----
        freq_raw = struct();
        for gi = 1:length(groups)
            fprintf('  wavelet: %s_%s ...\n', groups{gi}, conditions{ci});
            load(fullfile(data_dir, [groups{gi}, '_', conditions{ci}, '.mat'])); % data

            cfg_freq            = [];
            cfg_freq.method     = 'wavelet';
            cfg_freq.output     = 'pow';
            cfg_freq.keeptrials = 'yes';
            cfg_freq.foi        = foi;
            cfg_freq.width      = width;
            cfg_freq.toi        = round((data.time{1}(1) : 0.05 : data.time{1}(end)) * data.fsample) / data.fsample;
            freq_raw.(groups{gi}) = ft_freqanalysis(cfg_freq, data);
            clear data;
        end

        % ---- baseline correction and CBPT for each baseline window ----
        for bi = 1:n_bl
            if exist(fnames{bi}, 'file'), continue; end
            cfg_bl              = [];
            cfg_bl.baseline     = baselines{bi};
            cfg_bl.baselinetype = 'db';
            freq_exp = ft_freqbaseline(cfg_bl, freq_raw.exp);
            freq_nov = ft_freqbaseline(cfg_bl, freq_raw.nov);

            % diagnostic: NaN in the tested window (wavelet does not fit in the epoch)
            sel = freq_exp.time >= 0 & freq_exp.time <= 0.5;
            fprintf('  [%s %s %s] NaN fraction in 0-0.5 s: %.3f\n', band_name, conditions{ci}, bl_tags{bi}, ...
                    mean(isnan(freq_exp.powspctrm(1:min(50, end), :, :, sel)), 'all'));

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

            save(fnames{bi}, 'stat', '-v7.3');
            fprintf('  saved: %s\n', fnames{bi});
            clear freq_exp freq_nov stat;
        end
        clear freq_raw;
    end
end
disp('All done.');
