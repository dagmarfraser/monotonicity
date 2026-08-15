%% Getting Started with monotonicity
% Finding all the locally-monotonic segments of a noisy curve.
%
% *Note on format:* this file uses classic MATLAB publish-style
% sections (|%%|/|%| comments), not the newer Live Code (|.m|)
% markup used by some sibling toolboxes in this author's collection.
% That format requires visual verification via the Live Editor GUI
% that wasn't available while authoring this file; this plain format
% was chosen deliberately so every claim here could be verified by
% actually running it, rather than shipped unverified. Convertible to
% Live Code format via the Live Editor's own Save As, if wanted.

%% The problem this solves
% Given a noisy x-y curve, this toolbox answers a LOCAL question: which
% parts of the curve are monotonic? Not the global "is the whole curve
% monotonic" question classical nonparametric tests answer -- a curve
% can be locally monotonic in several separate stretches while not being
% monotonic overall, and knowing exactly where those stretches are (and
% where they stop) is often the actually useful thing.

%% Two ways to supply noise information
% |findMonotonicSegments| needs SOME estimate of the noise at each point
% to calibrate how much of a local decrease (in a rising segment) counts
% as a genuine reversal versus measurement noise. Two ways to provide it:

%%
% *Option 1: repeated draws at each point.* Whether these are genuine
% repeated measurements or repeat draws from an assumed noise model (a
% Monte Carlo simulation, say) makes no difference here -- pass them
% directly and the noise estimate is computed from their spread.

x = linspace(0, 10, 40);
trueFn = @(xx) sin(xx);
rng(1);
yReplicates = trueFn(x) + 0.15 * randn(20, numel(x));  % 20 noisy replicate curves
yMedian = median(yReplicates, 1);

segments = findMonotonicSegments(x, yMedian, 'YReplicates', yReplicates);
fprintf('Found %d rising segment(s), %d descending segment(s)\n', ...
    numel(segments.rise), numel(segments.desc));

%%
% *Option 2: a pre-computed per-point noise estimate.* If you already
% have your own sigma estimate (from a calibration study, a known
% instrument spec, or any other source), supply it directly via
% |SigmaY| instead. If both are supplied, |SigmaY| takes precedence.

sigmaY = std(yReplicates, 0, 1);  % same estimate, computed by hand this time
segments2 = findMonotonicSegments(x, yMedian, 'SigmaY', sigmaY);
fprintf('Same result via SigmaY directly: %d rising, %d descending\n', ...
    numel(segments2.rise), numel(segments2.desc));

%% Inspecting a segment
% Each segment carries its own x, y, point count, mean slope, and an
% |invertible| flag (always true for anything actually returned -- kept
% for interface compatibility with code written against the original
% internal function this toolbox generalises).

if ~isempty(segments.rise)
    seg = segments.rise(1);
    fprintf('First rising segment: x=[%.2f, %.2f], n=%d points, mean slope=%.3f\n', ...
        seg.x(1), seg.x(end), seg.n, seg.meanSlope);
end

%% A curve that is NOT globally monotonic
% This is the case that actually motivates the toolbox: a curve with a
% real reversal, where the segmenter must correctly refuse to merge
% across it into one long (wrong) monotonic run.

xPeak = linspace(0, 1, 40);
trueFnPeak = @(xx) -(xx - 0.4).^2 + 0.16;   % genuine peak at x=0.4
rng(1);
yPeakReps = trueFnPeak(xPeak) + 0.02 * randn(20, numel(xPeak));
yPeakMed = median(yPeakReps, 1);

segmentsPeak = findMonotonicSegments(xPeak, yPeakMed, 'YReplicates', yPeakReps);
fprintf('\nCurve with a real peak at x=0.40:\n');
for k = 1:numel(segmentsPeak.rise)
    fprintf('  rise segment %d: x=[%.3f, %.3f]\n', k, ...
        segmentsPeak.rise(k).x(1), segmentsPeak.rise(k).x(end));
end
for k = 1:numel(segmentsPeak.desc)
    fprintf('  desc segment %d: x=[%.3f, %.3f]\n', k, ...
        segmentsPeak.desc(k).x(1), segmentsPeak.desc(k).x(end));
end
% The rise segment should stop close to x=0.40 (within roughly one grid
% step) -- it can land on either side of the true reversal depending on
% grid discretisation and the specific noise draw, not reliably before
% it. "Close to the true reversal" is the real, tested property; "never
% runs past it" is not guaranteed and would be an overclaim (see
% doc/WhyValidatedAgainstR.m's own worked case, which lands at x=0.406
% with a different noise draw on the same true function -- past the
% peak by about one grid step, not before it).

%% Tuning the trim tolerance
% |TrimToleranceK| controls how much of a local decrease is tolerated
% as noise before a segment is truncated. Default 1.0. Setting it to 0
% recovers a zero-tolerance trim (any decrease at all ends the segment
% immediately) -- useful for comparison, not generally recommended, since
% it makes segment boundaries highly sensitive to individual noisy points.

segmentsStrict = findMonotonicSegments(x, yMedian, 'YReplicates', yReplicates, ...
    'TrimToleranceK', 0);
fprintf('\nZero-tolerance trim: %d rising segment(s) (vs %d with default tolerance)\n', ...
    numel(segmentsStrict.rise), numel(segments.rise));

%% See also
% |examples/WorkedExample.m| for a fuller worked case.
% |doc/WhyValidatedAgainstR.m| for the validation story and literature
% review behind this toolbox's design.
