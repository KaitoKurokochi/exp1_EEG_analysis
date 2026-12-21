% split_prepro2_into_blocks: split prepro2 data of every participant into 5 blocks (90 trials each)
% Block boundaries are every 90 trials in presentation order, counted on prepro1 (before rejection)
% so that rejected trials do not shift them. Files with fewer than 135 trials count as one block.
% read : result/prepro1/{pname}-{k}.mat, result/prepro2/{pname}-{k}.mat
% save : result/additional_analysis/prepro2_5blocks/{pname}-{b}.mat (b = 1..5)
%        result/additional_analysis/prepro2_5blocks/block_map.csv

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

trls_per_block = 90;
n_blocks_expected = 5;

pre1_dir = fullfile(prj_dir, 'result', 'prepro1');
pre2_dir = fullfile(prj_dir, 'result', 'prepro2');
res_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'prepro2_5blocks');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

block_map = table('Size', [0, 5], ...
    'VariableTypes', {'string', 'double', 'string', 'double', 'double'}, ...
    'VariableNames', {'participant', 'block', 'source_file', 'n_before_rejection', 'n_after_rejection'});

for g = 1:length(groups)
    for j = 1:12
        pname = [groups{g}, num2str(j)];
        block_offset = 0;

        for k = 1:5
            seg_id = [pname, '-', num2str(k)];
            fname_pre2 = fullfile(pre2_dir, [seg_id, '.mat']);
            if ~exist(fname_pre2, 'file')
                continue;
            end
            disp(['--- id: ', seg_id, ', start splitting ---']);

            load(fullfile(pre1_dir, [seg_id, '.mat'])); % data (before rejection)
            sampleinfo_pre1 = data.sampleinfo;
            clear data;
            load(fname_pre2); % data (after rejection)
            data_file = data;
            clear data;

            % block of each remaining trial
            n_before = size(sampleinfo_pre1, 1);
            n_blocks_in_file = max(1, round(n_before / trls_per_block));
            [~, pos_in_file] = ismember(data_file.sampleinfo, sampleinfo_pre1, 'rows');
            block_in_file = min(ceil(pos_in_file / trls_per_block), n_blocks_in_file);

            for b = 1:n_blocks_in_file
                cfg = [];
                cfg.trials = find(block_in_file == b);
                data = ft_selectdata(cfg, data_file);

                block_id = block_offset + b;
                save(fullfile(res_dir, [pname, '-', num2str(block_id), '.mat']), 'data', '-v7.3');

                if b < n_blocks_in_file
                    n_before_block = trls_per_block;
                else
                    n_before_block = n_before - (b - 1) * trls_per_block;
                end
                block_map(end+1, :) = {string(pname), block_id, string(seg_id), n_before_block, length(cfg.trials)};
            end
            block_offset = block_offset + n_blocks_in_file;
            clear data data_file;
        end

        if block_offset ~= n_blocks_expected
            warning('%s: %d blocks (expected %d)', pname, block_offset, n_blocks_expected);
        end
    end
end

writetable(block_map, fullfile(res_dir, 'block_map.csv'));
