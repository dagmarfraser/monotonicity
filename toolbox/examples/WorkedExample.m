%% Worked Example: A Dose-Response-Style Curve With a Real Reversal
% A fuller worked case: a noisy curve that rises, genuinely peaks, then
% falls -- the situation where naively assuming global monotonicity
% would silently mislead, and where knowing exactly where the local
% rising and falling stretches are matters in practice.

%% The scenario
% Suppose a measured quantity rises with some driving variable up to a
% point, then falls -- a shape common enough in practice (dose-response
% curves, many calibration curves, anything with an optimum). We have
% repeated measurements at each point (not just one noisy curve --
% genuine repeats or Monte Carlo draws work identically here, only the
% across-draw spread matters), and want to know where this curve rises, where
% it falls, and whether either part is one-to-one.

rng(7);
x = linspace(0, 20, 60);
trueFn = @(xx) 10 * xx .* exp(-xx / 8);   % rises, peaks near x=8, falls
nReplicates = 15;
noiseSD = 1.2;
yReplicates = trueFn(x) + noiseSD * randn(nReplicates, numel(x));
yMean = mean(yReplicates, 1);

%% Naive global check would be misleading
% The whole curve is obviously not monotonic (it has a real peak) -- a
% global monotonicity test would correctly say "no", but that single
% answer throws away the useful information: WHERE it rises or falls, and
% for how much of the domain?

fprintf('Full-domain range: y=[%.2f, %.2f]\n', min(yMean), max(yMean));

%% Finding the local segments
segments = findMonotonicSegments(x, yMean, 'YReplicates', yReplicates);

fprintf('\nFound %d rising segment(s):\n', numel(segments.rise));
for k = 1:numel(segments.rise)
    seg = segments.rise(k);
    fprintf('  segment %d: x=[%.2f, %.2f], %d points, mean slope=%.3f\n', ...
        k, seg.x(1), seg.x(end), seg.n, seg.meanSlope);
end

fprintf('\nFound %d falling segment(s):\n', numel(segments.fall));
for k = 1:numel(segments.fall)
    seg = segments.fall(k);
    fprintf('  segment %d: x=[%.2f, %.2f], %d points, mean slope=%.3f\n', ...
        k, seg.x(1), seg.x(end), seg.n, seg.meanSlope);
end

%% Using a segment for local inversion
% If y increases at every step of a segment, |interp1| can go from an observed y
% back to x. Not every segment does, so check |invertible| first. On the whole
% curve this would be wrong without warning: one y belongs to several x.

if ~isempty(segments.rise)
    seg = segments.rise(1);
    targetY = mean(seg.y);  % an arbitrary observed value within this segment's own range
    if seg.invertible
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
% instead of 15. The mean is noisier and the noise itself is less well known, so
% it takes a longer stretch to show a rise or a fall, and the turn is placed less
% exactly.

rng(7);
yFewReplicates = trueFn(x) + noiseSD * randn(3, numel(x));
segmentsFew = findMonotonicSegments(x, mean(yFewReplicates, 1), 'YReplicates', yFewReplicates);
stretchLength = @(s) mean(diff([vertcat(s.rise.stretches); vertcat(s.fall.stretches)], 1, 2));
fprintf('\nWith only 3 replicates: %d rising segment(s), %d falling, mean stretch %.1f long in x\n', ...
    numel(segmentsFew.rise), numel(segmentsFew.fall), stretchLength(segmentsFew));
fprintf('With 15: %d and %d, mean stretch %.1f long\n', ...
    numel(segments.rise), numel(segments.fall), stretchLength(segments));

%% See also
% |doc/GettingStarted.m| for the basic interface.
% |doc/HowTheMultiscaleMethodWorks.m| for the method and its sources.
