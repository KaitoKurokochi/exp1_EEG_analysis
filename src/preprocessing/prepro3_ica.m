% prepro3_ica: estimate ICA unmixing matrices on the continuous EEG of every block
% ICA only (components are not removed here; see the next step). One ICA per block, because
% artifacts can differ between blocks. ICA is trained on a copy of the data high-pass filtered at
% 1 Hz, without the first train_skip s of the block (amplifier transient); the unmixing matrix is
% later applied to the 0.1 Hz data of the whole block (Winkler et al., 2015).
% Blocks with an existing result file are skipped, so the script can be re-run after an interruption.
% read : result/preprocessing/prepro2/ica_256hz/{pname}-{b}.mat (data, 256 Hz; shared by every prepro_root)
% save : result/{prepro_root}/prepro3/{pname}-{b}_ica.mat (ica: unmixing, topo, topolabel, settings)
%        result/{prepro_root}/prepro3/ica_summary.csv (one row per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root   = 'preprocessing'; % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
ica_channels  = {'all', '-EOG'}; % channels of the ICA: {'all', '-EOG'} (63 ch) or {'all'} (64 ch)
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
n_workers     = 10;            % parallel workers (blocks computed at the same time)

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2', 'ica_256hz');
res_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro3');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% ICA (blocks in parallel)
todo = {};
for g = 1:length(groups)
    for j = 1:12
        files = dir(fullfile(data_dir, [groups{g}, num2str(j), '-*.mat']));
        for f = 1:length(files)
            [~, bname] = fileparts(files(f).name);
            if ~(ischar(run_blocks) && strcmp(run_blocks, 'all')) && ~ismember(bname, run_blocks)
                continue;
            end
            if exist(fullfile(res_dir, [bname, '_ica.mat']), 'file')
                disp(['--- ', bname, ': already done ---']);
                continue;
            end
            todo{end+1} = bname; %#ok<SAGROW>
        end
    end
end

settings = struct('channels', {ica_channels}, 'train_hpfreq', train_hpfreq, 'train_filt', train_filt, 'train_skip', train_skip, ...
                  'method', ica_method, 'extended', ica_extended, 'lrate', ica_lrate, 'rndreset', ica_rndreset);
if ~isempty(todo) && isempty(gcp('nocreate'))
    parpool('Processes', n_workers);
end
parfor k = 1:numel(todo)
    run_ica(todo{k}, data_dir, res_dir, settings);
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

%% local functions
function run_ica(bname, data_dir, res_dir, settings)
% ICA of one block (training copy: 1 Hz high-pass, start left out); saves {bname}_ica.mat
disp(['--- ', bname, ' ---']);
S = load(fullfile(data_dir, [bname, '.mat']), 'data');
ica = my_runica(S.data, settings);
save(fullfile(res_dir, [bname, '_ica.mat']), 'ica', '-v7.3');
end
