% tfr_participant_avg: time-frequency power (dB) of each participant and condition (correct trials only), alpha band
% the cluster-based permutation test of the time-frequency power uses these participant averages
% (one dB map per participant and condition) as the unit of observation
% read data as below
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}.mat: epoched data (-1 to 1 s) after ICA, 5 blocks per participant
% processing (main analysis)
% 1. select correct trials of the condition in each block (Go = 1, 4; No-Go = 2, 3) and append the 5 blocks
% 2. Morlet wavelet power averaged over the trials of the participant (ft_freqanalysis, keeptrials = 'no')
% 3. decibel baseline normalization of the averaged power (ft_freqbaseline, 'db')
%    (average first, then dB: Cohen, 2014, Chapter 18; the baseline is the average power of the trials)
% (the 5 frequency points are averaged in the statistics, as in the original analysis)
% saves as below
% - result/reanalysis/3_tfr_participant/{variant}/{group}_{condition}.mat
%   freq: 1 x n_participants cell, ft_freqbaseline output (powspctrm: chan x freq x time, dB) of each participant
%   n_trials: 1 x n_participants, number of trials averaged
%   pnames: 1 x n_participants cell, participant names
%   tfr_params: parameters of the analysis (foi, width, toi, baseline, db order)
% check (second section)
% - alpha (7-13 Hz) topographies of each participant x condition, all time points from -500 to 500 ms
% - result/reanalysis/3_tfr_participant/{variant}/tfr_check/{pname}/{condition}.png
%   (3 rows x 7 columns, left to right and top to bottom; color limits: symmetric, the maximum absolute value in the figure)

%% config
src_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'main');
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
addpath(src_dir);
config;
warning(w);

variant = 'alpha_avg_db'; % alpha band, dB of the trial-averaged power, baseline -100 to 0 ms (nominal)
data_dir = fullfile(prj_dir, 'result', 'reanalysis', '0_after_ica', 'data_ica');
res_dir = fullfile(prj_dir, 'result', 'reanalysis', '3_tfr_participant', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

n_participants = 12;
n_blocks = 5;

% trialinfo(:, 1) of the correct trials (positive = correct, negative = incorrect, NaN = no signal)
correct_codes.go = [1, 4];
correct_codes.nogo = [2, 3];

% time-frequency parameters (same as erp_to_freq_alpha.m)
tfr_params.foi = logspace(log10(7), log10(13), 5); % 5 log-spaced points in the alpha band
tfr_params.width = 3 * (tfr_params.foi / 3) .^ (log(12/3) / log(40/3)); % Minami & Amano (2017): width(f) = 3*(f/3)^0.535
tfr_params.toi_step = 0.05; % s, 50 ms steps over the whole epoch (same as erp_to_freq_alpha.m)
tfr_params.baseline = [-0.11, 0.0]; % s, nominal -100 to 0 ms; the time point at -0.1016 s (50 ms grid rounded to 256 Hz samples) is included
tfr_params.baselinetype = 'db'; % applied to the trial-averaged power of the participant (average first, then dB)

%% time-frequency power of each participant and condition
for i = 1:length(groups)
    for ci = 1:length(conditions)
        freq = cell(1, n_participants);
        n_trials = zeros(1, n_participants);
        pnames = cell(1, n_participants);

        for j = 1:n_participants
            pnames{j} = [groups{i}, num2str(j)];
            block_data = cell(1, n_blocks);

            for k = 1:n_blocks
                loaded = load(fullfile(data_dir, [pnames{j}, '-', num2str(k), '.mat']), 'data'); % include data
                data = loaded.data;

                % select correct trials of the condition
                is_correct = ismember(data.trialinfo(:, 1), correct_codes.(conditions{ci}));
                cfg_sel = [];
                cfg_sel.trials = find(is_correct);
                block_data{k} = ft_selectdata(cfg_sel, data);
            end

            % append the 5 blocks
            cfg_app = [];
            data_all = ft_appenddata(cfg_app, block_data{:});
            n_trials(j) = length(data_all.trial);
            fsample = 1 / mean(diff(data_all.time{1}));

            % wavelet power averaged over the trials of the participant
            cfg_freq = [];
            cfg_freq.method     = 'wavelet';
            cfg_freq.output     = 'pow';
            cfg_freq.keeptrials = 'no';
            cfg_freq.foi        = tfr_params.foi;
            cfg_freq.width      = tfr_params.width;
            cfg_freq.toi        = round((data_all.time{1}(1) : tfr_params.toi_step : data_all.time{1}(end)) * fsample) / fsample;
            freq_avg = ft_freqanalysis(cfg_freq, data_all);

            % decibel baseline normalization of the averaged power
            cfg_base = [];
            cfg_base.baseline     = tfr_params.baseline;
            cfg_base.baselinetype = tfr_params.baselinetype;
            freq{j} = ft_freqbaseline(cfg_base, freq_avg);

            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_trials(j));
        end

        save(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'freq', 'n_trials', 'pnames', 'tfr_params', '-v7.3');
    end
end

%% check: alpha topographies of each participant and condition
% one figure per participant x condition: alpha (7-13 Hz) power change (dB), all time points from -500 to 500 ms (3 rows x 7 columns)
check_dir = fullfile(res_dir, 'tfr_check');

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 150; % dpi
cond_names = {'Go', 'No-Go'}; % same order as conditions
band_alpha = [6.9, 13.1]; % Hz, includes the 5 frequency points of the alpha band (7 to 13 Hz)
t_range = [-0.501, 0.501]; % s, -500 to 500 ms
n_cols = 7;
row_height = 0.29; % normalized figure height of a row
map_size = [0.127, 0.23]; % normalized width and height of a topography axes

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
            n_rows = ceil(n_t / n_cols);
            z_max = max(abs(tfr.powspctrm(:)));

            out_dir = fullfile(check_dir, loaded.pnames{j});
            if ~exist(out_dir, 'dir')
                mkdir(out_dir);
            end

            fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

            for ti = 1:n_t
                row = ceil(ti / n_cols);
                col = ti - (row - 1) * n_cols;
                pos = [0.01 + (col - 1) * map_size(1), 0.02 + (n_rows - row) * row_height, map_size];
                ax = axes(fig, 'Position', pos);

                cfg_topo = [];
                cfg_topo.parameter = 'powspctrm';
                cfg_topo.layout = 'standard_waveguard64_1005_rotated.elc';
                cfg_topo.xlim = [tfr.time(ti), tfr.time(ti)];
                cfg_topo.zlim = [-z_max, z_max];
                cfg_topo.colormap = 'jet';
                cfg_topo.style = 'straight';
                cfg_topo.marker = 'off';
                cfg_topo.comment = 'no';
                cfg_topo.colorbar = 'no';
                cfg_topo.figure = 'gca';
                ft_topoplotTFR(cfg_topo, tfr);
                title(ax, sprintf('%d ms', round(tfr.time(ti) * 1000)), 'FontSize', font_size, 'FontWeight', 'normal');
            end

            % common color bar
            ax_cb = axes(fig, 'Position', [0.93, 0.20, 0.01, 0.50], 'Visible', 'off');
            colormap(ax_cb, jet(256));
            clim(ax_cb, [-z_max, z_max]);
            cb = colorbar(ax_cb, 'Position', [0.93, 0.20, 0.015, 0.50]);
            cb.Label.String = 'Power change (dB)';
            cb.FontSize = font_size;

            sgtitle(fig, sprintf('%s, %s (n = %d trials), alpha 7-13 Hz', loaded.pnames{j}, cond_names{ci}, loaded.n_trials(j)), 'FontSize', font_size);

            exportgraphics(fig, fullfile(out_dir, [conditions{ci}, '.png']), 'Resolution', fig_resolution);
            close(fig);
            fprintf('%s %s: saved (%d time points, z = +-%.2f dB)\n', loaded.pnames{j}, conditions{ci}, n_t, z_max);
        end
    end
end
