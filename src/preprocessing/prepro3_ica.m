% prepro3_ica: estimate ICA unmixing matrices on the continuous EEG of every block
% ICA only (components are not removed here; see the next step). One ICA per block, because
% artifacts can differ between blocks. ICA is trained on a copy of the data high-pass filtered at
% 1 Hz, without the first train_skip s of the block (amplifier transient); the unmixing matrix is
% later applied to the 0.1 Hz data of the whole block (Winkler et al., 2015).
% Blocks with an existing result file are skipped, so the script can be re-run after an interruption.
% read : result/preprocessing/prepro2/{pname}-{b}.mat (data)
% save : result/preprocessing/prepro3/{pname}-{b}_ica.mat (ica: unmixing, topo, topolabel, settings)
%        result/preprocessing/prepro3/ica_summary.csv (one row per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
train_hpfreq  = 1;             % high-pass cutoff of the training copy (Hz); Winkler et al. (2015)
train_filt    = 'firws';       % same filter type as prepro1
train_skip    = 7;             % first part of each block left out of training (s); amplifier transient
                               % (settles by 7 s in most blocks; data and trials are kept)
ica_method    = 'runica';      % Infomax (EEGLAB runica); ICLabel was trained on this decomposition
                               % EEGLAB runica is called directly: FieldTrip passes an option it does not accept
ica_extended  = 1;             % extended Infomax: also separates sub-Gaussian sources
ica_lrate     = 0.001;         % initial learning rate; same value pop_runica passes to runica
ica_rndreset  = 'no';          % 'no': fixed random state in runica (reproducibility)
run_blocks    = 'all';         % 'all' or a list of blocks, e.g. {'exp1-1'}

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro3');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% ICA
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));

        for f = 1:length(files)
            [~, bname] = fileparts(files(f).name);
            res_path = fullfile(res_dir, [bname, '_ica.mat']);
            if ~(ischar(run_blocks) && strcmp(run_blocks, 'all')) && ~ismember(bname, run_blocks)
                continue;
            end
            if exist(res_path, 'file')
                disp(['--- ', bname, ': already done ---']);
                continue;
            end
            disp(['--- ', bname, ' ---']);
            load(fullfile(data_dir, files(f).name), 'data');

            % training copy: 1 Hz high-pass
            cfg_hp            = [];
            cfg_hp.hpfilter   = 'yes';
            cfg_hp.hpfilttype = train_filt;
            cfg_hp.hpfreq     = train_hpfreq;
            cfg_hp.usefftfilt = 'yes';
            train = ft_preprocessing(cfg_hp, data);

            % leave out the start of the block
            cfg_sel         = [];
            cfg_sel.latency = [train_skip, Inf];
            train = ft_selectdata(cfg_sel, train);

            % number of components = data rank
            n_chan = numel(train.label);
            n_rank = rank(train.trial{1});

            opt_ica = {'extended', ica_extended, 'lrate', ica_lrate, 'rndreset', ica_rndreset, 'verbose', 'off'};
            if n_rank < n_chan
                opt_ica = [opt_ica, {'pca', n_rank}];
            end
            dat = train.trial{1} - mean(train.trial{1}, 2);
            tic;
            [weights, sphere] = runica(dat, opt_ica{:});
            t_ica = toc;

            ica           = [];
            ica.unmixing  = weights * sphere;       % components = unmixing * channels
            ica.topo      = pinv(ica.unmixing);     % scalp maps (channels x components)
            ica.topolabel = train.label;
            ica.settings  = struct('train_hpfreq', train_hpfreq, 'train_filt', train_filt, ...
                                   'train_skip', train_skip, 'method', ica_method, ...
                                   'extended', ica_extended, 'lrate', ica_lrate, 'rndreset', ica_rndreset);
            ica.n_train   = numel(train.time{1});
            ica.n_rank    = n_rank;
            ica.time_sec  = t_ica;
            save(res_path, 'ica', '-v7.3');
            clear data train dat weights sphere ica;
        end
    end
end

%% summary
% Training samples relative to the squared number of components (rule of thumb: >= 20-30).
res_files = dir(fullfile(res_dir, '*_ica.mat'));
summary = table();
for f = 1:length(res_files)
    S = load(fullfile(res_dir, res_files(f).name), 'ica');
    n_comp = size(S.ica.unmixing, 1);
    summary = [summary; table(erase(string(res_files(f).name), '_ica.mat'), numel(S.ica.topolabel), ...
                              S.ica.n_rank, n_comp, S.ica.n_train, S.ica.n_train / n_comp^2, S.ica.time_sec, ...
                              'VariableNames', {'block', 'n_chan', 'n_rank', 'n_comp', 'n_train', ...
                              'train_per_comp2', 'time_sec'})]; %#ok<AGROW>
end
writetable(summary, fullfile(res_dir, 'ica_summary.csv'));
disp(summary);
