% fig_group_alpha_topo_timecourse: group-mean alpha power change (dB) topographies, -500 to 500 ms,
% one figure per group x trial type (same layout as the participant check of tfr1), incl. the baseline window.
% Color limits are common to the 4 figures (symmetric).
% read : result/analysis/{prepro_root}/tfr1/{variant}/{group}_{condition}.mat (tfr1_participant_avg)
% save : result/additional_analysis/group_alpha_topo/{prepro_root}/{variant}/{group}_{condition}.{fig,png,tiff,svg}

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
prepro_root    = 'preprocessing';
variant        = 'minami_bl464';
band_alpha     = [7, 13];          % Hz
t_range        = [-0.501, 0.501];  % s, -500 to 500 ms
fig_resolution = 500;              % dpi
group_names    = struct('exp', 'Experienced', 'nov', 'Novice');
cond_names     = {'Go', 'No-Go'};  % same order as conditions

data_dir = fullfile(prj_dir, 'result', 'analysis', prepro_root, 'tfr1', variant);
out_dir  = fullfile(prj_dir, 'result', 'additional_analysis', 'group_alpha_topo', prepro_root, variant);
if ~exist(out_dir, 'dir')
    mkdir(out_dir);
end

%% group mean of the alpha power (dB)
ga = struct();
n_part = struct();
for ci = 1:length(conditions)
    for gi = 1:length(groups)
        loaded = load(fullfile(data_dir, [groups{gi}, '_', conditions{ci}, '.mat']), 'freq', 'tfr_params');
        freq_sel = cell(size(loaded.freq));
        for j = 1:numel(loaded.freq)
            cfg_sel = [];
            cfg_sel.frequency   = band_alpha;
            cfg_sel.avgoverfreq = 'yes';
            cfg_sel.latency     = t_range;
            freq_sel{j} = ft_selectdata(cfg_sel, loaded.freq{j});
        end
        cfg_ga = [];
        cfg_ga.parameter      = 'powspctrm';
        cfg_ga.keepindividual = 'no';
        ga.(conditions{ci}).(groups{gi}) = rmfield(ft_freqgrandaverage(cfg_ga, freq_sel{:}), 'cfg');
        n_part.(groups{gi}) = numel(loaded.freq);
    end
end
baseline_ms = round(loaded.tfr_params.baseline * 1000);

% common color limits of the 4 figures
z_max = 0;
for ci = 1:length(conditions)
    for gi = 1:length(groups)
        z_max = max(z_max, max(abs(ga.(conditions{ci}).(groups{gi}).powspctrm(:))));
    end
end

%% figures
for ci = 1:length(conditions)
    for gi = 1:length(groups)
        title_str = sprintf('%s, %s (n = %d), alpha 7-13 Hz, baseline %d to %d ms', group_names.(groups{gi}), ...
            cond_names{ci}, n_part.(groups{gi}), baseline_ms(1), baseline_ms(2));
        fig = plot_topo_timecourse(ga.(conditions{ci}).(groups{gi}), z_max, title_str);
        fname = fullfile(out_dir, [groups{gi}, '_', conditions{ci}]);
        savefig(fig, [fname, '.fig']);
        exportgraphics(fig, [fname, '.png'], 'Resolution', fig_resolution);
        exportgraphics(fig, [fname, '.tiff'], 'Resolution', fig_resolution);
        saveas(fig, [fname, '.svg']);
        close(fig);
        fprintf('%s %s: saved (z = +-%.2f dB)\n', groups{gi}, conditions{ci}, z_max);
    end
end
