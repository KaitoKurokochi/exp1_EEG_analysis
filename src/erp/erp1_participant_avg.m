% erp1_participant_avg: average ERP of each participant and trial type (correct trials only)
% The ERP cluster-based permutation test (erp2_cbpt) uses these averages (one waveform per participant
% and trial type). Each trial is baseline-corrected (mean of baseline_win subtracted) before averaging.
% read : result/{prepro_root}/prepro7/{pname}.mat (data: kept trials, trialinfo table)
% save : result/analysis/{prepro_root}/erp1/{variant}/{group}_{condition}.mat
%          erp (1 x n_participants cell, ft_timelockanalysis output), n_trials, pnames, erp_params
%        result/analysis/{prepro_root}/erp1/{variant}/n_trials.csv (one row per participant)
% check (second section): result/analysis/{prepro_root}/erp1/{variant}/erp_check/{pname}/{condition}/{channel}.png
%   one trial type per figure (mean +- SD over trials; baseline window in gray)
% check (third section): result/analysis/{prepro_root}/erp1/{variant}/erp_check/group/{condition}/{channel}.png
%   both groups in one figure (mean +- SD over participants; baseline window in gray)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root  = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
baseline_win = [-0.1, 0];       % baseline of each trial (s)
variant      = 'base100';       % folder name of this baseline
n_participants = 12;

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
res_dir  = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'erp1', variant);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
erp_params = struct('prepro_root', prepro_root, 'baseline_win', baseline_win);

%% average ERP of each participant and trial type
count = table();
for i = 1:length(groups)
    erp_all  = cell(length(conditions), n_participants);
    n_all    = zeros(length(conditions), n_participants);
    pnames   = cell(1, n_participants);
    for j = 1:n_participants
        pnames{j} = [groups{i}, num2str(j)];
        load(fullfile(data_dir, [pnames{j}, '.mat']), 'data');
        ti = data.trialinfo;

        cfg_base                = [];
        cfg_base.demean         = 'yes';
        cfg_base.baselinewindow = baseline_win;
        data = ft_preprocessing(cfg_base, data);

        for ci = 1:length(conditions)
            cfg_sel        = [];
            cfg_sel.trials = find(ti.go == strcmp(conditions{ci}, 'go') & ti.correct);
            sel = ft_selectdata(cfg_sel, data);

            cfg_avg            = [];
            cfg_avg.keeptrials = 'no';
            erp_all{ci, j} = ft_timelockanalysis(cfg_avg, sel);
            n_all(ci, j)   = numel(cfg_sel.trials);
            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_all(ci, j));
        end
        count = [count; table(string(pnames{j}), string(groups{i}), n_all(1, j), n_all(2, j), ...
                              'VariableNames', {'participant', 'group', ['n_', conditions{1}], ['n_', conditions{2}]})]; %#ok<AGROW>
        clear data sel;
    end
    for ci = 1:length(conditions)
        erp      = erp_all(ci, :);
        n_trials = n_all(ci, :);
        save(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'erp', 'n_trials', 'pnames', 'erp_params', '-v7.3');
    end
end
writetable(count, fullfile(res_dir, 'n_trials.csv'));

%% check: ERP waveform of each participant and trial type (mean +- SD over trials; baseline in gray)
check_dir = fullfile(res_dir, 'erp_check');
erp_tmin = -1; % s
erp_tmax = 1;  % s

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 150; % dpi
cond_colors = [0.00 0.45 0.74; 0.85 0.33 0.10]; % go, nogo
cond_names = {'Go', 'No-Go'};
col_base = [0.85, 0.85, 0.85];
plot_groups = {'exp', 'nov'}; % plotting order of the groups
group_colors = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as erp2_cbpt)
group_names = {'Experienced', 'Novice'};
band_alpha = 0.15;
line_width = 1.5;

for i = 1:length(groups)
    for ci = 1:length(conditions)
        loaded = load(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'erp', 'n_trials', 'pnames');
        labels = loaded.erp{1}.label;

        for j = 1:n_participants
            out_dir = fullfile(check_dir, loaded.pnames{j}, conditions{ci});
            if ~exist(out_dir, 'dir')
                mkdir(out_dir);
            end
            tl = loaded.erp{j};
            m  = tl.avg;
            sd = sqrt(tl.var);

            for c = 1:numel(labels)
                y_lim = [min(m(c, :) - sd(c, :)), max(m(c, :) + sd(c, :))];
                fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

                cfg_plot             = [];
                cfg_plot.channel     = labels{c};
                cfg_plot.xlim        = [erp_tmin, erp_tmax];
                cfg_plot.ylim        = y_lim;
                cfg_plot.linecolor   = cond_colors(ci, :);
                cfg_plot.linewidth   = line_width;
                cfg_plot.figure      = fig;
                cfg_plot.interactive = 'no';
                ft_singleplotER(cfg_plot, tl);

                ax = gca;
                hold(ax, 'on');
                h_base = patch(ax, baseline_win([1 2 2 1]), y_lim([1 1 2 2]), col_base, 'EdgeColor', 'none', ...
                               'HandleVisibility', 'off');
                uistack(h_base, 'bottom');
                fill(ax, [tl.time, fliplr(tl.time)], [m(c, :) + sd(c, :), fliplr(m(c, :) - sd(c, :))], ...
                     cond_colors(ci, :), 'FaceAlpha', band_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
                xline(ax, 0, 'k--', 'HandleVisibility', 'off');
                yline(ax, 0, 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
                xlabel(ax, 'Time (s)');
                ylabel(ax, 'Amplitude (\muV)');
                title(ax, sprintf('%s %s %s (n = %d)', loaded.pnames{j}, cond_names{ci}, labels{c}, loaded.n_trials(j)));
                set(ax, 'FontSize', font_size);

                exportgraphics(fig, fullfile(out_dir, [labels{c}, '.png']), 'Resolution', fig_resolution);
                close(fig);
            end
            disp(['--- ', loaded.pnames{j}, ' ', conditions{ci}, ': figures saved ---']);
        end
    end
end

%% check: group ERP of each trial type and channel (mean +- SD over participants; baseline in gray)
group_dir = fullfile(res_dir, 'erp_check', 'group');
for ci = 1:length(conditions)
    out_dir = fullfile(group_dir, conditions{ci});
    if ~exist(out_dir, 'dir')
        mkdir(out_dir);
    end
    m_grp  = cell(1, length(plot_groups));
    sd_grp = cell(1, length(plot_groups));
    n_grp  = zeros(1, length(plot_groups));
    for i = 1:length(plot_groups)
        loaded = load(fullfile(res_dir, [plot_groups{i}, '_', conditions{ci}, '.mat']), 'erp');
        avg_all = cellfun(@(x) x.avg, loaded.erp, 'UniformOutput', false);
        avg_all = cat(3, avg_all{:}); % channel x time x participant
        m_grp{i}  = mean(avg_all, 3);
        sd_grp{i} = std(avg_all, 0, 3);
        n_grp(i)  = size(avg_all, 3);
    end
    labels = loaded.erp{1}.label;
    t_vec  = loaded.erp{1}.time;
    t_idx  = t_vec >= erp_tmin & t_vec <= erp_tmax;
    t_plot = t_vec(t_idx);

    for c = 1:numel(labels)
        y_lo = min(cellfun(@(m, s) min(m(c, t_idx) - s(c, t_idx)), m_grp, sd_grp));
        y_hi = max(cellfun(@(m, s) max(m(c, t_idx) + s(c, t_idx)), m_grp, sd_grp));
        y_lim = [y_lo, y_hi];
        fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
        ax = axes(fig);
        hold(ax, 'on');
        patch(ax, baseline_win([1 2 2 1]), y_lim([1 1 2 2]), col_base, 'EdgeColor', 'none', 'HandleVisibility', 'off');
        h_line = gobjects(1, length(plot_groups));
        for i = 1:length(plot_groups)
            m  = m_grp{i}(c, t_idx);
            sd = sd_grp{i}(c, t_idx);
            fill(ax, [t_plot, fliplr(t_plot)], [m + sd, fliplr(m - sd)], group_colors(i, :), ...
                 'FaceAlpha', band_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
            h_line(i) = plot(ax, t_plot, m, 'Color', group_colors(i, :), 'LineWidth', line_width);
        end
        xline(ax, 0, 'k--', 'HandleVisibility', 'off');
        yline(ax, 0, 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
        xlim(ax, [erp_tmin, erp_tmax]);
        ylim(ax, y_lim);
        xlabel(ax, 'Time (s)');
        ylabel(ax, 'Amplitude (\muV)');
        legend(ax, h_line, arrayfun(@(i) sprintf('%s (n = %d)', group_names{i}, n_grp(i)), 1:length(plot_groups), ...
               'UniformOutput', false), 'Location', 'northwest', 'Box', 'off');
        title(ax, sprintf('%s %s', cond_names{ci}, labels{c}));
        set(ax, 'FontSize', font_size);

        exportgraphics(fig, fullfile(out_dir, [labels{c}, '.png']), 'Resolution', fig_resolution);
        close(fig);
    end
    disp(['--- group ', conditions{ci}, ': figures saved ---']);
end
