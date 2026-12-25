function EEG = my_ica2eeg(data, ica, chan_file, bname)
% my_ica2eeg: EEGLAB structure of the ICA training copy of one block (as used in prepro3)
% The training copy (high-pass and start skip from ica.settings) is rebuilt from the prepro2 data,
% and the decomposition of prepro3 is attached. Used for ICLabel and for viewing components.
% data      : FieldTrip raw data of one block (prepro2)
% ica       : prepro3 result (unmixing, topo, topolabel, settings)
% chan_file : EEGLAB channel location file for pop_chanedit 'lookup'
% bname     : block name, e.g. 'exp1-1'

% training copy, as in prepro3
cfg_hp            = [];
cfg_hp.hpfilter   = 'yes';
cfg_hp.hpfilttype = ica.settings.train_filt;
cfg_hp.hpfreq     = ica.settings.train_hpfreq;
cfg_hp.usefftfilt = 'yes';
train = ft_preprocessing(cfg_hp, data);

cfg_sel         = [];
cfg_sel.channel = ica.topolabel; % channels of the ICA (other channels of data are left out)
cfg_sel.latency = [ica.settings.train_skip, Inf];
train = ft_selectdata(cfg_sel, train);
if ~isequal(train.label, ica.topolabel)
    error('%s: channel labels differ between data and ICA', bname);
end

% EEGLAB structure (ICLabel re-references the maps to the average internally)
EEG          = eeg_emptyset;
EEG.setname  = bname;
EEG.data     = train.trial{1};
EEG.srate    = train.fsample;
EEG.nbchan   = size(EEG.data, 1);
EEG.pnts     = size(EEG.data, 2);
EEG.trials   = 1;
EEG.xmin     = train.time{1}(1);
EEG.chanlocs = struct('labels', train.label');
EEG = pop_chanedit(EEG, 'lookup', chan_file);
EEG.icaweights  = ica.unmixing;
EEG.icasphere   = eye(EEG.nbchan);
EEG.icawinv     = ica.topo;
EEG.icachansind = 1:EEG.nbchan;
EEG = eeg_checkset(EEG);
end
