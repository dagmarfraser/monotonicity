# Changelog

`monotonicity` follows semantic versioning.

## Unreleased

Documentation only. The code has not changed.

- Corrected, after reading Chaudhuri & Marron (1999) in full: SiZer's error rate is for one amount of smoothing in the R
  package that we tested, but the paper also has a version for the whole map. The README and
  `doc/HowTheMultiscaleMethodWorks.m` said only the first.
- Corrected: uneven spacing and uneven noise are not something this toolbox adds to SiZer, which takes both.

## v2.0.3 -- 2026-12-28

Documentation and a new check. The code has not changed, so results are the same as with v2.0.0 to v2.0.2.

- Corrected: Dümbgen & Spokoiny (2001) are now credited for the stretch-length allowance and the joint statement, and
  Hall & Heckman (2000) for the simulated cut-off. Page numbers are given, and
  `doc/HowTheMultiscaleMethodWorks.m` says which part of the error argument is our own.
- New warning, with measured rates: with heavy-tailed noise given as `SigmaY`, false findings can be more common than
  `Alpha`: on 7 to 16% of flat curves of single values. With the draws given as `YReplicates` they came on at most 5%.
  The check is `validation/heavyTails.m`.

## v2.0.2 -- 2026-12-23

- New `installRelease.m`, attached to the release beside the toolbox file. It lists the earlier versions it finds,
  asks before it replaces them, installs the new one and checks which copy MATLAB finds. Its tests are `release/testInstallRelease.m`; they need a separate MATLAB
  setup, described there, so `runtests("tests")` does not include them.
- Corrected: v2.0.1 said that with two versions installed MATLAB goes on using the old one. It may use either.
- Nothing in `toolbox/` has changed.

## v2.0.1 -- 2026-12-23

- The package now has the ID under which MATLAB File Exchange knows this toolbox. File Exchange refused v2.0.0 because the
  ID was a different one. Nothing in `toolbox/` has changed.
- **If you installed an earlier version from GitHub, uninstall it first** (Add-On Manager). MATLAB sees the new ID as
  another toolbox: it can keep both and go on using the old one.

## v2.0.0 -- 2026-12-23

### Changed

- **New default method, `Method="multiscale"`.** It fits a line to every stretch of points, compares each slope with the
  noise, and uses one simulated cut-off for all stretches, so that the chance of any false finding on the curve is at most
  about `Alpha` (0.05). It follows Hall & Heckman (2000) and Khismatullina & Vogt (2020); joining stretches into segments, and
  letting a rise and the fall after it meet at the highest point between them, are our own steps. See
  `doc/HowTheMultiscaleMethodWorks.m`. Results differ from v1: far fewer false findings.
- **The old method is `Method="legacy"`.** It finds the same segments: 0 of 20,000 random inputs differ from v1.0.0 in
  x, y, n or meanSlope (`validation/equivalenceToV100.m`). **To reproduce earlier results, add `'Method', 'legacy'`.**
  The old settings (`SlopeTol`, `SmoothWidth`, `MinSegWidth`, `TrimToleranceK`) now error without it, so old code does not
  change silently if it uses them.
- With the default method y must be the mean of the draws (the median errors), and `SigmaY` is the SD of the values in y.
- **Breaking: `segments.desc` is now `segments.fall`,** beside `segments.rise`. In old code, write `fall` for `desc`.
- **`invertible` is now a check, with both methods:** true if y increases at every step of the segment. Up to v1.0.2 it
  was always true, whatever the segment.
- **`meanSlope` with the default method is the slope of a line fitted to the segment.** The mean of the point-to-point
  slopes, which the legacy method keeps, can be swamped by two close points when x is unevenly spaced, and can even have
  the wrong sign.
- `Alpha` runs from 0.01 to 0.5. The cut-off comes from 5000 simulated curves, and below 0.01 too few of them decide it.
  `validation/cutOffAccuracy.m` shows how far the true rate can be from `Alpha`.
- **`SigmaY` and `YReplicates` together are now an error.** Up to v1.0.2 `SigmaY` was used without a word.

### Added

- `segments.rise(k).stretches` and `segments.fall(k).stretches`: the stretches of x the error rate is about.
- A warning when neighbouring values in the rows of `YReplicates` are clearly correlated, which the method does not allow
  for. With few rows or few points it can miss this; the help says so.
- The help and the error for a y that is not the mean say that `SigmaY` is taken as exactly known, so a standard error
  worked out from a few draws gives too many false findings. `validation/fewDraws.m` measures it.
- `tests/testMultiscaleMethod.m`; `tests/testAgainstRPackages.m` and `validation/compareWithSiZerAndMSinference.m`, beside
  the R packages SiZer and MSinference; `validation/multiscaleErrorsAndRecovery.m`.

- R is now also found when MATLAB is opened from the macOS Dock, through three helper functions shared by our toolboxes
  (`toolbox/+monotonicity/+internal`, `tests/testRHelpers.m`). `MONOTONICITY_RSCRIPT` can hold its path. The toolbox itself
  does not need R.
- A picture in the README (`images/makeReadmeFigure.m`), and segments in colour in `doc/HowTheMultiscaleMethodWorks.m`.

### Corrected

- Up to v1.0.2 the README and `WhyValidatedAgainstR` said that a search had found no other tool for this. That was wrong:
  SiZer (Chaudhuri & Marron, 1999) and the R packages `SiZer` and `MSinference` do it. All are now cited and compared.

- `WhyValidatedAgainstR` said that the legacy method and R "agreed when last run". It now shows one example and says so.
- Removed from the README: figures with no saved script behind them (recovery at 13 to 400 points, 40 seeds of the v1.0.0
  test, the 36-cell and 108-point comparisons) and a citation of Raue et al. (2009) that nothing here rests on.

### Also changed

- Files in `release/` and `validation/` have plain names, edited in place; git keeps earlier versions. Old names, as
  used up to v1.0.2: `release/buildToolbox_v001.m`, `release/installCheck_v001.m`,
  `validation/equivalenceToV100_v001.m`, `validation/mutationCheck_v001.m` and their outputs (now without `_v001`);
  `validation/outputs/suite_v102.txt` is now `suite.txt`. Removed, superseded by it: `suite_v101.txt` and
  `suiteAfterInputChecks_v001.txt` (at tag `v1.0.2`).
- The four defaults are labelled as our own conventions, with a test of what each one does
  (`validation/defaultSensitivity.m`). They now belong to the legacy method.
- **Corrected:** the README, help and `WhyValidatedAgainstR` said that the published monotonicity tests all build their
  null by bootstrap because they assume one curve. That is not so, and the claim is removed.

## v1.0.2 -- 2026-11-30

Documentation only. The README and help still described the trim as a walk
to a "strictly-monotonic prefix" and in places called segments monotonic,
against the limitations stated in v1.0.1. The code that runs is unchanged.

## v1.0.1 -- 2026-11-30

The segmentation is unchanged: on valid input, v1.0.1 returns what v1.0.0
returned (`validation/equivalenceToV100_v001.m`).

- **Documentation corrected.** Returned segments can contain reversals
  smaller than the noise tolerance, so `invertible` and "safe to invert with
  interp1" were wrong. Also now stated: the rest of a run after its first
  large reversal is dropped; noisy results depend on grid density; `SlopeTol`
  has units; there is no error-rate control.
- **Invalid input now errors** (it was accepted silently): unsorted, repeated
  or non-finite x; Inf or complex y; negative or infinite `SigmaY`; fewer
  than two replicates; negative or NaN widths; fewer than two usable points.
  A column with one finite replicate is now missing rather than noise-free.
- **Tests.** 26 of 35 deliberate code changes went undetected in v1.0.0; see
  `validation/mutationCheck_v001.m`. The monotonic arm of the R comparison
  passed on one seed only; its noise is now stated and lower.

## v1.0.0 -- 2026-08-15

First release. One function, delivered from `PowerLawSimulationPreReg`:

- `findMonotonicSegments.m` -- generalised from `findBothBranches_v008.m`,
  the validated end-state of a real investigation into simulation
  grid-density sensitivity in a local-monotonicity gate (Findings
  #149-160 in the source project's own reference). Same algorithm,
  verified via a 108-point direct behavioural diff against the source
  function (zero disagreements) -- only the interface is new.

New in this extraction, not present in the source function:

- **`YReplicates` convenience input.** The source function required a
  pre-computed per-point noise estimate (`SigmaY`). The source project's
  own actual use case was Monte Carlo simulation draws (repeated runs of
  the same generative pipeline under different random noise seeds), not
  genuine repeated-measures data -- but the underlying need (a noise
  estimate from repeated draws, however obtained) generalises directly
  to real repeated-measures callers too. Added an alternative input that
  computes `SigmaY` internally (`std(replicates, 0, 1, 'omitnan')`) from
  whichever kind of repeated draws the caller actually has -- exposed as
  a public convenience rather than left for every caller to reimplement.
- **Grid-invariant, range-relative default widths.** The source
  function's `smoothWidth`/`minSegWidth` defaults were a fixed absolute
  number (0.0625) tuned to the originating project's own domain
  (beta_gen in [0, 0.75]) -- meaningless as a default for an arbitrary
  caller's own x-scale. Replaced with a default computed from the
  actual input's own x-range at call-time (`range(x)/12`, chosen so it
  reproduces the original 0.0625 exactly at the originating project's
  own domain).
  **A real design bug caught during this exact genericisation, not
  shipped:** the first attempt tied the default to grid SPACING rather
  than RANGE (`2 * median grid spacing`). Spacing changes when the same
  domain is resampled at a different number of points, so this would
  have silently reintroduced the exact grid-density-dependence the
  source algorithm's whole width-based design exists to eliminate --
  caught by validating against a real 36-cell, multi-resolution
  benchmark from the source project before shipping, not assumed safe
  because it ran without error. Corrected to range-relative, verified
  via a direct behavioural diff against the source algorithm on the
  same benchmark (zero disagreements at any tested resolution).
- **Public `arguments`-block interface**, `functionSignatures.json` for
  tab-completion, proper Fail-Loud error identifiers for every validation
  path (`findMonotonicSegments:SizeMismatch`,
  `findMonotonicSegments:SigmaYSizeMismatch`,
  `findMonotonicSegments:YReplicatesSizeMismatch`,
  `findMonotonicSegments:NoNoiseInfo`) -- the source function, as an
  internal project script, assumed well-formed input implicitly.

Plus `doc/GettingStarted.m`, `doc/WhyValidatedAgainstR.m` (the full
literature review, the R cross-validation, and an honest account of two
candidate design approaches tried during the source algorithm's own
development and found to be dead ends -- kept in the record, not edited
out), `examples/WorkedExample.m`, and a 9-test suite covering both
ground-truth ends, error paths, the `SigmaY`/`YReplicates` precedence
rule, `TrimToleranceK=0` degenerate behaviour, output structure, the
descending-segment orientation convention, and a live (not just
gracefully-skipped) R cross-validation against `MonotonicityTest`
(Huynh, CRAN 2025) -- installed fresh on the development machine
specifically to exercise the presence path for real, not just confirm
the absence path degrades gracefully.

**Real bugs caught during test-writing itself, not just during the
algorithm's own genericisation** -- kept in the record as a reminder
that writing a test and running it are different things:
- A noise level in one ground-truth test case exceeded the true
  function's own per-step signal, making even a genuinely monotonic
  curve legitimately (correctly) fragment -- a flaky test design, not
  an algorithm bug, fixed by choosing a noise level with the signal
  scale in mind.
- Two tests intended to create a "small dip" instead computed a value
  that never actually decreased (an arithmetic oversight relative to
  the test curve's own base slope) -- fixed, then caught landing exactly
  on a tolerance threshold boundary on the first correction, since the
  trim condition uses `<=` -- fixed again with deliberate margin either
  side of the boundary.
- The R cross-validation test's own first version silently produced no
  output at all: `r$p.value` was the wrong field name for the
  `MonotonicityTest` package's actual return object (the real field is
  `$p`), so `cat(sprintf(...))` printed nothing rather than erroring --
  found by inspecting the R object's structure directly
  (`str(r)`/`names(r)`) rather than guessing at the field name a second
  time.

See `docs/README_MakingToolboxes_v002.md` and
`docs/TODO_Monotonicity_Toolbox_v001.md` (in the parent
`PowerLawSimulationPreReg` project) for the general lessons this
extraction drew on, and the full session-by-session build record.
