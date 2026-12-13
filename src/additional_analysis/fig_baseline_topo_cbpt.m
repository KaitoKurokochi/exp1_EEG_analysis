% fig_baseline_topo_cbpt.m
% Group-difference (experienced - novice) topomaps after dB baseline correction with
% three baseline windows (-100 to 0, -200 to 0, -300 to 0 ms), CBPT significant channels
% marked (*). Same workflow as stat_freq_cbpt.m (individual vector PDFs -> Illustrator).
%
% Saves one PDF per condition x band x baseline x time (0-500 ms, 11 points) and one
% colorbar PDF per band. Alpha -> main/, other bands -> supp/ (delta excluded).
% Colour limits are common to the three baselines and both conditions within a band.
% As in stat_freq_cbpt.m section 2, the limit is the maximum of |diff| over the individual
% frequency points (the 5 points are NOT averaged before taking the maximum); the topomaps
% themselves show the mean over the 5 frequency points (ft_topoplotTFR default).
%
% Same processing as stat_freq_cbpt_baseline.m (wavelet -> ft_freqbaseline (db)),
% then trial average per group and subtraction.
%
% Input : result/erp_group_cond_ep1000/                              (epochs)
%         result/additional_analysis/stat_freq_cbpt_baseline/        (CBPT masks)
% Cache : result/additional_analysis/baseline_group_diff_5f/{cond}_{band}.mat  (variable: diff_bl,
%         chan x 5 freq x time; the older baseline_group_diff/ holds frequency-averaged data)
% Output: result/additional_analysis/fig_baseline_topo/{main,supp}/{cond}_individual/
%           {band}_{bl100|bl200|bl300}_{ms}ms.pdf, colorbar_{band}.pdf

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..');
addpath(src_dir);
w = warning('off', 'MATLAB:mpath:nameNonexistentOrNotADirectory');
config;
warning(w);

data_dir  = fullfile(prj_dir, 'result', 'erp_group_cond_ep1000');
add_dir   = fullfile(prj_dir, 'result', 'additional_analysis');
stat_dir  = fullfile(add_dir, 'stat_freq_cbpt_baseline');
cache_dir = fullfile(add_dir, 'baseline_group_diff_5f');
res_dir   = fullfile(add_dir, 'fig_baseline_topo');
if ~exist(cache_dir, 'dir'), mkdir(cache_dir); end

% ---- Style (same values as stat_freq_cbpt.m section 3) ----
topo_sz     = 400;                            % px
topo_cmap   = 'jet';
topo_layout = 'standard_waveguard64_1005_rotated.elc';
hl_symbol   = '*';
hl_size     = 12;
hl_width    = 1.0;
cb_font_sz  = 18;
cb_label    = '\DeltaPower (dB)';
topo_cm_cb  = 2.96;
cb_w_cm     = 0.40;
tick_cm     = 1.00;
label_w_cm  = 0.70;
pad_l_cm    = 0.20;
pad_r_cm    = 0.20;
pad_v_cm    = 0.30;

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

times   = 0:0.05:0.5;
n_times = numel(times);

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
                freq_bl = ft_selectdata(cfg_sel, freq_bl);   % keep the 5 frequency points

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

for fi = 1:n_bands
    fprintf('zlim %s: +/-%.4f\n', bands{fi, 2}, zmax(fi));
end

%% 3. Individual topomap PDFs (vector) and colorbar PDFs
% colorbar figure layout (as stat_freq_cbpt.m section 3)
fig_cb_w     = pad_l_cm + cb_w_cm + tick_cm + label_w_cm + pad_r_cm;
char_w_cm    = cb_font_sz * 0.60 / 28.3465;
lbl_half_cm  = numel(cb_label) * char_w_cm / 2;
eff_pad_v_cm = max(pad_v_cm, lbl_half_cm - topo_cm_cb / 2);
fig_cb_h     = eff_pad_v_cm + topo_cm_cb / 2 + lbl_half_cm + pad_v_cm;
cb_x  = pad_l_cm     / fig_cb_w;
cb_wn = cb_w_cm      / fig_cb_w;
cb_y  = eff_pad_v_cm / fig_cb_h;
cb_hn = topo_cm_cb   / fig_cb_h;

for ci = 1:n_cond
    cond = conditions{ci};

    for fi = 1:n_bands
        band_name = bands{fi, 2};
        out_dir   = fullfile(res_dir, bands{fi, 3}, [cond, '_individual']);
        if ~exist(out_dir, 'dir'), mkdir(out_dir); end
        zlim_diff = [-zmax(fi), zmax(fi)];

        s = load(fullfile(cache_dir, [cond, '_', band_name, '.mat']));

        for bi = 1:n_bl
            st = load(fullfile(stat_dir, bl_tags{bi}, [cond, '_', band_name, '.mat'])); % stat

            for ti = 1:n_times
                t = times(ti);
                [~, d_idx] = min(abs(s.diff_bl{bi}.time - t));
                [~, t_idx] = min(abs(st.stat.time - t));
                mask_t = st.stat.mask(:, t_idx);

                cfg_sel         = [];
                cfg_sel.latency = s.diff_bl{bi}.time(d_idx) * [1 1];
                freq_diff       = ft_selectdata(cfg_sel, s.diff_bl{bi});

                fig_tmp = figure('Visible', 'off', 'Units', 'pixels', ...
                    'Position', [0 0 topo_sz topo_sz]);
                cfg_t          = [];
                cfg_t.colorbar = 'no';
                cfg_t.layout   = topo_layout;
                cfg_t.colormap = topo_cmap;
                cfg_t.zlim     = zlim_diff;
                cfg_t.ylim     = 'maxmin';   % mean over the 5 frequency points (as stat_freq_cbpt.m)
                cfg_t.comment  = 'no';
                cfg_t.title    = ' ';
                if any(mask_t)
                    cfg_t.highlight        = 'on';
                    cfg_t.highlightchannel = find(mask_t);
                    cfg_t.highlightsymbol  = hl_symbol;
                    cfg_t.highlightcolor   = [0 0 0];
                    cfg_t.highlightsize    = hl_size;
                else
                    cfg_t.highlight = 'off';
                end
                ft_topoplotTFR(cfg_t, freq_diff);
                if any(mask_t)
                    set(findobj(gca, 'Type', 'line', 'Marker', hl_symbol), 'LineWidth', hl_width);
                end

                fname_pdf = fullfile(out_dir, ...
                    sprintf('%s_%s_%03dms.pdf', band_name, bl_tags{bi}, round(t * 1000)));
                exportgraphics(fig_tmp, fname_pdf, 'ContentType', 'vector');
                close(fig_tmp);
            end
        end
        fprintf('  [%s] %s: topo PDFs saved\n', cond, band_name);

        % colorbar PDF (same for both conditions, overwritten)
        fig_cb = figure('Visible', 'off', 'Units', 'centimeters', ...
                        'Position', [0, 0, fig_cb_w, fig_cb_h]);
        ax_tmp = axes('Position', [cb_x - 0.001, cb_y, cb_wn, cb_hn], 'Visible', 'off'); %#ok<LAXES>
        colormap(ax_tmp, jet(256));
        set(ax_tmp, 'CLim', zlim_diff, 'CLimMode', 'manual');
        cb2                = colorbar(ax_tmp, 'Location', 'eastoutside');
        cb2.Position       = [cb_x, cb_y, cb_wn, cb_hn];
        cb2.FontSize       = cb_font_sz;
        cb2.Ticks          = [zlim_diff(1), 0, zlim_diff(2)];
        cb2.TickLabels     = {sprintf('%.1f', zlim_diff(1)), '0', sprintf('%.1f', zlim_diff(2))};
        cb2.Label.String   = cb_label;
        cb2.Label.FontSize = cb_font_sz;
        cb2.Label.Rotation = 270;
        drawnow;
        exportgraphics(fig_cb, fullfile(out_dir, sprintf('colorbar_%s.pdf', band_name)), ...
            'ContentType', 'vector');
        close(fig_cb);
    end
end
disp('All done.');
