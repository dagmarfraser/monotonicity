%% Getting Started with monotonicity
% Finding rising and falling segments of a noisy curve.

%% The problem this solves
% Given a noisy curve, which parts really rise and which really fall? A curve can
% do both without being monotonic as a whole, and chance alone makes any noisy
% curve go up and down a little. |findMonotonicSegments| reports the rises and
% falls that the noise cannot explain.

%% Repeated draws at each point
% One row per draw, one column per x: repeated measurements, or draws from a
% noise model (a Monte Carlo simulation, say). Pass their mean as y.

rng(1);
x = linspace(0, 10, 40);
draws = sin(x) + 0.15*randn(20, numel(x));
y = mean(draws, 1);

segments = findMonotonicSegments(x, y, 'YReplicates', draws);
fprintf('%d rising, %d falling\n', numel(segments.rise), numel(segments.fall));

%% A noise estimate of your own
% If you know the standard deviation of the values in y, pass it as |SigmaY|. For
% an average, that is its standard error, not the spread of the single draws.
% |SigmaY| is taken as exactly known. A standard error worked out from a few draws
% is not, and gives too many false findings, so give the draws when you have them.
% It is done here with 20 draws only to show the call.

standardError = std(draws, 0, 1)/sqrt(size(draws, 1));
segments2 = findMonotonicSegments(x, y, 'SigmaY', standardError);
fprintf('With SigmaY: %d rising, %d falling\n', numel(segments2.rise), numel(segments2.fall));

%% Reading the result
% Each segment has its points, the slope of a line fitted to them, and the stretches that carry the
% evidence. With a probability of about 95%, every one of those stretches, over the whole
% curve, contains a real rise (or fall).

for k = 1:numel(segments.rise)
    seg = segments.rise(k);
    fprintf('rise %d: x from %.2f to %.2f, mean slope %.2f, %d stretches\n', ...
        k, seg.x(1), seg.x(end), seg.meanSlope, size(seg.stretches, 1));
end
for k = 1:numel(segments.fall)
    seg = segments.fall(k);      % the points of a fall run from high x to low x
    fprintf('fall %d: x from %.2f to %.2f, mean slope %.2f, %d stretches\n', ...
        k, seg.x(end), seg.x(1), seg.meanSlope, size(seg.stretches, 1));
end
fprintf('true turns at %.2f, %.2f and %.2f\n', pi/2, 3*pi/2, 5*pi/2);

%% Being stricter
% |Alpha| is the accepted chance of any false finding on the curve. It is the only
% setting.

strict = findMonotonicSegments(x, y, 'YReplicates', draws, 'Alpha', 0.01);
fprintf('Alpha 0.01: %d rising, %d falling\n', numel(strict.rise), numel(strict.fall));

%% Before inverting a segment
% A segment is a trend and may contain small reversals. |invertible| says whether
% y increases at every step.

fprintf('rise %d can be inverted: %d\n', [1:numel(segments.rise); [segments.rise.invertible]]);

%% If rows are participants
% The method takes the noise as independent from one x to the next. A participant
% who is high at one x is usually high at the next, so that does not hold, and a
% warning is given. With few rows or few points the warning can fail to appear, so
% do not rely on it: if rows are participants, the 5% does not hold.

participants = draws + 0.5*randn(20, 1);
findMonotonicSegments(x, mean(participants, 1), 'YReplicates', participants);

%% The legacy method
% Up to v1.0.2 there was one method, a descriptive rule. It is kept, unchanged, to
% reproduce earlier results. Code written for v1 needs |'Method', 'legacy'| added.
% It took the median of the draws as y.

old = findMonotonicSegments(x, median(draws, 1), 'YReplicates', draws, 'Method', 'legacy');
fprintf('Legacy: %d rising, %d falling\n', numel(old.rise), numel(old.fall));

%% See also
% |doc/HowTheMultiscaleMethodWorks.m| for the method and its sources.
% |examples/WorkedExample.m| for a fuller worked case.
% |doc/WhyValidatedAgainstR.m| for the record of the legacy method.
