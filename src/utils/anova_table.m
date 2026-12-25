function out = anova_table(rtbl)
% anova_table: ranova table -> one row per effect with F, df1, df2, p and partial eta-squared
names = rtbl.Properties.RowNames;
out = table();
k = 1;
while k <= numel(names)
    e = find(startsWith(names(k:end), 'Error'), 1) + k - 1; % error row of this block
    for r = k:e - 1
        if strcmp(names{r}, '(Intercept)')
            continue;
        end
        ss = rtbl.SumSq(r);
        out = [out; table(string(erase(names{r}, '(Intercept):')), rtbl.F(r), rtbl.DF(r), rtbl.DF(e), ...
                          rtbl.pValue(r), ss / (ss + rtbl.SumSq(e)), ...
                          'VariableNames', {'effect', 'F', 'df1', 'df2', 'p', 'partial_eta2'})]; %#ok<AGROW>
    end
    k = e + 1;
end
end
