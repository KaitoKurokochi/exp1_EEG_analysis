% included_trials: trials included in the time-frequency analysis, per participant, group and trial type
% Included = correct trials kept after the epoch rejection (numbers stored by tfr1).
% read : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (n_trials, pnames)
% save : result/additional_analysis/included_trials/{prepro_root}/included_trials_participant.csv
%          (one row per participant x trial type; Total = Go + No-Go)
%        result/additional_analysis/included_trials/{prepro_root}/included_trials_group.csv
%          (group x trial type incl. Total: mean, sd, min, max)
%        result/additional_analysis/included_trials/{prepro_root}/included_trials_test.csv
%          (exp vs nov per trial type incl. Total: t-test and Mann-Whitney U test)
%        result/additional_analysis/included_trials/{prepro_root}/included_trials_box.{fig,png,tiff,svg}
%          box plot per group and trial type (Go, No-Go, Total), dots = participants

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
variant     = 'f30_avg_db';    % tfr1 setting
tt_names    = {'go', 'nogo'};
tt_labels   = {'Go', 'No-Go'};
sum_labels  = [tt_labels, {'Total'}]; % summary, tests and box plot
grp_order   = {'exp', 'nov'};
grp_labels  = {'Experienced', 'Novice'};

% figure style
font_size      = 18;                         % pt
box_fig_size   = [22, 13];                   % cm
fig_resolution = 500;                        % dpi
grp_colors     = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as the ERP figures)
box_width      = 0.3;                        % x units
grp_offset     = [-0.2, 0.2];                % exp, nov: x shift from the trial-type center
dot_jitter     = 0.08;                       % horizontal spread of the participant dots

tfr_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
res_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'included_trials', prepro_root);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% counts per participant and trial type
cnt = table();
for g = 1:numel(grp_order)
    for t = 1:numel(tt_names)
        S = load(fullfile(tfr_dir, [grp_order{g}, '_', tt_names{t}, '.mat']), 'n_trials', 'pnames');
        n = numel(S.pnames);
        cnt = [cnt; table(string(S.pnames(:)), repmat(string(grp_order{g}), n, 1), ...
                          repmat(string(tt_labels{t}), n, 1), S.n_trials(:), ...
                          'VariableNames', {'participant', 'group', 'trial_type', 'n_trials'})]; %#ok<AGROW>
    end
end

% Go + No-Go total per participant
for g = 1:numel(grp_order)
    go = cnt(cnt.group == grp_order{g} & cnt.trial_type == tt_labels{1}, :);
    ng = cnt(cnt.group == grp_order{g} & cnt.trial_type == tt_labels{2}, :);
    [ok, i_ng] = ismember(go.participant, ng.participant);
    if ~all(ok) || height(go) ~= height(ng)
        error('%s: participants of Go and No-Go differ', grp_order{g});
    end
    row = go;
    row.trial_type(:) = "Total";
    row.n_trials = go.n_trials + ng.n_trials(i_ng);
    cnt = [cnt; row]; %#ok<AGROW>
end
writetable(cnt, fullfile(res_dir, 'included_trials_participant.csv'));

%% summary per group and trial type (across participants)
summ = table();
for g = 1:numel(grp_order)
    for t = 1:numel(sum_labels)
        x = cnt.n_trials(cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t});
        summ = [summ; table(string(grp_order{g}), string(sum_labels{t}), numel(x), mean(x), std(x), min(x), max(x), ...
                            'VariableNames', {'group', 'trial_type', 'n_participants', 'mean', 'sd', ...
                                              'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(summ, fullfile(res_dir, 'included_trials_group.csv'));
disp(summ);

%% group comparison per trial type: t-test (Student), Mann-Whitney U test (ranksum)
test = table();
for t = 1:numel(sum_labels)
    x1 = cnt.n_trials(cnt.group == grp_order{1} & cnt.trial_type == sum_labels{t});
    x2 = cnt.n_trials(cnt.group == grp_order{2} & cnt.trial_type == sum_labels{t});
    [~, p_t, ~, st] = ttest2(x1, x2);
    d = (mean(x1) - mean(x2)) / sqrt(((numel(x1) - 1) * var(x1) + (numel(x2) - 1) * var(x2)) / (numel(x1) + numel(x2) - 2));
    [p_u, ~, su] = ranksum(x1, x2);
    u = su.ranksum - numel(x1) * (numel(x1) + 1) / 2; % U of the first group
    test = [test; table(string(sum_labels{t}), st.tstat, st.df, p_t, d, u, p_u, ...
                        'VariableNames', {'trial_type', 't', 'df', 'p_t', 'cohen_d', 'U', 'p_U'})]; %#ok<AGROW>
end
writetable(test, fullfile(res_dir, 'included_trials_test.csv'));
disp(test);

%% figure: box plot per group and trial type (dots = participants)
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, box_fig_size]);
ax = axes(fig);
hold(ax, 'on');
h_grp = gobjects(1, numel(grp_order));
for t = 1:numel(sum_labels)
    for g = 1:numel(grp_order)
        y = cnt.n_trials(cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t});
        h_grp(g) = draw_group_box(ax, t + grp_offset(g), y, grp_colors(g, :), box_width, dot_jitter);
    end
end
set(ax, 'XTick', 1:numel(sum_labels), 'XTickLabel', sum_labels, 'FontSize', font_size, 'Box', 'off', ...
        'XLim', [0.4, numel(sum_labels) + 0.6], 'YLim', [0, max(cnt.n_trials) * 1.1]);
xlabel(ax, 'Trial type');
ylabel(ax, 'Included trials (n)');
legend(ax, h_grp, grp_labels, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');

fname = fullfile(res_dir, 'included_trials_box');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);
