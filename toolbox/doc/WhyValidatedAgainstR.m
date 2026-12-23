%% Why Validated Against R
% The record of the legacy method: how it was checked against R, and two
% approaches tried and rejected while it was being developed, kept here
% deliberately. For the default method see |doc/HowTheMultiscaleMethodWorks.m|.

%% Correction: this was not the first tool of its kind
% Up to v1.0.2 this page and the README said that a search of the literature,
% MATLAB File Exchange, CRAN and PyPI had found nothing that finds the rising
% and falling parts of a noisy curve. That was wrong. SiZer (Chaudhuri & Marron
% 1999) has done so since 1999, and the CRAN packages |SiZer| and |MSinference|
% (Khismatullina & Vogt 2020) are available in R. Both are described, and
% compared with this toolbox, in |doc/HowTheMultiscaleMethodWorks.m| and
% |validation/compareWithSiZerAndMSinference.m|.
%
% The published tests of Hall & Heckman (2000), Bowman, Jones & Gijbels (1998)
% and Ghosal, Sen & van der Vaart (2000) ask whether a whole curve is monotonic.
% The R package |MonotonicityTest| (Huynh & Parast, CRAN, 2025) implements the
% first, and is what the legacy method is compared with below.

%% Two approaches tried and rejected during the source algorithm's own development
% Kept here honestly because they inform WHY the shipped design looks
% the way it does, not because either one is recommended.

%%
% *Rejected approach 1: a noise-calibrated slope-DETECTION threshold.*
% The intuitive first design: scale the threshold that decides whether a
% point-to-point slope counts as "part of a trend" by the noise level at
% that point, so noisier regions need a clearer trend before counting.
% This was tried in two corrected forms during the source algorithm's
% development and made things WORSE both times, for a structural reason,
% not a one-off arithmetic slip: the natural formula for a slope's own
% standard error is proportional to |1/dx| (grid spacing) -- meaning at
% COARSER grid resolution, the threshold gets MORE permissive exactly
% where it should get more conservative. This is a property of any
% test on the slope from one point to the next, not a bug specific to one
% implementation. Slopes fitted over longer stretches do not have it: the
% multiscale method, added later, uses those, and is noise-calibrated.

%%
% *Rejected approach 2: fitting and extrapolating beyond the observed
% domain.* Considered (and immediately self-corrected) as a way to
% resolve cases where an observed value falls outside a curve's own
% achieved range: fit a curve to the observed region and extrapolate. Not
% used -- extrapolating a fitted shape beyond what was actually measured
% reintroduces exactly the kind of unchecked assumption this whole
% toolbox's local, evidence-based approach exists to avoid. Genuinely
% extending the observed domain (more real measurements) is the
% legitimate alternative; guessing the shape beyond it is not.

%%
% *What actually worked: noise-tolerance on the TRIM step, not
% detection.* Once a concrete real example was traced through by hand,
% the actual mechanism turned out to be different from either of the
% above: a zero-tolerance strict-monotonicity trim (any decrease,
% however small, ends a segment immediately) was truncating otherwise-
% real segments at single noise-scale reversals. The fix that shipped
% calibrates the TRIM tolerance to the noise scale directly (a raw value
% comparison, no |1/dx| division anywhere), leaving detection itself
% using a simple flat threshold. This is why |findMonotonicSegments|'s
% |SlopeTol| parameter is NOT noise-calibrated but |TrimToleranceK| is --
% a deliberate, tested design choice, not an inconsistency.

%% Side by side with R
% Two made-up curves with known shapes: a straight line, which only rises, and a
% peak at x = 0.40. The legacy method says where each rises. R's MonotonicityTest
% (Hall & Heckman 2000) says whether the whole curve can be monotonic.

rng(2026);
x = linspace(0, 0.75, 25);
line = @(x) 0.4*x;
peak = @(x) 0.16 - (x - 0.40).^2;

lineDraws = line(x) + 0.005*randn(20, numel(x));
peakDraws = peak(x) + 0.03*randn(20, numel(x));
onLine = findMonotonicSegments(x, median(lineDraws, 1), 'YReplicates', lineDraws, 'Method', 'legacy');
onPeak = findMonotonicSegments(x, median(peakDraws, 1), 'YReplicates', peakDraws, 'Method', 'legacy');
fprintf('Line: %d rise, from x = %.2f to %.2f\n', ...
    numel(onLine.rise), onLine.rise(1).x(1), onLine.rise(1).x(end));
fprintf('Peak: the first rise stops at x = %.2f (true peak at 0.40)\n', onPeak.rise(1).x(end));

%%
% R gets 300 points of each curve, with noise of SD 0.03. A p value below 0.05 says
% that the curve is not monotonic. This part needs R and its package
% MonotonicityTest. Without them there is a warning, and the page goes on.

xForR = sort(0.75*rand(300, 1));
curves = struct('line', [xForR, line(xForR) + 0.03*randn(300, 1)], ...
    'peak', [xForR, peak(xForR) + 0.03*randn(300, 1)]);
source = [
    "p <- function(file) {"
    "  d <- read.csv(file, header = FALSE)"
    "  MonotonicityTest::monotonicity_test(d$V1, d$V2, boot_num = 200, seed = 2026)$p"
    "}"
    "result <- data.frame(line = p('line.csv'), peak = p('peak.csv'))"
    "write.csv(result, 'result.csv', row.names = FALSE)"
    ];
p = monotonicity.internal.runRScript(source, curves, ...
    "MonotonicityTest", "WhyValidatedAgainstR", "MONOTONICITY_RSCRIPT");
if ~isempty(p)
    assert(all(isfinite([p.line p.peak])), 'R returned no p value.');
    asText = @(p) replace(compose("p = %.2f", p), "p = 0.00", "p < 0.01");   % 200 samples cannot show p = 0
    fprintf('R, from 200 bootstrap samples: %s for the line, %s for the peak\n', asText(p.line), asText(p.peak));
end

%%
% This is one example of each curve, not a measure of how often the two agree. The
% test testRCrossValidationAgainstPublicAPI makes the same comparison. For error
% rates and shares recovered over many curves, see validation/outputs.

%% See also
% |doc/GettingStarted.m| for the basic interface.
% |examples/WorkedExample.m| for a fuller worked case.
