function [cleaned_data, artifact_ICs] = my_applyica(data, ica_old)
%MY_APPLYICA apply a previously computed ICA (my_autoica result) to new epochs
% and remove the same artifact components.
% input:
%   data    : EEG data (fieldtrip format, single-trial base)
%   ica_old : ica_result saved by my_autoica (icaweights, icasphere, icawinv, ic_classification)
% output:
%   cleaned_data : data after removing the artifact ICs
%   artifact_ICs : removed component indices (same criteria as my_autoica)

    [ALLEEG, EEG, CURRENTSET, ALLCOM] = eeglab('nogui'); %#ok<ASGLU>
    EEG = eeg_emptyset;

    % convert fieldtrip format data into EEG format (same as my_autoica)
    num_trl = length(data.trial);
    EEG.data = cat(3, data.trial{:}); % [channel x time x trial]
    EEG.srate = data.fsample;
    EEG.nbchan = size(EEG.data, 1);
    EEG.pnts = size(EEG.data, 2);
    EEG.trials = num_trl;
    EEG.times = (0:EEG.pnts-1) / EEG.srate;
    EEG.chanlocs = struct('labels', data.label);
    EEG = pop_chanedit(EEG, 'lookup', 'standard-10-5-cap385.elp');

    % channel check: same channels as in the ICA
    ica_channels = find(~strcmp(data.label, 'EOG'));
    old_labels = {ica_old.EEG.chanlocs.labels}';
    if ~isequal(old_labels, data.label(:))
        error('channel labels differ from the data used for the stored ICA');
    end

    % set stored ICA
    EEG.icaweights   = ica_old.icaweights;
    EEG.icasphere    = ica_old.icasphere;
    EEG.icawinv      = ica_old.icawinv;
    EEG.icachansind  = ica_channels;
    EEG.icaact       = [];
    EEG = eeg_checkset(EEG);

    % artifact ICs from the stored ICLabel result (same thresholds as my_autoica)
    artifact_threshold = 0.8;
    artifact_threshold_muscle = 0.3;
    cls = ica_old.ic_classification.ICLabel.classifications;
    artifact_ICs = find( ...
        cls(:,2) >= artifact_threshold_muscle | ... % Muscle
        cls(:,3) >= artifact_threshold | ...        % Eye
        cls(:,4) >= artifact_threshold | ...        % Heart
        cls(:,5) >= artifact_threshold | ...        % Line Noise
        cls(:,6) >= artifact_threshold);            % Channel Noise
    fprintf('Removing %d artifact components out of %d total ICs (stored ICA)\n', ...
            length(artifact_ICs), size(EEG.icaweights, 1));

    EEG = pop_subcomp(EEG, artifact_ICs, 0);

    cleaned_data = data;
    cleaned_data.trial = reshape(num2cell(EEG.data, [1, 2]), 1, EEG.trials);
end

