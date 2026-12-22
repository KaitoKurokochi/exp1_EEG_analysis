% prepro5_clean: remove the selected ICA components from the 0.1 Hz data and re-reference to the average
% The unmixing matrix of prepro3 (trained on the 1 Hz copy) is applied to the whole block of the 0.1 Hz
% data of prepro2 (Winkler et al., 2015), and the components chosen in prepro4 are projected out.
% Bad channels are not interpolated. The data are then re-referenced to the average of all channels;
% the recording reference (CPz) is added back as a channel (implicit reference).
% Blocks without a prepro4 result are skipped; blocks with an existing result file are skipped.
% read : result/preprocessing/prepro2/{pname}-{b}.mat (data, event, sequence, info)
%        result/preprocessing/prepro3/{pname}-{b}_ica.mat (ica)
%        result/preprocessing/prepro4/{pname}-{b}_iclabel.mat (iclabel)
% save : result/preprocessing/prepro5/{pname}-{b}.mat (data cleaned and re-referenced; event, sequence,
%        info passed through; info.ica_removed, info.reref added)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
reref_method  = 'avg';    % average reference
reref_channel = 'all';    % channels in the average
implicit_ref  = 'CPz';    % recording reference, added back as a channel of zeros before re-referencing
run_blocks    = 'all';    % 'all' or a list of blocks, e.g. {'exp1-1'}

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2');
ica_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro3');
lab_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro4');
res_dir  = fullfile(prj_dir, 'result', 'preprocessing', 'prepro5');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

%% component removal and re-reference
for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        files = dir(fullfile(data_dir, [pname, '-*.mat']));

        for f = 1:length(files)
            [~, bname] = fileparts(files(f).name);
            lab_path = fullfile(lab_dir, [bname, '_iclabel.mat']);
            res_path = fullfile(res_dir, [bname, '.mat']);
            if ~(ischar(run_blocks) && strcmp(run_blocks, 'all')) && ~ismember(bname, run_blocks)
                continue;
            end
            if ~exist(lab_path, 'file')
                disp(['--- ', bname, ': no ICLabel result, skipped ---']);
                continue;
            end
            if exist(res_path, 'file')
                disp(['--- ', bname, ': already done ---']);
                continue;
            end
            disp(['--- ', bname, ' ---']);
            load(fullfile(data_dir, files(f).name), 'data', 'event', 'sequence', 'info');
            load(fullfile(ica_dir, [bname, '_ica.mat']), 'ica');
            load(lab_path, 'iclabel');

            % components of the 0.1 Hz data with the stored unmixing matrix
            cfg_comp           = [];
            cfg_comp.method    = 'predetermined unmixing matrix';
            cfg_comp.unmixing  = ica.unmixing;
            cfg_comp.topolabel = ica.topolabel;
            cfg_comp.demean    = 'no';
            comp = ft_componentanalysis(cfg_comp, data);

            cfg_rej           = [];
            cfg_rej.component = iclabel.removed;
            cfg_rej.demean    = 'no';
            data = ft_rejectcomponent(cfg_rej, comp, data);

            % average reference with the recording reference added back
            cfg_ref             = [];
            cfg_ref.reref       = 'yes';
            cfg_ref.refmethod   = reref_method;
            cfg_ref.refchannel  = reref_channel;
            cfg_ref.implicitref = implicit_ref;
            data = ft_preprocessing(cfg_ref, data);

            info.ica_removed = iclabel.removed;
            info.reref       = struct('method', reref_method, 'channel', reref_channel, ...
                                      'implicitref', implicit_ref);
            save(res_path, 'data', 'event', 'sequence', 'info', '-v7.3');
            clear data comp ica iclabel event sequence info;
        end
    end
end
