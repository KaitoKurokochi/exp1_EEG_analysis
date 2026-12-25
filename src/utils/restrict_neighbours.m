function nb = restrict_neighbours(nb, labels)
% restrict_neighbours: neighbour structure limited to the channels in labels
% Channels not in labels are removed, both as entries and from every neighbour list.
% nb     : FieldTrip neighbour structure (label, neighblabel)
% labels : channel labels of the data

nb = nb(ismember({nb.label}, labels));
for k = 1:numel(nb)
    nb(k).neighblabel = nb(k).neighblabel(ismember(nb(k).neighblabel, labels));
end
end
