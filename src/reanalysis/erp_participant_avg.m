% erp_participant_avg: average ERP of each participant and condition (correct trials only)
% the cluster-based permutation test of ERP uses these participant averages
% (one waveform per participant and condition) as the unit of observation
% read data as below
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}.mat: epoched data (-1 to 1 s) after ICA, 5 blocks per participant
% processing
% 1. select correct trials of the condition in each block (Go = 1, 4; No-Go = 2, 3)
% 2. append the trials of the 5 blocks
% 3. average all trials of the participant (ft_timelockanalysis)
% saves as below
% - result/reanalysis/1_erp_participant/{group}_{condition}.mat
%   erp: 1 x n_participants cell, ft_timelockanalysis output (avg, var, dof, time, label) of each participant
%   n_trials: 1 x n_participants, number of trials averaged
%   pnames: 1 x n_participants cell, participant names
% check (second section)
% - waveform of each participant: Go and No-Go overlaid in one graph per participant x channel (mean +- SD over trials)
% - result/reanalysis/1_erp_participant/erp_check/{pname}/{channel}.png

%% config
src_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'main');
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
addpath(src_dir);
config;
warning(w);

data_dir = fullfile(prj_dir, 'result', 'reanalysis', '0_after_ica', 'data_ica');
res_dir = fullfile(prj_dir, 'result', 'reanalysis', '1_erp_participant');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

n_participants = 12;
n_blocks = 5;

% trialinfo(:, 1) of the correct trials (positive = correct, negative = incorrect, NaN = no signal)
correct_codes.go = [1, 4];
correct_codes.nogo = [2, 3];

%% average ERP of each participant and condition
for i = 1:length(groups)
    for ci = 1:length(conditions)
        erp = cell(1, n_participants);
        n_trials = zeros(1, n_participants);
        pnames = cell(1, n_participants);

        for j = 1:n_participants
            pnames{j} = [groups{i}, num2str(j)];
            block_data = cell(1, n_blocks);

            for k = 1:n_blocks
                loaded = load(fullfile(data_dir, [pnames{j}, '-', num2str(k), '.mat']), 'data'); % include data
                data = loaded.data;

                % select correct trials of the condition
                is_correct = ismember(data.trialinfo(:, 1), correct_codes.(conditions{ci}));
                cfg_sel = [];
                cfg_sel.trials = find(is_correct);
                block_data{k} = ft_selectdata(cfg_sel, data);
            end

            % append the 5 blocks
            cfg_app = [];
            data_all = ft_appenddata(cfg_app, block_data{:});
            n_trials(j) = length(data_all.trial);

            % average all trials of the participant
            cfg_avg = [];
            cfg_avg.keeptrials = 'no';
            erp{j} = ft_timelockanalysis(cfg_avg, data_all);

            fprintf('%s %s: %d trials\n', pnames{j}, conditions{ci}, n_trials(j));
        end

        save(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'erp', 'n_trials', 'pnames', '-v7.3');
    end
end

%% check: ERP waveform of each participant (Go and No-Go overlaid, mean +- SD over trials)
check_dir = fullfile(res_dir, 'erp_check');
erp_tmin = -1; % s
erp_tmax = 1;  % s

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 150; % dpi
cond_colors = [0.00 0.45 0.74; 0.85 0.33 0.10]; % go, nogo
cond_names = {'Go', 'No-Go'};
band_alpha = 0.15;
line_width = 1.5;

for i = 1:length(groups)
    % load the participant averages of both conditions
    erp_cond = cell(1, length(conditions));
    n_trials_cond = cell(1, length(conditions));
    for ci = 1:length(conditions)
        loaded = load(fullfile(res_dir, [groups{i}, '_', conditions{ci}, '.mat']), 'erp', 'n_trials', 'pnames');
        erp_cond{ci} = loaded.erp;
        n_trials_cond{ci} = loaded.n_trials;
        pnames = loaded.pnames;
    end
    labels = erp_cond{1}{1}.label;

    for j = 1:n_participants
        out_dir = fullfile(check_dir, pnames{j});
        if ~exist(out_dir, 'dir')
            mkdir(out_dir);
        end

        % y-limits: mean +- SD of both conditions of this participant, for each channel
        y_min = inf(numel(labels), 1);
        y_max = -inf(numel(labels), 1);
        for ci = 1:length(conditions)
            m = erp_cond{ci}{j}.avg;
            sd = sqrt(erp_cond{ci}{j}.var);
            y_min = min(y_min, min(m - sd, [], 2));
            y_max = max(y_max, max(m + sd, [], 2));
        end

        for c = 1:numel(labels)
            fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

            % mean waveform of each condition
            cfg_plot = [];
            cfg_plot.channel = labels{c};
            cfg_plot.xlim = [erp_tmin, erp_tmax];
            cfg_plot.ylim = [y_min(c), y_max(c)];
            cfg_plot.linecolor = cond_colors;
            cfg_plot.linewidth = line_width;
            cfg_plot.figure = fig;
            cfg_plot.interactive = 'no';
            ft_singleplotER(cfg_plot, erp_cond{1}{j}, erp_cond{2}{j});

            % SD band and legend
            ax = gca;
            hold(ax, 'on');
            h = gobjects(1, length(conditions));
            legend_text = cell(1, length(conditions));
            for ci = 1:length(conditions)
                tl = erp_cond{ci}{j};
                m = tl.avg(c, :);
                sd = sqrt(tl.var(c, :));
                fill(ax, [tl.time, fliplr(tl.time)], [m + sd, fliplr(m - sd)], cond_colors(ci, :), ...
                    'FaceAlpha', band_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
                h(ci) = plot(ax, NaN, NaN, 'Color', cond_colors(ci, :), 'LineWidth', line_width);
                legend_text{ci} = sprintf('%s (n = %d)', cond_names{ci}, n_trials_cond{ci}(j));
            end
            xline(ax, 0, 'k--', 'HandleVisibility', 'off');
            legend(ax, h, legend_text, 'Location', 'eastoutside');
            xlabel(ax, 'Time (s)');
            ylabel(ax, 'Amplitude (\muV)');
            title(ax, [pnames{j}, ' ', labels{c}]);
            set(ax, 'FontSize', font_size);

            exportgraphics(fig, fullfile(out_dir, [labels{c}, '.png']), 'Resolution', fig_resolution);
            close(fig);
        end
        disp(['--- ', pnames{j}, ': figures saved ---']);
    end
end
