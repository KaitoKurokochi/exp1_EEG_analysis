% sa_baseline1_tfr: alpha power (dB) of each participant and trial type with several dB baselines
% Sensitivity analysis #6 (baseline of the dB normalization). Same wavelets as tfr1_participant_avg
% (alpha points of the 30-point design); power is averaged over trials, then dB for each baseline.
% read : result/{prepro_root}/prepro7/{pname}.mat (data: kept trials, trialinfo table)
% save : result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{bl_name}/{group}_{condition}.mat
%          bl_name = w{start}_{end} (ms before release), e.g. w300_100 = -300 to -100 ms
%          freq (1 x n_participants cell, chan x freq x time, dB), n_trials, pnames, params (tfr_params with the baseline)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root    = 'preprocessing'; % main analysis (63 ch ICA)
n_participants = 12;

foi_all   = logspace(log10(2), log10(90), 30); % Hz, 30-point design of tfr1
width_all = logspace(log10(3), log10(30), 30); % cycles
alpha_idx = find(foi_all >= 7 & foi_all <= 13); % 5 points in the alpha band

bl_set      = 'pre_s1';   % 'position': fixed length, shifted; 'length': fixed end, different lengths;
                          % 'pre_s1': windows before S1 (-0.977 s), shifted and different lengths
pos_length  = 0.2;        % s, window length of the position set
pos_ends    = [0, -0.1, -0.15, -0.2, -0.3, -0.4, -0.5, -0.6, -0.7, -1.3]; % s; -1.3: before S1 (-0.977 s)
len_end     = 0.0;        % s, window end of the length set (set after the position results)
len_lengths = [0.1, 0.2, 0.3]; % s
% pre_s1: ends at least 2 sigma_t (284 ms at 7.43 Hz) before S1; starts after -2.07 s, where the
% 3 sigma_t (427 ms) wavelet still fits in the epoch (-2.5 s)
pre_ends        = [-1.3, -1.4, -1.5, -1.6, -1.7, -1.8]; % s, 0.2 s windows
pre_len_end     = -1.3;                                  % s
pre_len_lengths = [0.2, 0.4, 0.6, 0.7];                  % s

switch bl_set
    case 'position'
        wins = [pos_ends(:) - pos_length, pos_ends(:)];
    case 'length'
        wins = [len_end - len_lengths(:), len_end * ones(numel(len_lengths), 1)];
    case 'pre_s1'
        wins = [pre_ends(:) - pos_length, pre_ends(:); ...
                pre_len_end - pre_len_lengths(:), pre_len_end * ones(numel(pre_len_lengths), 1)];
end
wins = [[-0.1, 0.0]; wins]; % main analysis (-100 to 0 ms) as the reference
wins = unique(round(wins, 3), 'rows', 'stable');
baselines = struct('name', {}, 'win', {});
for w = 1:size(wins, 1)
    baselines(w).name = sprintf('w%d_%d', round(-wins(w, 1) * 1000), round(-wins(w, 2) * 1000));
    baselines(w).win  = wins(w, :);
end

tfr_params.prepro_root = prepro_root;
tfr_params.foi         = foi_all(alpha_idx);
tfr_params.width       = width_all(alpha_idx);
tfr_params.toi         = -2.05:0.05:1.5; % s, 50 ms steps (exact samples at 500 Hz)
tfr_params.baselinetype = 'db';         % dB of the trial-averaged power

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
res_root = fullfile(prj_dir, 'result', 'sensitivity_analysis', prepro_root, 'baseline', bl_set);
for b = 1:numel(baselines)
    if ~exist(fullfile(res_root, baselines(b).name), 'dir')
        mkdir(fullfile(res_root, baselines(b).name));
    end
end

%% power of each participant and trial type, then dB for each baseline
for i = 1:length(groups)
    freq_all = cell(numel(baselines), length(conditions), n_participants);
    n_all    = zeros(length(conditions), n_participants);
    pnames   = cell(1, n_participants);
    for j = 1:n_participants
        pnames{j} = [groups{i}, num2str(j)];
        load(fullfile(data_dir, [pnames{j}, '.mat']), 'data');
        ti = data.trialinfo;

        for ci = 1:length(conditions)
            cfg_freq            = [];
            cfg_freq.trials     = find(ti.go == strcmp(conditions{ci}, 'go') & ti.correct);
            cfg_freq.method     = 'wavelet';
            cfg_freq.output     = 'pow';
            cfg_freq.keeptrials = 'no';
            cfg_freq.foi        = tfr_params.foi;
            cfg_freq.width      = tfr_params.width;
            cfg_freq.toi        = tfr_params.toi;
            freq_avg = ft_freqanalysis(cfg_freq, data);
            n_all(ci, j) = numel(cfg_freq.trials);

            for b = 1:numel(baselines)
                cfg_base              = [];
                cfg_base.baseline     = baselines(b).win;
                cfg_base.baselinetype = tfr_params.baselinetype;
                freq_all{b, ci, j} = ft_freqbaseline(cfg_base, freq_avg);
            end
            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_all(ci, j));
        end
        clear data freq_avg;
    end

    for b = 1:numel(baselines)
        for ci = 1:length(conditions)
            freq     = squeeze(freq_all(b, ci, :))';
            n_trials = n_all(ci, :);
            params   = tfr_params;
            params.baseline = baselines(b).win;
            save(fullfile(res_root, baselines(b).name, [groups{i}, '_', conditions{ci}, '.mat']), ...
                 'freq', 'n_trials', 'pnames', 'params', '-v7.3');
        end
    end
end
