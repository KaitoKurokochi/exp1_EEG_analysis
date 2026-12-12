% fig_baseline_topo_cbpt.m
% Group-difference (experienced - novice) topomaps after dB baseline correction with
% three baseline windows, with CBPT significant channels marked (*).
% Rows: baseline window (-100 to 0, -200 to 0, -300 to 0 ms). Columns: 0-500 ms (11 points).
% One figure per condition x band. Alpha -> main/, other bands -> supp/ (delta excluded).
%
% Same processing as stat_freq_cbpt_baseline.m (wavelet -> ft_freqbaseline (db)),
% then trial average per group and subtraction (as stat_freq_cbpt.m, topomap section).
% Colour limits are common to the three baselines and both conditions within a band.
%
% Input : result/erp_group_cond_ep1000/                              (epochs)
%         result/additional_analysis/stat_freq_cbpt_baseline/        (CBPT masks)
% Cache : result/additional_analysis/baseline_group_diff/{cond}_{band}.mat  (variable: diff_bl)
% Output: result/additional_analysis/fig_baseline_topo/{main,supp}/  (fig, png, tiff, svg)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir  = fullfile(prj_dir, 'result', 'erp_group_cond_ep1000');
add_dir   = fullfile(prj_dir, 'result', 'additional_analysis');
stat_dir  = fullfile(add_dir, 'stat_freq_cbpt_baseline');
cache_dir = fullfile(add_dir, 'baseline_group_diff');
res_dir   = fullfile(add_dir, 'fig_baseline_topo');
if ~exist(cache_dir, 'dir'), mkdir(cache_dir); end

% ---- Style (defined once) ----
font_size   = 18;
fig_pos     = [2, 2, 34, 13];                 % cm
topo_cmap   = 'jet';
topo_layout = 'standard_waveguard64_1005_rotated.elc';
hl_symbol   = '*';
hl_size     = 6;
cb_label    = 'Power difference (dB)';
row_labels  = {'-100 to 0 ms', '-200 to 0 ms', '-300 to 0 ms'};

% ---- Bands: {[f_lo f_hi], name, output folder} (delta excluded) ----
bands = { ...
    [4  7],  'Theta',      'supp'; ...
    [7  13], 'alpha',      'main'; ...
    [13 30], 'beta',       'supp'; ...
    [30 45], 'Low_gamma',  'supp'; ...
    [60 95], 'High_gamma', 'supp'};
n_bands = size(bands, 1);

baselines = {[-0.1 0], [-0.2 0], [-0.3 0]};
bl_tags   = {'bl100', 'bl200', 'bl300'};
n_bl      = numel(baselines);
n_cond    = numel(conditions);

for d = unique(bands(:, 3))'
    if ~exist(fullfile(res_dir, d{1}), 'dir'), mkdir(fullfile(res_dir, d{1})); end
end

%% 1. Group difference per baseline (cached)
for fi = 1:n_bands
    band_freq = bands{fi, 1};
    band_name = bands{fi, 2};
    foi   = logspace(log10(band_freq(1)), log10(band_freq(2)), 5);
    width = 3 * (foi / 3) .^ (log(12/3) / log(40/3));   % Minami & Amano (2017)

    for ci = 1:n_cond
        cache_file = fullfile(cache_dir, [conditions{ci}, '_', band_name, '.mat']);
        if exist(cache_file, 'file'), continue; end
        fprintf('group difference: %s %s ...\n', conditions{ci}, band_name);

        freq_raw = struct();
        for gi = 1:length(groups)
            load(fullfile(data_dir, [groups{gi}, '_', conditions{ci}, '.mat'])); % data

            cfg_freq            = [];
            cfg_freq.method     = 'wavelet';
            cfg_freq.output     = 'pow';
            cfg_freq.keeptrials = 'yes';
            cfg_freq.foi        = foi;
            cfg_freq.width      = width;
            cfg_freq.toi        = round((data.time{1}(1) : 0.05 : data.time{1}(end)) * data.fsample) / data.fsample;
            freq_raw.(groups{gi}) = ft_freqanalysis(cfg_freq, data);
            clear data;
        end

        diff_bl = cell(1, n_bl);
        for bi = 1:n_bl
            cfg_bl              = [];
            cfg_bl.baseline     = baselines{bi};
            cfg_bl.baselinetype = 'db';
            avg = struct();
            for gi = 1:length(groups)
                freq_bl = ft_freqbaseline(cfg_bl, freq_raw.(groups{gi}));

                cfg_sel           = [];
                cfg_sel.channel   = {'all', '-EOG'};
                cfg_sel.latency   = [0 0.5];
                cfg_sel.avgoverfreq = 'yes';
                freq_bl = ft_selectdata(cfg_sel, freq_bl);

                cfg_avg            = [];
                cfg_avg.keeptrials = 'no';
                avg.(groups{gi}) = ft_freqdescriptives(cfg_avg, freq_bl);
                clear freq_bl;
            end
            cfg_math           = [];
            cfg_math.operation = 'x1 - x2';
            cfg_math.parameter = 'powspctrm';
            diff_bl{bi} = ft_math(cfg_math, avg.exp, avg.nov);
        end
        save(cache_file, 'diff_bl', '-v7.3');
        clear freq_raw diff_bl avg;
    end
end

%% 2. Colour limits per band (common to baselines and conditions)
zmax = zeros(1, n_bands);
for fi = 1:n_bands
    for ci = 1:n_cond
        s = load(fullfile(cache_dir, [conditions{ci}, '_', bands{fi, 2}, '.mat']));
        for bi = 1:n_bl
            zmax(fi) = max(zmax(fi), max(abs(s.diff_bl{bi}.powspctrm(:))));
        end
    end
end

%% 3. Figures
n_t = 11;
margin_l = 0.07; margin_r = 0.10; margin_b = 0.03; margin_t = 0.10;
cell_w = (1 - margin_l - margin_r) / n_t;
cell_h = (1 - margin_b - margin_t) / n_bl;

for fi = 1:n_bands
    band_name = bands{fi, 2};
    zlim_diff = [-zmax(fi), zmax(fi)];

    for ci = 1:n_cond
        cond = conditions{ci};
        s = load(fullfile(cache_dir, [cond, '_', band_name, '.mat']));

        fig = figure('Visible', 'off', 'Units', 'centimeters', 'Position', fig_pos, 'Color', 'w');
        colormap(fig, topo_cmap);

        for bi = 1:n_bl
            st = load(fullfile(stat_dir, bl_tags{bi}, [cond, '_', band_name, '.mat'])); % stat
            for ti = 1:n_t
                t = st.stat.time(ti);
                mask_t = st.stat.mask(:, ti);
                hl_chan = st.stat.label(mask_t);

                ax = axes('Position', [margin_l + (ti-1)*cell_w, ...
                    1 - margin_t - bi*cell_h, cell_w, cell_h]); %#ok<LAXES>
                cfg_t          = [];
                cfg_t.parameter = 'powspctrm';
                cfg_t.xlim     = [t t];
                cfg_t.layout   = topo_layout;
                cfg_t.zlim     = zlim_diff;
                cfg_t.colorbar = 'no';
                cfg_t.comment  = 'no';
                cfg_t.title    = ' ';
                cfg_t.style    = 'straight';
                if any(mask_t)
                    cfg_t.highlight        = 'on';
                    cfg_t.highlightchannel = hl_chan;
                    cfg_t.highlightsymbol  = hl_symbol;
                    cfg_t.highlightcolor   = [0 0 0];
                    cfg_t.highlightsize    = hl_size;
                else
                    cfg_t.highlight = 'off';
                end
                ft_topoplotTFR(cfg_t, s.diff_bl{bi});

                if bi == 1
                    text(ax, 0, 0.62, sprintf('%d', round(t * 1000)), 'Units', 'normalized', ...
                        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
                        'FontSize', font_size);
                end
                if ti == 1
                    text(ax, -0.15, 0.5, row_labels{bi}, 'Units', 'normalized', ...
                        'HorizontalAlignment', 'center', 'VerticalAlignment', 'bottom', ...
                        'Rotation', 90, 'FontSize', font_size);
                end
            end
        end

        % shared colorbar and time axis label
        cb_ax = axes('Position', [1 - margin_r + 0.02, 0.25, 0.01, 0.5], 'Visible', 'off'); %#ok<LAXES>
        colormap(cb_ax, topo_cmap);
        set(cb_ax, 'CLim', zlim_diff);
        cb = colorbar(cb_ax, 'Location', 'eastoutside');
        cb.Position       = [1 - margin_r + 0.02, 0.25, 0.012, 0.5];
        cb.FontSize       = font_size;
        cb.Label.String   = cb_label;
        cb.Label.FontSize = font_size;
        annotation(fig, 'textbox', [margin_l, 1 - margin_t + 0.045, 1 - margin_l - margin_r, 0.05], ...
            'String', 'Time (ms)', 'EdgeColor', 'none', 'HorizontalAlignment', 'center', ...
            'FontSize', font_size);

        out_base = fullfile(res_dir, bands{fi, 3}, sprintf('baseline_topo_%s_%s', cond, band_name));
        savefig(fig, [out_base, '.fig']);
        exportgraphics(fig, [out_base, '.png'],  'Resolution', 500);
        exportgraphics(fig, [out_base, '.tiff'], 'Resolution', 500);
        saveas(fig, [out_base, '.svg']);
        close(fig);
        fprintf('saved: %s\n', out_base);
    end
end
disp('All done.');
