function segments = findMonotonicSegments(x, y, options)
%FINDMONOTONICSEGMENTS Find where a noisy curve rises and where it falls.
%   segments = findMonotonicSegments(x, y, 'YReplicates', draws)
%   segments = findMonotonicSegments(x, y, 'SigmaY', sd)
%   segments = findMonotonicSegments(___, 'Alpha', 0.05)
%   segments = findMonotonicSegments(___, 'Method', 'legacy')
%
% TWO METHODS
%   "multiscale" (default, new in v2.0.0) is a statistical test. It fits a
%   straight line to every stretch of consecutive points, compares each slope
%   with the noise, and uses one cut-off for all stretches together. With a
%   probability of about 1 - Alpha, every stretch reported as rising contains a
%   real rise and every stretch reported as falling contains a real fall.
%
%   "legacy" is the only method up to v1.0.2, and finds the same segments: a
%   descriptive rule with four settings of our own and no control of false
%   findings. Use it to reproduce earlier results.
%
% INPUTS
%   x   Strictly increasing, at least two points. Need not be evenly spaced.
%   y   One value per x. NaN marks a missing value.
%
% NOISE (give one of these, not both)
%   YReplicates   Repeated draws, one row per draw and one column per x: repeated
%                 measurements, or draws from a noise model. NaN marks a missing
%                 draw. A column with fewer than two draws counts as missing.
%   SigmaY        A standard deviation for each x.
%
%   What the noise refers to depends on the method.
%     multiscale: the noise of y itself. With YReplicates, y must be the mean of
%                 the draws; its standard error is worked out here. With SigmaY,
%                 give the standard deviation of the values in y (for an average,
%                 its standard error). It is taken as exactly known. A standard
%                 error worked out from a few draws is not, and gives far more
%                 false findings than Alpha (validation/fewDraws.m). If y is the
%                 mean of the draws, give the draws.
%     legacy:     the spread of a single draw, whatever y is.
%
% SETTINGS
%   Method           "multiscale" (default) or "legacy".
%   Alpha            multiscale only. Chance of one or more false findings
%                    anywhere on the curve, 0.01 to 0.5. Default 0.05.
%   SlopeTol         legacy only. Smallest slope of the smoothed curve that
%                    counts, in units of y/x. Default 0.05.
%   SmoothWidth      legacy only. Width of the moving mean, in units of x.
%                    Default range(x)/12.
%   MinSegWidth      legacy only. Shortest segment kept, in units of x. Default
%                    range(x)/12.
%   TrimToleranceK   legacy only. A segment is cut at the first step against its
%                    direction of at least this many SDs. Default 1.
%
% OUTPUT
%   segments.rise and segments.fall are struct arrays, empty if nothing is found:
%     x, y         The points of the segment. For a falling segment both are in
%                  reverse order, so that y increases in trend in every segment.
%     n            Number of points.
%     meanSlope    multiscale: slope of a straight line fitted to the segment.
%                  legacy: mean of the point-to-point slopes, as in v1. If x is
%                  unevenly spaced, two close points can swamp that mean.
%     invertible   True if y increases at every step of the segment, so that each y
%                  in it belongs to one x.
%     stretches    multiscale only. One row [from to] of x for each stretch the
%                  statement above is about: the shortest ones that pass the
%                  test. Neighbouring stretches in the same direction make one
%                  segment, unless one in the other direction lies between them.
%
%   multiscale: a rise and the fall after it meet at the highest y between them,
%   and a fall and the rise after it at the lowest. Both segments hold that point.
%
% LIMITATIONS OF THE MULTISCALE METHOD
%   - The statement is that a stretch contains a rise, not that the curve rises
%     all the way along it. A segment can bridge a level part or a dip too
%     small to detect; its stretches show where the evidence is.
%   - On a curve with a level top, the rise and the fall still meet at one point,
%     the highest, so the level top is split between them. A wide gap between the
%     last stretch of one and the first stretch of the other is the sign of it. The
%     same holds for a level bottom. How often it happens depends on your curves.
%     In one large set of simulated curves, about 1 in 100 had a gap of 3 or more
%     steps of x at a top. The cut-off of 3 is our own. That set is not part of
%     this toolbox, so this figure cannot be checked from here.
%   - Nothing found means not shown, not flat.
%   - If a stretch that passes has one in the other direction inside it, it is not
%     a trend in one direction. It is left out, without a message, and the one
%     inside is kept.
%   - Alpha holds approximately, because the cut-off is itself simulated, from 5000
%     flat curves. validation/cutOffAccuracy.m shows how far the true rate can be
%     from Alpha. Below 0.01 too few of the curves would decide the cut-off.
%   - The noise is taken as normal and independent from one x to the next. If
%     each row of YReplicates is one participant, whose values drift along x,
%     that does not hold and false findings are common. A warning is given when
%     neighbouring values in the rows are clearly correlated, but with few rows or
%     few points it can miss this (validation/fewDraws.m). No warning is not proof.
%   - With heavy-tailed noise given as SigmaY, short stretches can pass more often
%     than Alpha allows, because the cut-off is simulated with normal noise (Hall &
%     Heckman 2000, pp. 27 and 32). In validation/heavyTails.m false findings came
%     on 7 to 16% of flat curves of single values, and on at most 5% when 3 to 20
%     draws were given as YReplicates. See doc/HowTheMultiscaleMethodWorks.
%   - Time grows with the square of the number of points.
%
% LIMITATIONS OF THE LEGACY METHOD
%   - Segments are found in pure noise.
%   - The rest of a run is dropped after its first large reversal, so a curve and
%     its mirror image can give different answers.
%   - Results on noisy curves depend on how densely x is sampled, and SlopeTol
%     depends on the units of y.
%   - The defaults are our own conventions; validation/defaultSensitivity.m shows
%     what each one does.
%
% In either method a segment can contain small reversals. Check that invertible is
% true before interp1(seg.y, seg.x, ...): interp1 sorts by y without warning.
%
% EXAMPLE
%   x = linspace(0, 10, 50);
%   draws = sin(x) + 0.1*randn(20, 50);
%   segments = findMonotonicSegments(x, mean(draws, 1), 'YReplicates', draws);
%   fprintf('%d rising, %d falling\n', numel(segments.rise), numel(segments.fall));
%
% SOURCES
%   Slopes over every stretch, scaled by the noise, and a cut-off simulated from
%   flat curves: Hall & Heckman (2000), Annals of Statistics 28(1), 20-39.
%   Allowance for stretch length and the joint confidence statement: Duembgen &
%   Spokoiny (2001), Annals of Statistics 29(1), 124-152. Reporting the shortest
%   stretches: Khismatullina & Vogt (2020), JRSS B 82(1), 5-37. How these are
%   combined here is set out in doc/HowTheMultiscaleMethodWorks.
%
% See also: README.md, doc/GettingStarted, doc/HowTheMultiscaleMethodWorks.
%
% Dagmar Scott Fraser, University of Birmingham (2026)

arguments
    x (1,:) double
    y (1,:) double
    options.Method (1,1) string {mustBeMember(options.Method, ["multiscale", "legacy"])} = "multiscale"
    options.SigmaY (1,:) double = []
    options.YReplicates (:,:) double = []
    options.Alpha (1,1) double {mustBeInRange(options.Alpha, 0.01, 0.5)}
    options.SlopeTol (1,1) double {mustBeNonnegative}
    options.SmoothWidth (1,1) double
    options.MinSegWidth (1,1) double
    options.TrimToleranceK (1,1) double {mustBeNonnegative}
end

checkCurve(x, y);
checkSettingsSuitMethod(options);
[sdOfOneDraw, nDraws] = readNoise(options, numel(x));
if nnz(~isnan(y) & ~isnan(sdOfOneDraw)) < 2
    error("findMonotonicSegments:TooFewPoints", "%s", ...
        "Fewer than two points have both a value and a noise estimate.");
end

if options.Method == "legacy"
    segments = legacySegments(x, y, sdOfOneDraw, options);
else
    if isempty(options.SigmaY)
        checkIsMeanOfDraws(y, options.YReplicates, nDraws);
        warnIfRowsAreLinked(options.YReplicates);
    end
    segments = multiscaleSegments(x, y, sdOfOneDraw, nDraws, settingOr(options, "Alpha", 0.05));
end
end

% ---------------------------------------------------------------- input checks

function checkCurve(x, y)
if numel(x) ~= numel(y)
    error("findMonotonicSegments:SizeMismatch", "%s", ...
        "x and y must have the same number of elements.");
end
if numel(x) < 2
    error("findMonotonicSegments:TooFewPoints", "%s", ...
        "At least two points are needed.");
end
if ~isreal(x) || ~all(isfinite(x))
    error("findMonotonicSegments:NonFiniteX", "%s", ...
        "x must be real and finite.");
end
if any(diff(x) <= 0)
    error("findMonotonicSegments:XNotStrictlyIncreasing", "%s", ...
        "x must be strictly increasing (sorted, no repeated values).");
end
if ~isreal(y) || any(isinf(y))
    error("findMonotonicSegments:InvalidY", "%s", ...
        "y must be real; use NaN, not Inf, for a missing value.");
end
end

function checkSettingsSuitMethod(options)
% A setting of the other method would otherwise be ignored without a word.
if options.Method == "legacy"
    wrongSettings = "Alpha";
else
    wrongSettings = ["SlopeTol", "SmoothWidth", "MinSegWidth", "TrimToleranceK"];
end
given = wrongSettings(isfield(options, wrongSettings));
if ~isempty(given)
    error("findMonotonicSegments:SettingOfOtherMethod", "%s", ...
        join(given, ", ") + " has no effect with Method = """ + options.Method + """. " + ...
        "Code written for v1 needs Method = ""legacy"".");
end
end

function [sdOfOneDraw, nDraws] = readNoise(options, nPoints)
% Noise SD at each x, and the number of draws behind it (Inf when the SD was given).
if ~isempty(options.SigmaY) && ~isempty(options.YReplicates)
    error("findMonotonicSegments:TwoNoiseInputs", "%s", ...
        "Give SigmaY or YReplicates, not both.");
end
if ~isempty(options.SigmaY)
    sdOfOneDraw = options.SigmaY;
    nDraws = Inf(1, nPoints);
    if numel(sdOfOneDraw) ~= nPoints
        error("findMonotonicSegments:SigmaYSizeMismatch", "%s", ...
            "SigmaY must have the same number of elements as x.");
    end
elseif ~isempty(options.YReplicates)
    draws = options.YReplicates;
    if size(draws, 2) ~= nPoints
        error("findMonotonicSegments:YReplicatesSizeMismatch", "%s", ...
            "YReplicates must have one column per element of x.");
    end
    if size(draws, 1) < 2
        error("findMonotonicSegments:TooFewReplicates", "%s", ...
            "YReplicates needs at least two rows to estimate noise.");
    end
    if ~isreal(draws) || any(isinf(draws(:)))
        error("findMonotonicSegments:InvalidYReplicates", "%s", ...
            "YReplicates must be real; use NaN, not Inf, for a missing value.");
    end
    sdOfOneDraw = std(draws, 0, 1, 'omitnan');
    nDraws = sum(~isnan(draws), 1);
    sdOfOneDraw(nDraws < 2) = NaN;  % one value gives no spread: missing
else
    error("findMonotonicSegments:NoNoiseInfo", "%s", ...
        "Either SigmaY or YReplicates must be supplied: both methods compare the curve with its noise.");
end
if ~isreal(sdOfOneDraw) || any(isinf(sdOfOneDraw) | sdOfOneDraw < 0)
    error("findMonotonicSegments:InvalidSigmaY", "%s", ...
        "SigmaY must be real, non-negative and finite (NaN marks a missing value).");
end
end

function checkIsMeanOfDraws(y, draws, nDraws)
% The standard error used by the multiscale method is that of the mean.
used = nDraws >= 2 & ~isnan(y);
meanOfDraws = mean(draws(:, used), 1, 'omitnan');
roundingError = 1e-9*max(abs(draws(:, used)), [], 'all');
if any(abs(y(used) - meanOfDraws) > roundingError)
    error("findMonotonicSegments:NotMeanOfDraws", "%s", ...
        "With YReplicates, y must be mean(YReplicates, 1, 'omitnan'). " + ...
        "For a median or another average, give its standard error as SigmaY. " + ...
        "That needs many draws: SigmaY is taken as exactly known, and an error " + ...
        "estimated from a few draws gives too many false findings.");
end
end

function warnIfRowsAreLinked(draws)
% Neighbouring values in a row should be unrelated once the mean curve is taken away.
residuals = (draws - mean(draws, 1, 'omitnan'))./std(draws, 0, 1, 'omitnan');
products = residuals(:, 1:end-1).*residuals(:, 2:end);
products = products(isfinite(products));
correlation = mean(products);
if abs(correlation) > 4/sqrt(numel(products))  % four standard errors: rare by chance
    warning("findMonotonicSegments:LinkedRows", "%s", ...
        "Neighbouring values in the rows of YReplicates are correlated (" + ...
        compose("%.2f", correlation) + "). The multiscale method takes them as independent, " + ...
        "so its error rate does not hold here.");
end
end

function value = settingOr(options, name, default)
if isfield(options, name)
    value = options.(name);
else
    value = default;
end
end

% ----------------------------------------------------------- multiscale method

function segments = multiscaleSegments(x, y, sdOfOneDraw, nDraws, alpha)
% Rising and falling segments with a joint error rate of alpha.
used = ~isnan(y) & ~isnan(sdOfOneDraw);
x = x(used).';
y = y(used).';
sdOfOneDraw = sdOfOneDraw(used).';
nDraws = nDraws(used).';

% Noise variance of y. A given SD already describes y; an SD from draws describes one draw.
fromDraws = isfinite(nDraws);
variance = sdOfOneDraw.^2;
variance(fromDraws) = variance(fromDraws)./nDraws(fromDraws);

[isRising, isFalling] = testEveryStretch(x, y, variance, nDraws - 1, alpha);
segments = joinStretches(x, y, isRising, isFalling);
end

function [isRising, isFalling] = testEveryStretch(x, y, variance, degreesOfFreedom, alpha)
% isRising(i, j) is true if the slope over points i to j is beyond the cut-off; same for isFalling.
% The cut-off comes from simulated flat curves with the same noise, each treated as the data are.
nCurves = 5000;
n = numel(x);
stream = RandStream("threefry4x64_20", "Seed", 0);  % own stream: repeatable, and rng is untouched
flatCurves = sqrt(variance).*randn(stream, n, nCurves);
flatVariances = variance.*varianceErrors(stream, degreesOfFreedom, nCurves);

excess = NaN(n);  % how far each slope is beyond its allowance
isUp = false(n);
largestOnFlat = -Inf(1, nCurves);
for i = 1:n-1
    toEnd = i:n;
    % Short stretches are many, so by chance they reach larger values; this evens them out.
    allowance = sqrt(2*log(n./(2:numel(toEnd)).'));

    z = slopesOverNoise(x(toEnd), y(toEnd), variance(toEnd));
    excess(i, i+1:n) = abs(z) - allowance;
    isUp(i, i+1:n) = z > 0;

    zFlat = slopesOverNoise(x(toEnd), flatCurves(toEnd, :), flatVariances(toEnd, :));
    largestOnFlat = max(largestOnFlat, max(abs(zFlat) - allowance, [], 1));
end

largestOnFlat = sort(largestOnFlat);
cutOff = largestOnFlat(ceil((1 - alpha)*(nCurves + 1)));
isRising = excess > cutOff & isUp;
isFalling = excess > cutOff & ~isUp;
end

function z = slopesOverNoise(x, y, variance)
% Least-squares slope over points 1 to k, divided by its standard error, for k = 2, 3, ... in rows.
% Each column of y is one curve. Written with running sums, so that all k are done at once.
x = x - x(1);
y = y - y(1, :);
k = (1:numel(x)).';
xMean = cumsum(x)./k;
slopeTop = cumsum(x.*y, 1) - xMean.*cumsum(y, 1);
topVariance = cumsum(x.^2.*variance, 1) - 2*xMean.*cumsum(x.*variance, 1) + xMean.^2.*cumsum(variance, 1);
z = slopeTop(2:end, :)./sqrt(max(0, topVariance(2:end, :)));
end

function errors = varianceErrors(stream, degreesOfFreedom, nCurves)
% Estimated over true variance for normal draws: chi-square over its degrees of freedom.
errors = ones(numel(degreesOfFreedom), nCurves);
for df = unique(degreesOfFreedom(isfinite(degreesOfFreedom))).'
    rows = degreesOfFreedom == df;
    chiSquare = 2*gammaincinv(rand(stream, nnz(rows), nCurves), df/2);
    errors(rows, :) = chiSquare/df;
end
end

function segments = joinStretches(x, y, isRising, isFalling)
% A segment is a series of stretches in one direction with none of the other direction between them.
[riseFrom, riseTo] = shortestStretches(isRising);
[fallFrom, fallTo] = shortestStretches(isFalling);
from = [riseFrom; fallFrom];
to = [riseTo; fallTo];
isRise = [true(size(riseFrom)); false(size(fallFrom))];

% A rise with a fall inside it, or the reverse, is not a trend in one direction. Leave it out.
hasOppositeInside = any(isRise ~= isRise.' & from <= from.' & to >= to.', 2);
from = from(~hasOppositeInside);
to = to(~hasOppositeInside);
isRise = isRise(~hasOppositeInside);

% No stretch now lies inside another, so sorting by first point also sorts by last point.
[from, order] = sort(from);
to = to(order);
isRise = isRise(order);

noSegments = struct("x", {}, "y", {}, "n", {}, "meanSlope", {}, "invertible", {}, "stretches", {});
segments = struct("rise", noSegments, "fall", noSegments);
if isempty(from)
    return
end
firstMember = find([true; diff(isRise) ~= 0]);
lastMember = [firstMember(2:end) - 1; numel(isRise)];
[firstPoint, lastPoint] = endAtTurns(y, from, to, isRise, firstMember, lastMember);
for k = 1:numel(firstMember)
    members = firstMember(k):lastMember(k);
    points = firstPoint(k):lastPoint(k);
    meanSlope = fittedSlope(x(points), y(points));
    if isRise(members(1))
        direction = "rise";
    else
        direction = "fall";
        points = flip(points);
    end
    segments.(direction)(end+1) = struct("x", x(points), "y", y(points), "n", numel(points), ...
        "meanSlope", meanSlope, "invertible", all(diff(y(points)) > 0), ...
        "stretches", [x(from(members)), x(to(members))]);
end
end

function slope = fittedSlope(x, y)
% Least-squares slope. A mean of the point-to-point slopes would be swamped by two close points.
xFromMean = x - mean(x);
slope = sum(xFromMean.*y)/sum(xFromMean.^2);
end

function [firstPoint, lastPoint] = endAtTurns(y, from, to, isRise, firstMember, lastMember)
% Neighbouring segments share one point: the highest between a rise and the fall after it,
% or the lowest between a fall and the rise after it.
firstPoint = from(firstMember);
lastPoint = to(lastMember);
for k = 1:numel(firstMember)-1
    % Look from the last stretch of this segment to the first stretch of the next. The limits
    % keep at least two points in every segment.
    between = max(from(lastMember(k)), firstPoint(k) + 1):to(firstMember(k+1)) - 1;
    if isRise(firstMember(k))
        [~, turn] = max(y(between));
    else
        [~, turn] = min(y(between));
    end
    lastPoint(k) = between(turn);
    firstPoint(k+1) = between(turn);
end
end

function [from, to] = shortestStretches(passes)
% Stretches that pass and have no other passing stretch inside them.
from = zeros(0, 1);
to = zeros(0, 1);
earliestEnd = Inf;
for i = size(passes, 1):-1:1
    j = find(passes(i, :), 1, "first");
    if ~isempty(j) && j < earliestEnd
        from = [i; from]; %#ok<AGROW>
        to = [j; to]; %#ok<AGROW>
        earliestEnd = j;
    end
end
end

% --------------------------------------------------------------- legacy method

function segments = legacySegments(x, y, sigmaY, options)
% The rule of v1.0.0 to v1.0.2. A width of -1 also means the default, as it did there.
defaultWidth = (max(x) - min(x)) / 12;
params.slopeTol = settingOr(options, "SlopeTol", 0.05);
params.smoothWidth = settingOr(options, "SmoothWidth", -1);
params.minSegWidth = settingOr(options, "MinSegWidth", -1);
params.trimToleranceK = settingOr(options, "TrimToleranceK", 1);
widths = [params.smoothWidth, params.minSegWidth];
if any(isnan(widths) | (widths < 0 & widths ~= -1))
    error("findMonotonicSegments:InvalidWidth", "%s", ...
        "SmoothWidth and MinSegWidth must be non-negative.");
end
if params.smoothWidth < 0
    params.smoothWidth = defaultWidth;
end
if params.minSegWidth < 0
    params.minSegWidth = defaultWidth;
end
segments.rise = findRuns(x, y, sigmaY, params, "rising");
segments.fall = findRuns(x, y, sigmaY, params, "falling");
end

function segs = findRuns(xGrid, yRaw, sigmaY, params, direction)
% Segments of one direction: runs where the smoothed slope is beyond SlopeTol,
% trimmed at the first step against the direction that the noise cannot explain.
segTemplate = struct("x", [], "y", [], "n", 0, "meanSlope", NaN, "invertible", false);
segs = segTemplate([]);

good = ~isnan(yRaw) & ~isnan(sigmaY);
if nnz(good) < 2
    return
end
x = xGrid(good);
y = yRaw(good);
sigma = sigmaY(good);

gridSpacing = median(diff(sort(x)));
if params.smoothWidth > 0 && isfinite(gridSpacing) && gridSpacing > 0
    windowPts = max(1, round(params.smoothWidth / gridSpacing));
else
    windowPts = 1;
end
if windowPts > 1 && numel(y) >= windowPts
    ySmooth = movmean(y, windowPts);
else
    ySmooth = y;
end

slope = diff(ySmooth) ./ diff(x);
switch direction
    case "rising"
        isValid = slope > params.slopeTol;
    case "falling"
        isValid = slope < -params.slopeTol;
    otherwise
        error("findMonotonicSegments:BadDirection", "%s", ...
            "internal error: direction must be 'rising' or 'falling'");
end

[starts, ends] = runsOfTrue(isValid);
for k = 1:numel(starts)
    runStart = starts(k);
    runEnd = ends(k);
    if (x(runEnd+1) - x(runStart)) < params.minSegWidth
        continue
    end

    segX = x(runStart:runEnd+1);
    segY = y(runStart:runEnd+1);
    segSigma = sigma(runStart:runEnd+1);

    % Trim at the first raw step against the direction larger than TrimToleranceK
    % times the mean noise SD of its two points.
    dY = diff(segY);
    stepNoise = (segSigma(1:end-1) + segSigma(2:end)) / 2;
    if direction == "rising"
        firstReversal = find(dY <= -params.trimToleranceK * stepNoise, 1, "first");
    else
        firstReversal = find(dY >= params.trimToleranceK * stepNoise, 1, "first");
    end
    if ~isempty(firstReversal)
        segX = segX(1:firstReversal);
        segY = segY(1:firstReversal);
    end

    if numel(segY) < 2 || (max(segX) - min(segX)) < params.minSegWidth
        continue
    end

    % A falling segment is returned in reverse order of x, so that y increases along every segment.
    if direction == "falling"
        segX = flipud(segX(:));
        segY = flipud(segY(:));
    else
        segX = segX(:);
        segY = segY(:);
    end

    meanSlope = mean(diff(segY) ./ diff(segX));
    if abs(meanSlope) <= params.slopeTol
        continue
    end

    seg = struct("x", segX, "y", segY, "n", numel(segY), "meanSlope", meanSlope, ...
        "invertible", all(diff(segY) > 0));
    segs = [segs, seg]; %#ok<AGROW>
end
end

function [starts, ends] = runsOfTrue(v)
% First and last index of each run of true values in v.
edges = diff([false; v(:); false]);
starts = find(edges == 1);
ends = find(edges == -1) - 1;
end
