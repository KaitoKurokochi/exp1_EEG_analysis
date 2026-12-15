% prepro_ep1000_5blocks: epoch -1000 to 1000 ms with the trials and the ICA of the 5-block analysis.
% Same as prepro_ep1000.m, except
%  - the trials kept are those of result/prepro2 (same as the main analysis; split into 5 blocks as in
%    split_prepro2_into_blocks.m, block = min(ceil(position / 90), n_blocks_in_file))
%  - the ICA applied to each block is the one of prepro3_ica_5blocks.m (no new ICA)
% read : rawdata/, result/prepro1/, prepro2/, additional_analysis/prepro3_5blocks/{pname}-{b}_ica_result.mat
% save : result/additional_analysis/prepro3_5blocks_ep1000/{pname}-{b}.mat, {pname}-{b}_artifact_ICs.mat

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
addpath(fileparts(mfilename('fullpath')));
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
addpath(fullfile(src_dir, 'utils'));
warning(w);

trls_per_block = 90;

old_pre1_dir = fullfile(prj_dir, 'result', 'prepro1');
old_pre2_dir = fullfile(prj_dir, 'result', 'prepro2');
ica_dir      = fullfile(prj_dir, 'result', 'additional_analysis', 'prepro3_5blocks');
res_dir      = fullfile(prj_dir, 'result', 'additional_analysis', 'prepro3_5blocks_ep1000');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

for g = 1:length(groups)
    for i = 1:12
        pname = [groups{g}, num2str(i)]; % like exp1
        data_dir = fullfile(prj_dir, 'rawdata', pname);
        vhdrs = dir(fullfile(data_dir, '*.vhdr'));
        block_offset = 0;

        for v = 1:length(vhdrs)
            vhdr_path = fullfile(data_dir, vhdrs(v).name);
            sequence_path = fullfile(data_dir, ['sequence_', num2str(v), '.csv']);
            seg_id = [pname, '-', num2str(v)];

            % same file list as split_prepro2_into_blocks.m
            if ~exist(fullfile(old_pre2_dir, [seg_id, '.mat']), 'file')
                continue;
            end

            disp(['--- id: ', seg_id, ', start pre-processing ---']);

            % ---- prepro1: filtering, trial definition, resampling, baseline ----
            cfg              = [];
            cfg.dataset      = vhdr_path;
            data = ft_preprocessing(cfg);

            % filtering (1-100)
            disp('--- filtering ---')
            cfg = [];
            cfg.channel       = {'all', '-EOG'};
            cfg.bpfilter      = 'yes';
            cfg.bpfilttype    = 'firws';
            cfg.bpfreq        = [1 100];
            cfg.bsfilter      = 'yes';
            cfg.bsfreq        = [49 51];
            cfg.bsfilttype    = 'firws';
            cfg.continuous    = 'yes';
            data = ft_preprocessing(cfg, data);

            % define trls (trial function depends on the participants)
            disp('--- trial def ---');
            cfg = [];
            if 1 <= i && i <= 5
                cfg.trialfun       = 'mytrialfun_2';
            elseif 6 <= i && i <= 12
                cfg.trialfun       = 'mytrialfun';
            end
            cfg.headerfile     = vhdr_path;
            cfg.sequencefile   = sequence_path;
            cfg = ft_definetrial(cfg);
            data = ft_redefinetrial(cfg, data);

            % down sampling rate
            disp('--- resampling ---');
            cfg = [];
            cfg.resamplefs = 256;
            cfg.detrend    = 'no';
            data = ft_resampledata(cfg, data);

            % baseline correction (-100 - 0 ms)
            disp('--- baseline correction ---');
            cfg = [];
            cfg.demean        = 'yes';
            cfg.baselinewindow = [-0.1 0.0];
            data = ft_preprocessing(cfg, data);

            % ---- prepro2 and block assignment (same as split_prepro2_into_blocks.m) ----
            old1 = load(fullfile(old_pre1_dir, [seg_id, '.mat'])); % old1.data
            old2 = load(fullfile(old_pre2_dir, [seg_id, '.mat'])); % old2.data

            % consistency check: same trials in the same order
            if numel(data.trial) ~= numel(old1.data.trial) || ~isequaln(data.trialinfo, old1.data.trialinfo)
                error('%s: trial list differs between new and main prepro1', seg_id);
            end

            n_before = size(old1.data.sampleinfo, 1);
            n_blocks_in_file = max(1, round(n_before / trls_per_block));
            is_kept = ismember(old1.data.sampleinfo, old2.data.sampleinfo, 'rows');
            [~, pos_pre1] = ismember(old2.data.sampleinfo, old1.data.sampleinfo, 'rows');
            block_of_pre1 = zeros(n_before, 1);
            block_of_pre1(pos_pre1) = min(ceil(pos_pre1 / trls_per_block), n_blocks_in_file);
            clear old1 old2;

            % ---- prepro3: apply the stored ICA of each block ----
            for b = 1:n_blocks_in_file
                block_id = block_offset + b;
                id = [pname, '-', num2str(block_id)];

                cfg = [];
                cfg.trials = find(is_kept & block_of_pre1 == b);
                data_block = ft_selectdata(cfg, data);
                fprintf('%s: %d trials\n', id, numel(cfg.trials));

                ica_old = load(fullfile(ica_dir, [id, '_ica_result.mat'])); % ica_old.ica_result
                [data_block, artifact_ICs] = my_applyica(data_block, ica_old.ica_result);

                out.data = data_block; % keep 'data' (whole segment) for the next block
                save(fullfile(res_dir, [id, '.mat']), '-struct', 'out', 'data', '-v7.3');
                save(fullfile(res_dir, [id, '_artifact_ICs.mat']), 'artifact_ICs');
                clear ica_old data_block out;
            end
            block_offset = block_offset + n_blocks_in_file;
            clear data;
        end
    end
end
