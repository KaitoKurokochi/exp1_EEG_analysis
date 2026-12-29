function s = sig_stars(p)
% sig_stars: significance mark for figures: '***' p < .001, '**' p < .01, '*' p < .05, '' otherwise
if p < 0.001
    s = '***';
elseif p < 0.01
    s = '**';
elseif p < 0.05
    s = '*';
else
    s = '';
end
end
