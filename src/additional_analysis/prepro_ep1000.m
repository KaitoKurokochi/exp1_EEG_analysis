% prepro_ep1000: prepro1 -> prepro2 -> prepro3 in one script (epoch -1000 to 1000 ms).
% Differences from the main analysis:
%  - utils/mytrialfun*.m cut the epoch from 1.0 s before the trigger (main: 0.5 s)
%  - prepro2: the trials removed in the main analysis (result/prepro2) are removed
%    by trial index (no new visual / 3SD rejection)
%  - prepro3: the ICA of the main analysis (result/prepro3/*_ica_result.mat) is applied
%    and the same components are removed (no new ICA)
% read : rawdata/, result/prepro1/, prepro2/, prepro3/ (main analysis)
% save : result/prepro3_ep1000/{pname}_{i}.mat, {pname}_{i}_artifact_ICs.mat

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
addpath(fileparts(mfilename('fullpath')));
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
addpath(fullfile(src_dir, 'utils'));
warning(w);

old_pre1_dir = fullfile(prj_dir, 'result', 'prepro1');
old_pre2_dir = fullfile(prj_dir, 'result', 'prepro2');
old_pre3_dir = fullfile(prj_dir, 'result', 'prepro3');
res_dir      = fullfile(prj_dir, 'result', 'prepro3_ep1000');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

for g = 1:length(groups)
    for i = 1:12
        pname = [groups{g}, num2str(i)]; % like exp1
        data_dir = fullfile(prj_dir, 'rawdata', pname);
        vhdrs = dir(fullfile(data_dir, '*.vhdr'));

        for v = 1:length(vhdrs)
            vhdr_path = fullfile(data_dir, vhdrs(v).name);
            sequence_path = fullfile(data_dir, ['sequence_', num2str(v), '.csv']);
            seg_id = [pname, '-', num2str(v)];

            disp(['--- id: ', seg_id, ', start pre-processing ---']);

            % ---- prepro1: filtering, trial definition, resampling, baseline ----
            % read raw data 
            cfg              = [];
            cfg.dataset      = vhdr_path;
            data = ft_preprocessing(cfg);
            % save raw data
            % save(fullfile(res_raw_dir, [seg_id, '.mat']), 'data', '-v7.3');

            % filtering (1-100)
            disp('--- filtering ---')
            cfg = [];
            % remove EOG 
            cfg.channel       = {'all', '-EOG'};
            % band-pass filter
            cfg.bpfilter      = 'yes';
            cfg.bpfilttype    = 'firws';
            cfg.bpfreq        = [1 100];
            % band-stop filter
            cfg.bsfilter      = 'yes';
            cfg.bsfreq        = [49 51];
            cfg.bsfilttype    = 'firws';
            cfg.continuous    = 'yes'; 
            data = ft_preprocessing(cfg, data);

            % define trls
            disp('--- trial def ---');
            cfg = [];
            % trial function depends on the participants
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

            % ---- prepro2: remove the same trials as in the main analysis ----
            disp('--- remove trials (same as main analysis) ---');
            old1 = load(fullfile(old_pre1_dir, [seg_id, '.mat'])); % old1.data
            old2 = load(fullfile(old_pre2_dir, [seg_id, '.mat'])); % old2.data
            is_kept = ismember(old1.data.sampleinfo, old2.data.sampleinfo, 'rows');

            % consistency check: same trials in the same order
            if numel(data.trial) ~= numel(old1.data.trial) || ~isequaln(data.trialinfo, old1.data.trialinfo)
                error('%s: trial list differs between new and main prepro1', seg_id);
            end

            cfg = [];
            cfg.trials = find(is_kept);
            data = ft_preprocessing(cfg, data);
            fprintf('%d trials removed (same as main analysis), %d kept\n', sum(~is_kept), sum(is_kept));
            clear old1 old2;

            % ---- prepro3: apply the stored ICA of the main analysis (same components removed) ----
            disp('--- apply stored ICA ---');
            ica_old = load(fullfile(old_pre3_dir, [seg_id, '_ica_result.mat'])); % ica_old.ica_result
            [data, artifact_ICs] = my_applyica(data, ica_old.ica_result);

            save(fullfile(res_dir, [seg_id, '.mat']), 'data', '-v7.3');
            save(fullfile(res_dir, [seg_id, '_artifact_ICs.mat']), 'artifact_ICs');
            clear ica_old;
        end
    end
end
