% tfr1_participant_avg: power (dB, 2-90 Hz) of each participant and trial type (correct trials only)
% Morlet wavelet power averaged over the trials of the participant, then dB baseline normalization of the
% average (average first, then dB: Cohen, 2014, Chapter 18). The alpha CBPT (tfr2_cbpt) uses these maps.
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
variant     = 'f30_avg_db';    % folder name of this setting
n_participants = 12;

tfr_params.prepro_root  = prepro_root;
tfr_params.foi          = logspace(log10(2), log10(90), 30); % Hz, 30 log-spaced points
tfr_params.width        = logspace(log10(3), log10(30), 30); % cycles, one per foi
tfr_params.toi          = -1.0:0.05:1.5; % s, 50 ms steps (exact samples at 500 Hz)
tfr_params.baseline     = [-0.1, 0.0];   % s
tfr_params.baselinetype = 'db';          % dB of the trial-averaged power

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
            cfg_freq.toi        = tfr_params.toi;
            freq_avg = ft_freqanalysis(cfg_freq, data);

            cfg_base              = [];
            cfg_base.baseline     = tfr_params.baseline;
            cfg_base.baselinetype = tfr_params.baselinetype;
            freq_all{ci, j} = ft_freqbaseline(cfg_base, freq_avg);
            n_all(ci, j)    = numel(cfg_freq.trials);
            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_all(ci, j));
        end
        clear data freq_avg;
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

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 150; % dpi
cond_names = {'Go', 'No-Go'}; % same order as conditions
band_alpha = [7, 13]; % Hz, alpha band (5 frequency points)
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
