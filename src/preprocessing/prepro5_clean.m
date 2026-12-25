% prepro5_clean: remove the selected ICA components from the 0.1 Hz data, then drop the ICA-only channels
% Check sections: power spectra before and after the removal; ICA again after the removal (re-check).
% read : result/preprocessing/{data_name}/{pname}-{b}.mat (data, event, sequence, info; shared)
%        result/{prepro_root}/prepro3/{pname}-{b}_ica.mat (ica)
%        result/{prepro_root}/prepro4/{pname}-{b}_iclabel.mat (iclabel)
%        result/{prepro_root}/prepro4/review.csv (blocks reviewed, for run_blocks = 'reviewed')
% save : result/{prepro_root}/prepro5/{pname}-{b}.mat (data cleaned; event, sequence, info passed
%        through; info.ica_removed, info.dropped_channels, info.reref added)
%        result/{prepro_root}/prepro5/psd_check/{pname}-{b}.png (spectra before and after, one per block)
%        result/{prepro_root}/prepro5/psd_check/psd_summary.csv (band power change per block, dB)
%        result/{prepro_root}/prepro5/ica_recheck/{pname}-{b}_ica.mat, _iclabel.mat (re-check ICA, ICLabel)
%        result/{prepro_root}/prepro5/ica_recheck/{pname}-{b}.png (maps of the components flagged again)
%        result/{prepro_root}/prepro5/ica_recheck/recheck_summary.csv (one row per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root   = 'preprocessing';     % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
data_name     = 'prepro2';           % data to clean: 'prepro2' (500 Hz) or 'prepro2/ica_256hz' (256 Hz)
drop_channels = {'EOG', 'M1', 'M2'}; % dropped after the component removal
do_reref      = false;               % false: CPz reference kept; true: average reference
reref_method  = 'avg';               % average reference (used only if do_reref)
reref_channel = 'all';               % channels in the average
run_blocks    = 'all';               % 'all', 'reviewed' (blocks saved in the prepro4 review) or a list, e.g. {'exp1-1'}
overwrite     = false;               % true: blocks already done are cleaned again

data_dir = fullfile(prj_dir, 'result', 'preprocessing', data_name); % shared
ica_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro3');
lab_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro4');
res_dir  = fullfile(prj_dir, 'result', prepro_root, 'prepro5');
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end
if ischar(run_blocks) && strcmp(run_blocks, 'reviewed')
    rev = readtable(fullfile(lab_dir, 'review.csv'), 'TextType', 'string', 'Delimiter', ',');
    run_blocks = cellstr(unique(rev.block))';
    clear rev;
end

%% component removal (and re-reference)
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
            if exist(res_path, 'file') && ~overwrite
                disp(['--- ', bname, ': already done ---']);
                continue;
            end
            disp(['--- ', bname, ' ---']);
            load(fullfile(data_dir, files(f).name), 'data', 'event', 'sequence', 'info');
            load(fullfile(ica_dir, [bname, '_ica.mat']), 'ica');
            load(lab_path, 'iclabel');

            data = remove_comps(data, ica, iclabel.removed); % 0.1 Hz data, stored unmixing matrix

            cfg_sel         = [];
            info.dropped_channels = intersect(drop_channels, data.label, 'stable');
            cfg_sel.channel = setdiff(data.label, drop_channels, 'stable');
            data = ft_selectdata(cfg_sel, data);

            info.ica_removed = iclabel.removed;
            if do_reref
                cfg_ref            = [];
                cfg_ref.reref      = 'yes';
                cfg_ref.refmethod  = reref_method;
                cfg_ref.refchannel = reref_channel;
                data = ft_preprocessing(cfg_ref, data);
                info.reref = struct('method', reref_method, 'channel', reref_channel);
            else
                info.reref = struct('method', 'none', 'channel', '');
            end
            save(res_path, 'data', 'event', 'sequence', 'info', '-v7.3');
            clear data ica iclabel event sequence info;
        end
    end
end

%% check: power spectra before and after the removal
check_blocks = run_blocks;       % 'all' or a list
skip_sec     = 7;                % first seconds left out (s)
seg_len      = 2;                % segment length (s); 0.5 Hz resolution
foi          = 1:0.5:90;         % frequencies of the spectra (Hz)
stop_bands   = [48 52; 87 93];   % band-stop of prepro1 (+-1 Hz); left out of the y-axis range
topo_freq    = [6, 10, 22];      % frequencies of the topographies (Hz)
% bands of psd_summary.csv
bands = struct('name',  {'eye',                  'alpha',                          'muscle',                   'muscle_high'}, ...
               'freq',  {[1 4],                  [8 12],                           [20 45],                    [52 87]}, ...
               'chans', {{'Fp1', 'Fpz', 'Fp2'},  {'Pz', 'POz', 'O1', 'Oz', 'O2'},  {'FT7', 'T7', 'FT8', 'T8'}, {'FT7', 'T7', 'FT8', 'T8'}});
layout       = 'standard_waveguard64_1005_rotated.elc';
font_size    = 18;
fig_size     = [34 26];          % figure size (cm)
png_res      = 150;              % check figures: PNG only

fig_dir = fullfile(res_dir, 'psd_check');
if ~exist(fig_dir, 'dir')
    mkdir(fig_dir);
end
summary = table();
files = dir(fullfile(res_dir, '*.mat'));
for f = 1:numel(files)
    [~, bname] = fileparts(files(f).name);
    if ~(ischar(check_blocks) && strcmp(check_blocks, 'all')) && ~ismember(bname, check_blocks)
        continue;
    end
    if exist(fullfile(fig_dir, [bname, '.png']), 'file') && ~overwrite
        continue;
    end
    disp(['--- ', bname, ' ---']);
    before = load(fullfile(data_dir, [bname, '.mat']), 'data');
    after  = load(fullfile(res_dir, files(f).name), 'data');
    cfg_sel         = [];
    cfg_sel.channel = after.data.label;                 % channels kept after the removal (drop_channels out)
    before.data     = ft_selectdata(cfg_sel, before.data);
    if ~isequal(before.data.label, after.data.label)
        error('%s: channels differ before and after the removal', bname);
    end

    psd = cell(1, 2);                                   % before, after (dB, chan x freq)
    src = {before.data, after.data};
    for k = 1:2
        cfg_seg         = [];
        cfg_seg.toilim  = [src{k}.time{1}(1) + skip_sec, src{k}.time{1}(end)];
        seg             = ft_redefinetrial(cfg_seg, src{k});
        cfg_cut         = [];
        cfg_cut.length  = seg_len;
        cfg_cut.overlap = 0;
        seg             = ft_redefinetrial(cfg_cut, seg);
        cfg_freq        = [];
        cfg_freq.method = 'mtmfft';
        cfg_freq.taper  = 'hanning';
        cfg_freq.output = 'pow';
        cfg_freq.foi    = foi;
        freq            = ft_freqanalysis(cfg_freq, seg);
        freq.powspctrm  = 10 * log10(freq.powspctrm);
        psd{k}          = freq;
    end
    clear before after src seg;

    % summary: change of band power (dB) over the band channels
    row = table(string(bname), 'VariableNames', {'block'});
    for b = 1:numel(bands)
        ch = ismember(psd{1}.label, bands(b).chans);
        fr = psd{1}.freq >= bands(b).freq(1) & psd{1}.freq <= bands(b).freq(2);
        p0 = mean(psd{1}.powspctrm(ch, fr), 'all');
        p1 = mean(psd{2}.powspctrm(ch, fr), 'all');
        row.([bands(b).name, '_before_dB']) = p0;
        row.([bands(b).name, '_after_dB'])  = p1;
        row.([bands(b).name, '_change_dB']) = p1 - p0;
    end
    summary = [summary; row]; %#ok<AGROW>

    % figure: before (left) and after (right) on common scales
    in_stop = any(psd{1}.freq(:) >= stop_bands(:, 1)' & psd{1}.freq(:) <= stop_bands(:, 2)', 2)';
    y_lim = [min(cellfun(@(x) min(x.powspctrm(:, ~in_stop), [], 'all'), psd)), ...
             max(cellfun(@(x) max(x.powspctrm(:, ~in_stop), [], 'all'), psd))];
    z_lim = zeros(numel(topo_freq), 2);
    for t = 1:numel(topo_freq)
        [~, fi] = min(abs(psd{1}.freq - topo_freq(t)));
        v = [psd{1}.powspctrm(:, fi); psd{2}.powspctrm(:, fi)];
        z_lim(t, :) = [min(v), max(v)];
    end
    fig = figure('Units', 'centimeters', 'Position', [2 2 fig_size], 'Color', 'w', 'Visible', 'off');
    titles = {'Before ICA removal', 'After ICA removal'};
    for k = 1:2
        x0 = 0.06 + (k - 1) * 0.48;
        for t = 1:numel(topo_freq)
            axes(fig, 'Position', [x0 + (t - 1) * 0.14, 0.64, 0.13, 0.22]);
            cfg_topo           = [];
            cfg_topo.parameter = 'powspctrm';
            cfg_topo.layout    = layout;
            cfg_topo.xlim      = [topo_freq(t), topo_freq(t)];
            cfg_topo.zlim      = z_lim(t, :);
            cfg_topo.colormap  = 'jet';
            cfg_topo.style     = 'straight';
            cfg_topo.marker    = 'off';
            cfg_topo.comment   = 'no';
            cfg_topo.colorbar  = 'no';
            cfg_topo.figure    = 'gca';
            ft_topoplotER(cfg_topo, psd{k});
            title(sprintf('%.1f Hz', topo_freq(t)), 'FontSize', font_size, 'FontWeight', 'normal');
        end
        axes(fig, 'Position', [x0, 0.10, 0.40, 0.46]);
        hold on;
        plot(psd{k}.freq, psd{k}.powspctrm', 'LineWidth', 1);
        xline(topo_freq, 'k-', 'LineWidth', 1.5);
        hold off;
        xlim([foi(1), foi(end)]);
        ylim(y_lim);
        box on;
        xlabel('Frequency (Hz)');
        ylabel('Power (dB)');
        title(titles{k}, 'FontWeight', 'normal');
        set(gca, 'FontSize', font_size);
    end
    annotation(fig, 'textbox', [0 0.93 1 0.06], 'String', bname, 'EdgeColor', 'none', ...
               'HorizontalAlignment', 'center', 'FontSize', font_size);
    exportgraphics(fig, fullfile(fig_dir, [bname, '.png']), 'Resolution', png_res);
    close(fig);
    clear psd freq;
end
% keep the rows of blocks not checked in this run
sum_path = fullfile(fig_dir, 'psd_summary.csv');
if ~isempty(summary)
    if exist(sum_path, 'file')
        old = readtable(sum_path, 'TextType', 'string');
        if isequal(old.Properties.VariableNames, summary.Properties.VariableNames)
            summary = [old(~ismember(old.block, summary.block), :); summary];
            summary = sortrows(summary, 'block');
        end
    end
    writetable(summary, sum_path);
    disp(summary);
end

%% check: ICA again after the removal (re-check ICA)
% The removed components are taken out of the 256 Hz data and ICA is run again on its training copy
% (settings of prepro3; components = ICA channels - removed). Components that the ICLabel rule of
% prepro4 flags again are counted.
recheck_blocks = run_blocks;  % 'all', 'none' or a list
n_workers      = 10;          % parallel workers (blocks computed at the same time)
chan_file      = 'standard-10-5-cap385.elp'; % EEGLAB channel location file (as prepro4)
iclabel_ver    = 'default';   % ICLabel classifier version (as prepro4)

rc_data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2', 'ica_256hz'); % shared
rc_dir      = fullfile(res_dir, 'ica_recheck');
if ~exist(rc_dir, 'dir')
    mkdir(rc_dir);
end
todo = {};
if ~(ischar(recheck_blocks) && strcmp(recheck_blocks, 'none'))
    files = dir(fullfile(lab_dir, '*_iclabel.mat'));
    for f = 1:numel(files)
        bname = erase(files(f).name, '_iclabel.mat');
        if ~(ischar(recheck_blocks) && strcmp(recheck_blocks, 'all')) && ~ismember(bname, recheck_blocks)
            continue;
        end
        if ~exist(fullfile(rc_dir, [bname, '_ica.mat']), 'file') || overwrite
            todo{end+1} = bname; %#ok<SAGROW>
        end
    end
end
if ~isempty(todo) && isempty(gcp('nocreate'))
    parpool('Processes', n_workers);
end
parfor k = 1:numel(todo)
    recheck_ica(todo{k}, rc_data_dir, ica_dir, lab_dir, rc_dir);
end

% ICLabel of the re-check ICA, rule of prepro4
eeglab('nogui');
files = dir(fullfile(rc_dir, '*_ica.mat'));
summary = table();
for f = 1:numel(files)
    bname   = erase(files(f).name, '_ica.mat');
    lab1    = load(fullfile(lab_dir, [bname, '_iclabel.mat']), 'iclabel');
    lab1    = lab1.iclabel;
    lab_path = fullfile(rc_dir, [bname, '_iclabel.mat']);
    if exist(lab_path, 'file') && ~overwrite
        load(lab_path, 'recheck');
    else
        disp(['--- ', bname, ': re-check ICLabel ---']);
        load(fullfile(rc_data_dir, [bname, '.mat']), 'data');
        ica1 = load(fullfile(ica_dir, [bname, '_ica.mat']), 'ica');
        ica2 = load(fullfile(rc_dir, files(f).name), 'ica');
        data = remove_comps(data, ica1.ica, lab1.removed);
        EEG  = my_ica2eeg(data, ica2.ica, chan_file, bname);
        EEG  = iclabel(EEG, iclabel_ver);
        recheck                 = [];
        recheck.classifications = EEG.etc.ic_classification.ICLabel.classifications;
        recheck.classes         = EEG.etc.ic_classification.ICLabel.classes;
        [~, rm_idx]     = ismember(lab1.settings.rm_classes, recheck.classes);
        recheck.flagged = find(any(recheck.classifications(:, rm_idx) >= lab1.settings.rm_thresh, 2));
        recheck.settings = struct('version', iclabel_ver, 'rm_classes', {lab1.settings.rm_classes}, ...
                                  'rm_thresh', lab1.settings.rm_thresh);
        save(lab_path, 'recheck');

        % maps of the flagged components
        if ~isempty(recheck.flagged)
            n_f = numel(recheck.flagged);
            n_col = min(n_f, 5);
            fig = figure('Visible', 'off', 'Units', 'centimeters', 'Color', 'w', ...
                         'Position', [2, 2, 7 * n_col, 7 * ceil(n_f / n_col)]);
            for c = 1:n_f
                ic = recheck.flagged(c);
                [p_max, i_max] = max(recheck.classifications(ic, :));
                subplot(ceil(n_f / n_col), n_col, c);
                topoplot(EEG.icawinv(:, ic), EEG.chanlocs, 'electrodes', 'off');
                title(sprintf('IC%d %s %.2f', ic, recheck.classes{i_max}, p_max), 'FontWeight', 'normal');
            end
            exportgraphics(fig, fullfile(rc_dir, [bname, '.png']), 'Resolution', png_res);
            close(fig);
        end
        clear data EEG ica1 ica2;
    end
    [~, top] = max(recheck.classifications(recheck.flagged, :), [], 2);
    row = table(string(bname), size(lab1.classifications, 1), numel(lab1.removed), ...
                size(recheck.classifications, 1), numel(recheck.flagged), ...
                'VariableNames', {'block', 'n_comp', 'n_removed', 'n_comp_recheck', 'n_flagged'});
    for c = 1:numel(recheck.classes)
        row.(['n_', strrep(recheck.classes{c}, ' ', '_')]) = sum(top == c);
    end
    summary = [summary; row]; %#ok<AGROW>
end
if ~isempty(summary)
    writetable(summary, fullfile(rc_dir, 'recheck_summary.csv'));
    disp(summary);
end

%% local functions
function data = remove_comps(data, ica, removed)
% remove ICA components from data with a stored unmixing matrix (no demeaning)
cfg_comp           = [];
cfg_comp.method    = 'predetermined unmixing matrix';
cfg_comp.unmixing  = ica.unmixing;
cfg_comp.topolabel = ica.topolabel;
cfg_comp.demean    = 'no';
comp = ft_componentanalysis(cfg_comp, data);

cfg_rej           = [];
cfg_rej.component = removed;
cfg_rej.demean    = 'no';
data = ft_rejectcomponent(cfg_rej, comp, data);
end

function recheck_ica(bname, data_dir, ica_dir, lab_dir, rc_dir)
% re-check ICA of one block: removed components out, ICA again (prepro3 settings); saves {bname}_ica.mat
disp(['--- ', bname, ': re-check ICA ---']);
S   = load(fullfile(data_dir, [bname, '.mat']), 'data');
I   = load(fullfile(ica_dir, [bname, '_ica.mat']), 'ica');
L   = load(fullfile(lab_dir, [bname, '_iclabel.mat']), 'iclabel');
data = remove_comps(S.data, I.ica, L.iclabel.removed);
settings            = I.ica.settings;
settings.channels   = I.ica.topolabel;
settings.n_comp_max = numel(I.ica.topolabel) - numel(L.iclabel.removed);
ica = my_runica(data, settings);
save(fullfile(rc_dir, [bname, '_ica.mat']), 'ica', '-v7.3');
end
