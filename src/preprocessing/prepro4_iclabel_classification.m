% prepro4_iclabel_classification: classify the ICA components with ICLabel and select those to remove
% (1) ICLabel probabilities (computed once per block), (2) selection: rule (rm_thresh) + review.csv,
% (3) PNG of the removed components, (4) review GUI. Removal is applied in prepro5.
% read : result/preprocessing/prepro2/ica_256hz/{pname}-{b}.mat (data, 256 Hz; shared)
%        result/{prepro_root}/prepro3/{pname}-{b}_ica.mat (ica)
% save : result/{prepro_root}/prepro4/{pname}-{b}_iclabel.mat (iclabel: classifications, removed, settings)
%        result/{prepro_root}/prepro4/iclabel_summary.csv (one row per block)
%        result/{prepro_root}/prepro4/review.csv (manual decisions: one row per component)
%        result/{prepro_root}/prepro4/auto_removed/{pname}/{pname}-{b}/{pname}-{b}_IC{n}.png (automatic removals)
%        result/{prepro_root}/prepro4/manual_removed/{pname}/{pname}-{b}/{pname}-{b}_IC{n}.png (manual removals)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root     = 'preprocessing';      % 'preprocessing' (main, 63 ch) or 'preprocessing_64ch' (with EOG)
iclabel_version = 'default';     % ICLabel classifier version
rm_classes      = {'Eye', 'Muscle', 'Heart', 'Line Noise', 'Channel Noise'}; % classes removed
rm_thresh       = [0.8, 0.3, 0.3, 0.8, 0.3]; % probability thresholds of rm_classes
chan_file       = 'standard-10-5-cap385.elp'; % EEGLAB channel location file
run_blocks      = 'all';         % 'all' or a list of blocks, e.g. {'exp1-1'}


data_dir    = fullfile(prj_dir, 'result', 'preprocessing', 'prepro2', 'ica_256hz');
ica_dir     = fullfile(prj_dir, 'result', prepro_root, 'prepro3');
res_dir     = fullfile(prj_dir, 'result', prepro_root, 'prepro4');
review_path = fullfile(res_dir, 'review.csv');
auto_fig_dir   = fullfile(res_dir, 'auto_removed');   % property windows of the automatic removals
manual_fig_dir = fullfile(res_dir, 'manual_removed'); % property windows of the manual removals (review)
if ~exist(res_dir, 'dir')
    mkdir(res_dir);
end

eeglab('nogui'); % adds the ICLabel plugin to the path
addpath(fullfile(fileparts(which('iclabel')), 'viewprops')); % pop_viewprops
all_participants = {};
for g = 1:length(groups)
    for j = 1:12
        all_participants{end+1} = [groups{g}, num2str(j)]; %#ok<SAGROW>
    end
end

review = load_review(review_path); % manual decisions so far (see load_review at the end)

%% ICLabel: classification (kept) and selection (recomputed)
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
            % (1) classification: run ICLabel only if the block has no result yet
            if exist(res_path, 'file')
                S = load(res_path, 'iclabel');
                iclabel = S.iclabel;
                prev_removed = iclabel.removed;
            else
                disp(['--- ', bname, ': ICLabel ---']);
                load(fullfile(data_dir, files(f).name), 'data');
                load(ica_path, 'ica');
                EEG = my_ica2eeg(data, ica, chan_file, bname); % training copy of prepro3
                EEG = iclabel(EEG, iclabel_version);
                iclabel                 = [];
                iclabel.classifications = EEG.etc.ic_classification.ICLabel.classifications; % comp x class
                iclabel.classes         = EEG.etc.ic_classification.ICLabel.classes;
                prev_removed = [];
                clear data EEG ica;
            end

            % (2) selection: automatic rule, then the manual decisions
            prob    = iclabel.classifications;
            classes = iclabel.classes;
            if ~all(ismember(rm_classes, classes))
                error('%s: unknown class in rm_classes', bname);
            end
            [~, rm_idx]  = ismember(rm_classes, classes);
            removed_rule = find(any(prob(:, rm_idx) >= rm_thresh, 2));

            rev     = review(review.block == bname, :);
            removed = union(removed_rule, rev.component(rev.decision == "remove"));

            iclabel.removed      = removed(:);
            iclabel.removed_rule = removed_rule(:);
            iclabel.settings     = struct('version', iclabel_version, 'rm_classes', {rm_classes}, ...
                                          'rm_thresh', rm_thresh, 'chan_file', chan_file, ...
                                          'reviewed', ~isempty(rev));
            if ~isequal(prev_removed(:), removed(:))
                fprintf('--- %s: %d components removed (was %d) ---\n', bname, numel(removed), numel(prev_removed));
            end
            save(res_path, 'iclabel');
            clear iclabel S prob removed removed_rule prev_removed rev; % not 'classes': clear option
        end
    end
end

%% summary
% Removed components per class (argmax class).
res_files = dir(fullfile(res_dir, '*_iclabel.mat'));
summary = table();
for f = 1:length(res_files)
    S = load(fullfile(res_dir, res_files(f).name), 'iclabel');
    L = S.iclabel;
    [~, top] = max(L.classifications(L.removed, :), [], 2);
    n_top = arrayfun(@(c) sum(top == c), 1:numel(L.classes));
    row = table(erase(string(res_files(f).name), '_iclabel.mat'), size(L.classifications, 1), ...
                numel(L.removed), numel(L.removed_rule), ...
                'VariableNames', {'block', 'n_comp', 'n_removed', 'n_removed_rule'});
    for c = 1:numel(L.classes)
        row.(['n_', strrep(L.classes{c}, ' ', '_')]) = n_top(c);
    end
    summary = [summary; row]; %#ok<AGROW>
end
writetable(summary, fullfile(res_dir, 'iclabel_summary.csv'));
disp(summary);

%% record of the removals (PNG)
% Property window of each removed component: auto_removed (rule) and manual_removed (review).
fig_participants = 'all';        % 'all', a list (e.g. {'exp9'}) or {} (none)
n_workers        = 6;            % parallel workers (blocks drawn at the same time)

if ischar(fig_participants) && strcmp(fig_participants, 'all')
    fig_participants = all_participants;
end
review = load_review(review_path); % read again: this section may be run alone (Run Section)
jobs = struct('bname', {}, 'data_path', {}, 'ica_path', {}, 'L', {}, 'comps', {}, 'png', {}, 'msg', {});
for p = 1:numel(fig_participants)
    pname = fig_participants{p};
    files = dir(fullfile(data_dir, [pname, '-*.mat']));
    if isempty(files)
        warning('%s: no prepro2 data, skipped', pname);
        continue;
    end
    for f = 1:numel(files)
        [~, bname] = fileparts(files(f).name);
        S = load(fullfile(res_dir, [bname, '_iclabel.mat']), 'iclabel');
        L = S.iclabel;
        auto_comps   = L.removed_rule(:);
        rev          = review(review.block == bname & review.decision == "remove", :);
        manual_comps = setdiff(rev.component, auto_comps);
        auto_png     = sync_png_dir(fullfile(auto_fig_dir, pname, bname), bname, auto_comps);
        manual_png   = sync_png_dir(fullfile(manual_fig_dir, pname, bname), bname, manual_comps);
        todo_comps   = [auto_comps; manual_comps];
        todo_png     = [auto_png; manual_png];
        missing      = ~cellfun(@(x) exist(x, 'file') == 2, todo_png);
        if ~any(missing)
            continue;
        end

        n_auto = numel(auto_comps);
        jobs(end+1) = struct('bname', bname, 'data_path', fullfile(data_dir, files(f).name), ...
                             'ica_path', fullfile(ica_dir, [bname, '_ica.mat']), 'L', L, ...
                             'comps', todo_comps(missing), 'png', {todo_png(missing)}, ...
                             'msg', sprintf('--- %s: PNGs saved for %d of %d automatic and %d of %d manual removals ---', ...
                                            bname, sum(missing(1:n_auto)), n_auto, sum(missing(n_auto + 1:end)), ...
                                            numel(manual_comps))); %#ok<SAGROW>
        clear S L rev;
    end
end
if ~isempty(jobs)
    delete(gcp('nocreate'));                    % new pool: the workers take the EEGLAB path
    parpool('Processes', n_workers);
end
parfor k = 1:numel(jobs)
    EEG = block_eeg(jobs(k).data_path, jobs(k).ica_path, chan_file, jobs(k).bname, jobs(k).L);
    save_props_png(EEG, jobs(k).comps, jobs(k).png);
    disp(jobs(k).msg);
end

%% manual review (GUI)
% Components not removed by the rule are shown (pop_viewprops + table); ticked ones are written to
% review.csv as remove. Re-run the script afterwards to update the selection. Skipped in batch mode.
gui_participants = {'exp4', 'exp8', 'nov4', 'nov10', 'exp1'}; % 'all', a list (e.g. {'exp9'}) or {} (no GUI)
gui_redo         = false;        % false: skip blocks already reviewed
reason_list      = {'Muscle', 'Eye', 'Heart', 'Line Noise', 'Channel Noise', 'Other'}; % reasons for a removal
table_width      = 760;          % width of the table window (pixels); pop_viewprops uses the rest

if ischar(gui_participants) && strcmp(gui_participants, 'all')
    gui_participants = all_participants;
end
if ~usejava('desktop')
    disp('--- review: no desktop (batch run), GUI skipped ---');
    gui_participants = {};
end
review = load_review(review_path); % read again: this section may be run alone (Run Section)
close(findall(0, 'Type', 'figure', '-regexp', 'Name', 'pop_prop_extended|pop_viewprops|components to review|review'));
scr      = get(0, 'ScreenSize');                    % [1 1 width height] (pixels)
win_bot  = 60;                                      % above the taskbar
win_h    = scr(4) - win_bot - 40;                   % below the title bar
for p = 1:numel(gui_participants)
    pname = gui_participants{p};
    files = dir(fullfile(data_dir, [pname, '-*.mat']));
    if isempty(files)
        warning('%s: no prepro2 data, skipped', pname);
        continue;
    end

    for f = 1:numel(files)
        [~, bname] = fileparts(files(f).name);
        if ~gui_redo && any(review.block == bname)
            disp(['--- review: ', bname, ' already reviewed ---']);
            continue;
        end
        S = load(fullfile(res_dir, [bname, '_iclabel.mat']), 'iclabel');
        L = S.iclabel;
        n_comp     = size(L.classifications, 1);
        auto_comps = L.removed_rule(:);                 % removed without review
        p_brain    = L.classifications(:, strcmp(L.classes, 'Brain'));
        [~, order] = sort(p_brain, 'ascend');           % lowest Brain probability first
        rev_comps  = order(~ismember(order, auto_comps)); % reviewed in the GUI

        disp(['--- review: preparing ', bname, ' ---']);
        EEG = block_eeg(fullfile(data_dir, files(f).name), fullfile(ica_dir, [bname, '_ica.mat']), chan_file, bname, L);

        figs_before = findall(0, 'Type', 'figure');
        rm_sel = [];
        rm_why = strings(0, 1);
        saved  = true;
        if ~isempty(rev_comps)
            % pop_viewprops pages (more than 35 components make several) side by side right of the table
            pop_viewprops(EEG, 0, rev_comps');
            pages = findall(0, 'Type', 'figure');
            pages = pages(~ismember(pages, figs_before));
            [~, i_pg] = sort([pages.Number]);
            pages = pages(i_pg);
            page_w = (scr(3) - table_width) / numel(pages);
            for i = 1:numel(pages)
                set(pages(i), 'Units', 'pixels', 'Position', [table_width + (i - 1) * page_w + 1, win_bot, page_w, win_h], ...
                    'Name', sprintf('%s: components to review (%d/%d)', bname, i, numel(pages)));
            end

            cls_name = strrep(strrep(L.classes, 'Line Noise', 'Line N.'), 'Channel Noise', 'Chan N.');
            [~, i_top] = max(L.classifications(rev_comps, :), [], 2);
            info = [num2cell(round(L.classifications(rev_comps, :), 2)), cls_name(i_top)'];
            [rm_sel, rm_why, saved] = my_review_comps(sprintf('%s: review (%d removed automatically)', bname, ...
                                                              numel(auto_comps)), rev_comps, info, ...
                                                      [cls_name, {'Top'}], false(numel(rev_comps), 1), ...
                                                      reason_list, [1, win_bot, table_width, win_h]);
            figs_now = findall(0, 'Type', 'figure');
            close(figs_now(~ismember(figs_now, figs_before))); % overview and component windows
        end
        if ~saved
            disp(['--- review: ', bname, ' not saved ---']);
            continue;
        end

        comps = (1:n_comp)';
        [p_top, i_top] = max(L.classifications, [], 2);
        decision = repmat("keep", n_comp, 1);
        decision(rm_sel) = "remove";
        decision(auto_comps) = "remove_auto";
        reason = strings(n_comp, 1);
        reason(rm_sel) = rm_why;
        reason(auto_comps) = "auto (" + string(L.classes(i_top(auto_comps))') + ")";
        rows = table(repmat(string(bname), n_comp, 1), comps, string(L.classes(i_top)'), p_top, decision, reason, ...
                     repmat(string(datetime('now', 'Format', 'yyyy-MM-dd HH:mm')), n_comp, 1), ...
                     'VariableNames', review.Properties.VariableNames);
        review = [review(review.block ~= bname, :); rows];
        writetable(review, review_path);
        fprintf('--- review: %s saved (%d removed automatically; %d of %d reviewed components marked remove) ---\n', ...
                bname, numel(auto_comps), numel(rm_sel), numel(rev_comps));
        save_props_png(EEG, rm_sel, sync_png_dir(fullfile(manual_fig_dir, pname, bname), bname, rm_sel));
        clear EEG S L rows decision reason;
    end
end

%% local functions
function review = load_review(review_path)
% Manual decisions (block, component, top_class, top_prob, decision, reason, date), empty if no file yet.
% decision: remove_auto (automatic rule, not reviewed), remove or keep (reviewed)
% reason  : auto (class) for remove_auto, one of reason_list for remove, empty for keep
names = {'block', 'component', 'top_class', 'top_prob', 'decision', 'reason', 'date'};
types = {'string', 'double', 'string', 'double', 'string', 'string', 'string'};
if exist(review_path, 'file')
    opts = detectImportOptions(review_path, 'TextType', 'string');
    opts = setvartype(opts, names, types);
    review = readtable(review_path, opts);
else
    review = table('Size', [0 numel(names)], 'VariableTypes', types, 'VariableNames', names);
end
end

function EEG = block_eeg(data_path, ica_path, chan_file, bname, L)
% EEGLAB dataset of the ICA training copy of a block, with the kept ICLabel probabilities
load(data_path, 'data');
load(ica_path, 'ica');
EEG = my_ica2eeg(data, ica, chan_file, bname);
EEG.etc.ic_classification.ICLabel.classifications = L.classifications;
EEG.etc.ic_classification.ICLabel.classes         = L.classes;
EEG.etc.ic_classification.ICLabel.version         = L.settings.version;
EEG.reject.gcompreject = false(1, size(EEG.icaweights, 1));
end

function png = sync_png_dir(bdir, bname, comps)
% PNG paths of comps in bdir (created if missing); PNGs of other components in bdir are deleted
if ~exist(bdir, 'dir')
    mkdir(bdir);
end
png = arrayfun(@(k) fullfile(bdir, sprintf('%s_IC%d.png', bname, k)), comps(:), 'UniformOutput', false);
old = dir(fullfile(bdir, [bname, '_IC*.png']));
for i = 1:numel(old)
    if ~ismember(fullfile(bdir, old(i).name), png)
        delete(fullfile(bdir, old(i).name));
    end
end
end

function save_props_png(EEG, comps, png)
% Property window (pop_viewprops defaults; winhandle 0) of each component saved as PNG and closed
for i = 1:numel(comps)
    fh = pop_prop_extended(EEG, 0, comps(i), 0, {}, {}, 1, 'ICLabel');
    set(fh, 'Visible', 'off');
    exportgraphics(fh, png{i}, 'Resolution', 150);
    close(fh);
end
end
