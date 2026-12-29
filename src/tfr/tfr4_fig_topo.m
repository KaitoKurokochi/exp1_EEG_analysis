% tfr4_fig_topo: paper figure of the alpha CBPT (main analysis): one vector pdf per topography, placed by
% src/layout/arrange_alpha_topo.jsx (6 rows: Go experienced / novice / difference, No-Go the same; 11 time points).
% Same data and color limits as the figure of tfr2_cbpt: group mean of the alpha power (dB, alpha frequency points
% averaged), symmetric limits shared by all conditions and time points (group rows, difference row).
% Asterisks in the difference rows: channels in a significant CBPT cluster (stat.mask) at that time point.
% read : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (tfr1_participant_avg)
%        result/analysis/{prepro_root}/tfr2_cbpt/{variant}/{condition}.mat (tfr2_cbpt)
% save : result/analysis/{prepro_root}/tfr2_cbpt/{variant}/figure/individual/
%          {condition}_{exp|nov|diff}_{NNN}ms.pdf (NNN = 000, 050, ... 500), colorbar_{grp|diff}.pdf

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root = 'preprocessing'; % same as tfr2_cbpt
variant     = 'minami_bl464';  % same as tfr2_cbpt
band_alpha  = [7, 13];         % Hz, same as tfr2_cbpt
grp_keys    = {'exp', 'nov', 'diff'}; % rows of each condition

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
stat_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr2_cbpt', variant);
ind_dir  = fullfile(stat_dir, 'figure', 'individual');
if ~exist(ind_dir, 'dir')
    mkdir(ind_dir);
end

% figure style (defined here and used below)
topo_px     = 400;  % px, size of the figure of one topography (scaled to topo_cm in Illustrator)
star_size   = 12;   % pt, asterisks of the significant electrodes
star_lw     = 1.0;  % pt, line width of the asterisks
font_size   = 18;   % pt, color bar text
topo_cm     = 2.96; % cm, topography cell in Illustrator (TOPO in arrange_alpha_topo.jsx)
cb_w_cm     = 0.40; % cm, width of the color bar
tick_cm     = 1.30; % cm, room for the tick labels (two decimals)
label_w_cm  = 0.90; % cm, room for the rotated label
pad_l_cm    = 0.20; % cm
pad_r_cm    = 0.20; % cm
pad_v_cm    = 0.30; % cm
cb_tags     = {'grp', 'diff'};
cb_labels   = {'Power (dB)', '\DeltaPower (dB)'};
cb_label_n  = [10, 11]; % characters of the labels (for the height of the pdf)

%% group means and the difference
ga = struct();
for ci = 1:length(conditions)
    for gi = 1:2
        loaded = load(fullfile(data_dir, [grp_keys{gi}, '_', conditions{ci}, '.mat']), 'freq');
        freq_sel = cell(size(loaded.freq));
        for j = 1:length(loaded.freq)
            cfg_sel = [];
            cfg_sel.frequency   = band_alpha;
            cfg_sel.avgoverfreq = 'yes'; % average of the alpha frequency points
            cfg_sel.latency     = [0.0 0.5];
            freq_sel{j} = ft_selectdata(cfg_sel, loaded.freq{j});
        end
        cfg_ga = [];
        cfg_ga.parameter      = 'powspctrm';
        cfg_ga.keepindividual = 'no';
        ga.(conditions{ci}).(grp_keys{gi}) = ft_freqgrandaverage(cfg_ga, freq_sel{:});
    end
    cfg_math = [];
    cfg_math.parameter = 'powspctrm';
    cfg_math.operation = 'x1 - x2';
    ga.(conditions{ci}).diff = ft_math(cfg_math, ga.(conditions{ci}).exp, ga.(conditions{ci}).nov);
    for gi = 1:length(grp_keys)
        ga.(conditions{ci}).(grp_keys{gi}) = rmfield(ga.(conditions{ci}).(grp_keys{gi}), 'cfg');
    end
end

% color limits: symmetric, shared by all conditions and time points (as tfr2_cbpt)
z_grp  = 0;
z_diff = 0;
for ci = 1:length(conditions)
    z_grp  = max([z_grp, max(abs(ga.(conditions{ci}).exp.powspctrm(:))), max(abs(ga.(conditions{ci}).nov.powspctrm(:)))]);
    z_diff = max(z_diff, max(abs(ga.(conditions{ci}).diff.powspctrm(:))));
end
fprintf('color limits: group rows +-%.2f dB, difference rows +-%.2f dB\n', z_grp, z_diff);

%% one pdf per topography
for ci = 1:length(conditions)
    loaded = load(fullfile(stat_dir, [conditions{ci}, '.mat']), 'stat');
    stat = loaded.stat;
    mask = reshape(stat.mask, numel(stat.label), []); % channel x time
    times = ga.(conditions{ci}).exp.time;
    if numel(stat.time) ~= numel(times) || any(abs(stat.time - times) > 1e-6)
        error('time points of the CBPT and of the group means differ (%s)', conditions{ci});
    end

    for gi = 1:length(grp_keys)
        if strcmp(grp_keys{gi}, 'diff')
            z_row = z_diff;
        else
            z_row = z_grp;
        end
        for ti = 1:length(times)
            fig = figure('Visible', 'off', 'Units', 'pixels', 'Position', [0, 0, topo_px, topo_px]);
            cfg_topo = [];
            cfg_topo.parameter   = 'powspctrm';
            cfg_topo.layout      = 'standard_waveguard64_1005_rotated.elc';
            cfg_topo.xlim        = [times(ti), times(ti)];
            cfg_topo.zlim        = [-z_row, z_row];
            cfg_topo.colormap    = 'jet';
            cfg_topo.comment     = 'no';
            cfg_topo.title       = ' ';
            cfg_topo.colorbar    = 'no';
            cfg_topo.interactive = 'no';
            if strcmp(grp_keys{gi}, 'diff') && any(mask(:, ti))
                cfg_topo.highlight        = 'on';
                cfg_topo.highlightchannel = stat.label(mask(:, ti));
                cfg_topo.highlightsymbol  = '*';
                cfg_topo.highlightcolor   = [0 0 0];
                cfg_topo.highlightsize    = star_size;
            else
                cfg_topo.highlight = 'off';
            end
            ft_topoplotTFR(cfg_topo, ga.(conditions{ci}).(grp_keys{gi}));
            set(findobj(gca, 'Type', 'line', 'Marker', '*'), 'LineWidth', star_lw);

            t_ms = 50 * round(times(ti) * 1000 / 50); % nominal 50 ms steps
            exportgraphics(fig, fullfile(ind_dir, sprintf('%s_%s_%03dms.pdf', conditions{ci}, grp_keys{gi}, t_ms)), ...
                           'ContentType', 'vector');
            close(fig);
        end
    end
    fprintf('%s: saved (significant electrodes at each time point: %s)\n', conditions{ci}, mat2str(sum(mask, 1)));
end

%% color bar pdfs
% height of the pdf: the bar (topo_cm) centered, with room for the rotated label
z_cb = [z_grp, z_diff];
fig_cb_w = pad_l_cm + cb_w_cm + tick_cm + label_w_cm + pad_r_cm;
char_w_cm = font_size * 0.60 / 28.3465; % cm, approximate width of a character
for k = 1:length(cb_tags)
    lbl_half_cm  = cb_label_n(k) * char_w_cm / 2;
    eff_pad_v_cm = max(pad_v_cm, lbl_half_cm - topo_cm / 2);
    fig_cb_h     = eff_pad_v_cm + topo_cm / 2 + lbl_half_cm + pad_v_cm;

    fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', [0, 0, fig_cb_w, fig_cb_h]);
    cb_pos = [pad_l_cm / fig_cb_w, eff_pad_v_cm / fig_cb_h, cb_w_cm / fig_cb_w, topo_cm / fig_cb_h];
    ax = axes(fig, 'Position', cb_pos, 'Visible', 'off');
    colormap(ax, jet(256));
    clim(ax, [-z_cb(k), z_cb(k)]);
    cb = colorbar(ax, 'Position', cb_pos); % position given in the call (as tfr2_cbpt), so that the ticks are drawn
    cb.FontSize   = font_size;
    cb.Ticks      = [-z_cb(k), 0, z_cb(k)];
    cb.TickLabels = {sprintf('%.2f', -z_cb(k)), '0', sprintf('%.2f', z_cb(k))};
    cb.Label.String      = cb_labels{k};
    cb.Label.Interpreter = 'tex';
    cb.Label.FontSize    = font_size;
    cb.Label.Rotation    = 270;
    drawnow;
    % print with the paper = the figure: exportgraphics crops the tick labels and the label of this small figure
    fig.PaperUnits    = 'centimeters';
    fig.PaperSize     = [fig_cb_w, fig_cb_h];
    fig.PaperPosition = [0, 0, fig_cb_w, fig_cb_h];
    print(fig, fullfile(ind_dir, sprintf('colorbar_%s.pdf', cb_tags{k})), '-dpdf', '-vector');
    close(fig);
    fprintf('colorbar_%s: eff_pad_v_cm = %.3f\n', cb_tags{k}, eff_pad_v_cm);
end
fprintf('saved to %s\n', ind_dir);
