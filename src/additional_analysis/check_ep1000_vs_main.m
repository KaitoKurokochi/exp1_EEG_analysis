% check_ep1000_vs_main: compare result/prepro3_ep1000 with the main result/prepro3
% in -100 to 500 ms (core_ms). Expect (near) zero difference.

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

new_dir = fullfile(prj_dir, 'result', 'prepro3_ep1000');
old_dir = fullfile(prj_dir, 'result', 'prepro3');
fnames  = dir(fullfile(new_dir, '*.mat'));
fnames  = {fnames(~contains({fnames.name}, {'_artifact_ICs'})).name};

core_ms = [-100, 500];   % comparison window (ms)
fprintf('%-10s %6s %6s | %10s %10s %8s | %10s\n', 'segment', 'n_new', 'n_old', 'rmsdiff', 'rms_old', 'ratio', 'max_win');
ratio_all = nan(numel(fnames), 1);
for fi = 1:numel(fnames)
    n = load(fullfile(new_dir, fnames{fi})); % n.data
    o = load(fullfile(old_dir, fnames{fi})); % o.data
    ss_diff = 0; ss_old = 0; cnt = 0; max_all = 0;
    if numel(n.data.trial) == numel(o.data.trial)
        for t = 1:numel(o.data.trial)
            [~, io, in] = intersect(round(o.data.time{t} * 1000), round(n.data.time{t} * 1000));
            tt = round(o.data.time{t}(io) * 1000);
            d  = o.data.trial{t}(:, io) - n.data.trial{t}(:, in);
            c0 = tt >= core_ms(1) & tt <= core_ms(2); max_all = max(max_all, max(max(abs(d(:, c0)))));
            c = tt >= core_ms(1) & tt <= core_ms(2);
            ss_diff = ss_diff + sum(d(:, c).^2, 'all');
            ss_old  = ss_old  + sum(o.data.trial{t}(:, io(c)).^2, 'all');
            cnt = cnt + numel(d(:, c));
        end
        rd = sqrt(ss_diff / cnt); ro = sqrt(ss_old / cnt);
    else
        rd = NaN; ro = NaN;
    end
    ratio_all(fi) = rd / ro;
    fprintf('%-10s %6d %6d | %10.4f %10.4f %8.4f | %10.4f\n', erase(fnames{fi}, '.mat'), ...
            numel(n.data.trial), numel(o.data.trial), rd, ro, rd / ro, max_all);
end
fprintf('\nrmsdiff/rms_old: median %.4f, max %.4f\n', median(ratio_all, 'omitnan'), max(ratio_all));

% time profile of the difference for one segment (mean |diff| per 100 ms bin)
n = load(fullfile(new_dir, fnames{1})); o = load(fullfile(old_dir, fnames{1}));
edges = -500:100:1000; prof = zeros(1, numel(edges)-1); cn = zeros(1, numel(edges)-1);
for t = 1:numel(o.data.trial)
    [~, io, in] = intersect(round(o.data.time{t} * 1000), round(n.data.time{t} * 1000));
    tt = round(o.data.time{t}(io) * 1000);
    d  = mean(abs(o.data.trial{t}(:, io) - n.data.trial{t}(:, in)), 1);
    for b = 1:numel(prof)
        m = tt >= edges(b) & tt < edges(b+1);
        prof(b) = prof(b) + sum(d(m)); cn(b) = cn(b) + nnz(m);
    end
end
fprintf('\nmean |diff| (uV) per 100 ms bin, %s:\n', fnames{1});
disp([edges(1:end-1); prof ./ cn]);
