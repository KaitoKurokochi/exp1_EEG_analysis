% stat_accuracy: task accuracy (%), experts vs novices
% Two-way mixed ANOVA: group (between) x trial type (Go / No-Go, within). Accuracy per cue-pitch key is
% descriptive only.
% read : result/preprocessing/prepro0/trial_info.mat (trial_info)
%        result/{prepro_root}/prepro7/{pname}.mat (data; only if trial_set = 'eeg')
% save : result/behavior/stat_accuracy/accuracy_participant.csv (one row per participant)
%        result/behavior/stat_accuracy/descriptive.csv, anova2.csv
%        result/behavior/stat_accuracy/stat.mat (stat)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
trial_set   = 'all';           % 'all' (every trial) or 'eeg' (trials kept after prepro7)
prepro_root = 'preprocessing'; % used only if trial_set = 'eeg'
keys        = {'ff', 'cc', 'fc', 'cf'}; % cue-pitch keys (descriptive only)

load(fullfile(prj_dir, 'result', 'preprocessing', 'prepro0', 'trial_info.mat'), 'trial_info');
trial_info.go      = logical(trial_info.go);
trial_info.correct = logical(trial_info.correct);
res_dir = fullfile(prj_dir, 'result', 'behavior', 'stat_accuracy');
if ~strcmp(trial_set, 'all')
    res_dir = [res_dir, '_', trial_set];
end
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% accuracy per participant
acc = table();
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        T = trial_info(trial_info.participant == pname, :);
        if strcmp(trial_set, 'eeg')
            load(fullfile(prj_dir, 'result', prepro_root, 'prepro7', [pname, '.mat']), 'data');
            T = T(ismember(T(:, {'block', 'trial'}), data.trialinfo(:, {'block', 'trial'})), :);
            clear data;
        end
        row = table(string(pname), string(groups{g}), height(T), ...
                    'VariableNames', {'participant', 'group', 'n_trial'});
        row.n_go   = sum(T.go);
        row.n_nogo = sum(~T.go);
        row.go     = mean(T.correct(T.go)) * 100;
        row.nogo   = mean(T.correct(~T.go)) * 100;
        for k = 1:numel(keys)
            row.(keys{k}) = mean(T.correct(T.key == keys{k})) * 100;
        end
        acc = [acc; row]; %#ok<AGROW>
    end
end
acc.group = categorical(acc.group, {'exp', 'nov'});
writetable(acc, fullfile(res_dir, 'accuracy_participant.csv'));

%% descriptive statistics
vars = [{'go', 'nogo'}, keys];
desc = table();
for grp = ["exp", "nov", "all"]
    sel = acc.group == grp | grp == "all";
    for v = 1:numel(vars)
        x = acc.(vars{v})(sel);
        desc = [desc; table(grp, string(vars{v}), mean(x), std(x), min(x), max(x), ...
                            'VariableNames', {'group', 'measure', 'mean', 'sd', 'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(desc, fullfile(res_dir, 'descriptive.csv'));

%% two-way mixed ANOVA: group x trial type
within2 = table(categorical({'Go'; 'NoGo'}), 'VariableNames', {'TrialType'});
rm2     = fitrm(acc, 'go-nogo ~ group', 'WithinDesign', within2);
anova2  = anova_table(ranova(rm2, 'WithinModel', 'TrialType'));
writetable(anova2, fullfile(res_dir, 'anova2.csv'));

%% save and display
stat = struct('trial_set', trial_set, 'acc', acc, 'desc', desc, 'anova2', anova2);
save(fullfile(res_dir, 'stat.mat'), 'stat');

disp(['--- trial set: ', trial_set, ' ---']);
disp(desc(ismember(desc.measure, ["go", "nogo"]), :));
disp(anova2);
