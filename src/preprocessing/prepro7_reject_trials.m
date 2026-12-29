% prepro7_reject_trials: mark and remove bad trials, one file per participant
% As in Muraskin et al. (2015), each trial is baseline-corrected (mean of base_win subtracted, whole epoch)
% before the rejection, and the corrected data are saved: this is the only time-domain baseline (the ERP
% uses it as is). The rejection is judged only inside judge_win (the data range that affects the analyses).
% The main criterion is the EEGLAB joint-probability rejection (pop_jointprob logic, Delorme et al., 2007):
% a trial is rejected if its probability exceeds jp_thresh SD for any single channel (local) or for all
% channels together (global). The probability is computed over all trials of the participant.
% An absolute peak-to-peak limit can be added (amp_thresh; Inf = off). Behavioural exclusions are not
% applied here (responses are added after this step).
% read : result/{prepro_root}/prepro6/{pname}.mat (data)
% save : result/{prepro_root}/prepro7/{pname}.mat (data: kept trials, baseline-corrected)
%        result/{prepro_root}/prepro7/{pname}_reject.mat (reject: all trials with metrics and flags)
%        result/{prepro_root}/prepro7/reject_summary.csv (one row per participant)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root  = 'preprocessing';                % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
judge_win  = [-0.75, 0.8];  % judgement window relative to release (s), or 'all' (whole epoch)
                            % data range used by the alpha analysis: baseline (-0.464 to -0.264 s) and
                            % analysis window (0 to 0.5 s) widened by the wavelet half-width at 7.33 Hz
                            % (3 sigma_t = 0.264 s) -> -0.728 to 0.764 s, rounded outward. With the whole
                            % epoch, 68% of the rejected trials peaked outside this range (2026-12-29)
base_win   = [-0.2, 0];     % baseline of each trial (s), subtracted before the judgement; Muraskin et al. (2015)
jp_thresh  = 5;             % joint-probability threshold, local and global (SD); Muraskin et al. (2015)
jp_norm    = 1;             % jointprob normalisation (1 = z-score of the log-probability, as pop_jointprob)
amp_thresh = Inf;           % absolute peak-to-peak limit at any channel (uV); Inf = off

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro6');
res_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro7');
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
        load(in_path, 'data');

        cfg_base                = [];
        cfg_base.demean         = 'yes';
        cfg_base.baselinewindow = base_win;
        data = ft_preprocessing(cfg_base, data);

        cfg_sel         = [];
        cfg_sel.latency = judge_win;
        judge = ft_selectdata(cfg_sel, data);
        dat = cat(3, judge.trial{:});      % channels x time x trials
        clear judge;

        % joint probability (same steps as pop_jointprob for channels)
        [jp_loc, rej_loc] = jointprob(dat, jp_thresh, [], jp_norm);
        dat_glob          = reshape(permute(dat, [3 1 2]), size(dat, 3), []);
        [jp_glob, rej_glob] = jointprob(dat_glob, jp_thresh, [], jp_norm);
        clear dat_glob;

        p2p = squeeze(max(max(dat, [], 2) - min(dat, [], 2), [], 1)); % max over channels (uV)
        [~, ch_max] = max(squeeze(max(dat, [], 2) - min(dat, [], 2)), [], 1);

        reject             = data.trialinfo(:, {'block', 'trial'});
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
        settings = struct('judge_win', {judge_win}, 'base_win', base_win, 'jp_thresh', jp_thresh, ...
                          'jp_norm', jp_norm, 'amp_thresh', amp_thresh);
        save(fullfile(res_dir, [pname, '_reject.mat']), 'reject', 'settings');

        keep = find(~reject.rejected);
        cfg_keep        = [];
        cfg_keep.trials = keep;
        data = ft_selectdata(cfg_keep, data);
        save(fullfile(res_dir, [pname, '.mat']), 'data', '-v7.3');

        summary = [summary; table(string(pname), string(groups{g}), height(reject), ...
                                  sum(reject.rejected), mean(reject.rejected) * 100, ...
                                  sum(reject.rej_global), sum(reject.rej_local), sum(reject.rej_amp), ...
                                  'VariableNames', {'participant', 'group', 'n_trial', 'n_rejected', ...
                                  'pct_rejected', 'n_global', 'n_local', 'n_amp'})]; %#ok<AGROW>
        clear data reject dat jp_loc rej_loc jp_glob rej_glob;
    end
end
writetable(summary, fullfile(res_dir, 'reject_summary.csv'));
disp(summary);
