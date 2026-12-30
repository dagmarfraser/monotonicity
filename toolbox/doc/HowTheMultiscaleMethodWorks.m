%% How the Multiscale Method Works
% What findMonotonicSegments does by default, step by step, where each step
% comes from, and which parts are our own.

%% The question
% A noisy curve goes up and down by chance. Which of its rises and falls are
% real? Looking at one step at a time does not help: each step is small beside
% the noise. Looking at the whole curve at once misses a rise followed by a
% fall. So look at every stretch of consecutive points, short and long.

rng(5);
x = linspace(0, 1, 40);
noiseSD = 0.015;
y = 0.1*sin(2*pi*x) + noiseSD*randn(1, 40);
plot(x, y, 'o-')
xlabel('x')
ylabel('y')

%% Step 1: a slope for every stretch
% A straight line is fitted by least squares to every stretch of two points or
% more, and its slope is divided by its standard error. The result, z, is
% comparable between stretches of any length: with no trend it has mean 0 and
% SD 1. This is the statistic of Hall & Heckman (2000, p. 23), here with a noise
% SD that may differ from point to point. Hall & Heckman sketch a version for
% uneven noise (p. 25) but give results only for even noise.

%% Step 2: an allowance for short stretches
% There are many separate short stretches and few long ones, so by chance alone
% the largest z among short stretches is larger. An allowance of
% sqrt(2*log(n/k)) is taken off for a stretch of k out of n points. This is the
% correction of Duembgen & Spokoiny (2001, pp. 128-129): it is about the size of
% the largest of n/k independent standard normal values. Khismatullina & Vogt
% (2020, p. 10) use it too, and their simulations show that it makes broad trends
% easier to detect at a small cost for narrow ones (pp. 26-27).

%% Step 3: one cut-off for all stretches together
% 5000 flat curves are simulated with the same noise, and go through steps 1 and
% 2. The largest value on each is noted. The cut-off is exceeded by 5% of these
% largest values (Alpha = 0.05). So on a flat curve the chance that any stretch
% at all passes, in either direction, is 5%. Hall & Heckman (2000, p. 24) set
% their cut-off in the same way, from simulated flat curves with normal noise.
%
% It also holds when the curve is not flat. Along a stretch where the true curve
% never rises, the expected slope is zero or negative, which makes a false rise
% less likely than on a flat curve. Hence the joint statement: with a probability
% of about 95%, every stretch that passes as rising contains a real rise, and
% every stretch that passes as falling contains a real fall.
%
% This argument is published. Duembgen & Spokoiny (2001, p. 133) make the joint
% statement for Gaussian noise. Hall & Heckman (2000, p. 31) show that a flat
% curve is the worst case, for any number of points. Khismatullina & Vogt (2020,
% pp. 13-14) prove it for long time series. All three give results only for noise
% that is equally large at every point. Our own part is noise that differs from
% point to point, or that is estimated at each point from a few draws. That part
% rests on the reasoning above and on simulated curves
% (validation/multiscaleErrorsAndRecovery.m).
%
% The 5% is approximate, because the cut-off comes from 5000 simulated curves and
% not from infinitely many. validation/cutOffAccuracy.m shows how far the true
% rate can be from Alpha.
%
% If the noise is estimated from a few draws, the estimate is itself uncertain.
% The simulated curves then get noise estimates with the same uncertainty. This
% works only if the draws are given (YReplicates). A noise SD given as SigmaY is
% taken as exactly known, so one worked out from a few draws gives too many false
% findings. validation/fewDraws.m measures how many.

%% Step 4: the shortest stretches
% If a stretch passes, most longer ones around it pass too and add nothing. Only
% those with no other passing stretch inside them are kept, as Khismatullina &
% Vogt (2020) do. They are in the field stretches.
%
% Now and then a stretch that passes has one in the other direction inside it: a
% long fall, say, with a small but clear rise in it. The outer one is not a trend
% in one direction, so it is left out and the inner one is kept. This is our own
% rule, and there is no message when it happens.

segments = findMonotonicSegments(x, y, 'SigmaY', noiseSD*ones(1, 40));
fprintf('stretches that show the first rise (from x, to x):\n');
fprintf('  %.2f to %.2f\n', segments.rise(1).stretches.');

%% Step 5: from stretches to segments
% Going from left to right, neighbouring stretches in the same direction are
% joined into one segment. A stretch in the other direction ends it. This step is
% our own. The first version joined only stretches that touch, and got worse with
% better data: with little noise the shortest stretches shrink to single steps,
% and one rise was reported as several.
%
% The curve is nearly level around a turn, so the last stretch of a rise often
% ends before the top. A rise and the fall after it therefore meet at the highest
% y between them, and a fall and the rise after it at the lowest. This is our own
% too, and it does not touch the test: the same rises and falls are found.

for k = 1:numel(segments.rise)
    fprintf('rise from %.2f to %.2f\n', min(segments.rise(k).x), max(segments.rise(k).x));
end
for k = 1:numel(segments.fall)
    fprintf('fall from %.2f to %.2f\n', min(segments.fall(k).x), max(segments.fall(k).x));
end
fprintf('true turns at 0.25 and 0.75\n');

figure
hold on
plot(x, y, 'o', 'Color', [0.5 0.5 0.5], 'DisplayName', 'y')
for k = 1:numel(segments.rise)
    plot(segments.rise(k).x, segments.rise(k).y, '-', 'Color', [0.165 0.47 0.84], 'LineWidth', 3, ...
        'DisplayName', sprintf('rise %d', k))
end
for k = 1:numel(segments.fall)
    plot(segments.fall(k).x, segments.fall(k).y, '-', 'Color', [0.92 0.41 0.20], 'LineWidth', 3, ...
        'DisplayName', sprintf('fall %d', k))
end
hold off
xlabel('x')
ylabel('y')
legend('Location', 'best')

%% What to expect
% * The turn is an estimate. The curve is nearly level there, so noise can move
%   the highest point some way from the true top, most of all on a fine grid with
%   few draws.
% * If the top is truly level, the rise and the fall still meet at one point on
%   it, so each includes part of the level top. The field stretches shows this: the
%   last stretch of the rise then ends well before the first stretch of the fall.
% * Multiplying y and its noise by a constant, or x by a constant, changes
%   nothing. Turning the curve upside down swaps rises and falls.
% * The same input gives the same answer: the simulation has its own fixed seed,
%   and the state of rng is left alone.

%% When not to trust it
% The noise must be independent from one x to the next. If every row of
% YReplicates is one participant, neighbouring values usually go up and down
% together, and false findings become common. findMonotonicSegments gives a
% warning when it sees this, but with few rows or few points it can miss it.
% validation/multiscaleErrorsAndRecovery.m and validation/fewDraws.m measure how
% large the effect is and how often the warning comes.
%
% The cut-off is simulated with normal noise. Stretches go down to two points,
% and with heavy-tailed noise the largest z on such short stretches is larger
% than normal noise predicts (Hall & Heckman 2000, p. 32). With t noise of 5
% degrees of freedom and a cut-off simulated with normal noise, they found the
% error rate close to Alpha only once the shortest stretch had 10 to 15 points or
% more (p. 27, Fig. 2).
%
% What that does here depends on how the noise is given. validation/heavyTails.m
% uses flat curves of 25 or 50 points, with t noise (5 or 3 degrees of freedom)
% or skewed noise. Something was found on
%
% * 0.5 to 5% of curves when y was the mean of 3 to 20 draws and the draws were
%   given as YReplicates;
% * 3 to 10% when y was the mean of 20 draws and its exact standard error was
%   given as SigmaY;
% * 4 to 13% when y was the mean of 3 or 5 draws and its exact standard error was
%   given as SigmaY;
% * 7 to 16% when y was a single value and its exact SD was given as SigmaY.
%
% The highest rates in the last three are with 3 degrees of freedom. So give the
% draws if you have them, and take care with single values. When 3 or 5
% draws were given as YReplicates, the rate was only 0.5 to 3.5%, so real rises
% and falls may be missed; that was not measured.

%% Published relatives
% * *SiZer* (Chaudhuri & Marron 1999; R package SiZer) asks the same question of
%   a smoothed curve, one amount of smoothing at a time, and draws the answers as
%   a map. It is meant mostly for exploring (p. 820), and the user reads off the
%   segments. In the R package the error rate is for one row of the map. The
%   paper also has a slower bootstrap version for the whole map, which it calls
%   its only rigorous test, and generally somewhat conservative (p. 813).
% * *MSinference* (Khismatullina & Vogt 2020; R package) is the closest. It is
%   made for one long time series with evenly spaced points and correlated
%   errors, uses weighted slopes, and returns intervals rather than segments.
% * *Zhao & Kaplan (2025)* test each step between a few chosen values of x, and
%   give an inner and an outer set of points where the function increases.
% * *Global tests* (Hall & Heckman 2000; Bowman, Jones & Gijbels 1998; Ghosal,
%   Sen & van der Vaart 2000) ask whether the whole curve is monotonic.
%
% What this toolbox adds is practical: MATLAB, repeated draws at each point as
% input, and segments as output. Like SiZer, and unlike MSinference, it takes
% uneven spacing and uneven noise.

%% References
% * Bowman, A. W., Jones, M. C., & Gijbels, I. (1998). Testing monotonicity of
%   regression. Journal of Computational and Graphical Statistics, 7(4), 489-500.
% * Chaudhuri, P., & Marron, J. S. (1999). SiZer for exploration of structures in
%   curves. Journal of the American Statistical Association, 94(447), 807-823.
%   https://doi.org/10.1080/01621459.1999.10474186
% * Duembgen, L., & Spokoiny, V. G. (2001). Multiscale testing of qualitative
%   hypotheses. The Annals of Statistics, 29(1), 124-152.
%   https://doi.org/10.1214/aos/996986504
% * Ghosal, S., Sen, A., & van der Vaart, A. W. (2000). Testing monotonicity of
%   regression. The Annals of Statistics, 28(4), 1054-1082.
% * Hall, P., & Heckman, N. E. (2000). Testing for monotonicity of a regression
%   mean by calibrating for linear functions. The Annals of Statistics, 28(1),
%   20-39.
% * Khismatullina, M., & Vogt, M. (2020). Multiscale inference and long-run
%   variance estimation in non-parametric regression with time series errors.
%   Journal of the Royal Statistical Society: Series B, 82(1), 5-37.
%   https://doi.org/10.1111/rssb.12347
% * Zhao, W., & Kaplan, D. M. (2025). Multiple testing of a function's
%   monotonicity. TEST, 34(4), 1080-1103.
%   https://doi.org/10.1007/s11749-025-00986-6
