function segments = findMonotonicSegments(x, y, options)
%FINDMONOTONICSEGMENTS Find all locally-monotonic segments of a noisy curve.
%
% Given a noisy x-y curve, finds ALL locally-monotonic segments (not just
% the longest), using a noise-calibrated tolerance on the strict-
% monotonicity trim so a single noise-scale reversal doesn't wrongly
% truncate an otherwise-real segment. Detection (which points are grouped
% into a candidate trend) uses a flat slope threshold on a lightly
% smoothed curve; the trim step (walking forward to the strictly-
% monotonic prefix of each candidate) is the part made noise-tolerant.
%
% Two things distinguish this from existing tooling (checked directly
% against the literature and MATLAB File Exchange/CRAN/PyPI before this
% was built, not assumed -- see the toolbox README for the full review):
%   - LOCAL, not global: finds which SEGMENTS of a curve are monotonic,
%     rather than testing whether the WHOLE curve is monotonic as a
%     single yes/no the way classical nonparametric monotonicity tests do
%     (Hall & Heckman 2000; Bowman, Jones & Gijbels 1998; Ghosal, Sen &
%     van der Vaart 2000).
%   - Uses noise information ESTIMATED FROM REPEATED DRAWS (either
%     genuine repeated-measures replicates, or Monte Carlo-style repeat
%     draws from an assumed noise model -- this function doesn't care
%     which), not a synthetic bootstrap null those same classical tests
%     have to manufacture from a single curve's own residuals because
%     they assume only one noisy realisation is available.
%
% SYNTAX:
%   segments = findMonotonicSegments(x, y, 'SigmaY', sigmaVec)
%   segments = findMonotonicSegments(x, y, 'YReplicates', repMatrix)
%   segments = findMonotonicSegments(___, Name, Value)
%
% INPUTS:
%   x  -- 1xN or Nx1, the grid/independent variable, sorted ascending.
%         Need not be evenly spaced, but the width-based parameters below
%         assume roughly regular spacing; behaviour on highly irregular
%         grids is untested.
%   y  -- 1xN or Nx1, the (noisy) dependent variable at each x. If
%         'YReplicates' is supplied instead of a pre-computed SigmaY,
%         pass the replicate-wise median (or your own preferred central-
%         tendency estimate) here -- this function does not compute it
%         for you, only the noise estimate.
%
% NAME-VALUE ARGUMENTS:
%   SigmaY          -- 1xN or Nx1, a per-point noise SD estimate, one
%                       value per x. Required unless YReplicates is
%                       supplied instead. If both are supplied, SigmaY
%                       takes precedence (a caller-supplied estimate is
%                       assumed more considered than an auto-computed
%                       one).
%   YReplicates     -- N_REPS x N, repeated y values at each x point --
%                       genuine repeated-measures data, or repeat draws
%                       from an assumed noise model (e.g. Monte Carlo),
%                       whichever the caller has; this function only
%                       needs the across-draw spread, not their
%                       provenance. If supplied without SigmaY, SigmaY is
%                       computed internally as std(YReplicates, 0, 1,
%                       'omitnan').
%   SlopeTol        -- scalar, flat detection threshold on the smoothed
%                       curve's finite-difference slope. Default 0.05.
%                       (This is NOT noise-calibrated -- noise-calibrated
%                       slope-DETECTION thresholds were tried during this
%                       function's own development and found to be
%                       actively counterproductive, for a structural
%                       reason unrelated to any specific formula error.
%                       See the toolbox README for why. Only the trim
%                       step below is noise-tolerant.)
%   SmoothWidth     -- scalar, in the same units as x, the width of the
%                       light smoothing applied before slope detection.
%                       Default: range(x)/12 (adapts automatically to
%                       whatever scale x is on -- NOT a fixed absolute
%                       number). Deliberately tied to the TOTAL RANGE of
%                       x, not to the grid spacing of any one call: tying
%                       it to spacing would make the width change if the
%                       SAME domain is resampled at a different number of
%                       points, silently reintroducing the exact grid-
%                       density-dependence this function's own width-
%                       based design exists to eliminate (caught by
%                       validating against a real multi-resolution
%                       benchmark before shipping, not assumed safe).
%   MinSegWidth     -- scalar, in the same units as x, the minimum width
%                       a candidate segment must span to qualify. Default:
%                       same range-relative rule as SmoothWidth.
%   TrimToleranceK  -- scalar >= 0, the noise-tolerance multiplier for the
%                       trim step: a decrease only ends a rising segment
%                       (or an increase only ends a falling one) if it
%                       exceeds TrimToleranceK * mean(SigmaY at the two
%                       points spanning that step). Default 1.0. Set to 0
%                       to recover a zero-tolerance (any-reversal-ends-it)
%                       trim.
%
% OUTPUT:
%   segments -- struct with fields .rise and .desc, each a struct array
%               (possibly empty, length 0) with fields:
%                 .x, .y        -- the segment's own x,y values. RISING
%                                  segments have both x and y in ascending
%                                  order. DESCENDING segments have x in
%                                  DESCENDING order and y in ASCENDING
%                                  order (both walked backward together
%                                  from detection order) -- this keeps y
%                                  consistently increasing across EVERY
%                                  segment regardless of direction, which
%                                  is convenient for direct interp1-based
%                                  inversion (y -> x) without a direction
%                                  check at the call site. If you need x
%                                  in ascending order for a descending
%                                  segment instead, flip both fields
%                                  together yourself.
%                 .n            -- number of points in the segment
%                 .meanSlope    -- mean slope across the segment (signed:
%                                  positive for rise, negative for desc)
%                 .invertible   -- true for every segment in the output
%                                  (segments failing any criterion are
%                                  never included; this field exists so
%                                  code written against the original
%                                  internal function's output shape does
%                                  not need to change)
%
% EXAMPLE:
%   x = linspace(0, 10, 50);
%   yReps = sin(x) + 0.1*randn(20, 50);  % 20 noisy replicate curves
%   yMed  = median(yReps, 1);
%   segments = findMonotonicSegments(x, yMed, 'YReplicates', yReps);
%   fprintf('Found %d rising, %d descending segments\n', ...
%       numel(segments.rise), numel(segments.desc));
%
% See also: the toolbox README for the full validation story (a real
% 36-cell benchmark achieving 0/36 grid-density-sensitivity flip,
% independent cross-validation against R's Hall & Heckman 2000
% implementation on synthetic ground truth, and a real production rerun
% at 7-dataset/42-cell scale), and why the detection/trim split is
% designed the way it is.
%
% Dagmar Scott Fraser, University of Birmingham (2026)
% Extracted from the PowerLawSimulationPreReg project's own
% findBothBranches_v008.m (developed and validated there across
% Findings #149-160 -- a real 36-cell grid-density-sensitivity benchmark,
% R cross-validation, and a 7-dataset/42-cell production rerun) -- same
% algorithm, generic interface.

arguments
    x (1,:) double
    y (1,:) double
    options.SigmaY (1,:) double = []
    options.YReplicates (:,:) double = []
    options.SlopeTol (1,1) double {mustBeNonnegative} = 0.05
    options.SmoothWidth (1,1) double = -1  % sentinel: compute from grid
    options.MinSegWidth (1,1) double = -1  % sentinel: compute from grid
    options.TrimToleranceK (1,1) double {mustBeNonnegative} = 1.0
end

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
widths = [options.SmoothWidth, options.MinSegWidth];
if any(isnan(widths) | (widths < 0 & widths ~= -1))
    error("findMonotonicSegments:InvalidWidth", "%s", ...
        "SmoothWidth and MinSegWidth must be non-negative.");
end

% Resolve sigmaY: explicit SigmaY takes precedence over YReplicates.
if ~isempty(options.SigmaY)
    sigmaY = options.SigmaY;
    if numel(sigmaY) ~= numel(x)
        error("findMonotonicSegments:SigmaYSizeMismatch", "%s", ...
            "SigmaY must have the same number of elements as x.");
    end
elseif ~isempty(options.YReplicates)
    if size(options.YReplicates, 2) ~= numel(x)
        error("findMonotonicSegments:YReplicatesSizeMismatch", "%s", ...
            "YReplicates must have one column per element of x.");
    end
    reps = options.YReplicates;
    if size(reps, 1) < 2
        error("findMonotonicSegments:TooFewReplicates", "%s", ...
            "YReplicates needs at least two rows to estimate noise.");
    end
    if ~isreal(reps) || any(isinf(reps(:)))
        error("findMonotonicSegments:InvalidYReplicates", "%s", ...
            "YReplicates must be real; use NaN, not Inf, for a missing value.");
    end
    sigmaY = std(reps, 0, 1, 'omitnan');
    sigmaY(sum(~isnan(reps), 1) < 2) = NaN;  % one value gives no spread: missing
else
    error("findMonotonicSegments:NoNoiseInfo", "%s", ...
        "Either SigmaY or YReplicates must be supplied -- this function''s " + ...
        "whole design point is a noise-calibrated trim, and it has no " + ...
        "default noise estimate to fall back on.");
end

if ~isreal(sigmaY) || any(isinf(sigmaY) | sigmaY < 0)
    error("findMonotonicSegments:InvalidSigmaY", "%s", ...
        "SigmaY must be real, non-negative and finite (NaN marks a missing value).");
end
if nnz(~isnan(y) & ~isnan(sigmaY)) < 2
    error("findMonotonicSegments:TooFewPoints", "%s", ...
        "Fewer than two points have both a value and a noise estimate.");
end

% Resolve range-relative defaults for SmoothWidth/MinSegWidth. Tied to
% the TOTAL RANGE of x, not to grid spacing -- see the SmoothWidth
% docstring above for why spacing-relative was tried first and rejected
% (it silently reintroduces grid-density-dependence).
xRange = max(x) - min(x);
if options.SmoothWidth < 0
    smoothWidth = xRange / 12;
else
    smoothWidth = options.SmoothWidth;
end
if options.MinSegWidth < 0
    minSegWidth = xRange / 12;
else
    minSegWidth = options.MinSegWidth;
end

params = struct('slopeTol', options.SlopeTol, 'smoothWidth', smoothWidth, ...
    'minSegWidth', minSegWidth, 'trimToleranceK', options.TrimToleranceK);

segments.rise = findMonotonicRuns_local(x, y, sigmaY, params, "rising");
segments.desc = findMonotonicRuns_local(x, y, sigmaY, params, "descending");

end

% --------------------------------------------------------------------------
function segs = findMonotonicRuns_local(xGrid, yRaw, sigmaY, params, direction)
    segTemplate = struct("x", [], "y", [], "n", 0, "meanSlope", NaN, "invertible", false);
    segs = segTemplate([]);

    good = ~isnan(yRaw) & ~isnan(sigmaY);
    if nnz(good) < 2, return, end
    x  = xGrid(good);
    y  = yRaw(good);
    sy = sigmaY(good);

    if numel(x) >= 2
        gridSpacing = median(diff(sort(x)));
    else
        gridSpacing = Inf;
    end
    if params.smoothWidth > 0 && isfinite(gridSpacing) && gridSpacing > 0
        windowPts = max(1, round(params.smoothWidth / gridSpacing));
    else
        windowPts = 1;
    end

    if windowPts > 1 && numel(y) >= windowPts
        ys = movmean(y, windowPts);
    else
        ys = y;
    end

    slope = diff(ys) ./ diff(x);
    switch direction
        case "rising",     isValid = slope >  params.slopeTol;
        case "descending", isValid = slope < -params.slopeTol;
        otherwise
            error("findMonotonicSegments:BadDirection", "%s", ...
                "internal error: direction must be 'rising' or 'descending'");
    end

    [starts, ends] = allTrueRuns_local(isValid);

    for k = 1:numel(starts)
        runStart = starts(k); runEnd = ends(k);

        if (x(runEnd+1) - x(runStart)) < params.minSegWidth, continue, end

        sx  = x(runStart:runEnd+1);
        syv = y(runStart:runEnd+1);
        ssy = sy(runStart:runEnd+1);

        dY = diff(syv);
        sigmaTolLocal = (ssy(1:end-1) + ssy(2:end)) / 2;
        if direction == "rising"
            bad = find(dY <= -params.trimToleranceK * sigmaTolLocal, 1, "first");
        else
            bad = find(dY >=  params.trimToleranceK * sigmaTolLocal, 1, "first");
        end
        if ~isempty(bad)
            sx  = sx(1:bad);
            syv = syv(1:bad);
        end

        if numel(syv) < 2 || (max(sx) - min(sx)) < params.minSegWidth
            continue
        end

        if direction == "descending"
            sx  = flipud(sx(:));
            syv = flipud(syv(:));
        else
            sx  = sx(:);
            syv = syv(:);
        end

        meanSlope = mean(diff(syv) ./ diff(sx));
        if abs(meanSlope) <= params.slopeTol, continue, end

        seg = struct("x", sx, "y", syv, "n", numel(syv), ...
            "meanSlope", meanSlope, "invertible", true);
        segs = [segs, seg]; %#ok<AGROW>
    end
end

% --------------------------------------------------------------------------
function [starts, ends] = allTrueRuns_local(v)
    d      = diff([false; v(:); false]);
    starts = find(d ==  1);
    ends   = find(d == -1) - 1;
end
