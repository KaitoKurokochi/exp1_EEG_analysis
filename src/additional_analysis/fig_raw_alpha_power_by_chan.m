% fig_raw_alpha_power_by_chan.m
% Alpha power time course without dB baseline correction, one figure per channel.
% (The time-domain baseline correction of prepro1, -100 to 0 ms demean, is already applied.)
% Lines: experienced / novice. Go and No-Go (correct) trials are pooled.
% Per group: mean +- SE over trials (all participants' trials pooled).
%
% Wavelet parameters are identical to erp_to_freq_alpha.m.
% Power is averaged over the 5 alpha frequency points (7-13 Hz), as in the CBPT.
% Plotted range -500 to 600 ms (inside the reliable range, about -660 to 660 ms,
% of the 7 Hz wavelet for the -1000 to 1000 ms epoch).
%
% Input : result/prepro3_ep1000/  (segments of each participant)
% Cache : result/additional_analysis/alpha_power_sums.mat  (sum, sum of squares, trial count)
% Output: result/additional_analysis/raw_alpha_power_by_chan_trial/ (png)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir   = fullfile(prj_dir, 'result', 'prepro3_ep1000');
out_dir    = fullfile(prj_dir, 'result', 'additional_analysis');
res_dir    = fullfile(out_dir, 'raw_alpha_power_by_chan_trial');
cache_file = fullfile(out_dir, 'alpha_power_sums.mat');
if ~exist(res_dir, 'dir'), mkdir(res_dir); end

% ---- Style (defined once) ----
font_size  = 18;
fig_pos    = [2, 2, 17, 13];                 % cm
grp_names  = {'exp', 'nov'};                 % plotting order
grp_labels = {'Experienced', 'Novice'};
grp_colors = {[0.85 0.33 0.10], [0.00 0.45 0.74]};
shade_alpha = 0.25;
base_starts_ms = [-100, -200, -300];         % candidate baseline start lines (dashed)
plot_ms     = [-500, 600];                   % plotted time range
n_part      = 12;

% ---- Wavelet parameters (same as erp_to_freq_alpha.m) ----
foi   = logspace(log10(7), log10(13), 5);
width = 3 * (foi / 3) .^ (log(12/3) / log(40/3));

% ================================================================
% Sum and sum of squares of single-trial alpha power per group
% (correct Go + No-Go trials pooled)
%   S1{g}, S2{g} : [n_chan x n_time],  N(g) : number of trials
% ================================================================
if exist(cache_file, 'file')
    load(cache_file); % S1, S2, N, time_ms, chan_labels
else
    S1 = cell(1, numel(grp_names)); S2 = S1; N = zeros(1, numel(grp_names));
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

                % [trial x chan x freq x time] -> mean over freq
                p = squeeze(mean(freq.powspctrm, 3));      % [trial x chan x time]
                if isempty(S1{gi})
                    S1{gi} = zeros(size(p, 2), size(p, 3)); S2{gi} = S1{gi};
                end
                S1{gi} = S1{gi} + squeeze(sum(p, 1));
                S2{gi} = S2{gi} + squeeze(sum(p.^2, 1));
                N(gi)  = N(gi) + size(p, 1);

                time_ms     = freq.time * 1000;
                chan_labels = freq.label;
                clear data freq p;
            end
        end
        fprintf('%s: n_trials = %d\n', grp_names{gi}, N(gi));
    end
    save(cache_file, 'S1', 'S2', 'N', 'time_ms', 'chan_labels', '-v7.3');
end

% ---- group mean and SE over trials ----
m  = cell(1, numel(grp_names));
se = cell(1, numel(grp_names));
for gi = 1:numel(grp_names)
    m{gi}  = S1{gi} / N(gi);
    sd     = sqrt(max((S2{gi} - N(gi) * m{gi}.^2) / (N(gi) - 1), 0));
    se{gi} = sd / sqrt(N(gi));
end

% ================================================================
% One figure per channel
% ================================================================
n_chan = numel(chan_labels);
tw = time_ms >= plot_ms(1) & time_ms <= plot_ms(2);
for chi = 1:n_chan
    ch = chan_labels{chi};

    y_all = [];
    for gi = 1:numel(grp_names)
        y_all = [y_all, m{gi}(chi,tw) + se{gi}(chi,tw), m{gi}(chi,tw) - se{gi}(chi,tw)]; %#ok<AGROW>
    end
    y_lim = [min(y_all), max(y_all)];
    y_pad = diff(y_lim) * 0.08;
    y_lim = y_lim + [-y_pad, y_pad];

    fig = figure('Units', 'centimeters', 'Position', fig_pos, 'Visible', 'off');
    hold on;

    for gi = 1:numel(grp_names)
        col = grp_colors{gi};
        % plotted window only: time points outside the reliable range are NaN
        % (NaN in a patch's vertices stops the band from being drawn)
        tp = time_ms(tw);
        mu = m{gi}(chi, tw);
        e  = se{gi}(chi, tw);
        fill([tp, fliplr(tp)], [mu + e, fliplr(mu - e)], col, ...
             'FaceAlpha', shade_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        plot(tp, mu, '-', 'Color', col, 'LineWidth', 2, 'DisplayName', grp_labels{gi});
    end
    xline(0, 'k-', 'LineWidth', 1, 'HandleVisibility', 'off');
    xline(base_starts_ms, 'k--', 'LineWidth', 1, 'HandleVisibility', 'off');

    xlim(plot_ms); ylim(y_lim);
    xlabel('Time (ms)'); ylabel('Power (\muV^2)');
    title(ch);
    set(gca, 'FontSize', font_size, 'Box', 'on', 'Layer', 'top');
    legend('Location', 'best');

    exportgraphics(fig, fullfile(res_dir, ['alpha_raw_', ch, '.png']), 'Resolution', 500);
    close(fig);
    if mod(chi, 10) == 0, fprintf('  %d / %d figures\n', chi, n_chan); end
end
fprintf('Done. Saved to %s\n', res_dir);
