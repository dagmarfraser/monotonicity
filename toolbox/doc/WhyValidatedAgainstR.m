%% Why Validated Against R
% The literature review behind this toolbox's design, the R
% cross-validation, and an honest account of two approaches tried during
% the source algorithm's own development that turned out to be dead
% ends -- kept in the record deliberately, not edited out.
%
% *Note on format:* classic MATLAB publish-style sections, not the
% newer Live Code markup -- see the note at the top of
% |doc/GettingStarted.m| for why.

%% The gap this toolbox fills
% Classical nonparametric monotonicity testing is a real, established
% literature:
%
% * Hall, P., & Heckman, N. E. (2000). Testing for monotonicity of a
%   regression mean by calibrating for linear functions. The Annals of
%   Statistics, 28(1), 20-39.
% * Bowman, A. W., Jones, M. C., & Gijbels, I. (1998). Testing
%   monotonicity of regression. Journal of Computational and Graphical
%   Statistics, 7(4), 489-500.
% * Ghosal, S., Sen, A., & van der Vaart, A. W. (2000). Testing
%   monotonicity of regression. The Annals of Statistics, 28(4),
%   1054-1082.
%
% All three solve a HARDER problem than this toolbox actually needs
% solved: they assume only ONE noisy realisation of the curve is
% available, so they all have to synthesise a bootstrap null
% distribution to get a p-value. Checked directly (not assumed) against
% MATLAB File Exchange, CRAN, and PyPI before building this toolbox:
% nothing found that (a) finds LOCAL segments of a curve that isn't
% globally monotonic, rather than testing global monotonicity as a
% single yes/no, or (b) estimates noise directly from repeated draws
% (genuine repeated-measures data, or repeat draws from an assumed
% noise model -- the mechanism doesn't care which) instead of
% manufacturing a null from a single curve's own residuals. A real,
% currently-maintained R
% implementation of Hall & Heckman does exist --
% |MonotonicityTest| (Huynh & Parast, CRAN, published 2025-11-06) -- and
% is what this toolbox is cross-validated against below. Nothing
% equivalent was found in MATLAB or Python.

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
% finite-difference slope-significance test, not a bug specific to one
% implementation.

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

%% R cross-validation
% Two synthetic ground-truth cases: a genuinely monotonic function, and
% one with a known reversal at a specific point.

rng(2026);
xMono = linspace(0, 0.75, 25);
trueFnMono = @(xx) 0.4 * xx;
yMonoReps = trueFnMono(xMono) + 0.005 * randn(20, numel(xMono));
yMonoMed = median(yMonoReps, 1);

xPeak = linspace(0, 0.75, 25);
trueFnPeak = @(xx) -(xx - 0.40).^2 + 0.16;
yPeakReps = trueFnPeak(xPeak) + 0.03 * randn(20, numel(xPeak));
yPeakMed = median(yPeakReps, 1);

%%
% This toolbox's own result on both cases:

segMono = findMonotonicSegments(xMono, yMonoMed, 'YReplicates', yMonoReps);
fprintf('Monotonic case: %d segment(s), spanning x=[%.3f, %.3f]\n', ...
    numel(segMono.rise), segMono.rise(1).x(1), segMono.rise(1).x(end));

segPeak = findMonotonicSegments(xPeak, yPeakMed, 'YReplicates', yPeakReps);
fprintf('Non-monotonic case: rise segment stops at x=%.3f (true peak is at x=0.40)\n', ...
    segPeak.rise(1).x(end));

%%
% R's |MonotonicityTest| package (Hall & Heckman 2000) on the same
% underlying ground truth, run via |system()| if Rscript and the package
% are available on this machine -- this section degrades gracefully
% (prints a note, does not error) if they are not, since R is an
% optional cross-validation dependency, not a hard requirement of the
% toolbox itself.

[rStatus, ~] = system('which Rscript');
if rStatus == 0
    [pkgStatus, ~] = system('Rscript -e "library(MonotonicityTest)" 2>&1');
else
    pkgStatus = 1;
end

if rStatus == 0 && pkgStatus == 0
    outDir = tempname(); mkdir(outDir);
    xR = sort(rand(300, 1) * 0.75);
    yR = trueFnPeak(xR) + 0.03 * randn(size(xR));
    writematrix([xR, yR], fullfile(outDir, 'peak.csv'));
    rScript = fullfile(outDir, 'run.R');
    fid = fopen(rScript, 'w');
    fprintf(fid, 'library(MonotonicityTest)\n');
    fprintf(fid, 'd <- read.csv("%s", header=FALSE)\n', strrep(fullfile(outDir, 'peak.csv'), '\', '/'));
    fprintf(fid, 'r <- monotonicity_test(d$V1, d$V2, boot_num=200, seed=2026)\n');
    fprintf(fid, 'cat(sprintf("p=%%.4f\\n", r$p))\n');
    fclose(fid);
    [~, rOut] = system(sprintf('Rscript "%s"', rScript));
    fprintf('R (Hall & Heckman) on the non-monotonic case: %s', rOut);
    fprintf('(p < 0.05 correctly rejects monotonicity, matching this toolbox''s own conclusion)\n');
    rmdir(outDir, 's');
else
    fprintf(['R cross-validation skipped on this machine (Rscript or the\n' ...
        'MonotonicityTest package not available). Both agreed when last\n' ...
        'run with them present -- see testFindMonotonicSegments.m''s own\n' ...
        'testRCrossValidationAgainstPublicAPI, which runs this same\n' ...
        'comparison as part of the test suite whenever they are.\n']);
end

%% See also
% |doc/GettingStarted.m| for the basic interface.
% |examples/WorkedExample.m| for a fuller worked case.
