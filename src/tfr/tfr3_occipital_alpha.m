% tfr3_occipital_alpha: occipital alpha power (dB) of experienced vs novice participants (main analysis)
% One value per participant and trial type: alpha power averaged over the occipital ROI, the alpha frequency
% points and 0 to 500 ms after S2. The ROI (Brodmann areas 18 and 19) and the window are fixed before the test.
%   ROI: O1, Oz, O2, PO7, PO8 (BA18) and PO3, POz, PO4 (BA19) (Koessler et al., 2009, Table 1;
%        Scrivener & Reader, 2022, Table 3)
% Group comparison per trial type (independent t-test; Welch and Cohen's d as well). Go and No-Go are analyzed
% separately because the Go window contains the button press; no correction across the trial types (same as
% the CBPT of tfr2_cbpt and erp2_cbpt).
% read : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (tfr1_participant_avg)
% save : result/analysis/{prepro_root}/tfr3_occipital_alpha/{variant}/
%          alpha_participant.csv (one row per participant), descriptive.csv, ttest.csv, stat.mat
%          figure/occipital_alpha_{condition}.{fig,png,tiff,svg,pdf} (bar: group mean +- SE, dots: participants,
%            bracket and asterisks only where the group t-test is significant; shared y limits). The vector pdf is placed as panels A and B
%            by src/layout/arrange_occipital_alpha.jsx.

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root  = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
variant      = 'minami_bl464';  % tfr1 folder
roi_channels = {'O1', 'Oz', 'O2', 'PO7', 'PO8', 'PO3', 'POz', 'PO4'}; % BA18 and BA19
band_alpha   = [7, 13];         % Hz, alpha band (7 points in minami_bl464)
t_window     = [0.0, 0.5];      % s, after S2
grp_order    = {'exp', 'nov'};  % group 1 = experienced (positive t = experienced > novice)

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
res_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr3_occipital_alpha', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% occipital alpha power of each participant and trial type
alpha = table();
for gi = 1:length(grp_order)
    vals = [];
    n_tr = [];
    for ci = 1:length(conditions)
        loaded = load(fullfile(data_dir, [grp_order{gi}, '_', conditions{ci}, '.mat']), 'freq', 'n_trials', 'pnames');
        missing = setdiff(roi_channels, loaded.freq{1}.label);
        if ~isempty(missing)
            error('ROI channels not in the data: %s', strjoin(missing, ', '));
        end
        for j = 1:numel(loaded.freq)
            cfg_sel = [];
            cfg_sel.channel     = roi_channels;
            cfg_sel.frequency   = band_alpha;
            cfg_sel.latency     = t_window;
            cfg_sel.avgoverchan = 'yes';
            cfg_sel.avgoverfreq = 'yes';
            cfg_sel.avgovertime = 'yes';
            sel = ft_selectdata(cfg_sel, loaded.freq{j});
            vals(j, ci) = sel.powspctrm; %#ok<SAGROW>
        end
        n_tr(:, ci) = loaded.n_trials(:); %#ok<SAGROW>
        if ci == 1
            pnames = loaded.pnames(:);
        elseif ~isequal(pnames, loaded.pnames(:))
            error('participant order differs between the conditions');
        end
    end
    alpha = [alpha; table(string(pnames), repmat(string(grp_order{gi}), numel(pnames), 1), n_tr(:, 1), n_tr(:, 2), ...
                          vals(:, 1), vals(:, 2), ...
                          'VariableNames', {'participant', 'group', 'n_go', 'n_nogo', 'go', 'nogo'})]; %#ok<AGROW>
end
alpha.group = categorical(alpha.group, grp_order);
writetable(alpha, fullfile(res_dir, 'alpha_participant.csv'));
% record of the averaged points
f_sel = loaded.freq{1}.freq(loaded.freq{1}.freq >= band_alpha(1) & loaded.freq{1}.freq <= band_alpha(2));
t_sel = loaded.freq{1}.time(loaded.freq{1}.time >= t_window(1) - 1e-6 & loaded.freq{1}.time <= t_window(2) + 1e-6);
fprintf('averaged: %d channels, %d frequency points (%.2f-%.2f Hz), %d time points (%.0f-%.0f ms)\n', ...
    numel(roi_channels), numel(f_sel), f_sel(1), f_sel(end), numel(t_sel), t_sel(1) * 1000, t_sel(end) * 1000);

%% descriptive statistics
desc = table();
for grp = [string(grp_order), "all"]
    sel_g = alpha.group == grp | grp == "all";
    for ci = 1:length(conditions)
        x = alpha.(conditions{ci})(sel_g);
        desc = [desc; table(grp, string(conditions{ci}), numel(x), mean(x), std(x), std(x) / sqrt(numel(x)), min(x), max(x), ...
                            'VariableNames', {'group', 'condition', 'n', 'mean', 'sd', 'se', 'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(desc, fullfile(res_dir, 'descriptive.csv'));

%% group t-test per trial type (no correction across the trial types)
ttest_tbl = table();
for ci = 1:length(conditions)
    x = alpha.(conditions{ci})(alpha.group == grp_order{1});
    y = alpha.(conditions{ci})(alpha.group == grp_order{2});
    [~, p, ~, st]     = ttest2(x, y);
    [~, p_w, ~, st_w] = ttest2(x, y, 'Vartype', 'unequal');
    sd_pool = sqrt(((numel(x) - 1) * var(x) + (numel(y) - 1) * var(y)) / (numel(x) + numel(y) - 2));
    ttest_tbl = [ttest_tbl; table(string(conditions{ci}), mean(x) - mean(y), st.tstat, st.df, p, ...
                                  st_w.tstat, st_w.df, p_w, (mean(x) - mean(y)) / sd_pool, ...
                                  'VariableNames', {'condition', 'diff_exp_nov', 't', 'df', 'p', ...
                                                    't_welch', 'df_welch', 'p_welch', 'cohens_d'})]; %#ok<AGROW>
end
writetable(ttest_tbl, fullfile(res_dir, 'ttest.csv'));

%% save and display
stat = struct('roi_channels', {roi_channels}, 'band_alpha', band_alpha, 't_window', t_window, 'variant', variant, ...
              'alpha', alpha, 'desc', desc, 'ttest', ttest_tbl);
save(fullfile(res_dir, 'stat.mat'), 'stat');

disp(desc(desc.group ~= "all", :));
disp(ttest_tbl);

%% figures: one per trial type, bar graph (group mean +- SE) with the participants as dots
% Each figure is one panel of the paper figure (half width): 17 x 13 cm at 18 pt keeps the ratio of the
% full-width figures (34 x 13 cm). The two panels share the y limits.
fig_dir = fullfile(res_dir, 'figure');
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end

% figure style (defined here and used below)
font_size      = 18; % pt
fig_size       = [17, 13]; % cm, one panel
fig_resolution = 500; % dpi
grp_colors     = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as the ERP figures)
grp_names      = {'Experienced', 'Novice'}; % same order as grp_order
cond_titles    = {'Go trials', 'No-Go trials'}; % same order as conditions
bar_width      = 0.6; % x units
dot_jitter     = 0.15; % half-width of the dot spread (x units)
dot_size       = 60; % pt^2
bar_alpha      = 0.35; % face transparency of the bars
line_width     = 1.5; % pt
cap_size       = 12; % pt, error bar caps
y_step         = 0.5; % dB, y tick interval
bracket_gap    = 0.15; % dB, space between the highest dot and the bracket
bracket_tick   = 0.10; % dB, length of the bracket ends
text_gap       = 0.02; % dB, space between the bracket and the asterisks
star_size      = 24; % pt, asterisks (larger than the axis text so that they read as marks)

% shared y limits: all participants of both trial types, with room for the bracket and the asterisks
% (the room is kept in both panels, so the panels have the same axes even if only one is significant)
all_vals = [alpha.go; alpha.nogo];
y_bracket = max(all_vals) + bracket_gap;
y_lim = [floor(min(all_vals) / y_step) * y_step, ceil((y_bracket + text_gap + 0.35) / y_step) * y_step];

for ci = 1:length(conditions)
    fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
    ax = axes(fig);
    hold(ax, 'on');
    for gi = 1:length(grp_order)
        y = alpha.(conditions{ci})(alpha.group == grp_order{gi});
        m = mean(y);
        se = std(y) / sqrt(numel(y));
        bar(ax, gi, m, bar_width, 'FaceColor', grp_colors(gi, :), 'FaceAlpha', bar_alpha, ...
            'EdgeColor', grp_colors(gi, :), 'LineWidth', line_width);
        errorbar(ax, gi, m, se, 'k', 'LineWidth', line_width, 'CapSize', cap_size);
        scatter(ax, gi + linspace(-dot_jitter, dot_jitter, numel(y))', y, dot_size, grp_colors(gi, :), 'filled', ...
                'MarkerEdgeColor', 'k');
    end
    yline(ax, 0, 'k', 'LineWidth', 1);

    % bracket with asterisks only if the group t-test is significant (* p < .05, ** p < .01, *** p < .001)
    p = ttest_tbl.p(ttest_tbl.condition == conditions{ci});
    stars = sig_stars(p);
    if ~isempty(stars)
        plot(ax, [1, 1, 2, 2], y_bracket + [-bracket_tick, 0, 0, -bracket_tick], 'k', 'LineWidth', line_width);
        text(ax, 1.5, y_bracket + text_gap, stars, 'FontSize', star_size, ...
             'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom');
    end
    hold(ax, 'off');

    ax.XLim = [0.4, 2.6];
    ax.XTick = 1:length(grp_order);
    ax.XTickLabel = grp_names;
    ax.YLim = y_lim;
    ax.YTick = y_lim(1):y_step:y_lim(2);
    ax.FontSize = font_size;
    ax.LineWidth = 1;
    ax.Box = 'off';
    ax.TickDir = 'out';
    ylabel(ax, 'Occipital alpha power (dB)');
    title(ax, cond_titles{ci}, 'FontSize', font_size, 'FontWeight', 'bold');

    fname = fullfile(fig_dir, ['occipital_alpha_', conditions{ci}]);
    savefig(fig, [fname, '.fig']);
    exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
    exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
    saveas(fig, [fname, '.svg']);
    exportgraphics(fig, [fname, '.pdf'], 'ContentType', 'vector'); % placed by src/layout/arrange_occipital_alpha.jsx
    close(fig);
    fprintf('figure saved: %s (p = %.3f, mark: "%s")\n', fname, p, stars);
end
