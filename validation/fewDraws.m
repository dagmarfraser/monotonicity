function fewDraws(options)
%FEWDRAWS What goes wrong in the multiscale method when there are few draws?
%   fewDraws() runs findMonotonicSegments on flat curves, on which anything found is
%   false, and saves two tables, with a manifest, in validation/outputs. The share of
%   curves with a false finding should be 0.05.
%
%   Table 1, independent noise. The same draws are given in two ways:
%     draws   as YReplicates, so the method knows how many there are
%     SE      as SigmaY = std(draws)/sqrt(number of draws), which the method takes as
%             exactly known. With few draws it is not, and that costs the error rate.
%
%   Table 2, linked rows. Each row is a series whose neighbouring values correlate 0.5,
%   which the method does not allow for. "Warned" is the share of curves for which it
%   says so, and "false, no warning" the share with a false finding and no warning.
%
%   y is the mean of the draws, and the noise has SD 1.
%
%   Seeds (docs/README_SeedPractice_v001.md in the PowerLawSimulationPreReg project):
%   threefry4x64_20; each curve has its own substream, numbered from its row in the
%   table and its place in the row. The tables give all masters side by side.
%
%   Options: Masters (default [20261130 1729 271828]), NumCurves (default 1000), OutName.
arguments
    options.Masters (1,:) double {mustBeInteger, mustBeNonnegative} = [20261130 1729 271828]
    options.NumCurves (1,1) double {mustBeInteger, mustBePositive} = 1000
    options.OutName (1,1) string = "fewDraws"
end
here = fileparts(mfilename("fullpath"));
addpath(fullfile(here, "..", "toolbox"));

cells = listCells();
nMasters = numel(options.Masters);
shares = NaN(height(cells), 4, nMasters);  % draws, SE, warned, false without warning
for iMaster = 1:nMasters
    for iCell = 1:height(cells)
        shares(iCell, :, iMaster) = runCell(cells(iCell, :), firstSubstream(iCell), ...
            options.Masters(iMaster), options.NumCurves);
    end
end

lines = [
    sprintf("%d flat curves per row; masters %s, side by side", options.NumCurves, join(string(options.Masters), ", "))
    ""
    "1. Independent noise: share of curves with a false finding (should be 0.05)"
    sprintf("%6s %7s   %-24s %-24s", "draws", "points", "given as draws", "given as SE")
    ];
for iCell = find(cells.correlation == 0).'
    lines(end+1) = sprintf("%6d %7d   %-24s %-24s", cells.draws(iCell), cells.points(iCell), ...
        listed(shares(iCell, 1, :)), listed(shares(iCell, 2, :))); %#ok<AGROW>
end
lines = [lines
    ""
    "2. Neighbouring values in a row correlate 0.5: given as draws"
    sprintf("%6s %7s   %-24s %-24s %-24s", "draws", "points", "false finding", "warned", "false, no warning")
    ];
for iCell = find(cells.correlation > 0).'
    lines(end+1) = sprintf("%6d %7d   %-24s %-24s %-24s", cells.draws(iCell), cells.points(iCell), ...
        listed(shares(iCell, 1, :)), listed(shares(iCell, 3, :)), listed(shares(iCell, 4, :))); %#ok<AGROW>
end
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", options.OutName + ".txt"));

manifest = repmat(cells, nMasters, 1);
manifest.master = repelem(options.Masters(:), height(cells), 1);
manifest.firstSubstream = repmat(firstSubstream((1:height(cells)).'), nMasters, 1);
manifest.numCurves(:) = options.NumCurves;
writetable(manifest, fullfile(here, "outputs", options.OutName + "Manifest.csv"));
end

function cells = listCells()
% One row per simulated condition.
cells = [combinations([3 5 10 20 200], [25 50], 0)
    combinations([3 5 10 20], [25 50], 0.5)];
cells.Properties.VariableNames = ["draws" "points" "correlation"];
end

function number = firstSubstream(iCell)
number = iCell*1e5 + 1;
end

function text = listed(values)
text = join(compose("%.3f", values(:).'), "  ");
end

function shares = runCell(condition, first, master, nCurves)
x = 1:condition.points;
outcome = false(nCurves, 4);
parfor i = 1:nCurves
    stream = RandStream("threefry4x64_20", "Seed", master);
    stream.Substream = first + i - 1;
    draws = linkedRows(randn(stream, condition.draws, condition.points), condition.correlation);

    warningState = warning("off", "findMonotonicSegments:LinkedRows");
    lastwarn("", "");
    fromDraws = findMonotonicSegments(x, mean(draws, 1), 'YReplicates', draws);
    [~, warningId] = lastwarn;
    warning(warningState);
    standardError = std(draws, 0, 1)/sqrt(condition.draws);
    fromSE = findMonotonicSegments(x, mean(draws, 1), 'SigmaY', standardError);

    isWarned = string(warningId) == "findMonotonicSegments:LinkedRows";
    outcome(i, :) = [foundAny(fromDraws), foundAny(fromSE), isWarned, foundAny(fromDraws) && ~isWarned];
end
shares = mean(outcome, 1);
end

function series = linkedRows(noise, correlation)
% Each row becomes a first-order autoregressive series with the same SD throughout.
series = noise;
for j = 2:size(noise, 2)
    series(:, j) = correlation*series(:, j-1) + sqrt(1 - correlation^2)*noise(:, j);
end
end

function tf = foundAny(segments)
tf = ~isempty(segments.rise) || ~isempty(segments.fall);
end
