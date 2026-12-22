% prepro0_split_blocks: split raw EEG of every participant into task blocks
% Only reorganizes rawdata into blocks (no filtering, no trial rejection, no response scoring).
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

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

n_blocks_expected = 5;
valid_keys        = {'ff', 'fc', 'cf', 'cc'}; % drop empty or dummy rows in sequence csv

res_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro0');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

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
