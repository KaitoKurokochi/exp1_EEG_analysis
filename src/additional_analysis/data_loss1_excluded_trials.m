% data_loss1_excluded_trials: trials without EEG recording, per participant, group and trial type
% Excluded trials = planned trials (5 blocks x 90: Go 270, No-Go 180) - trials in the EEG recording.
% Incorrect responses are not counted here.
% read : result/preprocessing/prepro0/trial_info.mat (trial_info)
% save : result/additional_analysis/excluded_trials/excluded_trials_participant.csv (one row per participant x trial type; Total = Go + No-Go)
%        result/additional_analysis/excluded_trials/excluded_trials_group.csv (group x trial type incl. Total: mean, sd, min, max)
%        result/additional_analysis/excluded_trials/excluded_trials.{fig,png,tiff,svg}
%          stacked bars per participant (Go and No-Go), colored by group
%        result/additional_analysis/excluded_trials/excluded_trials_box.{fig,png,tiff,svg}
%          box plot per group and trial type (Go, No-Go, Total), dots = participants

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
n_planned  = struct('go', 270, 'nogo', 180); % planned trials per participant
tt_names   = {'go', 'nogo'};
tt_labels  = {'Go', 'No-Go'};
sum_labels = [tt_labels, {'Total'}]; % summary and box plot
grp_order  = {'exp', 'nov'};
grp_labels = {'Experienced', 'Novice'};

% figure style
font_size      = 18;                         % pt
fig_size       = [34, 13];                   % cm
fig_resolution = 500;                        % dpi
grp_colors     = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as the ERP figures)
nogo_tint      = 0.55;                       % No-Go: group color mixed with white
box_fig_size   = [22, 13];                   % cm, box plot
box_width      = 0.3;                        % x units
grp_offset     = [-0.2, 0.2];                % exp, nov: x shift from the trial-type center
dot_jitter     = 0.08;                       % horizontal spread of the participant dots

load(fullfile(prj_dir, 'result', 'preprocessing', 'prepro0', 'trial_info.mat'), 'trial_info');
res_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'excluded_trials');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% counts per participant and trial type
cnt = table();
for g = 1:numel(grp_order)
    for j = 1:12
        pname = [grp_order{g}, num2str(j)];
        T = trial_info(trial_info.participant == pname, :);
        for t = 1:numel(tt_names)
            n_rec = sum(T.go == strcmp(tt_names{t}, 'go'));
            n_exc = n_planned.(tt_names{t}) - n_rec;
            cnt = [cnt; table(string(pname), string(grp_order{g}), string(tt_labels{t}), ...
                              n_planned.(tt_names{t}), n_rec, n_exc, n_exc / n_planned.(tt_names{t}) * 100, ...
                              'VariableNames', {'participant', 'group', 'trial_type', 'n_planned', ...
                                                'n_recorded', 'n_excluded', 'pct_excluded'})]; %#ok<AGROW>
        end
    end
end

% Go + No-Go total per participant
for k = 1:2:height(cnt)
    R = cnt(k:k + 1, :);
    row = R(1, :);
    row.trial_type = "Total";
    row{1, {'n_planned', 'n_recorded', 'n_excluded'}} = sum(R{:, {'n_planned', 'n_recorded', 'n_excluded'}}, 1);
    row.pct_excluded = row.n_excluded / row.n_planned * 100;
    cnt = [cnt; row]; %#ok<AGROW>
end
[~, i_p] = ismember(cnt.participant, unique(cnt.participant, 'stable'));
[~, i_t] = ismember(cnt.trial_type, sum_labels);
[~, ord] = sortrows([i_p, i_t]);
cnt = cnt(ord, :);
writetable(cnt, fullfile(res_dir, 'excluded_trials_participant.csv'));

%% summary per group and trial type (across participants)
summ = table();
for g = 1:numel(grp_order)
    for t = 1:numel(sum_labels)
        sel = cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t};
        x = cnt.n_excluded(sel);
        p = cnt.pct_excluded(sel);
        summ = [summ; table(string(grp_order{g}), string(sum_labels{t}), numel(x), ...
                            mean(x), std(x), min(x), max(x), mean(p), std(p), min(p), max(p), ...
                            'VariableNames', {'group', 'trial_type', 'n_participants', 'mean', 'sd', 'min', ...
                                              'max', 'pct_mean', 'pct_sd', 'pct_min', 'pct_max'})]; %#ok<AGROW>
    end
end
writetable(summ, fullfile(res_dir, 'excluded_trials_group.csv'));
disp(summ);

%% figure: stacked bars per participant
pnames = unique(cnt.participant, 'stable');
vals = zeros(numel(pnames), numel(tt_labels));
for t = 1:numel(tt_labels)
    sel = cnt.trial_type == tt_labels{t};
    vals(:, t) = cnt.n_excluded(sel);
end

fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
ax = axes(fig);
hold(ax, 'on');
h_leg = gobjects(1, numel(grp_order) * numel(tt_labels));
leg_text = cell(1, numel(h_leg));
for g = 1:numel(grp_order)
    idx = find(startsWith(pnames, grp_order{g}));
    b = bar(ax, idx, vals(idx, :), 'stacked', 'BarWidth', 0.8, 'EdgeColor', 'none');
    b(1).FaceColor = grp_colors(g, :);
    b(2).FaceColor = grp_colors(g, :) + (1 - grp_colors(g, :)) * nogo_tint;
    for t = 1:numel(tt_labels)
        h_leg((g - 1) * numel(tt_labels) + t) = b(t);
        leg_text{(g - 1) * numel(tt_labels) + t} = [grp_labels{g}, ', ', tt_labels{t}];
    end
end
set(ax, 'XTick', 1:numel(pnames), 'XTickLabel', pnames, 'XTickLabelRotation', 45, 'FontSize', font_size, ...
        'Box', 'off', 'XLim', [0.3, numel(pnames) + 0.7]);
xlabel(ax, 'Participant');
ylabel(ax, 'Excluded trials (n)');
legend(ax, h_leg, leg_text, 'Location', 'northwest', 'Box', 'off');

fname = fullfile(res_dir, 'excluded_trials');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);

%% figure: box plot per group and trial type (dots = participants)
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, box_fig_size]);
ax = axes(fig);
hold(ax, 'on');
h_grp = gobjects(1, numel(grp_order));
for t = 1:numel(sum_labels)
    for g = 1:numel(grp_order)
        y = cnt.n_excluded(cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t});
        h_grp(g) = draw_group_box(ax, t + grp_offset(g), y, grp_colors(g, :), box_width, dot_jitter);
    end
end
set(ax, 'XTick', 1:numel(sum_labels), 'XTickLabel', sum_labels, 'FontSize', font_size, 'Box', 'off', ...
        'XLim', [0.4, numel(sum_labels) + 0.6], 'YLim', [0, max(cnt.n_excluded) * 1.1 + 1]);
xlabel(ax, 'Trial type');
ylabel(ax, 'Excluded trials (n)');
legend(ax, h_grp, grp_labels, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');

fname = fullfile(res_dir, 'excluded_trials_box');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);
