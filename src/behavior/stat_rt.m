% stat_rt: reaction time (ms) of correct Go trials, experts vs novices
% Group comparison of the mean RT (Student t, Welch t, Cohen's d).
% Two-way mixed ANOVA: group (between) x pitch (fastball / slider, within).
% read : result/preprocessing/prepro0/trial_info.mat (trial_info)
%        result/{prepro_root}/prepro7/{pname}.mat (data; only if trial_set = 'eeg')
% save : result/behavior/stat_rt/rt_participant.csv (one row per participant)
%        result/behavior/stat_rt/descriptive.csv, ttest.csv, anova2.csv
%        result/behavior/stat_rt/stat.mat (stat)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
trial_set   = 'all';           % 'all' (every trial) or 'eeg' (trials kept after prepro7)
prepro_root = 'preprocessing'; % used only if trial_set = 'eeg'

load(fullfile(prj_dir, 'result', 'preprocessing', 'prepro0', 'trial_info.mat'), 'trial_info');
trial_info.go      = logical(trial_info.go);
trial_info.correct = logical(trial_info.correct);
res_dir = fullfile(prj_dir, 'result', 'behavior', 'stat_rt');
if ~strcmp(trial_set, 'all')
    res_dir = [res_dir, '_', trial_set];
end
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% mean RT per participant (correct Go trials)
rt = table();
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        T = trial_info(trial_info.participant == pname & trial_info.go & trial_info.correct, :);
        if strcmp(trial_set, 'eeg')
            load(fullfile(prj_dir, 'result', prepro_root, 'prepro7', [pname, '.mat']), 'data');
            T = T(ismember(T(:, {'block', 'trial'}), data.trialinfo(:, {'block', 'trial'})), :);
            clear data;
        end
        row = table(string(pname), string(groups{g}), height(T), ...
                    'VariableNames', {'participant', 'group', 'n_trial'});
        row.rt   = mean(T.rt) * 1000;
        row.rt_f = mean(T.rt(T.actual_pitch == "f")) * 1000;
        row.rt_c = mean(T.rt(T.actual_pitch == "c")) * 1000;
        rt = [rt; row]; %#ok<AGROW>
    end
end
rt.group = categorical(rt.group, {'exp', 'nov'});
writetable(rt, fullfile(res_dir, 'rt_participant.csv'));

%% descriptive statistics
vars = {'rt', 'rt_f', 'rt_c'};
desc = table();
for grp = ["exp", "nov", "all"]
    sel = rt.group == grp | grp == "all";
    for v = 1:numel(vars)
        x = rt.(vars{v})(sel);
        desc = [desc; table(grp, string(vars{v}), mean(x), std(x), min(x), max(x), ...
                            'VariableNames', {'group', 'measure', 'mean', 'sd', 'min', 'max'})]; %#ok<AGROW>
    end
end
writetable(desc, fullfile(res_dir, 'descriptive.csv'));

%% group comparison of the mean RT
x = rt.rt(rt.group == 'exp');
y = rt.rt(rt.group == 'nov');
[~, p, ~, st]     = ttest2(x, y);
[~, p_w, ~, st_w] = ttest2(x, y, 'Vartype', 'unequal');
sd_pool = sqrt(((numel(x) - 1) * var(x) + (numel(y) - 1) * var(y)) / (numel(x) + numel(y) - 2));
ttest_tbl = table(mean(x) - mean(y), st.tstat, st.df, p, st_w.tstat, st_w.df, p_w, ...
                  (mean(x) - mean(y)) / sd_pool, ...
                  'VariableNames', {'diff_exp_nov', 't', 'df', 'p', 't_welch', 'df_welch', 'p_welch', ...
                                    'cohens_d'});
writetable(ttest_tbl, fullfile(res_dir, 'ttest.csv'));

%% two-way mixed ANOVA: group x pitch
within = table(categorical({'f'; 'c'}), 'VariableNames', {'Pitch'});
rm     = fitrm(rt, 'rt_f-rt_c ~ group', 'WithinDesign', within);
anova2 = anova_table(ranova(rm, 'WithinModel', 'Pitch'));
writetable(anova2, fullfile(res_dir, 'anova2.csv'));

%% save and display
stat = struct('trial_set', trial_set, 'rt', rt, 'desc', desc, 'ttest', ttest_tbl, 'anova2', anova2);
save(fullfile(res_dir, 'stat.mat'), 'stat');

disp(['--- trial set: ', trial_set, ' ---']);
disp(desc);
disp(ttest_tbl);
disp(anova2);
