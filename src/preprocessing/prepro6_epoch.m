% prepro6_epoch: cut release-locked epochs and join them with the trial table, one file per participant
% Epochs are cut around the release marker of every trial (no trial is dropped here). The range is long
% (pre-cue period included) so that later steps can choose the baseline and shorten the epoch.
% Consecutive epochs may overlap; this does not matter for the following steps (ICA is already done).
% The 5 blocks of a participant are appended; trial_table holds the rows of trial_info in the same order.
% read : result/preprocessing/prepro5/{pname}-{b}.mat (data, event, info)
%        result/preprocessing/trial_info/trial_info.mat (trial_info)
% save : result/preprocessing/prepro6/{pname}.mat (data: epochs; trial_table)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
epoch_win    = [-2.5, 2.0];                     % epoch relative to release (s)
release_code = struct('jan', 's4', 'nov', 's2'); % release marker per program version
max_time_err = 1 / 256;                          % allowed release-time difference to trial_info (s)

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro5');
tinf_dir = fullfile(prj_dir, 'result', 'preprocessing', 'trial_info');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro6');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
load(fullfile(tinf_dir, 'trial_info.mat'), 'trial_info');

%% epoching
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));
        n_blk = sum(trial_info.participant == pname & trial_info.trial == 1);
        if numel(files) < n_blk
            disp(['--- ', pname, ': ', num2str(numel(files)), '/', num2str(n_blk), ' blocks ready, skipped ---']);
            continue;
        end
        disp(['--- ', pname, ' ---']);

        epochs = cell(1, numel(files));
        for f = 1:numel(files)
            load(fullfile(data_dir, files(f).name), 'data', 'event', 'info');
            fs  = data.fsample;
            rel = event(strcmp({event.value}, release_code.(info.version)));
            smp = [rel.sample]';

            T = trial_info(trial_info.participant == pname & trial_info.block == info.block, :);
            if numel(smp) ~= height(T)
                error('%s: %d releases but %d rows in trial_info', files(f).name, numel(smp), height(T));
            end
            t_err = max(abs((smp - 1) / fs - T.release_time));
            if t_err > max_time_err
                error('%s: release time differs from trial_info by %.4f s', files(f).name, t_err);
            end

            trl = [smp + round(epoch_win(1) * fs), smp + round(epoch_win(2) * fs), ...
                   repmat(round(epoch_win(1) * fs), numel(smp), 1)];
            if any(trl(:, 1) < 1) || any(trl(:, 2) > size(data.trial{1}, 2))
                error('%s: epoch outside the block', files(f).name);
            end

            cfg_trl     = [];
            cfg_trl.trl = [trl, repmat(info.block, numel(smp), 1), T.trial];
            ep = ft_redefinetrial(cfg_trl, data);
            ep = rmfield(ep, 'sampleinfo'); % sample numbers restart in every block
            epochs{f} = ep;
            clear data event info ep;
        end

        cfg_app = [];
        data = ft_appenddata(cfg_app, epochs{:});
        clear epochs;

        % trial table in the order of the epochs (columns 1-2 of trialinfo: block, trial)
        T = trial_info(trial_info.participant == pname, :);
        [~, idx] = ismember(data.trialinfo, [T.block, T.trial], 'rows');
        if any(idx == 0) || numel(unique(idx)) ~= height(T)
            error('%s: epochs do not match trial_info', pname);
        end
        trial_table = T(idx, :);
        trial_table.epoch_win = repmat(epoch_win, height(trial_table), 1);

        save(fullfile(res_dir, [pname, '.mat']), 'data', 'trial_table', '-v7.3');
        clear data trial_table T;
    end
end
