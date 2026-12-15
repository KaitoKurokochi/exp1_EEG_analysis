% prepro3_ica_5blocks: run ICA on each of the 5 blocks of every participant
% New ICA is run (not the ICA of the main analysis), so the removed components can differ from result/prepro3.
% Blocks that already have a result file are skipped, so the script can be re-run after an interruption.
% read : result/additional_analysis/prepro2_5blocks/{pname}-{b}.mat (split_prepro2_into_blocks.m)
% save : result/additional_analysis/prepro3_5blocks/{pname}-{b}.mat, {pname}-{b}_ica_result.mat
%        result/additional_analysis/prepro3_5blocks/ica_counts.csv (components and removed components per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
addpath(fullfile(src_dir, 'utils'));
warning(w);

data_dir = fullfile(prj_dir, 'result', 'additional_analysis', 'prepro2_5blocks');
res_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'prepro3_5blocks');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

counts_path = fullfile(res_dir, 'ica_counts.csv');
if exist(counts_path, 'file')
    ica_counts = readtable(counts_path, 'TextType', 'string');
else
    ica_counts = table('Size', [0, 4], ...
        'VariableTypes', {'string', 'double', 'double', 'double'}, ...
        'VariableNames', {'participant', 'block', 'n_components', 'n_removed'});
end

for g = 1:length(groups)
    for j = 1:12
        for b = 1:5
            id = [groups{g}, num2str(j), '-', num2str(b)];
            fname = fullfile(data_dir, [id, '.mat']);
            if ~exist(fname, 'file')
                warning('%s: block file not found', id);
                continue;
            end
            if exist(fullfile(res_dir, [id, '.mat']), 'file')
                disp(['--- id: ', id, ', already done ---']);
                continue;
            end

            disp(['--- id: ', id, ', start ICA ---']);
            load(fname); % data

            [data, ica_result, artifact_ICs] = my_autoica(data, id);

            save(fullfile(res_dir, [id, '_ica_result.mat']), 'ica_result', '-v7.3');
            save(fullfile(res_dir, [id, '.mat']), 'data', '-v7.3');

            ica_counts(end+1, :) = {string([groups{g}, num2str(j)]), b, size(ica_result.icaweights, 1), length(artifact_ICs)};
            writetable(ica_counts, counts_path);
        end
    end
end
