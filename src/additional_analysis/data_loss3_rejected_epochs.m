% data_loss3_rejected_epochs: epochs rejected as artifacts (prepro7), per participant, group and trial type
% Rejected epochs are counted among the recorded trials and among the correct trials (used in the
% ERP and TFR analyses). Retained = correct and not rejected.
% read : result/{prepro_root}/prepro7/{pname}_reject.mat (reject: block, trial, rejected)
%        result/preprocessing/prepro0/trial_info.mat (trial_info)
% save : result/additional_analysis/rejected_epochs/{prepro_root}/rejected_epochs_participant.csv
%          (one row per participant x trial type; Total = Go + No-Go)
%        result/additional_analysis/rejected_epochs/{prepro_root}/rejected_epochs_group.csv
%          (group x trial type incl. Total: mean, sd, min, max)
%        result/additional_analysis/rejected_epochs/{prepro_root}/rejected_epochs.{fig,png,tiff,svg}
%          stacked bars per participant (Go and No-Go), colored by group
%        result/additional_analysis/rejected_epochs/{prepro_root}/rejected_epochs_box.{fig,png,tiff,svg}
%          box plot per group and trial type (Go, No-Go, Total), dots = participants

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
tt_labels   = {'Go', 'No-Go'};
sum_labels  = [tt_labels, {'Total'}]; % summary and box plot
grp_order   = {'exp', 'nov'};
grp_labels  = {'Experienced', 'Novice'};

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
rej_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
res_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'rejected_epochs', prepro_root);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% counts per participant and trial type
cnt = table();
for g = 1:numel(grp_order)
    for j = 1:12
        pname = [grp_order{g}, num2str(j)];
        load(fullfile(rej_dir, [pname, '_reject.mat']), 'reject');
        T = trial_info(trial_info.participant == pname, {'block', 'trial', 'go', 'correct'});
        T = innerjoin(T, reject(:, {'block', 'trial', 'rejected'}), 'Keys', {'block', 'trial'});
        if height(T) ~= height(reject)
            error('%s: trials of prepro7 and trial_info do not match', pname);
        end
        for t = 1:numel(tt_labels)
            S = T(logical(T.go) == (t == 1), :);
            ok = logical(S.correct);
            n_rej   = sum(S.rejected);
            n_rej_c = sum(S.rejected & ok);
            cnt = [cnt; table(string(pname), string(grp_order{g}), string(tt_labels{t}), height(S), n_rej, ...
                              n_rej / height(S) * 100, sum(ok), n_rej_c, n_rej_c / sum(ok) * 100, sum(ok) - n_rej_c, ...
                              'VariableNames', {'participant', 'group', 'trial_type', 'n_recorded', 'n_rejected', ...
                                                'pct_rejected', 'n_correct', 'n_rejected_correct', ...
                                                'pct_rejected_correct', 'n_retained'})]; %#ok<AGROW>
        end
        clear reject;
    end
end

% Go + No-Go total per participant
for k = 1:2:height(cnt)
    R = cnt(k:k + 1, :);
    row = R(1, :);
    row.trial_type = "Total";
    row{1, {'n_recorded', 'n_rejected', 'n_correct', 'n_rejected_correct', 'n_retained'}} = ...
        sum(R{:, {'n_recorded', 'n_rejected', 'n_correct', 'n_rejected_correct', 'n_retained'}}, 1);
    row.pct_rejected         = row.n_rejected / row.n_recorded * 100;
    row.pct_rejected_correct = row.n_rejected_correct / row.n_correct * 100;
    cnt = [cnt; row]; %#ok<AGROW>
end
[~, i_p] = ismember(cnt.participant, unique(cnt.participant, 'stable'));
[~, i_t] = ismember(cnt.trial_type, sum_labels);
[~, ord] = sortrows([i_p, i_t]);
cnt = cnt(ord, :);
writetable(cnt, fullfile(res_dir, 'rejected_epochs_participant.csv'));

%% summary per group and trial type (across participants)
measures = {'n_rejected', 'pct_rejected', 'n_rejected_correct', 'pct_rejected_correct', 'n_retained'};
summ = table();
for g = 1:numel(grp_order)
    for t = 1:numel(sum_labels)
        sel = cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t};
        for m = 1:numel(measures)
            x = cnt.(measures{m})(sel);
            summ = [summ; table(string(grp_order{g}), string(sum_labels{t}), string(measures{m}), numel(x), ...
                                mean(x), std(x), min(x), max(x), ...
                                'VariableNames', {'group', 'trial_type', 'measure', 'n_participants', ...
                                                  'mean', 'sd', 'min', 'max'})]; %#ok<AGROW>
        end
    end
end
writetable(summ, fullfile(res_dir, 'rejected_epochs_group.csv'));
disp(summ);

%% figure: stacked bars per participant (rejected among the recorded trials)
pnames = unique(cnt.participant, 'stable');
vals = zeros(numel(pnames), numel(tt_labels));
for t = 1:numel(tt_labels)
    vals(:, t) = cnt.n_rejected(cnt.trial_type == tt_labels{t});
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
        'Box', 'off', 'XLim', [0.3, numel(pnames) + 0.7], 'YLim', [0, max(sum(vals, 2)) * 1.1]);
xlabel(ax, 'Participant');
ylabel(ax, 'Rejected epochs (n)');
legend(ax, h_leg, leg_text, 'Location', 'northoutside', 'Orientation', 'horizontal', 'NumColumns', 2, 'Box', 'off');

fname = fullfile(res_dir, 'rejected_epochs');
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
        y = cnt.n_rejected(cnt.group == grp_order{g} & cnt.trial_type == sum_labels{t});
        h_grp(g) = draw_group_box(ax, t + grp_offset(g), y, grp_colors(g, :), box_width, dot_jitter);
    end
end
set(ax, 'XTick', 1:numel(sum_labels), 'XTickLabel', sum_labels, 'FontSize', font_size, 'Box', 'off', ...
        'XLim', [0.4, numel(sum_labels) + 0.6], 'YLim', [0, max(cnt.n_rejected) * 1.1 + 1]);
xlabel(ax, 'Trial type');
ylabel(ax, 'Rejected epochs (n)');
legend(ax, h_grp, grp_labels, 'Location', 'northoutside', 'Orientation', 'horizontal', 'Box', 'off');

fname = fullfile(res_dir, 'rejected_epochs_box');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);
