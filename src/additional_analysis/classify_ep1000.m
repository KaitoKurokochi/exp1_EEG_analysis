% classify_ep1000: collect correct trials and concat each group (epoch -1000 to 1000 ms)
% Same as the first part of classification_by_label.m, with ep1000 input/output.
% read : result/prepro3_ep1000/
% save : result/erp_group_cond_ep1000/{group}_{condition}.mat

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir = fullfile(prj_dir, 'result', 'prepro3_ep1000');
res_dir  = fullfile(prj_dir, 'result', 'erp_group_cond_ep1000');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

for gi = 1:length(groups)
    for ci = 1:length(conditions)
        data_all = [];
        for pi = 1:12 % participant index
            for si = 1:5 % segment index
                id = [groups{gi}, num2str(pi), '-', num2str(si)];
                fname = fullfile(data_dir, [id, '.mat']);
                if ~exist(fname, 'file')
                    continue;
                end

                disp(['loading ', id, ' (', conditions{ci}, ')']);
                load(fname); % data

                cfg = [];
                if strcmp(conditions{ci}, 'go')
                    cfg.trials = find(data.trialinfo(:,1) == 1 | data.trialinfo(:,1) == 4);
                elseif strcmp(conditions{ci}, 'nogo')
                    cfg.trials = find(data.trialinfo(:,1) == 2 | data.trialinfo(:,1) == 3);
                end
                data_tmp = ft_selectdata(cfg, data);

                if isempty(data_all)
                    data_all = data_tmp;
                else
                    data_all = ft_appenddata([], data_all, data_tmp);
                end
            end
        end

        data = data_all;
        save(fullfile(res_dir, [groups{gi}, '_', conditions{ci}, '.mat']), 'data', '-v7.3');
    end
end
