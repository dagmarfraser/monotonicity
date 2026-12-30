function compareWithSiZerAndMSinference(options)
%COMPAREWITHSIZERANDMSINFERENCE findMonotonicSegments beside two published R packages.
%   compareWithSiZerAndMSinference() gives the same simulated curves to both methods of
%   findMonotonicSegments and to the CRAN packages SiZer (Chaudhuri & Marron 1999) and
%   MSinference (Khismatullina & Vogt 2020), and saves the results, with a manifest, in
%   validation/outputs. It needs Rscript and both packages; how each is called is set out
%   in runSiZerAndMSinference.R.
%
%   "Untrue" is the share of curves with at least one untrue finding: an increase reported
%   where the true curve has none, or the reverse. At the 0.05 level used throughout, it
%   should be at most 0.05 for multiscale and MSinference, which control it for the whole
%   curve. The R package SiZer controls it for one bandwidth at a time (the paper also has a
%   version for all bandwidths together, p. 813), and its statements are about the smoothed
%   curve, so its share is given for the flat line only: any finding, at any bandwidth.
%
%   "Right" is the share of curves for which the directions found, from left to right, are the
%   true ones, for example rise, fall, rise. SiZer gives one answer per bandwidth, and is
%   counted right if any one of its 41 bandwidths is; the user still has to choose which.
%
%   SiZer works out the noise from the curve. The others are given its true SD.
%
%   Seeds (docs/README_SeedPractice_v001.md in the PowerLawSimulationPreReg project):
%   threefry4x64_20, one substream per condition. The table is for the first master; the
%   others check it.
%
%   Options: Masters (default [20261130 1729 271828]), NumCurves (default 200), OutName.
arguments
    options.Masters (1,:) double {mustBeInteger, mustBeNonnegative} = [20261130 1729 271828]
    options.NumCurves (1,1) double {mustBeInteger, mustBePositive} = 200
    options.OutName (1,1) string = "compareWithSiZerAndMSinference"
end
here = string(fileparts(mfilename("fullpath")));
addpath(fullfile(here, "..", "toolbox"));

conditions = table(Size=[0 3], VariableTypes=["string" "double" "double"], ...
    VariableNames=["curve" "points" "noiseSD"]);
for curve = ["flat" "line" "peak" "wave"]
    for points = [50 100]
        for noiseSD = [0.007 0.02]
            conditions(end+1, :) = {curve, points, noiseSD}; %#ok<AGROW>
        end
    end
end

nMasters = numel(options.Masters);
manifest = repmat(conditions, nMasters, 1);
manifest.master = repelem(options.Masters(:), height(conditions), 1);
manifest.substream = repmat((1:height(conditions)).', nMasters, 1);
manifest.numCurves(:) = options.NumCurves;

shares = zeros(height(manifest), 8);
parfor i = 1:height(manifest)
    shares(i, :) = runCondition(manifest(i, :), here);
end

isFirst = manifest.master == options.Masters(1);
lines = [
    sprintf("master %d, %d curves per row; R packages SiZer and MSinference, versions %s", ...
        options.Masters(1), options.NumCurves, packageVersions())
    tableLines(conditions, shares(isFirst, :))
    ];
for master = options.Masters(2:end)
    lines(end+1, 1) = agreementLine(master, options.Masters(1), shares(manifest.master == master, :), ...
        shares(isFirst, :), options.NumCurves); %#ok<AGROW>
end
fprintf("%s\n", lines);
writelines(lines, fullfile(here, "outputs", options.OutName + ".txt"));
writetable(manifest, fullfile(here, "outputs", options.OutName + "Manifest.csv"));
end

function shares = runCondition(condition, here)
% Untrue and right, for multiscale, MSinference, SiZer and legacy in turn.
n = condition.points;
x = (1:n)/n;
[trueY, trueDirections] = trueCurve(condition.curve, x);
stream = RandStream("threefry4x64_20", "Seed", condition.master);
stream.Substream = condition.substream;
curves = trueY + condition.noiseSD*randn(stream, condition.numCurves, n);

folder = string(tempname);
mkdir(folder);
cleanUp = onCleanup(@() rmdir(folder, "s"));
writematrix(curves, fullfile(folder, "curves.csv"));
writematrix(condition.noiseSD, fullfile(folder, "noiseSD.csv"));
[status, message] = system(sprintf('"%s" "%s" "%s"', findR(), fullfile(here, "runSiZerAndMSinference.R"), folder));
assert(status == 0, "%s", message);
sizer = readtable(fullfile(folder, "sizer.csv"), TextType="string", Delimiter=",", ...
    Format="%d%f%q");
msinference = readmatrix(fullfile(folder, "msinference.csv"), NumHeaderLines=1);
msinference = reshape(msinference, [], 4);
assert(all(isfinite(msinference), "all") && ~any(ismissing(sizer.directions)), "R returned a missing value.");

outcome = zeros(condition.numCurves, 8);
for i = 1:condition.numCurves
    sd = condition.noiseSD*ones(1, n);
    ours = pointRanges(findMonotonicSegments(x, curves(i, :), 'SigmaY', sd), "stretches", x);
    legacy = pointRanges(findMonotonicSegments(x, curves(i, :), 'SigmaY', sd, 'Method', 'legacy'), "x", x);
    theirs = msinference(msinference(:, 1) == i, 2:4);
    sizerDirections = sizer.directions(sizer.curve == i);
    outcome(i, :) = [
        anyUntrue(ours, trueY),   directionsMet(ours) == trueDirections, ...
        anyUntrue(theirs, trueY), directionsMet(theirs) == trueDirections, ...
        any(sizerDirections ~= "0"), any(sizerDirections == trueDirections), ...
        anyUntrue(legacy, trueY), directionsMet(legacy) == trueDirections];
end
shares = mean(outcome, 1);
if condition.curve == "flat"
    shares(6) = 1 - shares(5);   % right for a flat line: nothing at any bandwidth
else
    shares(5) = NaN;
end
end

function [y, directions] = trueCurve(name, x)
switch name
    case "flat"
        y = zeros(size(x));
        directions = "0";
    case "line"
        y = 0.3*x;
        directions = "+";
    case "peak"
        y = 0.16 - (0.75*x - 0.4).^2;
        directions = "+-";
    case "wave"
        y = 0.1*sin(2*pi*x);
        directions = "+-+";
end
end

function found = pointRanges(segments, field, x)
% One row per finding: direction (1 or -1), first and last point number.
found = zeros(0, 3);
for direction = [1 -1]
    if direction == 1
        list = segments.rise;
    else
        list = segments.fall;
    end
    for k = 1:numel(list)
        limits = list(k).(field);
        if field == "x"
            limits = [min(limits), max(limits)];
        end
        [~, points] = ismember(limits, x);
        found = [found; repmat(direction, size(points, 1), 1), reshape(points, [], 2)]; %#ok<AGROW>
    end
end
end

function untrue = anyUntrue(found, trueY)
% Is there a finding whose stretch has no true step in its direction?
untrue = false;
for k = 1:size(found, 1)
    steps = diff(trueY(found(k, 2):found(k, 3)));
    untrue = untrue || ~any(found(k, 1)*steps > 0);
end
end

function directions = directionsMet(found)
% The directions from left to right, such as "+-+"; "0" if nothing was found. A finding with
% one of the other direction inside it is left out, as findMonotonicSegments does.
direction = found(:, 1);
hasOppositeInside = any(direction ~= direction.' & found(:, 2) <= found(:, 2).' & found(:, 3) >= found(:, 3).', 2);
found = sortrows(found(~hasOppositeInside, :), [2 3]);
if isempty(found)
    directions = "0";
    return
end
changes = [true; diff(found(:, 1)) ~= 0];
signs = ["-" "?" "+"];
directions = join(signs(found(changes, 1) + 2), "");
end

function text = packageVersions()
[status, text] = system(['"' char(findR()) '" -e "cat(as.character(packageVersion(''SiZer'')), ' ...
    'as.character(packageVersion(''MSinference'')), sep='' and '')"']);
assert(status == 0, "%s", text);
text = strtrim(text);
end

function exe = findR()
exe = monotonicity.internal.findRscript("MONOTONICITY_RSCRIPT");
assert(exe ~= "", "Rscript not found.");
end

function lines = tableLines(conditions, shares)
lines = [
    sprintf("%-6s %6s %6s | %-13s | %-13s | %-13s | %-13s", "", "", "noise", ...
        "multiscale", "MSinference", "SiZer", "legacy")
    sprintf("%-6s %6s %6s", "curve", "points", "SD") + join(repmat(" | untrue  right", 1, 4), "")
    ];
for i = 1:height(conditions)
    numbers = replace(compose("%6.3f", shares(i, :)), "   NaN", "     -");
    lines(end+1, 1) = sprintf("%-6s %6d %6.3f", conditions.curve(i), conditions.points(i), conditions.noiseSD(i)) + ...
        sprintf(" | %s %s", numbers); %#ok<AGROW>
end
end

function line = agreementLine(master, firstMaster, shares, first, nCurves)
% Shares from a later master against the first, within 2 binomial SEs of the difference.
allowed = 2*sqrt((first.*(1 - first) + shares.*(1 - shares))/nCurves);
gap = abs(shares - first);
line = sprintf("master %d against %d: %d of %d shares agree within 2 SE, largest gap %.3f", ...
    master, firstMaster, nnz(gap <= allowed), nnz(~isnan(gap)), max(gap, [], "all"));
end
