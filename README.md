# monotonicity

A small, standalone MATLAB toolbox for finding locally-monotonic
segments in a noisy curve. Extracted and generalised from an internal
function of
[velocity-curvature-power-law-simulation](https://github.com/dagmarfraser/velocity-curvature-power-law-simulation)
(University of Birmingham, School of Psychology). `monotonicity` itself
has no connection to that project's power-law or kinematics work -- it's
a general-purpose curve-analysis tool, offered here as a standalone,
dependency-light utility.

**Status:** v1.0.0 (2026-08-15).

---

## Why this toolbox

Given a noisy x-y curve, two genuinely different questions can be asked
of it: "is this whole curve monotonic?" (a global yes/no), or "which
parts of this curve are monotonic?" (a local, segment-level answer).
Classical nonparametric statistics has real, well-established tools for
the first question -- Hall & Heckman (2000), Bowman/Jones/Gijbels
(1998), Ghosal/Sen/van der Vaart (2000) -- but every one of them
synthesises a bootstrap null distribution, because they all assume only
ONE noisy realisation of the curve is available. `monotonicity` answers
the second, different question, and does so by estimating noise directly
from repeated draws (genuine repeated-measures replicates, or repeat
draws from an assumed noise model -- it doesn't care which, only the
across-draw spread) rather than manufacturing a null from a single
curve's own residuals -- checked directly against
the literature, MATLAB File Exchange, CRAN, and PyPI before building
this (nothing found doing the same job; full review in
`doc/WhyValidatedAgainstR.m`).

The practical motivation: many real analyses need to know not just
*whether* a noisy measurement curve is well-behaved, but *where*,
precisely, it's safe to treat locally as invertible -- clinical
dose-response curves, calibration curves, any forward-map-then-invert
pipeline where the underlying relationship may fold back on itself in
regions the analyst can't assume away.

## What's in it

One function: `findMonotonicSegments.m` -- finds ALL locally-monotonic
segments of a curve (not just the longest), using a noise-calibrated
tolerance on the strict-monotonicity trim step so a single noise-scale
reversal doesn't wrongly truncate an otherwise-real segment. Detection
(which points form a candidate trend) uses a flat slope threshold on a
lightly smoothed curve; only the trim step (walking forward to each
candidate's strictly-monotonic prefix) is noise-tolerant -- a
noise-calibrated slope-DETECTION threshold was tried during this
function's own development and found to be actively counterproductive
for a structural reason unrelated to any specific formula error (see
`doc/WhyValidatedAgainstR.m` for the full account, kept as an honest
record rather than smoothed over).

Accepts either repeated draws at each point (`YReplicates` -- genuine
repeated-measures data or repeat draws from an assumed noise model,
noise estimated internally as the across-draw SD) or a
caller-supplied per-point noise estimate (`SigmaY`) directly. Width
parameters (`SmoothWidth`, `MinSegWidth`) default to a value computed
from the curve's own x-range, not a fixed absolute number -- adapts
automatically to whatever scale the caller's data is on, and deliberately
tied to range rather than grid spacing so the result doesn't change if
the same domain happens to be resampled at a different number of points
(verified directly, not assumed -- an earlier spacing-relative version
was caught failing exactly this check before shipping).

## Installation

```matlab
addpath('/path/to/monotonicity/toolbox');
```

## Quick example

```matlab
x = linspace(0, 10, 50);
yReps = sin(x) + 0.1 * randn(20, 50);   % 20 noisy replicate curves
yMed  = median(yReps, 1);

segments = findMonotonicSegments(x, yMed, 'YReplicates', yReps);
fprintf('Found %d rising, %d descending segments\n', ...
    numel(segments.rise), numel(segments.desc));
```

See `doc/GettingStarted.m` for the full interface (both `SigmaY` and
`YReplicates` input paths, all name-value options) and
`examples/WorkedExample.m` for a worked case with a genuine reversal,
showing exactly where the segmenter correctly refuses to merge across it.

## Validation

Cross-validated against R's `MonotonicityTest` package (Huynh, CRAN,
2025), implementing Hall & Heckman (2000): on synthetic ground truth (a
genuinely monotonic function and one with a known reversal), R correctly
distinguishes the two cases (p=1.000 vs p<0.05), and `findMonotonicSegments`
independently agrees -- one segment spanning the domain for the monotonic
case, a segment boundary landing at the true reversal point for the other.
See `doc/WhyValidatedAgainstR.m` for the full comparison, methodology
review, and the honest account of what was tried and rejected along the
way (a noise-calibrated detection threshold made things structurally
*worse*, not better -- kept in the record, not edited out).

## Testing

```matlab
results = runtests('/path/to/monotonicity/tests');
```

9 tests. `testFindMonotonicSegments.m` covers both ground-truth ends
(genuinely monotonic, genuinely non-monotonic with a known reversal
point), the `SigmaY`/`YReplicates` precedence rule, error paths,
`TrimToleranceK=0` recovering zero-tolerance behaviour, output field
structure, the descending-segment x/y orientation convention, and a live
R cross-validation (gated on Rscript + the `MonotonicityTest` package
being available -- degrades to a clean skip, not a failure, when they
aren't). `testToolboxSelfContained.m` verifies the toolbox resolves and
runs correctly with nothing but its own folder on path.

## Credits

- Hall, P., & Heckman, N. E. (2000). Testing for monotonicity of a
  regression mean by calibrating for linear functions. The Annals of
  Statistics, 28(1), 20-39.
- Bowman, A. W., Jones, M. C., & Gijbels, I. (1998). Testing monotonicity
  of regression. Journal of Computational and Graphical Statistics,
  7(4), 489-500.
- Ghosal, S., Sen, A., & van der Vaart, A. W. (2000). Testing
  monotonicity of regression. The Annals of Statistics, 28(4), 1054-1082.
- Raue, A., et al. (2009). Structural and practical identifiability
  analysis of partially observed dynamical models by exploiting the
  profile likelihood. Bioinformatics, 25(15), 1923-1929. (The
  structural/practical identifiability distinction this toolbox's own
  local-vs-global framing runs parallel to.)
- Huynh, D., & Parast, L. MonotonicityTest: An R Package for Efficient
  Nonparametric Monotonicity Testing. CRAN, 2025. (Reference
  implementation for cross-validation.)

## Origin

Generalised from `findBothBranches_v008.m`, developed and validated
inside
[velocity-curvature-power-law-simulation](https://github.com/dagmarfraser/velocity-curvature-power-law-simulation)
across a real investigation into simulation grid-density sensitivity in
a local-monotonicity gate: a 72.2% classification-flip rate on real data
traced to a genuine algorithmic bug (a zero-tolerance strict-monotonicity
trim), fixed, independently cross-validated against R, and confirmed at
7-dataset/42-cell production scale. Two candidate fixes tried and found
to be dead ends along the way are documented honestly in the source
project's own `docs/README_NoiseCalibratedInvertibilityGate_v001.md`,
not edited out of the record. `monotonicity` has no dependency back on
that project -- the extracted algorithm is identical (verified via a
108-point direct behavioural diff against the source function, zero
disagreements), with only the parameter interface generalised.

## License

MIT. See `license.txt`.
