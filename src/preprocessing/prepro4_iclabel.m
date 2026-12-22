% prepro4_iclabel: classify the ICA components of every block with ICLabel and choose those to remove
% Components are only selected here (applied in prepro5). ICLabel is run on the same 1 Hz high-pass
% training copy that prepro3 used for the decomposition (settings read from ica.settings).
% Removal is conservative (Cohen, 2014, ch. 8): stereotyped non-brain sources with a high probability
% (Eye, Heart, Line Noise, Channel Noise). Muscle components are kept; trials with remaining EMG are
% handled by trial rejection (prepro7). The previous rule (my_autoica: Muscle >= 0.3, others >= 0.8)
% is also counted in the summary for comparison.
% Blocks without a prepro3 result are skipped; blocks with an existing result file are skipped.
% read : result/preprocessing/prepro2/{pname}-{b}.mat (data)
%        result/preprocessing/prepro3/{pname}-{b}_ica.mat (ica)
% save : result/preprocessing/prepro4/{pname}-{b}_iclabel.mat (iclabel: classifications, removed, settings)
%        result/preprocessing/prepro4/iclabel_summary.csv (one row per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
iclabel_version = 'default';     % ICLabel classifier version
rm_classes      = {'Eye', 'Heart', 'Line Noise', 'Channel Noise'}; % classes removed
rm_thresh       = 0.8;           % removed if the probability of one of rm_classes >= this value
old_classes     = {'Muscle', 'Eye', 'Heart', 'Line Noise', 'Channel Noise'}; % previous rule (my_autoica),
old_thresh      = [0.3, 0.8, 0.8, 0.8, 0.8];                              % for comparison only
chan_file       = 'standard-10-5-cap385.elp'; % EEGLAB channel location file
run_blocks      = 'all';         % 'all' or a list of blocks, e.g. {'exp1-1'}

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2');
ica_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro3');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro4');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

eeglab('nogui'); % adds the ICLabel plugin to the path

%% ICLabel
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));

        for f = 1:length(files)
            [~, bname] = fileparts(files(f).name);
            ica_path = fullfile(ica_dir, [bname, '_ica.mat']);
            res_path = fullfile(res_dir, [bname, '_iclabel.mat']);
            if ~(ischar(run_blocks) && strcmp(run_blocks, 'all')) && ~ismember(bname, run_blocks)
                continue;
            end
            if ~exist(ica_path, 'file')
                disp(['--- ', bname, ': no ICA result, skipped ---']);
                continue;
            end
            if exist(res_path, 'file')
                disp(['--- ', bname, ': already done ---']);
                continue;
            end
            disp(['--- ', bname, ' ---']);
            load(fullfile(data_dir, files(f).name), 'data');
            load(ica_path, 'ica');

            % training copy, as in prepro3
            cfg_hp            = [];
            cfg_hp.hpfilter   = 'yes';
            cfg_hp.hpfilttype = ica.settings.train_filt;
            cfg_hp.hpfreq     = ica.settings.train_hpfreq;
            cfg_hp.usefftfilt = 'yes';
            train = ft_preprocessing(cfg_hp, data);

            cfg_sel         = [];
            cfg_sel.latency = [ica.settings.train_skip, Inf];
            train = ft_selectdata(cfg_sel, train);
            if ~isequal(train.label, ica.topolabel)
                error('%s: channel labels differ between data and ICA', bname);
            end

            % EEGLAB structure (ICLabel re-references the maps to the average internally)
            EEG          = eeg_emptyset;
            EEG.setname  = bname;
            EEG.data     = train.trial{1};
            EEG.srate    = train.fsample;
            EEG.nbchan   = size(EEG.data, 1);
            EEG.pnts     = size(EEG.data, 2);
            EEG.trials   = 1;
            EEG.xmin     = train.time{1}(1);
            EEG.chanlocs = struct('labels', train.label');
            EEG = pop_chanedit(EEG, 'lookup', chan_file);
            EEG.icaweights  = ica.unmixing;
            EEG.icasphere   = eye(EEG.nbchan);
            EEG.icawinv     = ica.topo;
            EEG.icachansind = 1:EEG.nbchan;
            EEG = eeg_checkset(EEG);
            EEG = iclabel(EEG, iclabel_version);

            prob    = EEG.etc.ic_classification.ICLabel.classifications; % components x classes
            classes = EEG.etc.ic_classification.ICLabel.classes;
            removed = find(any(prob(:, ismember(classes, rm_classes)) >= rm_thresh, 2));

            old_hit = false(size(prob, 1), 1);
            for c = 1:numel(old_classes)
                old_hit = old_hit | prob(:, strcmp(classes, old_classes{c})) >= old_thresh(c);
            end

            iclabel                 = [];
            iclabel.classifications = prob;
            iclabel.classes         = classes;
            iclabel.removed         = removed;
            iclabel.removed_old     = find(old_hit);
            iclabel.settings        = struct('version', iclabel_version, 'rm_classes', {rm_classes}, ...
                                             'rm_thresh', rm_thresh, 'chan_file', chan_file);
            save(res_path, 'iclabel');
            clear data train EEG ica iclabel;
        end
    end
end

%% summary
% Number of removed components per class (argmax class among the removed ones).
res_files = dir(fullfile(res_dir, '*_iclabel.mat'));
summary = table();
for f = 1:length(res_files)
    S = load(fullfile(res_dir, res_files(f).name), 'iclabel');
    L = S.iclabel;
    [~, top] = max(L.classifications(L.removed, :), [], 2);
    n_top = arrayfun(@(c) sum(top == c), 1:numel(L.classes));
    row = table(erase(string(res_files(f).name), '_iclabel.mat'), size(L.classifications, 1), ...
                numel(L.removed), numel(L.removed_old), ...
                'VariableNames', {'block', 'n_comp', 'n_removed', 'n_removed_old_rule'});
    for c = 1:numel(L.classes)
        row.(['n_', strrep(L.classes{c}, ' ', '_')]) = n_top(c);
    end
    summary = [summary; row]; %#ok<AGROW>
end
writetable(summary, fullfile(res_dir, 'iclabel_summary.csv'));
disp(summary);
