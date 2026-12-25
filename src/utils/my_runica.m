function ica = my_runica(data, settings)
% my_runica: ICA of one block on its training copy (prepro3; also the re-check ICA of prepro5)
% data     : FieldTrip raw data of one block (one trial)
% settings : channels, train_hpfreq, train_filt, train_skip, extended, lrate, rndreset;
%            optional n_comp_max (upper limit of the number of components)
% ica      : unmixing, topo, topolabel, settings, n_train, n_rank, time_sec

% training copy: high-pass, start left out
cfg_hp            = [];
cfg_hp.hpfilter   = 'yes';
cfg_hp.hpfilttype = settings.train_filt;
cfg_hp.hpfreq     = settings.train_hpfreq;
cfg_hp.usefftfilt = 'yes';
train = ft_preprocessing(cfg_hp, data);

cfg_sel         = [];
cfg_sel.channel = settings.channels;
cfg_sel.latency = [settings.train_skip, Inf];
train = ft_selectdata(cfg_sel, train);

% number of components = data rank
n_chan = numel(train.label);
n_rank = rank(train.trial{1});
if isfield(settings, 'n_comp_max')
    n_rank = min(n_rank, settings.n_comp_max);
end
opt_ica = {'extended', settings.extended, 'lrate', settings.lrate, 'rndreset', settings.rndreset, 'verbose', 'off'};
if n_rank < n_chan
    opt_ica = [opt_ica, {'pca', n_rank}];
end
dat = train.trial{1} - mean(train.trial{1}, 2);
tic;
[weights, sphere] = runica(dat, opt_ica{:});
t_ica = toc;

ica           = [];
ica.unmixing  = weights * sphere;       % components = unmixing * channels
ica.topo      = pinv(ica.unmixing);     % scalp maps (channels x components)
ica.topolabel = train.label;
ica.settings  = settings;
ica.n_train   = numel(train.time{1});
ica.n_rank    = n_rank;
ica.time_sec  = t_ica;
end
