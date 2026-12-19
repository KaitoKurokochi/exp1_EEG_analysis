% fig_thesis_fft.m
% Thesis figure (Section 2.4.1): time-domain EEG -> Fourier transform ->
% power spectrum with scalp maps (real data).
%
% Left  : raw EEG waveform of selected channels (short segment).
% Right : power spectrum of all channels (gray) with one highlighted channel,
%         and scalp maps at selected frequencies above the spectrum.
%
% Data source: rawdata/{pname}/*.vhdr (one segment), cleaned with the ICA result
%               of prepro3 (artifact ICs removed)
% Output:      result/fig_thesis_fft/fft_figure.pdf (vector)

clear;
prj_dir = 'C:\Users\kaito\repos\exp1_EEG_analysis'; % config.m in supplemental points to a non-existent path

% ---- Data selection ----
pname      = 'exp11';
seg_idx    = 1;                    % index of the .vhdr file in the folder
wave_start = 20;                   % start of the displayed waveform (s)
wave_len   = 3;                    % length of the displayed waveform (s)
wave_chans = {'Fz', 'C3', 'Cz', 'C4', 'P3', 'Pz', 'P4', 'POz', 'O1', 'Oz'}; % channels in the waveform panel
hl_chan    = 'Oz';                 % channel highlighted in the spectrum
map_freqs  = [6 10 22];            % frequencies of the scalp maps (Hz)
freq_range = [1 40];               % plotted frequency range (Hz)
epoch_len  = 2;                    % epoch length for the spectrum (s)

% ---- Style (defined once) ----
font_size = 18;
c_wave    = [0.00 0.45 0.74];
c_gray    = [0.75 0.75 0.75];
c_hl      = [0.85 0.33 0.10];
fig_size  = [2 2 34 13];           % cm

res_dir = fullfile(prj_dir, 'result', 'fig_thesis_fft');
if ~exist(res_dir, 'dir'), mkdir(res_dir); end

% ---- Read and filter (same as prepro1) ----
data_dir = fullfile(prj_dir, 'rawdata', pname);
vhdrs    = dir(fullfile(data_dir, '*.vhdr'));
cfg = [];
cfg.dataset = fullfile(data_dir, vhdrs(seg_idx).name);
data = ft_preprocessing(cfg);

cfg = [];
cfg.channel    = {'all', '-EOG'};
cfg.bpfilter   = 'yes';
cfg.bpfilttype = 'firws';
cfg.bpfreq     = [1 100];
cfg.bsfilter   = 'yes';
cfg.bsfilttype = 'firws';
cfg.bsfreq     = [49 51];
cfg.continuous = 'yes';
data = ft_preprocessing(cfg, data);

cfg = [];
cfg.resamplefs = 256;
cfg.detrend    = 'no';
data = ft_resampledata(cfg, data);

% ---- Remove artifact ICs (same criteria as my_autoica) ----
% The ICA result of prepro3 (segment-wise) is applied to the continuous data.
ica_file   = fullfile(prj_dir, 'result', 'prepro3', [pname, '-', num2str(seg_idx), '_ica_result.mat']);
ica_loaded = load(ica_file, 'ica_result');
ica_result = ica_loaded.ica_result;
W_all      = ica_result.icaweights * ica_result.icasphere;  % IC x channel
n_chan     = size(W_all, 2);
assert(n_chan == numel(data.label), 'Channel number differs between ICA and data.');
cls = ica_result.ic_classification.ICLabel.classifications;
artifact_ICs = find(cls(:, 2) >= 0.3 | cls(:, 3) >= 0.8 | cls(:, 4) >= 0.8 | ...
                    cls(:, 5) >= 0.8 | cls(:, 6) >= 0.8);   % muscle, eye, heart, line, channel
fprintf('Removing %d artifact ICs out of %d\n', numel(artifact_ICs), size(W_all, 1));
x_all   = data.trial{1};
ic_act  = W_all * x_all;
data.trial{1} = x_all - ica_result.icawinv(:, artifact_ICs) * ic_act(artifact_ICs, :);

% ---- Waveform segment ----
cfg = [];
cfg.channel = wave_chans;
cfg.latency = [wave_start, wave_start + wave_len];
wave = ft_selectdata(cfg, data);
t_wave = wave.time{1};
x_wave = wave.trial{1};            % channels x time (uV)

% ---- Power spectrum ----
cfg = [];
cfg.length  = epoch_len;
cfg.overlap = 0;
epochs = ft_redefinetrial(cfg, data);

cfg = [];
cfg.method    = 'mtmfft';
cfg.taper     = 'hanning';
cfg.output    = 'pow';
cfg.foilim    = freq_range;
cfg.keeptrials = 'no';
spectr = ft_freqanalysis(cfg, epochs);
spectr.powspctrm = 10 * log10(spectr.powspctrm); % dB

% ---- Figure ----
fig = figure('Units', 'centimeters', 'Position', fig_size, 'Color', 'w');

% left: waveform (stacked channels)
ax_w = axes(fig, 'Position', [0.07 0.17 0.32 0.68]);
hold(ax_w, 'on');
n_ch   = numel(wave_chans);
scale  = 3 * max(std(x_wave, 0, 2));
for k = 1:n_ch
    y_off = (n_ch - k) * scale;
    plot(ax_w, t_wave, x_wave(k, :) + y_off, 'Color', c_wave, 'LineWidth', 0.75);
end
set(ax_w, 'YTick', (0:n_ch-1) * scale, 'YTickLabel', flip(wave_chans), ...
    'FontSize', font_size, 'Box', 'off', 'TickDir', 'out');
xlim(ax_w, [t_wave(1), t_wave(end)]);
ylim(ax_w, [-scale, n_ch * scale]);
xlabel(ax_w, 'Time (s)');
title(ax_w, 'Time domain', 'FontSize', font_size, 'FontWeight', 'normal');

% center: arrow and label
annotation(fig, 'arrow', [0.43 0.53], [0.50 0.50], 'LineWidth', 3, ...
    'HeadStyle', 'vback2', 'HeadLength', 14, 'HeadWidth', 14);
annotation(fig, 'textbox', [0.40 0.53 0.16 0.10], 'String', 'Fourier transform', ...
    'FontSize', font_size, 'EdgeColor', 'none', 'HorizontalAlignment', 'center');

% right: spectrum
ax_s = axes(fig, 'Position', [0.62 0.17 0.35 0.40]);
hold(ax_s, 'on');
freqs = spectr.freq;
for k = 1:numel(spectr.label)
    plot(ax_s, freqs, spectr.powspctrm(k, :), 'Color', c_gray, 'LineWidth', 1);
end
hl_idx = find(strcmp(spectr.label, hl_chan));
plot(ax_s, freqs, spectr.powspctrm(hl_idx, :), 'Color', c_hl, 'LineWidth', 2.5);
for f = map_freqs
    xline(ax_s, f, '--k', 'LineWidth', 1);
end
set(ax_s, 'FontSize', font_size, 'Box', 'off', 'TickDir', 'out');
xlim(ax_s, freq_range);
xlabel(ax_s, 'Frequency (Hz)');
ylabel(ax_s, 'Power (dB)');
title(ax_s, 'Frequency domain', 'FontSize', font_size, 'FontWeight', 'normal');

% right: scalp maps above the spectrum
map_w = 0.11;
x_map = linspace(0.64, 0.84, numel(map_freqs));
for k = 1:numel(map_freqs)
    ax_m = axes(fig, 'Position', [x_map(k), 0.64, map_w, 0.24]);
    cfg = [];
    cfg.layout      = 'easycapM11.mat';
    cfg.parameter   = 'powspctrm';
    cfg.xlim        = [map_freqs(k), map_freqs(k)];
    cfg.interactive = 'no';
    cfg.comment     = 'no';
    cfg.colorbar    = 'no';
    cfg.figure      = 'gca';
    ft_topoplotER(cfg, spectr);
    title(ax_m, sprintf('%d Hz', map_freqs(k)), 'FontSize', font_size, 'FontWeight', 'normal');
end

% ---- Save (vector) ----
exportgraphics(fig, fullfile(res_dir, 'fft_figure.pdf'), 'ContentType', 'vector');
