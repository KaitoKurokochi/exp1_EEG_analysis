% config_template: copy this file to src/config.m (gitignored) and set prj_dir
prj_dir = 'C:\path\to\exp1_EEG_analysis';

% paths (absolute, independent of the current folder)
old_utils_dir = fullfile(prj_dir, 'src', 'main', 'utils'); % folder before the restructure
if contains(path, old_utils_dir)
    rmpath(old_utils_dir);
end
addpath(fullfile(prj_dir, 'src', 'utils'));

main_channels = {'Cz', 'Fz', 'Pz'};
groups = {'nov', 'exp'};
conditions = {'go', 'nogo'};
