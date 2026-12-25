% prepro2_downsample: downsample the filtered continuous EEG of every block
% Downsampling only. Event samples are converted to the new sampling rate; only task markers
% ('Stimulus') are kept (recorder markers such as 'New Segment' and 'Impedance' are not used later).
% After downsampling, every block is checked (sampling rate, length, events before/after).
% read : result/preprocessing/prepro1/{pname}-{b}.mat (data, event, sequence, info)
% save : result/preprocessing/prepro2/{pname}-{b}.mat (500 Hz, analysis; event converted; sequence, info passed through)
%        result/preprocessing/prepro2/ica_256hz/{pname}-{b}.mat (256 Hz, ICA and ICLabel only)
%        resample_check.csv in each folder (one row per block)

clear;
src_dir = fullfile(fileparts(mfilename('fullpath')), '..'); % src/
addpath(src_dir);
config;

%% parameters
rates      = struct('fs',   {256,                 500}, ...       % new sampling rate (Hz)
                    'name', {'prepro2/ica_256hz', 'prepro2'});  % ICA (prepro3, prepro4); analysis (prepro5-)
method     = 'resample'; % MATLAB resample with its own anti-aliasing filter
event_type = 'Stimulus'; % event type to keep (task markers)

data_dir = fullfile(prj_dir, 'result', 'preprocessing', 'prepro1');

for r = 1:numel(rates)
    resamplefs = rates(r).fs;
    res_dir    = fullfile(prj_dir, 'result', 'preprocessing', rates(r).name);
    if ~exist(res_dir, 'dir')
        mkdir(res_dir);
    end

    % downsampling
    for g = 1:length(groups)
        for j = 1:12
            pname = [groups{g}, num2str(j)];
            files = dir(fullfile(data_dir, [pname, '-*.mat']));

            for f = 1:length(files)
                if exist(fullfile(res_dir, files(f).name), 'file')
                    continue;
                end
                disp(['--- ', rates(r).name, ': ', files(f).name, ' ---']);
                load(fullfile(data_dir, files(f).name), 'data', 'event', 'sequence', 'info');
                fs_orig = data.fsample;

                cfg_rs            = [];
                cfg_rs.resamplefs = resamplefs;
                cfg_rs.method     = method;
                data = ft_resampledata(cfg_rs, data);

                % keep task markers and convert their samples (1 = first sample of the block) to the new rate
                event = event(strcmp({event.type}, event_type));
                for e = 1:length(event)
                    event(e).sample = round((event(e).sample - 1) * resamplefs / fs_orig) + 1;
                end

                % record the settings
                info.fs       = resamplefs;
                info.resample = struct('fs_orig', fs_orig, 'resamplefs', resamplefs, 'method', method);

                save(fullfile(res_dir, files(f).name), 'data', 'event', 'sequence', 'info', '-v7.3');
                clear data event sequence info;
            end
        end
    end

    % resample check
    % For every block: sampling rate and length of the data, and whether the events keep
    % their number, order, codes and timing (error should be <= half a new sample).
    max_err_allowed = 0.5 / resamplefs * 1000; % ms
    check = table();
    for g = 1:length(groups)
        for j = 1:12
            pname = [groups{g}, num2str(j)];
            files = dir(fullfile(res_dir, [pname, '-*.mat']));

            for f = 1:length(files)
                old = load(fullfile(data_dir, files(f).name), 'event', 'info');
                new = load(fullfile(res_dir,  files(f).name), 'data', 'event');
                old.event = old.event(strcmp({old.event.type}, event_type)); % compare task markers only

                n_orig      = old.info.endsample - old.info.begsample + 1;
                n_new       = numel(new.data.time{1});
                n_expected  = ceil(n_orig * resamplefs / old.info.fs);
                dt          = diff(new.data.time{1});

                same_n      = numel(old.event) == numel(new.event);
                same_codes  = same_n && isequal({old.event.type}, {new.event.type}) ...
                                     && isequal({old.event.value}, {new.event.value});
                t_old       = ([old.event.sample] - 1) / old.info.fs;
                t_new       = ([new.event.sample] - 1) / new.data.fsample;
                if same_n
                    time_err = max(abs(t_new - t_old)) * 1000;                 % ms
                    ivl_err  = max(abs(diff(t_new) - diff(t_old))) * 1000;     % ms, between successive events
                else
                    time_err = NaN;
                    ivl_err  = NaN;
                end
                n_out = sum([new.event.sample] < 1 | [new.event.sample] > n_new);

                pass = new.data.fsample == resamplefs && n_new == n_expected ...
                       && max(abs(dt - 1/resamplefs)) < 1e-9 && same_codes ...
                       && time_err <= max_err_allowed + 1e-6 && n_out == 0;

                [~, bname] = fileparts(files(f).name);
                check = [check; table({bname}, new.data.fsample, n_orig, n_new, n_expected, ...
                                      numel(old.event), numel(new.event), same_codes, ...
                                      time_err, ivl_err, n_out, pass, ...
                                      'VariableNames', {'block', 'fs', 'n_orig', 'n_new', 'n_expected', ...
                                      'n_event_old', 'n_event_new', 'same_codes', ...
                                      'max_time_err_ms', 'max_interval_err_ms', 'n_event_out', 'pass'})]; %#ok<AGROW>
                clear old new;
            end
        end
    end
    writetable(check, fullfile(res_dir, 'resample_check.csv'));
    disp(check);
    disp(['blocks passed: ', num2str(sum(check.pass)), ' / ', num2str(height(check))]);
end
