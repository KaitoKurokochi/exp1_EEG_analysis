function [remove, reason, saved] = my_review_comps(title_str, comps, info, info_names, init_remove, reason_list, position)
% my_review_comps: table window to mark ICA components for removal (manual review)
% Tick Remove, choose a reason and press Save (a ticked row without a reason blocks the save).
% input : title_str   - window title (e.g. block name)
%         comps       - component indices shown (n x 1)
%         info        - n x k cell, extra columns shown read-only (e.g. probabilities)
%         info_names  - 1 x k cell, column names of info
%         init_remove - n x 1 logical, initial ticks
%         reason_list - 1 x r cell of char, reasons offered for a removal (drop-down)
%         position    - window position in pixels [left bottom width height]
% output: remove      - components ticked when saved (m x 1)
%         reason      - reason of each removed component (m x 1 string)
%         saved       - true if "Save" was pressed

remove = [];
reason = strings(0, 1);
saved  = false;
comps  = comps(:);
n      = numel(comps);
k      = numel(info_names);

fig = figure('Name', title_str, 'NumberTitle', 'off', 'MenuBar', 'none', 'ToolBar', 'none', ...
             'Units', 'pixels', 'Position', position);
tbl = uitable(fig, 'Units', 'normalized', 'Position', [0.01 0.07 0.98 0.92], ...
              'Data', [num2cell(comps), info, num2cell(logical(init_remove(:))), repmat({'-'}, n, 1)], ...
              'ColumnName', [{'IC'}, info_names, {'Remove', 'Reason'}], ...
              'ColumnFormat', [repmat({[]}, 1, 1 + k), {'logical'}, {[{'-'}, reason_list]}], ...
              'ColumnEditable', [false(1, 1 + k), true, true], ...
              'ColumnWidth', [{40}, repmat({'auto'}, 1, k), {55}, {115}], ...
              'RowName', []);
uicontrol(fig, 'Style', 'pushbutton', 'String', 'Save', 'Units', 'normalized', ...
          'Position', [0.70 0.01 0.28 0.05], 'Callback', @on_save);
waitfor(fig);

    function on_save(~, ~)
        d    = get(tbl, 'Data');
        tick = cell2mat(d(:, end - 1));
        why  = string(d(:, end));
        if any(tick & why == "-")
            errordlg(sprintf('Choose a reason for IC %s.', mat2str(comps(tick & why == "-")')), 'Reason missing');
            return;
        end
        remove = comps(tick);
        reason = why(tick);
        saved  = true;
        delete(fig);
    end
end
