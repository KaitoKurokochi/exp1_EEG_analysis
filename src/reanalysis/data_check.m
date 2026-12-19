% data_check: check the data after ICA (result/reanalysis/0_after_ica)
% read data as below
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}.mat: epoched data (-1 to 1 s) after ICA
% checks
% 1. all files exist (groups x 12 participants x 5 blocks)
% 2. epoch definition (time range, sampling rate, number of channels, NaN)
% 3. channel labels (same names and order in all files)
% 4. averaged waveform of all trials (mean +- SD), 5 blocks overlaid in one graph per participant x channel
% 5. removed ICA components (tables per block, per participant and per group, bar graph per group)
% 6. classes (ICLabel) and variance of the removed ICA components (tables per block, per participant and per group, bar graph per group)
% 7. number of trials: recorded (after recording problems), rejected (noisy trials) and remained, by Go / No-Go and correct / incorrect
%    (tables per block, per participant and per group, bar graphs per group and condition)
% read data as below (check 5)
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}_ica_result.mat: ICA result (number of components)
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}_artifact_ICs.mat: removed components
% - result/reanalysis/0_after_ica/data_ica/{pname}-{i}.mat: remained trials (check 7)
% - result/trialinfo/{group}.mat: trialinfo after prepro1, recorded trials (check 7)
% saves as below
% - result/reanalysis/0_after_ica/averaged_wave_form/{pname}/{channel}.png
% - result/reanalysis/0_after_ica/ica_check/: ica_counts.csv, ica_removed_per_participant.csv,
%   ica_removed_per_group.csv, ica_removed_by_group.{fig,png,tiff,svg},
%   ica_class_per_block.csv, ica_class_per_participant.csv, ica_class_per_group.csv,
%   ica_variance_by_group.{fig,png,tiff,svg}
% - result/reanalysis/0_after_ica/trial_check/: trial_per_block.csv, trial_per_participant.csv,
%   trial_per_group.csv, recorded_{go,nogo}.{fig,png,tiff,svg}, remained_correct_{go,nogo}.{fig,png,tiff,svg}

%% config
src_dir = fullfile(fileparts(mfilename('fullpath')), '..', 'main');
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
addpath(src_dir);
config;
warning(w);

data_dir = fullfile(prj_dir, 'result', 'reanalysis', '0_after_ica', 'data_ica');

n_participants = 12;
n_blocks = 5;
exp_tmin = -1; % s
exp_tmax = 1;  % s
exp_fsample = 256; % Hz
time_tol = 1e-4; % s

%% check data info
ref_label = [];
missing = {};
bad_epoch = {};
bad_label = {};
n_found = 0;

for i = 1:length(groups)
    for j = 1:n_participants
        for k = 1:n_blocks
            id = [groups{i}, num2str(j), '-', num2str(k)];

            % 1. file exists
            fname = fullfile(data_dir, [id, '.mat']);
            if ~exist(fname, 'file')
                missing{end+1} = id; %#ok<SAGROW>
                continue;
            end
            n_found = n_found + 1;

            disp(['--- id: ', id, ', start processing ---']);
            load(fname); % include data

            % 2. epoch definition
            tmin = min(cellfun(@(t) t(1), data.time));
            tmax = max(cellfun(@(t) t(end), data.time));
            n_chan = unique(cellfun(@(x) size(x, 1), data.trial));
            n_time = unique(cellfun(@(x) size(x, 2), data.trial));
            has_nan = any(cellfun(@(x) any(isnan(x(:))), data.trial));
            ok_epoch = abs(tmin - exp_tmin) < time_tol && abs(tmax - exp_tmax) < time_tol ...
                       && data.fsample == exp_fsample && isscalar(n_chan) && isscalar(n_time) ...
                       && n_chan == numel(data.label) && ~has_nan;
            if ~ok_epoch
                bad_epoch{end+1} = id; %#ok<SAGROW>
                fprintf('  epoch NG: time %.2f to %.2f s, fs %d Hz, chan %s, samples %s, NaN %d\n', ...
                    tmin, tmax, data.fsample, mat2str(n_chan), mat2str(n_time), has_nan);
            end

            % 3. channel labels
            if isempty(ref_label)
                ref_label = data.label;
                ref_id = id;
            end
            if ~isequal(data.label, ref_label)
                bad_label{end+1} = id; %#ok<SAGROW>
            end
        end
    end
end

% result
n_expected = length(groups) * n_participants * n_blocks;
disp('=== result ===');
fprintf('1. files: %d / %d found, missing: %s\n', n_found, n_expected, strjoin(missing, ', '));
fprintf('2. epoch: NG %d (%s)\n', numel(bad_epoch), strjoin(bad_epoch, ', '));
fprintf('3. labels: %d channels (reference %s), different from reference: %d (%s)\n', ...
    numel(ref_label), ref_id, numel(bad_label), strjoin(bad_label, ', '));

%% averaged waveform
res_dir = fullfile(prj_dir, 'result', 'reanalysis', '0_after_ica', 'averaged_wave_form');

% figure style (defined here and used below)
font_size = 18; % pt
fig_size = [34, 13]; % cm
fig_resolution = 150; % dpi
block_colors = lines(n_blocks);
band_alpha = 0.15;
line_width = 1.5;

pnames = {};
for i = 1:length(groups)
    for j = 1:n_participants
        pnames{end+1} = [groups{i}, num2str(j)]; %#ok<SAGROW>
    end
end
n_p = numel(pnames);

% mean and variance over trials of each block
timelock = cell(n_p, n_blocks);
n_trl = zeros(n_p, n_blocks);
for p = 1:n_p
    for k = 1:n_blocks
        id = [pnames{p}, '-', num2str(k)];
        fname = fullfile(data_dir, [id, '.mat']);
        if ~exist(fname, 'file')
            continue;
        end

        disp(['--- id: ', id, ', start processing ---']);
        load(fname); % include data

        cfg = [];
        cfg.keeptrials = 'no'; % avg and var over all trials
        timelock{p, k} = ft_timelockanalysis(cfg, data);
        n_trl(p, k) = numel(data.trial);
    end
end

labels = timelock{find(n_trl > 0, 1)}.label;

% figures: 5 blocks overlaid, mean (line) and SD (band)
for p = 1:n_p
    out_dir = fullfile(res_dir, pnames{p});
    if ~exist(out_dir, 'dir')
        mkdir(out_dir);
    end
    blocks = find(n_trl(p, :) > 0);

    % y-limits: mean +- SD of the blocks of this participant, for each channel
    y_min = inf(numel(labels), 1);
    y_max = -inf(numel(labels), 1);
    for k = blocks
        m = timelock{p, k}.avg;
        s = sqrt(timelock{p, k}.var);
        y_min = min(y_min, min(m - s, [], 2));
        y_max = max(y_max, max(m + s, [], 2));
    end

    for c = 1:numel(labels)
        fname = fullfile(out_dir, [labels{c}, '.png']);

        fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, fig_size]);

        % mean waveform of each block
        cfg = [];
        cfg.channel = labels{c};
        cfg.xlim = [exp_tmin, exp_tmax];
        cfg.ylim = [y_min(c), y_max(c)];
        cfg.linecolor = block_colors(blocks, :);
        cfg.linewidth = line_width;
        cfg.figure = fig;
        cfg.interactive = 'no';
        ft_singleplotER(cfg, timelock{p, blocks});

        % SD band and legend
        ax = gca;
        hold(ax, 'on');
        h = gobjects(1, numel(blocks));
        legend_text = cell(1, numel(blocks));
        for b = 1:numel(blocks)
            k = blocks(b);
            tl = timelock{p, k};
            m = tl.avg(c, :);
            s = sqrt(tl.var(c, :));
            fill(ax, [tl.time, fliplr(tl.time)], [m + s, fliplr(m - s)], block_colors(k, :), ...
                'FaceAlpha', band_alpha, 'EdgeColor', 'none', 'HandleVisibility', 'off');
            h(b) = plot(ax, NaN, NaN, 'Color', block_colors(k, :), 'LineWidth', line_width);
            legend_text{b} = sprintf('Block %d (n = %d)', k, n_trl(p, k));
        end
        xline(ax, 0, 'k--', 'HandleVisibility', 'off');
        legend(ax, h, legend_text, 'Location', 'eastoutside');
        xlabel(ax, 'Time (s)');
        ylabel(ax, 'Amplitude (\muV)');
        title(ax, [pnames{p}, ' ', labels{c}]);
        set(ax, 'FontSize', font_size);

        exportgraphics(fig, fname, 'Resolution', fig_resolution);
        close(fig);
    end
    disp(['--- ', pnames{p}, ': figures saved ---']);
end

%% ICA check: collect the number of removed components
in_dir = fullfile(prj_dir, 'result', 'reanalysis', '0_after_ica');
ica_dir = fullfile(in_dir, 'ica_check');
if ~exist(ica_dir, 'dir')
    mkdir(ica_dir);
end

group_names = replace(groups, {'nov', 'exp'}, {'Novice', 'Experienced'}); % axis labels

% per block
counts = table();
for i = 1:length(groups)
    for j = 1:n_participants
        for k = 1:n_blocks
            pname = [groups{i}, num2str(j)];
            id = [pname, '-', num2str(k)];
            ica_fname = fullfile(data_dir, [id, '_ica_result.mat']);
            art_fname = fullfile(data_dir, [id, '_artifact_ICs.mat']);
            if ~exist(ica_fname, 'file') || ~exist(art_fname, 'file')
                continue;
            end

            disp(['--- id: ', id, ', start processing ---']);
            ica = load(ica_fname, 'ica_result');
            art = load(art_fname, 'artifact_ICs');

            row = table({pname}, groups(i), k, size(ica.ica_result.icaweights, 1), numel(art.artifact_ICs), ...
                'VariableNames', {'participant', 'group', 'block', 'n_components', 'n_removed'});
            counts = [counts; row]; %#ok<AGROW>
        end
    end
end
writetable(counts, fullfile(ica_dir, 'ica_counts.csv'));

% per participant: removed components of each block and the total
block_names = arrayfun(@(k) ['block', num2str(k)], 1:n_blocks, 'UniformOutput', false);
per_participant = table();
for i = 1:length(groups)
    for j = 1:n_participants
        pname = [groups{i}, num2str(j)];
        n_removed = nan(1, n_blocks);
        idx = strcmp(counts.participant, pname);
        n_removed(counts.block(idx)) = counts.n_removed(idx);
        row = table({pname}, groups(i), 'VariableNames', {'participant', 'group'});
        row = [row, array2table(n_removed, 'VariableNames', block_names)];
        row.total = sum(n_removed, 'omitnan');
        per_participant = [per_participant; row]; %#ok<AGROW>
    end
end
writetable(per_participant, fullfile(ica_dir, 'ica_removed_per_participant.csv'));

% per group: statistics of the total over participants (used for the bar graph)
per_group = table();
for i = 1:length(groups)
    idx = strcmp(per_participant.group, groups{i});
    total = per_participant.total(idx);
    block_mean = mean(per_participant{idx, block_names}, 1, 'omitnan');
    row = table(groups(i), sum(idx), mean(total), std(total), std(total) / sqrt(numel(total)), ...
        median(total), min(total), max(total), ...
        'VariableNames', {'group', 'n', 'mean', 'sd', 'se', 'median', 'min', 'max'});
    row = [row, array2table(block_mean, 'VariableNames', strcat('mean_', block_names))];
    per_group = [per_group; row]; %#ok<AGROW>
end
writetable(per_group, fullfile(ica_dir, 'ica_removed_per_group.csv'));

disp(per_participant);
disp(per_group);

% bar graph of the total removed components per group
% style (defined here and used below, also for the trial graph)
bar_fig_size = [14, 13]; % cm
bar_fig_resolution = 500; % dpi
bar_alpha = 0.5;
col_exp = [0.00, 0.45, 0.74]; % same colors as in the ERP figures
col_nov = [0.85, 0.33, 0.10];
group_colors = zeros(length(groups), 3);
group_colors(strcmp(groups, 'exp'), :) = col_exp;
group_colors(strcmp(groups, 'nov'), :) = col_nov;
bar_point_color = [0.2, 0.2, 0.2];
bar_point_size = 40;
bar_jitter = 0.15;
bar_line_width = 1.5;

rng(1); % jitter of the points
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, bar_fig_size]);
ax = axes(fig);
hold(ax, 'on');
for i = 1:length(groups)
    idx = strcmp(per_participant.group, groups{i});
    total = per_participant.total(idx);
    bar(ax, i, per_group.mean(i), 0.6, 'FaceColor', group_colors(i, :), 'FaceAlpha', bar_alpha, 'EdgeColor', 'k', 'LineWidth', bar_line_width);
    errorbar(ax, i, per_group.mean(i), per_group.sd(i), 'k', 'LineWidth', bar_line_width, 'CapSize', 12);
    scatter(ax, i + (rand(size(total)) - 0.5) * 2 * bar_jitter, total, bar_point_size, bar_point_color, 'filled');
end
set(ax, 'XTick', 1:length(groups), 'XTickLabel', group_names, 'FontSize', font_size);
xlim(ax, [0.4, length(groups) + 0.6]);
ylabel(ax, 'Rejected components (count)');
box(ax, 'off');

fname = fullfile(ica_dir, 'ica_removed_by_group');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', bar_fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', bar_fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);

%% ICA check: classes and variance of the removed components
% ICLabel classes (columns of the stored classification)
class_names = {'Brain', 'Muscle', 'Eye', 'Heart', 'LineNoise', 'ChannelNoise', 'Other'};
class_vars = strcat('n_', lower(class_names));

% per block
class_counts = table();
for i = 1:length(groups)
    for j = 1:n_participants
        for k = 1:n_blocks
            pname = [groups{i}, num2str(j)];
            id = [pname, '-', num2str(k)];
            ica_fname = fullfile(data_dir, [id, '_ica_result.mat']);
            art_fname = fullfile(data_dir, [id, '_artifact_ICs.mat']);
            if ~exist(ica_fname, 'file') || ~exist(art_fname, 'file')
                continue;
            end

            disp(['--- id: ', id, ', start processing ---']);
            ica = load(ica_fname, 'ica_result');
            art = load(art_fname, 'artifact_ICs');
            r = ica.ica_result;
            removed = art.artifact_ICs(:);

            % class with the highest probability of each removed component
            probs = r.ic_classification.ICLabel.classifications; % component x class
            [~, top_class] = max(probs(removed, :), [], 2);
            n_class = histcounts(top_class, 1:(numel(class_names) + 1));

            % variance of the data (input of the ICA) explained by the removed components
            x = double(r.EEG.data(r.EEG.icachansind, :, :));
            x = reshape(x, size(x, 1), []); % channel x (time x trial)
            x = x - mean(x, 2);
            x_removed = r.icawinv(:, removed) * (r.icaweights(removed, :) * r.icasphere * x);
            variance_removed = 100 * sum(x_removed(:) .^ 2) / sum(x(:) .^ 2); % %

            row = table({pname}, groups(i), k, numel(removed), 'VariableNames', {'participant', 'group', 'block', 'n_removed'});
            row = [row, array2table(n_class, 'VariableNames', class_vars)];
            row.variance_removed = variance_removed;
            class_counts = [class_counts; row]; %#ok<AGROW>
        end
    end
end
writetable(class_counts, fullfile(ica_dir, 'ica_class_per_block.csv'));

% per participant: classes of the removed components (sum over blocks) and variance (mean over blocks)
class_per_participant = table();
for i = 1:length(groups)
    for j = 1:n_participants
        pname = [groups{i}, num2str(j)];
        idx = strcmp(class_counts.participant, pname);
        row = table({pname}, groups(i), 'VariableNames', {'participant', 'group'});
        row = [row, array2table(sum(class_counts{idx, class_vars}, 1), 'VariableNames', class_vars)];
        row.mean_variance_removed = mean(class_counts.variance_removed(idx));
        class_per_participant = [class_per_participant; row]; %#ok<AGROW>
    end
end
writetable(class_per_participant, fullfile(ica_dir, 'ica_class_per_participant.csv'));

% per group: variance removed (mean over blocks of each participant) and classes (mean over participants)
class_per_group = table();
for i = 1:length(groups)
    idx = strcmp(class_per_participant.group, groups{i});
    v = class_per_participant.mean_variance_removed(idx);
    row = table(groups(i), sum(idx), mean(v), std(v), std(v) / sqrt(numel(v)), median(v), min(v), max(v), ...
        'VariableNames', {'group', 'n', 'mean', 'sd', 'se', 'median', 'min', 'max'});
    row = [row, array2table(mean(class_per_participant{idx, class_vars}, 1), 'VariableNames', strcat('mean_', class_vars))];
    class_per_group = [class_per_group; row]; %#ok<AGROW>
end
writetable(class_per_group, fullfile(ica_dir, 'ica_class_per_group.csv'));

disp(class_per_participant);
disp(class_per_group);

% bar graph of the variance removed per group
rng(1); % jitter of the points
fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, bar_fig_size]);
ax = axes(fig);
hold(ax, 'on');
for i = 1:length(groups)
    idx = strcmp(class_per_participant.group, groups{i});
    v = class_per_participant.mean_variance_removed(idx);
    bar(ax, i, class_per_group.mean(i), 0.6, 'FaceColor', group_colors(i, :), 'FaceAlpha', bar_alpha, ...
        'EdgeColor', 'k', 'LineWidth', bar_line_width);
    errorbar(ax, i, class_per_group.mean(i), class_per_group.sd(i), 'k', 'LineWidth', bar_line_width, 'CapSize', 12);
    scatter(ax, i + (rand(size(v)) - 0.5) * 2 * bar_jitter, v, bar_point_size, bar_point_color, 'filled');
end
set(ax, 'XTick', 1:length(groups), 'XTickLabel', group_names, 'FontSize', font_size);
xlim(ax, [0.4, length(groups) + 0.6]);
ylabel(ax, 'Variance removed (%)');
box(ax, 'off');

fname = fullfile(ica_dir, 'ica_variance_by_group');
savefig(fig, [fname, '.fig']);
exportgraphics(fig, [fname, '.png'], 'Resolution', bar_fig_resolution);
exportgraphics(fig, [fname, '.tiff'], 'Resolution', bar_fig_resolution);
saveas(fig, [fname, '.svg']);
close(fig);

%% trial check: number of trials
% order of the trial loss: (1) recording problems (trials not recorded, i.e. fewer than planned, and no signal = NaN code):
% not recorded, the baseline is the trials after this
% (2) noisy trials removed by prepro2 (manual rejection and 3SD) (3) only correct trials are used for ERP and TFR
trial_dir = fullfile(in_dir, 'trial_check');
if ~exist(trial_dir, 'dir')
    mkdir(trial_dir);
end
trialinfo_dir = fullfile(prj_dir, 'result', 'trialinfo'); % trialinfo after prepro1 (before noisy trial removal)

% trial codes of trialinfo(:, 1) (mytrialfun): positive = correct, negative = incorrect, NaN = no signal
conds = {'go', 'nogo'};
codes.go.correct = [1, 4];
codes.go.incorrect = [-1, -4];
codes.nogo.correct = [2, 3];
codes.nogo.incorrect = [-2, -3];
count_code = @(x, c) sum(ismember(x, c)); % NaN is never counted

% planned number of trials (design: 90 trials per block, Go 54 and No-Go 36)
planned.all = n_blocks * 90;
planned.go = n_blocks * 54;
planned.nogo = n_blocks * 36;

% remained trials of each block (data_ica, after noisy trial removal)
block_rows = [];
for i = 1:length(groups)
    for j = 1:n_participants
        for k = 1:n_blocks
            pname = [groups{i}, num2str(j)];
            id = [pname, '-', num2str(k)];
            fname = fullfile(data_dir, [id, '.mat']);
            if ~exist(fname, 'file')
                continue;
            end

            disp(['--- id: ', id, ', start processing ---']);
            load(fname); % include data
            x = data.trialinfo(:, 1);

            row = struct('participant', pname, 'group', groups{i}, 'block', k, 'n_trials', numel(x), 'no_signal', sum(isnan(x)));
            for c = 1:numel(conds)
                row.([conds{c}, '_correct']) = count_code(x, codes.(conds{c}).correct);
                row.([conds{c}, '_incorrect']) = count_code(x, codes.(conds{c}).incorrect);
            end
            block_rows = [block_rows; row]; %#ok<AGROW>
        end
    end
end
trial_per_block = struct2table(block_rows);
writetable(trial_per_block, fullfile(trial_dir, 'trial_per_block.csv'));

% per participant: recorded (prepro1), rejected and remained (sum of the blocks)
trial_rows = [];
for i = 1:length(groups)
    trialinfo_all = load(fullfile(trialinfo_dir, [groups{i}, '.mat'])); % trialinfo_all.(group).trialinfo{participant}
    for j = 1:n_participants
        pname = [groups{i}, num2str(j)];
        x = trialinfo_all.(groups{i}).trialinfo{j}(:, 1);
        idx = strcmp(trial_per_block.participant, pname);

        % recording problems: not recorded (fewer than planned) and no signal (NaN)
        row = struct('participant', pname, 'group', groups{i}, 'n_planned', planned.all, 'n_trials_prepro1', numel(x), ...
            'not_recorded', planned.all - numel(x), 'no_signal', sum(isnan(x)));
        all_recorded = 0;
        all_remained = 0;
        for c = 1:numel(conds)
            cn = conds{c};
            recorded = count_code(x, [codes.(cn).correct, codes.(cn).incorrect]);
            correct = sum(trial_per_block.([cn, '_correct'])(idx));
            incorrect = sum(trial_per_block.([cn, '_incorrect'])(idx));
            remained = correct + incorrect;
            if correct > count_code(x, codes.(cn).correct) || incorrect > count_code(x, codes.(cn).incorrect)
                warning('%s %s: remained trials exceed recorded trials (trialinfo files differ?)', pname, cn); %#ok<WNTAG>
            end

            row.([cn, '_planned']) = planned.(cn);
            row.([cn, '_recording_issue']) = planned.(cn) - recorded;
            row.([cn, '_recorded']) = recorded;
            row.([cn, '_rejected']) = recorded - remained;
            row.([cn, '_remained']) = remained;
            row.([cn, '_remained_rate']) = 100 * remained / recorded; % %
            row.([cn, '_correct']) = correct;
            row.([cn, '_incorrect']) = incorrect;
            all_recorded = all_recorded + recorded;
            all_remained = all_remained + remained;
        end
        row.all_planned = planned.all;
        row.all_recording_issue = planned.all - all_recorded; % = not_recorded + no_signal
        row.all_recorded = all_recorded;
        row.all_rejected = all_recorded - all_remained;
        row.all_remained = all_remained;
        row.all_remained_rate = 100 * all_remained / all_recorded; % %
        trial_rows = [trial_rows; row]; %#ok<AGROW>
    end
end
trial_per_participant = struct2table(trial_rows);
writetable(trial_per_participant, fullfile(trial_dir, 'trial_per_participant.csv'));

% per group: statistics over participants of each column (long format)
stat_vars = trial_per_participant.Properties.VariableNames(3:end);
group_rows = [];
for i = 1:length(groups)
    idx = strcmp(trial_per_participant.group, groups{i});
    for v = 1:numel(stat_vars)
        y = trial_per_participant.(stat_vars{v})(idx);
        group_rows = [group_rows; struct('group', groups{i}, 'variable', stat_vars{v}, 'n', numel(y), ...
            'mean', mean(y), 'sd', std(y), 'se', std(y) / sqrt(numel(y)), 'median', median(y), 'min', min(y), 'max', max(y))]; %#ok<AGROW>
    end
end
trial_per_group = struct2table(group_rows);
writetable(trial_per_group, fullfile(trial_dir, 'trial_per_group.csv'));

disp(trial_per_participant);
disp(trial_per_group);

% bar graphs of the number of trials per group, one file for each condition (read the table above)
% - recorded: denominator of the accuracy (after recording problems, before noisy trial removal)
% - remained correct: trials used for ERP and TFR (after noisy trial removal)
trial_table = readtable(fullfile(trial_dir, 'trial_per_participant.csv'));
bar_specs = struct( ...
    'column', {'go_recorded', 'nogo_recorded', 'go_correct', 'nogo_correct'}, ...
    'ylabel', {'Recorded trials (count)', 'Recorded trials (count)', 'Remained correct trials (count)', 'Remained correct trials (count)'}, ...
    'title', {'Go trials', 'No-Go trials', 'Go trials', 'No-Go trials'}, ...
    'file', {'recorded_go', 'recorded_nogo', 'remained_correct_go', 'remained_correct_nogo'});

for b = 1:numel(bar_specs)
    rng(1); % jitter of the points
    fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [2, 2, bar_fig_size]);
    ax = axes(fig);
    hold(ax, 'on');
    for i = 1:length(groups)
        v = trial_table.(bar_specs(b).column)(strcmp(trial_table.group, groups{i}));
        bar(ax, i, mean(v), 0.6, 'FaceColor', group_colors(i, :), 'FaceAlpha', bar_alpha, ...
            'EdgeColor', 'k', 'LineWidth', bar_line_width);
        errorbar(ax, i, mean(v), std(v), 'k', 'LineWidth', bar_line_width, 'CapSize', 12);
        scatter(ax, i + (rand(size(v)) - 0.5) * 2 * bar_jitter, v, bar_point_size, bar_point_color, 'filled');
    end
    set(ax, 'XTick', 1:length(groups), 'XTickLabel', group_names, 'FontSize', font_size);
    xlim(ax, [0.4, length(groups) + 0.6]);
    ylabel(ax, bar_specs(b).ylabel);
    title(ax, bar_specs(b).title);
    box(ax, 'off');

    fname = fullfile(trial_dir, bar_specs(b).file);
    savefig(fig, [fname, '.fig']);
    exportgraphics(fig, [fname, '.png'], 'Resolution', bar_fig_resolution);
    exportgraphics(fig, [fname, '.tiff'], 'Resolution', bar_fig_resolution);
    saveas(fig, [fname, '.svg']);
    close(fig);
end
