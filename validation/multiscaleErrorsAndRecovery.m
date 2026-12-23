function multiscaleErrorsAndRecovery(options)
%MULTISCALEERRORSANDRECOVERY How often is each method wrong, and how often does it find what is there?
%   multiscaleErrorsAndRecovery() runs both methods of findMonotonicSegments on the
%   same simulated curves, whose rises and falls are known, and saves the results,
%   with a manifest, in validation/outputs.
%
%   "Untrue" is the share of curves with at least one untrue finding: something
%   reported as rising that contains no true rise, or as falling with no true fall.
%   For "multiscale" this is checked for every stretch, and should be at most 0.05.
%   For "legacy", which makes no such promise, it is checked for every segment.
%
%   "Recovered" is the share with the right number of rises and falls, each covering
%   at least 80% of the true one. For a flat line it is the share with nothing found.
%
%   "Overrun" is the largest share of a segment that lies outside the true rise or fall,
%   averaged over the curves with the right number of them. It shows what it costs to
%   let a rise and a fall meet at one point, most of all on the flat top.
%
%   Curves on x from 0 to 0.75: a line, a peak, a wave and a flat line, as in
%   defaultSensitivity, and a rise and a fall with a level third between them (flat top).
%   The noise has SD 0.03. The kinds of noise are
%     independent   normal, unrelated from one x to the next
%     uneven        the same, with an SD rising from 0.01 to 0.05 along x
%     skewed        exponential, centred on 0
%     offsets       independent, plus a constant of SD 0.09 for each row
%     drift 0.5     each row is a series whose neighbouring values correlate 0.5
%     drift 0.9     the same, with 0.9
%   The last three break what the multiscale method assumes, or strain it. "Warned" is
%   the share of curves for which it says that the rows are linked.
%
%   y is the mean of the draws for multiscale and their median for legacy, as each
%   is documented.
%
%   Seeds (docs/README_SeedPractice_v001.md in the PowerLawSimulationPreReg project):
%   threefry4x64_20; each curve has its own substream, numbered from its cell and
%   its place in the cell. The tables are for the first master; the others check it.
%
%   Options: Masters (default [20261130 1729 271828]), NumCurves (default 400), OutName.
arguments
    options.Masters (1,:) double {mustBeInteger, mustBeNonnegative} = [20261130 1729 271828]
    options.NumCurves (1,1) double {mustBeInteger, mustBePositive} = 400
    options.OutName (1,1) string = "multiscaleErrorsAndRecovery"
end
here = fileparts(mfilename("fullpath"));
addpath(fullfile(here, "..", "toolbox"));

cells = listCells();
shares = cell(1, numel(options.Masters));
for iMaster = 1:numel(options.Masters)
    shares{iMaster} = runCells(cells, options.Masters(iMaster), options.NumCurves);
end
lines = [
    sprintf("master %d, %d curves per row", options.Masters(1), options.NumCurves)
    tableLines(cells, shares{1})
    agreementLines(options.Masters, shares, options.NumCurves)
    ];
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", options.OutName + ".txt"));

manifest = repmat(cells, numel(options.Masters), 1);
manifest.master = repelem(options.Masters(:), height(cells), 1);
manifest.firstSubstream = repmat(firstSubstream((1:height(cells)).'), numel(options.Masters), 1);
manifest.numCurves(:) = options.NumCurves;
writetable(manifest, fullfile(here, "outputs", options.OutName + "Manifest.csv"));
end

function cells = listCells()
% One row per simulated condition.
cells = table(Size=[0 4], VariableTypes=["string" "string" "double" "double"], ...
    VariableNames=["curve" "noise" "points" "draws"]);
for draws = [3 20 200]
    for points = [10 25 50 100]
        cells(end+1, :) = {"flat", "independent", points, draws}; %#ok<AGROW>
    end
end
for noise = ["uneven" "skewed" "offsets" "drift 0.5" "drift 0.9"]
    for points = [25 50]
        cells(end+1, :) = {"flat", noise, points, 20}; %#ok<AGROW>
    end
end
for curve = ["line" "peak" "wave" "flat top"]
    for draws = [20 200]
        for points = [25 50 100]
            cells(end+1, :) = {curve, "independent", points, draws}; %#ok<AGROW>
        end
    end
end
end

function number = firstSubstream(iCell)
number = iCell*1e5 + 1;
end

function shares = runCells(cells, master, nCurves)
% One row per cell: untrue, recovered and warned for multiscale; untrue and recovered for legacy;
% overrun for both.
shares = zeros(height(cells), 7);
for iCell = 1:height(cells)
    condition = cells(iCell, :);
    [curve, trueRises, trueFalls] = trueCurve(condition.curve);
    x = linspace(0, 0.75, condition.points);
    outcome = zeros(nCurves, 7);
    parfor i = 1:nCurves
        stream = RandStream("threefry4x64_20", "Seed", master);
        stream.Substream = firstSubstream(iCell) + i - 1;
        draws = curve(x) + drawNoise(stream, condition.noise, condition.draws, condition.points);

        warningState = warning("off", "findMonotonicSegments:LinkedRows");
        lastwarn("", "");
        found = findMonotonicSegments(x, mean(draws, 1), 'YReplicates', draws);
        [~, warningId] = lastwarn;
        warning(warningState);
        old = findMonotonicSegments(x, median(draws, 1), 'YReplicates', draws, 'Method', 'legacy');

        outcome(i, :) = [
            anyUntrue(vertcat(found.rise.stretches), x, curve(x)) || ...
                anyUntrue(vertcat(found.fall.stretches), x, -curve(x)), ...
            isRecovered(found.rise, trueRises) && isRecovered(found.fall, trueFalls), ...
            string(warningId) == "findMonotonicSegments:LinkedRows", ...
            anyUntrue(ranges(old.rise), x, curve(x)) || anyUntrue(ranges(old.fall), x, -curve(x)), ...
            isRecovered(old.rise, trueRises) && isRecovered(old.fall, trueFalls), ...
            overrun(found, trueRises, trueFalls), overrun(old, trueRises, trueFalls)];
    end
    shares(iCell, :) = mean(outcome, 1, 'omitnan');
end
end

function [curve, trueRises, trueFalls] = trueCurve(name)
% The curve, and one [from to] per true rise and per true fall.
switch name
    case "flat"
        curve = @(x) zeros(size(x));
        trueRises = zeros(0, 2);
        trueFalls = zeros(0, 2);
    case "line"
        curve = @(x) 0.4*x;
        trueRises = [0 0.75];
        trueFalls = zeros(0, 2);
    case "peak"
        curve = @(x) 0.16 - (x - 0.4).^2;
        trueRises = [0 0.4];
        trueFalls = [0.4 0.75];
    case "wave"
        curve = @(x) 0.1*sin(2*pi*x/0.75);
        trueRises = [0 0.1875; 0.5625 0.75];
        trueFalls = [0.1875 0.5625];
    case "flat top"
        curve = @(x) 0.16*min(1, min(x, 0.75 - x)/0.25);
        trueRises = [0 0.25];
        trueFalls = [0.5 0.75];
end
end

function noise = drawNoise(stream, kind, nDraws, nPoints)
sigma = 0.03;
noise = sigma*randn(stream, nDraws, nPoints);
switch kind
    case "uneven"
        noise = noise.*linspace(0.01, 0.05, nPoints)/sigma;
    case "skewed"
        noise = sigma*(-log(rand(stream, nDraws, nPoints)) - 1);
    case "offsets"
        noise = noise + 3*sigma*randn(stream, nDraws, 1);
    case "drift 0.5"
        noise = drift(noise, 0.5);
    case "drift 0.9"
        noise = drift(noise, 0.9);
end
end

function series = drift(noise, correlation)
% Each row becomes a first-order autoregressive series with the same SD throughout.
series = noise;
for j = 2:size(noise, 2)
    series(:, j) = correlation*series(:, j-1) + sqrt(1 - correlation^2)*noise(:, j);
end
end

function untrue = anyUntrue(stretches, x, trueY)
% Is there a stretch, one [from to] per row, along which trueY never rises?
untrue = false;
for k = 1:size(stretches, 1)
    inside = x >= stretches(k, 1) & x <= stretches(k, 2);
    untrue = untrue || ~any(diff(trueY(inside)) > 0);
end
end

function limits = ranges(segments)
limits = zeros(numel(segments), 2);
for k = 1:numel(segments)
    limits(k, :) = [min(segments(k).x), max(segments(k).x)];
end
end

function ok = isRecovered(found, trueSegments)
% The right number of segments, each covering at least 80% of the true one in the same place.
ok = numel(found) == size(trueSegments, 1);
if ~ok
    return
end
limits = ranges(found);
for i = 1:numel(found)
    from = max(limits(i, 1), trueSegments(i, 1));
    to = min(limits(i, 2), trueSegments(i, 2));
    ok = ok && (to - from) >= 0.8*diff(trueSegments(i, :));
end
end

function share = overrun(found, trueRises, trueFalls)
% Largest share of a segment that lies outside the true rise or fall it belongs to.
% NaN if the number of rises or falls is wrong.
share = NaN;
if numel(found.rise) ~= size(trueRises, 1) || numel(found.fall) ~= size(trueFalls, 1) || isempty([trueRises; trueFalls])
    return
end
limits = [ranges(found.rise); ranges(found.fall)];
trueLimits = [trueRises; trueFalls];
inside = max(0, min(limits(:, 2), trueLimits(:, 2)) - max(limits(:, 1), trueLimits(:, 1)));
share = max(1 - inside./diff(limits, 1, 2));
end

function lines = tableLines(cells, shares)
order = [1 2 6 3 4 5 7];
lines = [
    sprintf("%-8s %-12s %6s %6s | %8s %10s %8s %7s | %8s %10s %8s", "", "", "", "", "multisc.", "", "", "", "legacy", "", "")
    sprintf("%-8s %-12s %6s %6s | %8s %10s %8s %7s | %8s %10s %8s", "curve", "noise", "points", "draws", ...
        "untrue", "recovered", "overrun", "warned", "untrue", "recovered", "overrun")
    ];
for i = 1:height(cells)
    lines(end+1, 1) = sprintf("%-8s %-12s %6d %6d | %8.3f %10.3f %8.3f %7.3f | %8.3f %10.3f %8.3f", ...
        cells.curve(i), cells.noise(i), cells.points(i), cells.draws(i), shares(i, order)); %#ok<AGROW>
end
end

function lines = agreementLines(masters, shares, nCurves)
% Shares from each later master against the first, within 2 binomial SEs of the difference.
lines = strings(0, 1);
first = shares{1}(:, 1:5);  % the shares of curves; overrun is an average
for iMaster = 2:numel(masters)
    other = shares{iMaster}(:, 1:5);
    allowed = 2*sqrt((first.*(1 - first) + other.*(1 - other))/nCurves);
    gap = abs(other - first);
    lines(end+1, 1) = sprintf("master %d against %d: %d of %d shares agree within 2 SE, largest gap %.3f", ...
        masters(iMaster), masters(1), nnz(gap <= allowed), numel(gap), max(gap, [], "all")); %#ok<AGROW>
end
end
