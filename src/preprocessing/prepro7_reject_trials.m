% prepro7_reject_trials: mark and remove bad trials, one file per participant
% Trials are judged only inside judge_win (relative to release). The main criterion is the EEGLAB
% joint-probability rejection (pop_jointprob logic, Delorme et al., 2007), as in Muraskin et al. (2015):
% a trial is rejected if its probability exceeds jp_thresh SD for any single channel (local) or for all
% channels together (global). The probability is computed over all trials of the participant.
% An absolute peak-to-peak limit can be added (amp_thresh; Inf = off). Metrics are computed on a copy
% demeaned within judge_win; the saved data are not changed. Behavioural exclusions are not applied here
% (trial_table already holds correct, pressed, early_press, rt).
% read : result/preprocessing/prepro6/{pname}.mat (data, trial_table)
% save : result/preprocessing/prepro7/{pname}.mat (data: kept trials; trial_table: kept trials)
%        result/preprocessing/prepro7/{pname}_reject.mat (reject: all trials with metrics and flags)
%        result/preprocessing/prepro7/reject_summary.csv (one row per participant)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
judge_win  = [-0.5, 1.0];   % judgement window relative to release (s)
jp_thresh  = 5;             % joint-probability threshold, local and global (SD); Muraskin et al. (2015)
jp_norm    = 1;             % jointprob normalisation (1 = z-score of the log-probability, as pop_jointprob)
amp_thresh = Inf;           % absolute peak-to-peak limit at any channel (uV); Inf = off

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro6');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro7');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

eeglab('nogui'); % jointprob, realproba

%% rejection
summary = table();
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        in_path = fullfile(data_dir, [pname, '.mat']);
        if ~exist(in_path, 'file')
            disp(['--- ', pname, ': no epochs, skipped ---']);
            continue;
        end
        disp(['--- ', pname, ' ---']);
        load(in_path, 'data', 'trial_table');

        cfg_sel         = [];
        cfg_sel.latency = judge_win;
        judge = ft_selectdata(cfg_sel, data);
        dat = cat(3, judge.trial{:});      % channels x time x trials
        dat = dat - mean(dat, 2);          % demean within the window
        clear judge;

        % joint probability (same steps as pop_jointprob for channels)
        [jp_loc, rej_loc] = jointprob(dat, jp_thresh, [], jp_norm);
        dat_glob          = reshape(permute(dat, [3 1 2]), size(dat, 3), []);
        [jp_glob, rej_glob] = jointprob(dat_glob, jp_thresh, [], jp_norm);
        clear dat_glob;

        p2p = squeeze(max(max(dat, [], 2) - min(dat, [], 2), [], 1)); % max over channels (uV)
        [~, ch_max] = max(squeeze(max(dat, [], 2) - min(dat, [], 2)), [], 1);

        reject             = trial_table(:, {'participant', 'group', 'block', 'trial'});
        reject.jp_global   = jp_glob(:);
        reject.jp_local_max = max(jp_loc, [], 1)';
        reject.jp_local_ch = arrayfun(@(t) strjoin(data.label(rej_loc(:, t) == 1)', ' '), ...
                                      (1:size(dat, 3))', 'UniformOutput', false);
        reject.p2p_max     = p2p(:);
        reject.p2p_ch      = data.label(ch_max(:));
        reject.rej_global  = rej_glob(:) == 1;
        reject.rej_local   = any(rej_loc == 1, 1)';
        reject.rej_amp     = p2p(:) > amp_thresh;
        reject.rejected    = reject.rej_global | reject.rej_local | reject.rej_amp;
        settings = struct('judge_win', judge_win, 'jp_thresh', jp_thresh, 'jp_norm', jp_norm, ...
                          'amp_thresh', amp_thresh);
        save(fullfile(res_dir, [pname, '_reject.mat']), 'reject', 'settings');

        keep = find(~reject.rejected);
        cfg_keep        = [];
        cfg_keep.trials = keep;
        data        = ft_selectdata(cfg_keep, data);
        trial_table = trial_table(keep, :);
        save(fullfile(res_dir, [pname, '.mat']), 'data', 'trial_table', '-v7.3');

        summary = [summary; table(string(pname), string(groups{g}), height(reject), ...
                                  sum(reject.rejected), mean(reject.rejected) * 100, ...
                                  sum(reject.rej_global), sum(reject.rej_local), sum(reject.rej_amp), ...
                                  'VariableNames', {'participant', 'group', 'n_trial', 'n_rejected', ...
                                  'pct_rejected', 'n_global', 'n_local', 'n_amp'})]; %#ok<AGROW>
        clear data trial_table reject dat jp_loc rej_loc jp_glob rej_glob;
    end
end
writetable(summary, fullfile(res_dir, 'reject_summary.csv'));
disp(summary);
