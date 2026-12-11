% fig_baseline_alpha_power_by_chan.m
% Alpha power (dB) after baseline correction with three baseline windows,
% one figure per channel (3 panels = baseline windows).
% Lines: experienced / novice. Go and No-Go (correct) trials are pooled.
% Mean +- SE over trials (all participants' trials pooled).
%
% Same processing as the main analysis (erp_to_freq_alpha.m + stat_freq_cbpt_alpha.m):
%   single-trial wavelet power -> dB baseline per trial, channel and frequency
%   (10*log10(power / mean power in the baseline window)) -> mean over the 5 alpha frequencies.
% The baseline window is mapped to the nearest time points (as ft_freqbaseline does).
%
% The time-domain baseline correction of prepro1 (-100 to 0 ms demean) is kept as is;
% only the dB baseline window is varied here.
%
% Input : result/prepro3_ep1000/
% Cache : result/additional_analysis/alpha_db_sums.mat  (sum, sum of squares, trial count)
% Output: result/additional_analysis/baseline_alpha_power_by_chan/ (png)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir   = fullfile(prj_dir, 'result', 'prepro3_ep1000');
out_dir    = fullfile(prj_dir, 'result', 'additional_analysis');
res_dir    = fullfile(out_dir, 'baseline_alpha_power_by_chan');
cache_file = fullfile(out_dir, 'alpha_db_sums.mat');
if ~exist(res_dir, 'dir'), mkdir(res_dir); end

% ---- Style (defined once) ----
font_size  = 18;
fig_pos    = [2, 2, 34, 13];                 % cm
grp_names  = {'exp', 'nov'};                 % plotting order
grp_labels = {'Experienced', 'Novice'};
grp_colors = {[0.85 0.33 0.10], [0.00 0.45 0.74]};
shade_alpha = 0.25;
base_color  = [0.85 0.85 0.85];              % baseline window shading
plot_ms     = [-500, 600];                   % plotted time range
n_part      = 12;

% ---- Baseline windows (s) ----
baselines = {[-0.1 0], [-0.2 0], [-0.3 0]};
n_bl = numel(baselines);

% ---- Wavelet parameters (same as erp_to_freq_alpha.m) ----
foi   = logspace(log10(7), log10(13), 5);
width = 3 * (foi / 3) .^ (log(12/3) / log(40/3));

% ================================================================
% Sum and sum of squares of single-trial alpha power (dB), per group and baseline
%   S1{g,b}, S2{g,b} : [n_chan x n_time],  N(g) : number of trials
%   SA1{g,b}, SA2{g,b} : [1 x n_time]  same for the mean over all channels of each trial
% ================================================================
if exist(cache_file, 'file') && ~isempty(who('-file', cache_file, 'SA1'))
    load(cache_file); % S1, S2, SA1, SA2, N, time_ms, chan_labels, bl_idx
else
    S1 = cell(numel(grp_names), n_bl); S2 = S1; SA1 = S1; SA2 = S1; N = zeros(1, numel(grp_names));
    for gi = 1:numel(grp_names)
        for pi = 1:n_part
            for si = 1:5
                id = [grp_names{gi}, num2str(pi), '-', num2str(si)];
                fname = fullfile(data_dir, [id, '.mat']);
                if ~exist(fname, 'file'), continue; end
                fprintf('loading %s ...\n', id);
                load(fname); % data

                % correct trials only (1,4: Go, 2,3: No-Go)
                cfg_sel = [];
                cfg_sel.trials = find(ismember(data.trialinfo(:,1), [1 2 3 4]));
                data = ft_selectdata(cfg_sel, data);

                cfg_freq            = [];
                cfg_freq.method     = 'wavelet';
                cfg_freq.output     = 'pow';
                cfg_freq.keeptrials = 'yes';
                cfg_freq.foi        = foi;
                cfg_freq.width      = width;
                cfg_freq.toi        = round((data.time{1}(1) : 0.05 : data.time{1}(end)) * data.fsample) / data.fsample;
                freq = ft_freqanalysis(cfg_freq, data);
                pw = freq.powspctrm;                       % [trial x chan x freq x time]
                tm = freq.time;

                for bi = 1:n_bl
                    % nearest time points of the baseline window (as ft_freqbaseline)
                    [~, i1] = min(abs(tm - baselines{bi}(1)));
                    [~, i2] = min(abs(tm - baselines{bi}(2)));
                    bl_idx(bi, :) = [i1, i2]; %#ok<SAGROW>
                    bmean = mean(pw(:, :, :, i1:i2), 4);   % [trial x chan x freq]
                    db = 10 * log10(pw ./ bmean);          % [trial x chan x freq x time]
                    p = squeeze(mean(db, 3));              % mean over freq: [trial x chan x time]
                    if isempty(S1{gi, bi})
                        S1{gi, bi} = zeros(size(p, 2), size(p, 3)); S2{gi, bi} = S1{gi, bi};
                    end
                    S1{gi, bi} = S1{gi, bi} + squeeze(sum(p, 1));
                    S2{gi, bi} = S2{gi, bi} + squeeze(sum(p.^2, 1));
                    pa = squeeze(mean(p, 2));              % mean over channels: [trial x time]
                    if size(pa, 2) ~= size(p, 3), pa = pa'; end % single-trial case
                    if isempty(SA1{gi, bi})
                        SA1{gi, bi} = zeros(1, size(pa, 2)); SA2{gi, bi} = SA1{gi, bi};
                    end
                    SA1{gi, bi} = SA1{gi, bi} + sum(pa, 1);
                    SA2{gi, bi} = SA2{gi, bi} + sum(pa.^2, 1);
                end
                N(gi) = N(gi) + size(pw, 1);

                time_ms     = tm * 1000;
                chan_labels = freq.label;
                clear data freq pw db p bmean;
            end
        end
        fprintf('%s: n_trials = %d\n', grp_names{gi}, N(gi));
    end
    save(cache_file, 'S1', 'S2', 'SA1', 'SA2', 'N', 'time_ms', 'chan_labels', 'bl_idx', '-v7.3');
end
fprintf('baseline points used (ms):\n');
for bi = 1:n_bl
    fprintf('  [%g %g] s -> %.1f to %.1f ms (%d points)\n', baselines{bi}, ...
            time_ms(bl_idx(bi,1)), time_ms(bl_idx(bi,2)), diff(bl_idx(bi,:)) + 1);
end

% ---- group mean and SE over trials ----
m  = cell(numel(grp_names), n_bl);
se = cell(size(m)); mA = cell(size(m)); seA = cell(size(m)); % mA, seA: mean over all channels
for gi = 1:numel(grp_names)
    for bi = 1:n_bl
        m{gi,bi}  = S1{gi,bi} / N(gi);
        sd        = sqrt(max((S2{gi,bi} - N(gi) * m{gi,bi}.^2) / (N(gi) - 1), 0));
        se{gi,bi} = sd / sqrt(N(gi));
        mA{gi,bi}  = SA1{gi,bi} / N(gi);
        sdA        = sqrt(max((SA2{gi,bi} - N(gi) * mA{gi,bi}.^2) / (N(gi) - 1), 0));
        seA{gi,bi} = sdA / sqrt(N(gi));
    end
end

% ================================================================
% Plot function: 3 panels (baseline windows) for one channel or the all-channel mean
% ================================================================
tw = time_ms >= plot_ms(1) & time_ms <= plot_ms(2);
tp = time_ms(tw);
n_chan = numel(chan_labels);

% ---- all-channel mean (1 figure) ----
y_all = [];
for gi = 1:numel(grp_names)
    for bi = 1:n_bl
        y_all = [y_all, mA{gi,bi}(tw) + seA{gi,bi}(tw), mA{gi,bi}(tw) - seA{gi,bi}(tw)]; %#ok<AGROW>
    end
end
y_lim = [min(y_all), max(y_all)];
y_lim = y_lim + [-1, 1] * diff(y_lim) * 0.08;
fig = figure('Units', 'centimeters', 'Position', fig_pos, 'Visible', 'off');
for bi = 1:n_bl
    subplot(1, n_bl, bi); hold on;
    bx = time_ms(bl_idx(bi, :));
    patch([bx(1) bx(2) bx(2) bx(1)], y_lim([1 1 2 2]), base_color, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    for gi = 1:numel(grp_names)
        col = grp_colors{gi};
        mu = mA{gi,bi}(tw); e = seA{gi,bi}(tw);
        fill([tp, fliplr(tp)], [mu + e, fliplr(mu - e)], col, ...
             'FaceAlpha', shade_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        plot(tp, mu, '-', 'Color', col, 'LineWidth', 2, 'DisplayName', grp_labels{gi});
    end
    xline(0, 'k-', 'LineWidth', 1, 'HandleVisibility', 'off');
    xlim(plot_ms); ylim(y_lim);
    xlabel('Time (ms)');
    if bi == 1, ylabel('Power (dB)'); end
    title(sprintf('All channels: %d to 0 ms', round(baselines{bi}(1) * 1000)));
    set(gca, 'FontSize', font_size, 'Box', 'on', 'Layer', 'top');
    if bi == 1, legend('Location', 'best'); end
end
exportgraphics(fig, fullfile(res_dir, 'alpha_bl_AllChannels_mean.png'), 'Resolution', 500);
close(fig);

% ================================================================
% One figure per channel: 3 panels (baseline windows)
% ================================================================
for chi = 1:n_chan
    ch = chan_labels{chi};

    % common y-limits across panels
    y_all = [];
    for gi = 1:numel(grp_names)
        for bi = 1:n_bl
            y_all = [y_all, m{gi,bi}(chi,tw) + se{gi,bi}(chi,tw), m{gi,bi}(chi,tw) - se{gi,bi}(chi,tw)]; %#ok<AGROW>
        end
    end
    y_lim = [min(y_all), max(y_all)];
    y_pad = diff(y_lim) * 0.08;
    y_lim = y_lim + [-y_pad, y_pad];

    fig = figure('Units', 'centimeters', 'Position', fig_pos, 'Visible', 'off');
    for bi = 1:n_bl
        subplot(1, n_bl, bi); hold on;

        % baseline window shading (the time points actually used)
        bx = time_ms(bl_idx(bi, :));
        patch([bx(1) bx(2) bx(2) bx(1)], y_lim([1 1 2 2]), base_color, 'EdgeColor', 'none', 'HandleVisibility', 'off');

        for gi = 1:numel(grp_names)
            col = grp_colors{gi};
            mu = m{gi,bi}(chi, tw);
            e  = se{gi,bi}(chi, tw);
            fill([tp, fliplr(tp)], [mu + e, fliplr(mu - e)], col, ...
                 'FaceAlpha', shade_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
            plot(tp, mu, '-', 'Color', col, 'LineWidth', 2, 'DisplayName', grp_labels{gi});
        end
        xline(0, 'k-', 'LineWidth', 1, 'HandleVisibility', 'off');

        xlim(plot_ms); ylim(y_lim);
        xlabel('Time (ms)');
        if bi == 1, ylabel('Power (dB)'); end
        title(sprintf('%s: %d to 0 ms', ch, round(baselines{bi}(1) * 1000)));
        set(gca, 'FontSize', font_size, 'Box', 'on', 'Layer', 'top');
        if bi == 1, legend('Location', 'best'); end
    end

    exportgraphics(fig, fullfile(res_dir, ['alpha_bl_', ch, '.png']), 'Resolution', 500);
    close(fig);
    if mod(chi, 10) == 0, fprintf('  %d / %d figures\n', chi, n_chan); end
end
fprintf('Done. Saved to %s\n', res_dir);
