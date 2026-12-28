% sa_baseline3_participant_alpha: mean alpha power (dB) of each participant for each dB baseline (sensitivity analysis #6)
% Alpha points and 0 to 500 ms are averaged, over all channels and over the channels of the significant
% positive cluster of the main baseline (-100 to 0 ms) of each condition.
% read : result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{bl_name}/{group}_{condition}.mat (sa_baseline1_tfr)
%        result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/{main_bl}/stat_{condition}.mat (sa_baseline2_cbpt)
% save : result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/participant_alpha/participant_alpha.csv
%          one row per baseline x condition x participant
%        result/sensitivity_analysis/{prepro_root}/baseline/{bl_set}/participant_alpha/alpha_{condition}_{all|cluster}.png
%          dots: participants; horizontal lines: group means

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % main analysis (63 ch ICA)
bl_set      = 'pre_s1';        % 'position', 'length' or 'pre_s1' (as in sa_baseline1_tfr)
main_bl     = 'w100_0';        % baseline of the main analysis (cluster channels)
band_alpha  = [7, 13];         % Hz, alpha band (5 frequency points)
avg_win     = [0.0, 0.5];      % s

res_root = fullfile(prj_dir, 'result', 'sensitivity_analysis', prepro_root, 'baseline', bl_set);
out_dir  = fullfile(res_root, 'participant_alpha');
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end
bl_list  = dir(fullfile(res_root, 'w*'));
bl_names = {bl_list([bl_list.isdir]).name};
bl_ms    = cell2mat(cellfun(@(x) sscanf(x, 'w%d_%d')', bl_names, 'UniformOutput', false)'); % ms before 0
[~, order] = sortrows(bl_ms, [2, 1]); % from the latest window to the earliest
bl_names = bl_names(order);
bl_ms    = bl_ms(order, :);

%% mean alpha power of each participant
rows = {};
for ci = 1:length(conditions)
    loaded = load(fullfile(res_root, main_bl, ['stat_', conditions{ci}, '.mat']), 'stat');
    mask = reshape(loaded.stat.mask, numel(loaded.stat.label), []);
    clus_chan = loaded.stat.label(any(mask, 2));
    for b = 1:numel(bl_names)
        for g = {'exp', 'nov'}
            d = load(fullfile(res_root, bl_names{b}, [g{1}, '_', conditions{ci}, '.mat']), 'freq', 'pnames');
            for j = 1:numel(d.freq)
                fq = d.freq{j};
                f_idx = fq.freq >= band_alpha(1) & fq.freq <= band_alpha(2);
                t_idx = fq.time >= avg_win(1) - 1e-6 & fq.time <= avg_win(2) + 1e-6;
                c_idx = ismember(fq.label, clus_chan);
                pow = fq.powspctrm(:, f_idx, t_idx); % channel x freq x time (dB)
                rows(end+1, :) = {bl_names{b}, -bl_ms(b, 1), -bl_ms(b, 2), conditions{ci}, g{1}, d.pnames{j}, ...
                    mean(pow, 'all', 'omitnan'), mean(pow(c_idx, :, :), 'all', 'omitnan'), numel(clus_chan)}; %#ok<SAGROW>
            end
        end
    end
end
alpha_table = cell2table(rows, 'VariableNames', {'baseline', 'bl_start_ms', 'bl_end_ms', 'condition', 'group', ...
    'participant', 'alpha_all_db', 'alpha_cluster_db', 'n_cluster_channels'});
writetable(alpha_table, fullfile(out_dir, 'participant_alpha.csv'));

%% figure: mean alpha power of each participant for each baseline
% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 500; % dpi
plot_groups = {'exp', 'nov'};
group_colors = [0.00 0.45 0.74; 0.85 0.33 0.10]; % exp, nov (same as erp2_cbpt)
group_names = {'Experienced', 'Novice'};
cond_names = {'Go', 'No-Go'};
x_offset = [-0.18, 0.18]; % horizontal shift of the groups
jitter = 0.06; % horizontal jitter of the dots
dot_size = 30;
mean_w = 0.14; % half width of the group mean lines
measures = {'alpha_all_db', 'alpha_cluster_db'};
measure_names = {'all', 'cluster'};
measure_titles = {'all channels', 'cluster channels of the main baseline'};
bl_labels = arrayfun(@(i) sprintf('%d to %d', -bl_ms(i, 1), -bl_ms(i, 2)), 1:numel(bl_names), 'UniformOutput', false);
rng(1); % same jitter in every run

for ci = 1:length(conditions)
    for mi = 1:numel(measures)
        fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);
        ax = axes(fig);
        hold(ax, 'on');
        h_grp = gobjects(1, numel(plot_groups));
        for b = 1:numel(bl_names)
            for gi = 1:numel(plot_groups)
                sel = strcmp(alpha_table.baseline, bl_names{b}) & strcmp(alpha_table.condition, conditions{ci}) ...
                      & strcmp(alpha_table.group, plot_groups{gi});
                y = alpha_table.(measures{mi})(sel);
                x = b + x_offset(gi) + jitter * (rand(size(y)) - 0.5) * 2;
                h_grp(gi) = scatter(ax, x, y, dot_size, group_colors(gi, :), 'filled', 'MarkerFaceAlpha', 0.6);
                plot(ax, b + x_offset(gi) + [-mean_w, mean_w], mean(y) * [1, 1], 'Color', group_colors(gi, :), ...
                     'LineWidth', 3, 'HandleVisibility', 'off');
            end
        end
        yline(ax, 0, 'Color', [0.6 0.6 0.6], 'HandleVisibility', 'off');
        xlim(ax, [0.5, numel(bl_names) + 0.5]);
        set(ax, 'XTick', 1:numel(bl_names), 'XTickLabel', bl_labels, 'FontSize', font_size);
        xtickangle(ax, 30);
        xlabel(ax, 'Baseline (ms)');
        ylabel(ax, 'Alpha power (dB)');
        title(ax, sprintf('%s, %s (0 to 500 ms)', cond_names{ci}, measure_titles{mi}));
        legend(ax, h_grp, group_names, 'Location', 'northeast', 'Box', 'off');
        exportgraphics(fig, fullfile(out_dir, ['alpha_', conditions{ci}, '_', measure_names{mi}, '.png']), ...
                       'Resolution', fig_resolution);
        close(fig);
    end
end
disp(groupsummary(alpha_table, {'baseline', 'condition', 'group'}, 'mean', {'alpha_all_db', 'alpha_cluster_db'}));
