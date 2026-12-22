% collect_trial_info: build the trial table (condition, response, correctness) of every trial
% No EEG processing and no trial rejection: one row per trial, with flags for later steps.
% Marker codes differ between program versions (see exp1_details.md, "Trial Structure & Event Markers"):
%   jan (participants 1-5) : s1 = ITI start, s2 = cue start, s4 = release, s32 = button press
%   nov (participants 6-12): s1 = ITI start, (no cue marker), s2 = release, s4 = button press, s32 = pitch end
% Response scoring is identical for both versions: a press counts only if the first press falls
% between release and release + pitch duration (fastball 0.50 s, slider 0.57 s). The nov pitch-end
% marker (s32) is not used for scoring (it is missing in ~1.6% of trials) and is kept only for reference.
% Event times are taken from prepro0 (original 2048 Hz, block time; 0 s = first sample of the block),
% so response timing keeps the original precision; later steps match trials by block and trial number.
% read : result/preprocessing/prepro0/{pname}-{b}.mat (event, sequence, info)
% save : result/preprocessing/trial_info/trial_info.mat, trial_info.csv (one row per trial)
%        result/preprocessing/trial_info/trial_info_summary.csv (one row per participant)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
codes.jan = struct('iti', 's1', 'cue', 's2', 'release', 's4', 'press', 's32', 'pitch_end', '');
codes.nov = struct('iti', 's1', 'cue', '',   'release', 's2', 'press', 's4',  'pitch_end', 's32');
pitch_dur      = struct('f', 0.50, 'c', 0.57); % pitch duration from release (s); f = fastball, c = slider
cue_to_release = 0.97674;                      % cue start to release (s); jan mean (SD 2 ms), used for nov

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro0');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'trial_info');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% trial table
rows = struct([]);
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));
        trial_in_participant = 0;

        for f = 1:length(files)
            disp(['--- ', files(f).name, ' ---']);
            S  = load(fullfile(data_dir, files(f).name), 'event', 'sequence', 'info');
            c  = codes.(S.info.version);
            fs = S.info.fs;
            block_dur = (S.info.endsample - S.info.begsample + 1) / fs;

            is_stim = strcmp({S.event.type}, 'Stimulus');
            val     = {S.event.value};
            t_ev    = ([S.event.sample] - 1) / fs; % block time (s)
            t_rel   = t_ev(is_stim & strcmp(val, c.release));
            t_iti   = t_ev(is_stim & strcmp(val, c.iti));
            t_press = t_ev(is_stim & strcmp(val, c.press));
            t_cue   = [];
            t_end   = [];
            if ~isempty(c.cue)
                t_cue = t_ev(is_stim & strcmp(val, c.cue));
            end
            if ~isempty(c.pitch_end)
                t_end = t_ev(is_stim & strcmp(val, c.pitch_end));
            end

            n_trl = numel(t_rel);
            if n_trl ~= height(S.sequence)
                error('%s: %d releases but %d sequence rows', files(f).name, n_trl, height(S.sequence));
            end

            for k = 1:n_trl
                r = t_rel(k);
                % trial window: previous release < t <= next ITI start (or block end)
                if k > 1
                    t_prev = t_rel(k-1);
                else
                    t_prev = -Inf;
                end
                t_next = min([t_iti(t_iti > r), block_dur]);

                key    = S.sequence.Key{k};
                cue_p  = key(1);
                act_p  = key(2);
                is_go  = cue_p == act_p;

                iti_t = max([t_iti(t_iti > t_prev & t_iti < r), NaN]);
                if isempty(c.cue)
                    cue_t   = r - cue_to_release;
                    cue_est = true;
                else
                    cue_t   = max([t_cue(t_cue > t_prev & t_cue < r), NaN]);
                    cue_est = false;
                end

                end_t        = r + pitch_dur.(act_p);
                end_measured = min([t_end(t_end > r & t_end <= t_next), NaN]);

                % the program accepts only the first press after cue start
                press_t     = min([t_press(t_press > max(cue_t, t_prev) & t_press <= t_next), NaN]);
                early_press = press_t < r;
                pressed     = press_t >= r & press_t <= end_t;
                late_press  = press_t > end_t;
                rt          = NaN;
                if pressed
                    rt = press_t - r;
                end

                trial_in_participant = trial_in_participant + 1;
                row = struct();
                row.participant          = string(pname);
                row.group                = string(groups{g});
                row.participant_no       = j;
                row.version              = string(S.info.version);
                row.block                = S.info.block;
                row.trial                = k;
                row.trial_in_participant = trial_in_participant;
                row.key                  = string(key);
                row.cue_pitch            = string(cue_p);
                row.actual_pitch         = string(act_p);
                row.go                   = is_go;
                row.iti_time             = iti_t;
                row.cue_time             = cue_t;
                row.cue_estimated        = cue_est;
                row.release_time         = r;
                row.pitch_end_time       = end_t;
                row.pitch_end_measured   = end_measured;
                row.press_time           = press_t;
                row.pressed              = pressed;
                row.early_press          = early_press;
                row.late_press           = late_press;
                row.rt                   = rt;
                row.correct              = (is_go && pressed) || (~is_go && ~pressed);
                row.time_from_block_start = r;
                row.time_to_block_end    = block_dur - r;
                rows = [rows; row]; %#ok<AGROW>
            end
            clear S;
        end
    end
end
trial_info = struct2table(rows);

save(fullfile(res_dir, 'trial_info.mat'), 'trial_info');
writetable(trial_info, fullfile(res_dir, 'trial_info.csv'));

%% summary per participant (check)
pnames  = unique(trial_info.participant, 'stable');
summary = table();
for p = 1:length(pnames)
    T  = trial_info(trial_info.participant == pnames(p), :);
    go = T.go;
    n_end_missing = NaN; % jan has no pitch-end marker
    if T.version(1) == "nov"
        n_end_missing = sum(isnan(T.pitch_end_measured));
    end
    summary = [summary; table(pnames(p), T.version(1), height(T), sum(go), sum(~go), ...
                              mean(T.correct(go)), mean(T.correct(~go)), ...
                              mean(T.rt(go & T.pressed)) * 1000, ...
                              sum(T.early_press), sum(T.late_press), ...
                              n_end_missing, ...
                              'VariableNames', {'participant', 'version', 'n_trial', 'n_go', 'n_nogo', ...
                              'acc_go', 'acc_nogo', 'mean_rt_ms', ...
                              'n_early_press', 'n_late_press', 'n_pitch_end_missing'})]; %#ok<AGROW>
end
writetable(summary, fullfile(res_dir, 'trial_info_summary.csv'));
disp(summary);
