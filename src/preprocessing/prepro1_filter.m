% prepro1_filter: filter the continuous EEG of every block
% Filtering only (no resampling, no epoching, no rejection). Applied per block because
% blocks are separate recording segments (discontinuous at block boundaries).
% High-pass and low-pass are applied separately so that each transition width is explicit.
% After filtering, the filter is checked on check_blocks (PSD before/after and gain).
% read : result/preprocessing/prepro0/{pname}-{b}.mat (data, event, sequence, info)
% save : result/preprocessing/prepro1/{pname}-{b}.mat (data filtered; event, sequence, info passed through)
%        result/preprocessing/prepro1/filter_check/{block}_psd.{fig,png,tiff,svg}

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
channels   = {'all'};          % 64 channels (EOG, M1, M2 are dropped in prepro5)
% FieldTrip defaults used: Hamming window, high-pass transition width 0.2 Hz,
% band-stop transition width 2 Hz, DC padding of half the filter length at both ends
filttype   = 'firws';         % windowed-sinc FIR, zero-phase (Widmann et al., 2015)
hpfreq     = 0.1;             % high-pass cutoff (Hz); ERP literature, Cohen (2014) sec. 7.5
lpfreq     = 95;              % low-pass cutoff (Hz); matched to Minami et al. (2023, 2024)
lpfiltdf   = 10;              % low-pass transition width (Hz); passband 0-90, stopband 100- Hz (default 23.75)
bsfreq     = [49 51; 88 92];  % band-stop (Hz), one row per band: line noise (50 Hz) and
                              % HMD refresh rate (Valve Index, 90 Hz; Weber et al., 2021)
usefftfilt = 'yes';           % FFT-based convolution, same output (the high-pass kernel is ~16.5 s long)

% filter check
run_filter     = true;                 % false: skip filtering and only redraw the check figures
check_blocks   = 'all';                % 'all' or a list of blocks, e.g. {'exp1-1', 'nov6-1'}
check_channels = {'Cz', 'Fz', 'Pz'};   % PSD is averaged over these channels
psd_win_full   = 2;                    % PSD window for 0-128 Hz (s)
psd_win_low    = 40;                   % PSD window for 0-2 Hz (s); long for fine resolution
col_raw        = [0.6 0.6 0.6];        % before filtering
col_filt       = [0.0 0.3 0.7];        % after filtering
col_mark       = [0.8 0.2 0.2];        % cutoffs
font_size      = 18;

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro0');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro1');
fig_dir  = fullfile(res_dir, 'filter_check');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end

%% filtering
if run_filter
    for g = 1:length(groups)
        for j = 1:12
            pname = [groups{g}, num2str(j)];
            files = dir(fullfile(data_dir, [pname, '-*.mat']));

            for f = 1:length(files)
                disp(['--- ', files(f).name, ' ---']);
                load(fullfile(data_dir, files(f).name), 'data', 'event', 'sequence', 'info');

                cfg_filt               = [];
                cfg_filt.channel       = channels;
                cfg_filt.hpfilter      = 'yes';
                cfg_filt.hpfilttype    = filttype;
                cfg_filt.hpfreq        = hpfreq;
                cfg_filt.lpfilter      = 'yes';
                cfg_filt.lpfilttype    = filttype;
                cfg_filt.lpfreq        = lpfreq;
                cfg_filt.lpfiltdf      = lpfiltdf;
                cfg_filt.bsfilter      = 'yes';
                cfg_filt.bsfilttype    = filttype;
                cfg_filt.bsfreq        = bsfreq;
                cfg_filt.usefftfilt    = usefftfilt;
                data = ft_preprocessing(cfg_filt, data);

                % record the filter settings
                info.filter = struct('channels', {channels}, 'filttype', filttype, ...
                                     'hpfreq', hpfreq, 'lpfreq', lpfreq, 'lpfiltdf', lpfiltdf, ...
                                     'bsfreq', bsfreq);

                save(fullfile(res_dir, files(f).name), 'data', 'event', 'sequence', 'info', '-v7.3');
                clear data event sequence info;
            end
        end
    end
end

%% filter check
if ischar(check_blocks) && strcmp(check_blocks, 'all')
    check_files  = dir(fullfile(res_dir, '*-*.mat'));
    [~, check_blocks] = cellfun(@fileparts, {check_files.name}, 'UniformOutput', false);
end
for c = 1:length(check_blocks)
    bname = check_blocks{c};
    disp(['--- filter check: ', bname, ' ---']);
    raw  = load(fullfile(data_dir, [bname, '.mat']), 'data');
    filt = load(fullfile(res_dir,  [bname, '.mat']), 'data');

    % PSD before/after, averaged over check_channels
    win_list = [psd_win_full, psd_win_low];
    psd_raw  = cell(1, 2);
    psd_filt = cell(1, 2);
    freq_ax  = cell(1, 2);
    for w = 1:2
        cfg_seg         = [];
        cfg_seg.length  = win_list(w);
        cfg_seg.overlap = 0.5;
        seg_raw  = ft_redefinetrial(cfg_seg, raw.data);
        seg_filt = ft_redefinetrial(cfg_seg, filt.data);

        cfg_psd         = [];
        cfg_psd.method  = 'mtmfft';
        cfg_psd.taper   = 'hanning';
        cfg_psd.output  = 'pow';
        cfg_psd.channel = check_channels;
        cfg_psd.foilim  = [0 128];
        pow_raw  = ft_freqanalysis(cfg_psd, seg_raw);
        pow_filt = ft_freqanalysis(cfg_psd, seg_filt);

        psd_raw{w}  = mean(pow_raw.powspctrm, 1);
        psd_filt{w} = mean(pow_filt.powspctrm, 1);
        freq_ax{w}  = pow_raw.freq;
    end

    % figure 1: PSD (0-128 Hz), PSD (0-2 Hz), gain (after / before)
    fig = figure('Units', 'centimeters', 'Position', [2 2 34 26]);
    tiledlayout(fig, 2, 2, 'TileSpacing', 'compact', 'Padding', 'compact');

    nexttile([1 2]);
    hold on;
    plot(freq_ax{1}, 10*log10(psd_raw{1}),  'Color', col_raw,  'LineWidth', 1.5);
    plot(freq_ax{1}, 10*log10(psd_filt{1}), 'Color', col_filt, 'LineWidth', 1.5);
    xline([lpfreq - lpfiltdf/2, lpfreq + lpfiltdf/2], '--', 'Color', col_mark);
    xline(mean(bsfreq, 2), ':', 'Color', col_mark);
    xlim([0 128]);
    xlabel('Frequency (Hz)'); ylabel('Power (dB)');
    legend({'before', 'after'}, 'Location', 'northeast', 'Box', 'off');
    title([bname, ' (', strjoin(check_channels, ', '), ')'], 'Interpreter', 'none');
    set(gca, 'FontSize', font_size);

    nexttile;
    hold on;
    plot(freq_ax{2}, 10*log10(psd_raw{2}),  'Color', col_raw,  'LineWidth', 1.5);
    plot(freq_ax{2}, 10*log10(psd_filt{2}), 'Color', col_filt, 'LineWidth', 1.5);
    xline(hpfreq, '--', 'Color', col_mark);
    xlim([0 2]);
    xlabel('Frequency (Hz)'); ylabel('Power (dB)');
    set(gca, 'FontSize', font_size);

    nexttile;
    hold on;
    plot(freq_ax{1}, 10*log10(psd_filt{1} ./ psd_raw{1}), 'Color', col_filt, 'LineWidth', 1.5);
    yline(0, '-', 'Color', col_raw);
    xline([lpfreq - lpfiltdf/2, lpfreq + lpfiltdf/2], '--', 'Color', col_mark);
    xline(mean(bsfreq, 2), ':', 'Color', col_mark);
    xlim([0 128]);
    xlabel('Frequency (Hz)'); ylabel('Gain (dB)');
    set(gca, 'FontSize', font_size);

    fig_path = fullfile(fig_dir, [bname, '_psd']);
    savefig(fig, [fig_path, '.fig']);
    exportgraphics(fig, [fig_path, '.png'],  'Resolution', 500);
    exportgraphics(fig, [fig_path, '.tiff'], 'Resolution', 500);
    saveas(fig, [fig_path, '.svg']);
    close(fig);

    clear raw filt;
end
