% data_loss2_ica_components: independent components removed in the ICA, per participant and group
% ICA is computed per block, so components are summarized per group only (not per trial type).
% Per participant: mean over the blocks of the number of removed components; classes are the top
% ICLabel class of each removed component.
% read : result/{prepro_root}/prepro4/iclabel_summary.csv (one row per block)
% save : result/additional_analysis/rejected_ica_components/{prepro_root}/ica_components_participant.csv (one row per participant)
%        result/additional_analysis/rejected_ica_components/{prepro_root}/ica_components_group.csv (per group: mean, sd, min, max)
%        result/additional_analysis/rejected_ica_components/{prepro_root}/ica_components.{fig,png,tiff,svg}
%          stacked bars per participant (mean removed components per block, by ICLabel class)
%        result/additional_analysis/rejected_ica_components/{prepro_root}/ica_components_box.{fig,png,tiff,svg}
%          box plot per group (5-block total per participant, all classes), dots = participants

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
classes     = {'Muscle', 'Eye', 'Heart', 'Line_Noise', 'Channel_Noise', 'Other', 'Brain'};
cls_labels  = {'Muscle', 'Eye', 'Heart', 'Line noise', 'Channel noise', 'Other', 'Brain'};
grp_order   = {'exp', 'nov'};
grp_labels  = {'Experienced', 'Novice'};

% figure style
font_size      = 18;       % pt
fig_size       = [34, 13]; % cm
fig_resolution = 500;      % dpi
box_fig_size   = [13, 13]; % cm, group box plot
dot_jitter     = 0.15;     % horizontal spread of the participant dots
grp_colors     = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as the ERP figures)
cls_colors     = [0.80 0.47 0.74; 0.00 0.45 0.70; 0.84 0.37 0.00; 0.94 0.89 0.26; ...
                  0.34 0.71 0.91; 0.60 0.60 0.60; 0.00 0.62 0.45]; % Okabe-Ito, same order as classes

summary = readtable(fullfile(prj_dir, 'result', prepro_root, 'prepro4', 'iclabel_summary.csv'), 'TextType', 'string');
res_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'rejected_ica_components', prepro_root);
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
summary.participant = extractBefore(summary.block, '-');
summary.n_manual    = summary.n_removed - summary.n_removed_rule;

%% per participant
part = table();
for g = 1:numel(grp_order)
    for j = 1:12
        pname = string([grp_order{g}, num2str(j)]);
        S = summary(summary.participant == pname, :);
        row = table(pname, string(grp_order{g}), height(S), S.n_comp(1), sum(S.n_removed), mean(S.n_removed), ...
                    min(S.n_removed), max(S.n_removed), mean(S.n_removed) / S.n_comp(1) * 100, ...
                    mean(S.n_removed_rule), mean(S.n_manual), ...
                    'VariableNames', {'participant', 'group', 'n_block', 'n_comp', 'removed_total', ...
                                      'removed_mean', 'removed_min', 'removed_max', 'removed_pct', ...
                                      'rule_mean', 'manual_mean'});
        for c = 1:numel(classes)
            row.([classes{c}, '_mean']) = mean(S.(['n_', classes{c}]));
        end
        part = [part; row]; %#ok<AGROW>
    end
end
writetable(part, fullfile(res_dir, 'ica_components_participant.csv'));

%% per group (across participants)
measures = [{'removed_mean', 'removed_pct', 'removed_total', 'rule_mean', 'manual_mean'}, ...
            strcat(classes, '_mean')];
grp = table();
for g = 1:numel(grp_order)
    P = part(part.group == grp_order{g}, :);
    for m = 1:numel(measures)
        x = P.(measures{m});
        grp = [grp; table(string(grp_order{g}), string(measures{m}), height(P), mean(x), std(x), min(x), max(x), ...
                          'VariableNames', {'group', 'measure', 'n_participants', 'mean', 'sd', 'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(grp, fullfile(res_dir, 'ica_components_group.csv'));
disp(grp);

%% figure: stacked bars per participant (by class)
vals = part{:, strcat(classes, '_mean')};
n_p  = height(part);

fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
ax = axes(fig);
hold(ax, 'on');
b = bar(ax, 1:n_p, vals, 'stacked', 'BarWidth', 0.8, 'EdgeColor', 'none');
for c = 1:numel(classes)
    b(c).FaceColor = cls_colors(c, :);
end
y_top = max(sum(vals, 2)) * 1.15;
n_exp = sum(part.group == grp_order{1});
xline(ax, n_exp + 0.5, 'k:', 'LineWidth', 1.5, 'HandleVisibility', 'off');
for g = 1:numel(grp_order)
    idx = find(part.group == grp_order{g});
    text(ax, mean(idx), y_top, grp_labels{g}, 'HorizontalAlignment', 'center', 'VerticalAlignment', 'top', ...
         'FontSize', font_size);
end
set(ax, 'XTick', 1:n_p, 'XTickLabel', part.participant, 'XTickLabelRotation', 45, 'FontSize', font_size, ...
        'Box', 'off', 'XLim', [0.3, n_p + 0.7], 'YLim', [0, y_top]);
xlabel(ax, 'Participant');
ylabel(ax, 'Removed components (n)'); % mean per block
legend(ax, b, cls_labels, 'Location', 'eastoutside', 'Box', 'off');

fname = fullfile(res_dir, 'ica_components');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);

%% figure: removed components per group, box over participants (5-block total, no class breakdown)
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, box_fig_size]);
ax = axes(fig);
hold(ax, 'on');
for g = 1:numel(grp_order)
    draw_group_box(ax, g, part.removed_total(part.group == grp_order{g}), grp_colors(g, :), 0.5, dot_jitter);
end
set(ax, 'XTick', 1:numel(grp_order), 'XTickLabel', grp_labels, 'FontSize', font_size, 'Box', 'off', ...
        'XLim', [0.4, numel(grp_order) + 0.6], 'YLim', [0, max(part.removed_total) * 1.1]);
xlabel(ax, 'Group');
ylabel(ax, 'Removed components (n)'); % total of the 5 blocks

fname = fullfile(res_dir, 'ica_components_box');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);
