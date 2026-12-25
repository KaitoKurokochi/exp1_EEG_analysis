% prepro6_epoch: cut release-locked epochs, one file per participant (no trial is dropped)
% The epoch range includes the pre-cue period so that later steps can choose the baseline.
% data.trialinfo (table): rows of the prepro0 trial table (condition, response, correctness) in epoch
% order. Checks: number of releases and release times against the trial table.
% read : result/{prepro_root}/prepro5/{pname}-{b}.mat (data, event, sequence, info)
%        result/preprocessing/prepro0/trial_info.mat (trial_info)
% save : result/{prepro_root}/prepro6/{pname}.mat (data: epochs)
%        result/{prepro_root}/prepro6/epoch_summary.csv (check: epochs, responses, removed ICA components)
%        result/{prepro_root}/prepro6/epoch_summary_group.csv (check: group mean, SD, min, max)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root  = 'preprocessing';                 % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
epoch_win    = [-2.5, 2.0];                     % epoch relative to release (s)
release_code = struct('jan', 's4', 'nov', 's2'); % release marker per program version
max_err_smp  = 1;                               % allowed release-time difference to trial_info (samples)
n_block      = 5;                               % blocks per participant

data_dir = fullfile(prj_dir, 'result', prepro_root, 'prepro5');
res_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro6');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
load(fullfile(prj_dir, 'result', 'preprocessing', 'prepro0', 'trial_info.mat'), 'trial_info');

%% epoching
summary = table();
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));
        if numel(files) < n_block
            disp(['--- ', pname, ': ', num2str(numel(files)), '/', num2str(n_block), ' blocks ready, skipped ---']);
            continue;
        end
        disp(['--- ', pname, ' ---']);

        epochs = cell(1, numel(files));
        isi    = cell(1, numel(files));                  % release-to-release intervals (s)
        for f = 1:numel(files)
            load(fullfile(data_dir, files(f).name), 'data', 'event', 'sequence', 'info');
            fs  = data.fsample;
            smp = [event(strcmp({event.value}, release_code.(info.version))).sample]';
            T   = trial_info(trial_info.participant == pname & trial_info.block == info.block, :);
            if numel(smp) ~= height(sequence) || numel(smp) ~= height(T)
                error('%s: %d releases, %d sequence rows, %d trial_info rows', files(f).name, ...
                      numel(smp), height(sequence), height(T));
            end
            if max(abs((smp - 1) / fs - T.release_time)) > max_err_smp / fs
                error('%s: release times differ from trial_info', files(f).name);
            end

            trl = [smp + round(epoch_win(1) * fs), smp + round(epoch_win(2) * fs), ...
                   repmat(round(epoch_win(1) * fs), numel(smp), 1)];
            if any(trl(:, 1) < 1) || any(trl(:, 2) > size(data.trial{1}, 2))
                error('%s: epoch outside the block', files(f).name);
            end

            cfg_trl     = [];
            cfg_trl.trl = trl;
            ep = ft_redefinetrial(cfg_trl, data);
            ep = rmfield(ep, 'sampleinfo'); % sample numbers restart in every block

            T = renamevars(T(:, {'block', 'trial', 'key', 'cue_pitch', 'actual_pitch', 'go', 'pressed', ...
                                 'early_press', 'late_press', 'correct', 'rt'}), ...
                           {'cue_pitch', 'actual_pitch'}, {'cue', 'pitch'});
            ep.trialinfo = T;
            epochs{f} = ep;
            isi{f}    = diff(smp) / fs;
            clear data event sequence info ep T;
        end

        cfg_app = [];
        data = ft_appenddata(cfg_app, epochs{:});
        clear epochs;
        if ~istable(data.trialinfo) || height(data.trialinfo) ~= numel(data.trial)
            error('%s: trialinfo lost in appending', pname);
        end

        save(fullfile(res_dir, [pname, '.mat']), 'data', '-v7.3');

        ti  = data.trialinfo;
        isi = vertcat(isi{:});
        summary = [summary; table(string(pname), string(groups{g}), numel(files), height(ti), ...
                                  sum(ti.go), sum(ti.go & ti.correct), sum(ti.go & ~ti.correct), ...
                                  sum(~ti.go), sum(~ti.go & ti.correct), sum(~ti.go & ~ti.correct), ...
                                  sum(ti.key == "ff"), sum(ti.key == "cc"), sum(ti.key == "fc"), sum(ti.key == "cf"), ...
                                  mean(ti.rt(ti.go & ti.correct)) * 1000, ...
                                  numel(data.label), data.fsample, numel(data.time{1}), min(isi), ...
                                  sum(isi < diff(epoch_win)), ...
                                  'VariableNames', {'participant', 'group', 'n_block', 'n_trial', ...
                                  'n_go', 'n_go_correct', 'n_go_error', 'n_nogo', 'n_nogo_correct', ...
                                  'n_nogo_error', 'n_ff', 'n_cc', 'n_fc', 'n_cf', 'rt_go_ms', ...
                                  'n_chan', 'fs', 'n_sample', 'min_isi_s', 'n_overlap'})]; %#ok<AGROW>
        clear data ti isi;
    end
end

%% check: summary of the steps so far
% Per participant: epochs, responses (above) and removed ICA components (prepro4).
lab_path  = fullfile(prj_dir, 'result', prepro_root, 'prepro4', 'iclabel_summary.csv');
classes   = ["Brain", "Muscle", "Eye", "Heart", "Line_Noise", "Channel_Noise", "Other"];

if exist(lab_path, 'file')
    L = readtable(lab_path, 'TextType', 'string');
    L.participant = extractBefore(L.block, '-');
    for k = 1:height(summary)
        B = L(L.participant == summary.participant(k), :);
        summary.n_comp_mean(k)        = mean(B.n_comp);
        summary.ica_removed(k)        = sum(B.n_removed);
        summary.ica_removed_mean(k)   = mean(B.n_removed);
        summary.ica_removed_min(k)    = min(B.n_removed);
        summary.ica_removed_max(k)    = max(B.n_removed);
        summary.ica_removed_rule(k)   = sum(B.n_removed_rule);
        summary.ica_removed_manual(k) = sum(B.n_removed - B.n_removed_rule);
        for c = classes
            summary.(['ica_removed_', char(c)])(k) = sum(B.(['n_', char(c)]));
        end
    end
end
writetable(summary, fullfile(res_dir, 'epoch_summary.csv'));

% group mean, SD, min and max of every count
vars  = setdiff(summary.Properties.VariableNames, {'participant', 'group'}, 'stable');
group = table();
for g = 1:length(groups)
    G = summary(summary.group == groups{g}, :);
    for v = 1:numel(vars)
        x = G.(vars{v});
        group = [group; table(string(groups{g}), string(vars{v}), mean(x), std(x), min(x), max(x), ...
                              'VariableNames', {'group', 'measure', 'mean', 'sd', 'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(group, fullfile(res_dir, 'epoch_summary_group.csv'));
disp(summary);
