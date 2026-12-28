% tfr1_participant_avg: power (dB) of each participant and trial type (correct trials only)
% Morlet wavelet power averaged over the trials of the participant, then dB baseline normalization of the
% average (average first, then dB: Cohen, 2014, Chapter 18). The alpha CBPT (tfr2_cbpt) uses these maps.
% variant 'minami_bl464': 3-40 Hz, cycles 3 -> 12 linear (Minami et al., 2017); baseline -464 to -264 ms,
%   the latest 200 ms whose alpha wavelets (lowest point 7.33 Hz, +-264 ms) use no data after 0 ms.
% read : result/{prepro_root}/prepro7/{pname}.mat (data: kept trials, trialinfo table)
% save : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat
%          freq (1 x n_participants cell, chan x freq x time, dB), n_trials, pnames, tfr_params
% check (second section): result/analysis/{prepro_root}/tfr1/{variant}/tfr_check/{pname}/{condition}.png
%   alpha (7-13 Hz) topographies, -500 to 500 ms (3 rows x 7 columns; symmetric color limits)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
variant     = 'minami_bl464';  % folder name of this setting: 'f30_avg_db' or 'minami_bl464'
n_participants = 12;

tfr_params.prepro_root  = prepro_root;
tfr_params.toi          = -1.0:0.05:1.5; % s, 50 ms steps (exact samples at 500 Hz), saved time points
tfr_params.baselinetype = 'db';          % dB of the trial-averaged power
switch variant
    case 'f30_avg_db'
        tfr_params.foi      = logspace(log10(2), log10(90), 30); % Hz, 30 log-spaced points
        tfr_params.width    = logspace(log10(3), log10(30), 30); % cycles, one per foi
        tfr_params.baseline = [-0.1, 0.0]; % s
    case 'minami_bl464'
        tfr_params.foi      = logspace(log10(3), log10(40), 30); % Hz, 30 log-spaced points
        tfr_params.width    = 3 + 9 * (tfr_params.foi - 3) / (40 - 3); % cycles, linear 3 -> 12
        tfr_params.baseline = [-0.464, -0.264]; % s
end
% power is also computed at every sample (2 ms) of the baseline, so that the whole window is averaged
toi_base = tfr_params.baseline(1):0.002:tfr_params.baseline(2);
toi_calc = unique(round([tfr_params.toi, toi_base], 3));

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
res_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% time-frequency power of each participant and trial type
for i = 1:length(groups)
    freq_all = cell(length(conditions), n_participants);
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
            cfg_freq.toi        = toi_calc;
            freq_avg = ft_freqanalysis(cfg_freq, data);

            cfg_base              = [];
            cfg_base.baseline     = tfr_params.baseline + [-1e-6, 1e-6]; % keep both end samples (rounding)
            cfg_base.baselinetype = tfr_params.baselinetype;
            freq_db = ft_freqbaseline(cfg_base, freq_avg);
            keep_t = ismembertol(freq_db.time, tfr_params.toi, 1e-6); % keep the 50 ms steps only
            freq_db.time       = freq_db.time(keep_t);
            freq_db.powspctrm  = freq_db.powspctrm(:, :, keep_t);
            freq_all{ci, j} = freq_db;
            n_all(ci, j)    = numel(cfg_freq.trials);
            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_all(ci, j));
        end
        clear data freq_avg freq_db;
    end
    for ci = 1:length(conditions)
        freq     = freq_all(ci, :);
        n_trials = n_all(ci, :);
        save(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'freq', 'n_trials', 'pnames', 'tfr_params', '-v7.3');
    end
end

%% check: alpha topographies of each participant and condition
% one figure per participant x condition: alpha (7-13 Hz) power change (dB), all time points from -500 to 500 ms (3 rows x 7 columns)
check_dir = fullfile(res_dir, 'tfr_check');

% figure settings (layout and fonts: utils/plot_topo_timecourse)
fig_resolution = 150; % dpi
cond_names = {'Go', 'No-Go'}; % same order as conditions
band_alpha = [7, 13]; % Hz, alpha band (5 points in f30_avg_db, 7 in minami_bl464)
t_range = [-0.501, 0.501]; % s, -500 to 500 ms

for i = 1:length(groups)
    for ci = 1:length(conditions)
        loaded = load(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'freq', 'n_trials', 'pnames');

        for j = 1:numel(loaded.freq)
            % average over the alpha frequency points and select -500 to 500 ms
            cfg_sel = [];
            cfg_sel.frequency = band_alpha;
            cfg_sel.avgoverfreq = 'yes';
            cfg_sel.latency = t_range;
            tfr = ft_selectdata(cfg_sel, loaded.freq{j});

            n_t = numel(tfr.time);
            z_max = max(abs(tfr.powspctrm(:)));

            out_dir = fullfile(check_dir, loaded.pnames{j});
            if ~exist(out_dir, 'dir')
                mkdir(out_dir);
            end

            fig = plot_topo_timecourse(tfr, z_max, sprintf('%s, %s (n = %d trials), alpha 7-13 Hz', ...
                loaded.pnames{j}, cond_names{ci}, loaded.n_trials(j)));
            exportgraphics(fig, fullfile(out_dir, [conditions{ci}, '.png']), 'Resolution', fig_resolution);
            close(fig);
            fprintf('%s %s: saved (%d time points, z = +-%.2f dB)\n', loaded.pnames{j}, conditions{ci}, n_t, z_max);
        end
    end
end
