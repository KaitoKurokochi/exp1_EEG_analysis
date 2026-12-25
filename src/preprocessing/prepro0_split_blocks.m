% prepro0_split_blocks: split raw EEG of every participant into task blocks
% Reorganizes rawdata into blocks (no filtering, no trial rejection). Last section: trial table
% (condition, response, correctness) from the original 2048 Hz events.
% One block = one recording segment, delimited by 'New Segment' markers (recording start/resume).
% Segments without any pitch onset (e.g. a short restart, an empty segment at the file end) are skipped.
% Pitch-onset marker depends on the recording version (used only to assign sequence rows to blocks):
%   jan (participants 1-5, 2025-01): s4 = pitch onset
%   nov (participants 6-12, 2025-11): s2 = pitch onset
% read : rawdata/{pname}/*.vhdr, rawdata/{pname}/sequence_{k}.csv
% save : result/preprocessing/prepro0/{pname}-{b}.mat (b = 1..5)
%          data     : continuous EEG of the block (FieldTrip raw, 1 trial, unfiltered, original fs)
%          event    : events in the block (sample relative to the block start, original codes)
%          sequence : rows of sequence_{k}.csv for the trials in the block
%          info     : participant, block, version, source file, sample range
%        result/preprocessing/prepro0/block_map.csv
%        result/preprocessing/prepro0/trial_info.mat, trial_info.csv (one row per trial)
%        result/preprocessing/prepro0/trial_info_summary.csv (one row per participant)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
n_blocks_expected = 5;
valid_keys        = {'ff', 'fc', 'cf', 'cc'}; % drop empty or dummy rows in sequence csv

res_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro0');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% split into blocks
block_map = table('Size', [0, 9], ...
    'VariableTypes', {'string', 'double', 'string', 'string', 'double', 'double', 'double', 'double', 'double'}, ...
    'VariableNames', {'participant', 'block', 'version', 'source_file', 'n_onsets', ...
                      'begsample', 'endsample', 'duration_sec', 'fs'});

for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        if j <= 5
            version    = 'jan';
            onset_code = 's4';
        else
            version    = 'nov';
            onset_code = 's2';
        end

        raw_dir = fullfile(prj_dir, 'rawdata', pname);
        vhdrs = dir(fullfile(raw_dir, '*.vhdr')); % names contain timestamps -> chronological
        block_id = 0;

        for k = 1:length(vhdrs)
            vhdr_path     = fullfile(raw_dir, vhdrs(k).name);
            sequence_path = fullfile(raw_dir, ['sequence_', num2str(k), '.csv']);
            disp(['--- ', pname, ', file ', num2str(k), ': ', vhdrs(k).name, ' ---']);

            hdr       = ft_read_header(vhdr_path);
            event_all = ft_read_event(vhdr_path);
            seq_all   = readtable(sequence_path);
            seq_all   = seq_all(ismember(seq_all.Key, valid_keys), :);
            ev_smp    = [event_all.sample];

            % pitch onsets of this file (one per sequence row)
            is_onset  = strcmp({event_all.type}, 'Stimulus') & strcmp({event_all.value}, onset_code);
            onset_smp = ev_smp(is_onset)';
            if numel(onset_smp) ~= height(seq_all)
                error('%s file %d: %d onsets but %d sequence rows', pname, k, numel(onset_smp), height(seq_all));
            end

            % recording segments of this file
            seg_beg = sort(ev_smp(strcmp({event_all.type}, 'New Segment')))';
            seg_end = [seg_beg(2:end) - 1; hdr.nSamples];

            for s = 1:length(seg_beg)
                trl_in_seg = find(onset_smp >= seg_beg(s) & onset_smp <= seg_end(s));
                if isempty(trl_in_seg)
                    disp(['    segment ', num2str(s), ': no onset, skipped']);
                    continue;
                end
                block_id  = block_id + 1;
                begsample = seg_beg(s);
                endsample = seg_end(s);

                % read continuous EEG of the block
                cfg_read         = [];
                cfg_read.dataset = vhdr_path;
                cfg_read.trl     = [begsample, endsample, 0];
                data = ft_preprocessing(cfg_read);

                % events of the block, sample relative to the block start
                event = event_all(ev_smp >= begsample & ev_smp <= endsample);
                for e = 1:length(event)
                    event(e).sample = event(e).sample - begsample + 1;
                end

                sequence = seq_all(trl_in_seg, :);

                info             = struct();
                info.participant = pname;
                info.block       = block_id;
                info.version     = version; % marker codes differ between versions (mapped in later steps)
                info.source_file = vhdrs(k).name;
                info.begsample   = begsample; % in the source file
                info.endsample   = endsample;
                info.fs          = hdr.Fs;

                save(fullfile(res_dir, [pname, '-', num2str(block_id), '.mat']), ...
                    'data', 'event', 'sequence', 'info', '-v7.3');

                block_map(end+1, :) = {string(pname), block_id, string(version), string(vhdrs(k).name), ...
                    numel(trl_in_seg), begsample, endsample, ...
                    (endsample - begsample + 1) / hdr.Fs, hdr.Fs};
                clear data event sequence info;
            end
        end

        if block_id ~= n_blocks_expected
            warning('%s: %d blocks (expected %d)', pname, block_id, n_blocks_expected);
        end
    end
end

writetable(block_map, fullfile(res_dir, 'block_map.csv'));

%% trial table (responses from the original events)
% Response window: release to pitch end (fastball 0.50 s, slider 0.57 s) for Go; pitch end + nogo_grace
% for No-Go. A press after the window counts as no press. The nov pitch-end marker (s32) is not used.
codes.jan = struct('iti', 's1', 'cue', 's2', 'release', 's4', 'press', 's32', 'pitch_end', '');
codes.nov = struct('iti', 's1', 'cue', '',   'release', 's2', 'press', 's4',  'pitch_end', 's32');
pitch_dur      = struct('f', 0.50, 'c', 0.57); % pitch duration from release (s); f = fastball, c = slider
cue_to_release = 0.97674;                      % cue start to release (s); jan mean (SD 2 ms), used for nov
nogo_grace     = 0.10;                         % No-Go window extension after pitch end (s)

rows = struct([]);
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(res_dir, [pname, '-*.mat']));
        trial_in_participant = 0;

        for f = 1:length(files)
            disp(['--- ', files(f).name, ' ---']);
            S  = load(fullfile(res_dir, files(f).name), 'event', 'sequence', 'info');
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
                resp_end     = end_t + ~is_go * nogo_grace;
                end_measured = min([t_end(t_end > r & t_end <= t_next), NaN]);

                % the program accepts only the first press after cue start
                press_t     = min([t_press(t_press > max(cue_t, t_prev) & t_press <= t_next), NaN]);
                early_press = press_t < r;
                pressed     = press_t >= r & press_t <= resp_end;
                late_press  = press_t > resp_end;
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
                row.resp_end_time        = resp_end;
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

% summary per participant (check)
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
