%% Worked Example: A Dose-Response-Style Curve With a Real Reversal
% A fuller worked case: a noisy curve that rises, genuinely peaks, then
% falls -- the situation where naively assuming global monotonicity
% would silently mislead, and where knowing exactly where the local
% monotonic stretches are (and are not) matters in practice.
%
% *Note on format:* classic MATLAB publish-style sections, not the
% newer Live Code markup -- see the note at the top of
% |doc/GettingStarted.m| for why.

%% The scenario
% Suppose a measured quantity rises with some driving variable up to a
% point, then falls -- a shape common enough in practice (dose-response
% curves, many calibration curves, anything with an optimum). We have
% repeated measurements at each point (not just one noisy curve --
% genuine repeats or Monte Carlo draws work identically here, only the
% across-draw spread matters), and want to know: where, precisely, is
% does this curve rise and fall, and is either part one-to-one?

rng(7);
x = linspace(0, 20, 60);
trueFn = @(xx) 10 * xx .* exp(-xx / 8);   % rises, peaks near x=8, falls
nReplicates = 15;
noiseSD = 1.2;
yReplicates = trueFn(x) + noiseSD * randn(nReplicates, numel(x));
yMedian = median(yReplicates, 1);

%% Naive global check would be misleading
% The whole curve is obviously not monotonic (it has a real peak) -- a
% global monotonicity test would correctly say "no", but that single
% answer throws away the useful information: WHERE is it monotonic, and
% for how much of the domain?

fprintf('Full-domain range: y=[%.2f, %.2f]\n', min(yMedian), max(yMedian));

%% Finding the local segments
segments = findMonotonicSegments(x, yMedian, 'YReplicates', yReplicates);

fprintf('\nFound %d rising segment(s):\n', numel(segments.rise));
for k = 1:numel(segments.rise)
    seg = segments.rise(k);
    fprintf('  segment %d: x=[%.2f, %.2f], %d points, mean slope=%.3f\n', ...
        k, seg.x(1), seg.x(end), seg.n, seg.meanSlope);
end

fprintf('\nFound %d descending segment(s):\n', numel(segments.desc));
for k = 1:numel(segments.desc)
    seg = segments.desc(k);
    fprintf('  segment %d: x=[%.2f, %.2f], %d points, mean slope=%.3f\n', ...
        k, seg.x(1), seg.x(end), seg.n, seg.meanSlope);
end

%% Using a segment for local inversion
% If a segment's y is strictly increasing, |interp1| can invert
% observed y back to x. Returned segments need not be, so check -- something that would be nonsensical (or
% silently wrong, returning an arbitrary one of several valid answers)
% applied to the whole curve, since the whole curve is not one-to-one.

if ~isempty(segments.rise)
    seg = segments.rise(1);
    targetY = mean(seg.y);  % an arbitrary observed value within this segment's own range
    if all(diff(seg.y) > 0)
        recoveredX = interp1(seg.y, seg.x, targetY, 'linear');
        fprintf('\nWithin the first rising segment, an observed y=%.2f inverts to x=%.2f\n', ...
            targetY, recoveredX);
    else
        s = sign(seg.y - targetY);
        fprintf(['\nThe first rising segment contains reversals (%d of %d steps), so it is\n' ...
            'not one-to-one. It crosses y=%.2f %d time(s).\n'], ...
            sum(diff(seg.y) <= 0), seg.n - 1, targetY, sum(diff(s) ~= 0));
    end
    fprintf('(An inversion is only valid WITHIN this segment''s own y-range,\n');
    fprintf(' [%.2f, %.2f] -- applying it to a y-value from outside the\n', ...
        min(seg.y), max(seg.y));
    fprintf(' segment, or to the whole curve at once, would be meaningless.)\n');
end

%% What this would look like with insufficient replicates
% For comparison: the same true curve, but with only 3 replicates
% instead of 15 -- noisier per-point estimates, more fragmented segments.
% Not "wrong", but a concrete illustration of why replicate count (or
% noise-estimate quality generally) affects how finely the domain gets
% split.

rng(7);
yFewReplicates = trueFn(x) + noiseSD * randn(3, numel(x));
yFewMedian = median(yFewReplicates, 1);
segmentsFew = findMonotonicSegments(x, yFewMedian, 'YReplicates', yFewReplicates);
fprintf('\nWith only 3 replicates: %d rising segment(s), %d descending (vs %d/%d with 15)\n', ...
    numel(segmentsFew.rise), numel(segmentsFew.desc), ...
    numel(segments.rise), numel(segments.desc));

%% See also
% |doc/GettingStarted.m| for the basic interface.
% |doc/WhyValidatedAgainstR.m| for the validation story.
