# monotonicity

**You have a noisy curve. Where does it really rise, and where does it really fall?**

Any noisy curve goes up and down a little by chance. `monotonicity` finds the rises and falls that chance does not
explain. You give it the curve and its noise, or repeated measurements, in MATLAB. It gives back each rising and each
falling part, with one 5% chance of a false finding for the whole curve.

![Two panels. Left: a noisy wave with its two rises and two falls coloured. Right: a flat curve with the same noise, on which nothing is found.](images/readmeSegments.png)

*Left: the example below. Right: a curve that is really flat, with the same noise. Made by `images/makeReadmeFigure.m`.*

**Status:** v2.0.3 (2026-12-28), with a **new default method**. For the old results, add `'Method', 'legacy'`, and write
`fall` for `desc`; see the CHANGELOG.

## Install

Download `monotonicity.mltbx` and `installRelease.m` from the
[Releases page](https://github.com/dagmarfraser/monotonicity/releases) into one folder, and run
`installRelease("monotonicity.mltbx")` there. It lists the earlier versions it finds and asks before it replaces them. After a
double-click, MATLAB can keep both versions and go on using the old one. Restart MATLAB afterwards.

Or clone this repository and run `addpath('toolbox')`. You need no other toolboxes.

## Try it

```matlab
rng(1)
x = linspace(0, 10, 50);
draws = sin(x) + 0.5*randn(20, 50);      % 20 noisy copies of a wave
y = mean(draws, 1);

segments = findMonotonicSegments(x, y, 'YReplicates', draws);
for rise = segments.rise
    fprintf('rises from x = %.1f to %.1f\n', rise.x(1), rise.x(end))
end
for fall = segments.fall
    fprintf('falls from x = %.1f to %.1f\n', fall.x(end), fall.x(1))
end
```

```text
rises from x = 0.0 to 1.8
rises from x = 4.9 to 7.8
falls from x = 1.8 to 4.9
falls from x = 7.8 to 9.8
```

The true turns are at 1.6, 4.7 and 7.9.

- `doc/GettingStarted.m` shows the whole interface.
- `examples/WorkedExample.m` is a longer case, with the check to make before reading a segment backwards.
- `doc/HowTheMultiscaleMethodWorks.m` explains the test step by step.

## What you give and what you get

There is one function, `findMonotonicSegments`. It takes a curve and its noise, in one of two forms:

- `YReplicates`: repeated draws at each point, either measurements or draws from a noise model.
- `SigmaY`: a noise SD for each point. With the default method this is the SD of the values in y, so for an average its
  standard error. With the legacy method it is the SD of a single draw.

Each rise and each fall has its points (`x`, `y`, `n`), its slope (`meanSlope`), whether y increases at every step
(`invertible`) and, with the default method, the stretches that carry the evidence (`stretches`).

## Two methods

| | `"multiscale"` (default) | `"legacy"` (all versions up to v1.0.2) |
|---|---|---|
| What it is | A statistical test | A descriptive rule |
| How | Fits a line to every stretch of points, compares each slope with the noise, and uses one cut-off for all of them | Smooths, thresholds the slope, and cuts at the first large reversal |
| Settings | `Alpha`, default 0.05 | Four, all our own conventions |
| False findings | About `Alpha` per curve at most, if the noise is as assumed | Not controlled |
| y should be | the mean of the draws | any summary, such as the median |
| Use it for | New work | Reproducing earlier results |

With a probability of about 95%, every stretch the default method reports as rising contains a real rise, and every
stretch it reports as falling contains a real fall. `doc/HowTheMultiscaleMethodWorks.m` explains it step by step, says
where each step comes from (Hall & Heckman, 2000; Dümbgen & Spokoiny, 2001; Khismatullina & Vogt, 2020), and which
parts are our own: joining stretches into segments, letting neighbours meet at the turn, and noise that differs from
point to point.

## Limitations

Of both methods:

- **A segment is a trend, not a strictly monotonic sequence.** It can contain small reversals. Check that
  `seg.invertible` is true before inverting: `interp1` sorts by y without warning and errors on ties.

Of the default method:

- **The statement is that a stretch contains a rise,** not that the curve rises all the way along it. A segment can
  bridge a level part or a dip too small to detect. The field `stretches` shows where the evidence is.
- **Nothing found means not shown, not flat.**
- **The 5% is approximate.** The cut-off comes from 5000 simulated curves. For 95% of such sets the true rate at `Alpha`
  0.05 lies between 0.044 and 0.056 (`validation/cutOffAccuracy.m`).
- **The noise is taken as normal.** The cut-off is simulated with normal noise. With heavy-tailed noise, short stretches
  give large slopes more often (Hall & Heckman, 2000, p. 32). What that does depends on how you give the noise.
  On flat curves of 25 or 50 points, with t noise (5 or 3 degrees of freedom) or skewed noise, something was found on:

  | y at each point | noise given as | curves with a false finding |
  |---|---|---|
  | mean of 3 to 20 draws | the draws, `YReplicates` | 0.5 to 5% |
  | mean of 20 draws | its exact standard error, `SigmaY` | 3 to 10% |
  | mean of 3 or 5 draws | its exact standard error, `SigmaY` | 4 to 13% |
  | a single value | its exact SD, `SigmaY` | 7 to 16% |

  The highest rates in the last three rows are with 3 degrees of freedom. **So give the draws if you have them,** and take
  care with single values. When 3 or 5 draws were given as `YReplicates`, the rate was only 0.5 to 3.5%, so real
  rises and falls may be missed; that was not measured (`validation/heavyTails.m`: 1000 curves per case, three seeds).
- **A trend with the opposite inside it is left out,** without a message, and the one inside is kept.
- **The noise must be independent from one x to the next.** If each row of `YReplicates` is one participant, whose
  values drift along x, false findings are common. A warning is given when neighbouring values are clearly correlated,
  but with few rows or few points it can miss this. In a test on flat curves whose neighbouring values correlate 0.5, it
  was given on 99.6 to 100% of curves with 10 or 20 rows, but on only half of those with 5 rows and 25 points
  (`validation/fewDraws.m`).
- **`SigmaY` is taken as exactly known.** A standard error worked out from a few draws is not, and gives too many false
  findings: on 46 to 63% of flat curves with 3 draws, 20 to 24% with 5 and 8 to 10% with 10. If y is the mean of the
  draws, give the draws as `YReplicates`, which allows for their number: 2 to 7%, from 3 draws to 200, on the same curves
  (`validation/fewDraws.m`).
- **A rise and the fall after it always meet at one point,** the highest y between them. On a curve with a level top, each
  therefore includes part of the level top. The field `stretches` shows it: a wide gap between the last stretch of the
  rise and the first stretch of the fall. How often it happens depends on your curves. In one large set of simulated
  curves, about 1 in 100 had a gap of 3 or more steps of x at a top. The cut-off of 3 is our own. That set is not part of
  this toolbox, so you cannot check this figure from here.

Of the legacy method:

- **Segments are found in pure noise.** There is no control of the error rate.
- **Each run is cut at its first larger reversal and the rest of that run is dropped.** A curve and its mirror image can
  give different answers.
- **Noisy results depend on how densely x is sampled.** With 20 draws, a straight line was recovered on 54% of curves with
  25 points and on 7% with 100 points (`validation/multiscaleErrorsAndRecovery.m`).
- **`meanSlope` is the mean of the point-to-point slopes.** If x is unevenly spaced, two close points can swamp it. The
  default method fits a line instead.
- **`SlopeTol` is in y/x units.** In a test on curves with y ranges of 0.16 to 0.3 over x from 0 to 0.75, dividing y by
  10 made the default find none of them.
- **The tolerance uses the SD of one draw.** More draws do not tighten it.

### The legacy settings

They come from the project this function was written for.
`validation/defaultSensitivity.m` varies them one at a time on a line, a peak, a wave and a flat line, with 20 or 200
draws (SD 0.03) at 25 or 50 points:

| Setting | Default | What the test shows |
|---|---|---|
| `SlopeTol` | 0.05 | Larger values miss real segments, smaller ones find more in pure noise. Depends on the units of y. |
| `SmoothWidth` | range(x)/12 | Matters a lot on noisy curves. On these broad curves range/6 and range/4 did better (one peak, 25 points, 20 draws: 67% and 88% recovered, against 13%). Narrower features need less smoothing. |
| `MinSegWidth` | range(x)/12 | From range/24 to range/6 real segments are found about as often, but smaller widths find more in pure noise. Range/4 removes real short segments. |
| `TrimToleranceK` | 1 | 1 to 3 give nearly the same answers. 0 cuts segments at noise. |

With 200 draws at 25 points the legacy defaults recovered 87 to 100% of the three
curves; with 20 draws, 13 to 69%.

## Pairs well with inversion

Want to go back from a y value to the x that produced it? Use
[`inversion`](https://github.com/dagmarfraser/inversion). `monotonicity` shows where a curve rises and where it falls;
`inversion` reads a value backwards through the curve, with an interval, and says so when several x values fit, when the
answer is too imprecise, or when the curve never reaches the value. Use it for that, not a segment from here: a segment
is a trend and can contain small reversals (see Limitations). Neither toolbox needs the other.

## Validation

**The default method, against R.** `validation/compareWithSiZerAndMSinference.m` gives the same simulated curves (200 for
each of 16 conditions, and three master seeds) to this toolbox and to the R packages SiZer 0.1-8 and MSinference 0.2.1:

- On a flat curve this method found something in 4.5 to 6.0% of cases, as intended at `Alpha` 0.05, and MSinference in
  2.5 to 4.0%. SiZer showed something somewhere on its map in 43 to 62%; this R package works out its error rate for one
  amount of smoothing at a time. The 1999 paper also gives a slower version for the whole map (p. 813), which the package
  does not have, so it is not tested here. The legacy method found something in 0 to 26%, depending on the noise and the
  number of points.
- On a line, a peak and a wave, this method and MSinference found the right rises and falls on every curve in 11 of the
  12 conditions, and on 94% and 91% in the last (the noisier wave with 50 points). SiZer was right on 99.5% or more at
  its best amount of smoothing. It is meant for looking at all of them together, and on real data you would not know which
  one is best. The legacy method was right on 0 to 84%.

SiZer worked out the noise from the curve; the others were given its true SD.

**Both methods, on curves with known rises and falls.** `validation/multiscaleErrorsAndRecovery.m` uses repeated draws with
SD 0.03 (400 curves for each of 46 conditions, three master seeds). "Recovered" means the right number of rises and falls,
each covering at least 80% of the true one. "Past the turn" is the average share of a segment that lies beyond
the true turn.

| | default method | legacy method |
|---|---|---|
| Flat curve, independent noise (16 conditions, 3 to 200 draws): something found | 1 to 6% | 0 to 100% |
| Line recovered, 25 to 100 points: 20 draws | 100% | 54 to 7% |
| Peak recovered: 20 draws | 88 to 92% | 12 to 0.5% |
| Peak recovered: 200 draws | 100% | 84 to 80% |
| Wave recovered: 20 draws | 86 to 87% | 71 to 29% |
| Wave recovered: 200 draws | 100% | 100% |
| Past the turn, peak and wave | 4 to 11% | 0 to 7% |
| Past the turn, curve with a wide level top | 42 to 44% | 9 to 17% |

- **The default method splits a level top between the rise and the fall.** The two always meet at one point, so on a curve
  with a wide level top each segment includes a good part of it. The legacy method leaves most of a level top out. If
  that matters, use `stretches`, which shows where the evidence for the rise and for the fall is.
- **Rows that drift along x break the error rate:** false findings on 31 to 71% of flat curves. With the 20 rows used here
  the warning was given every time; with fewer rows it can fail to appear. A constant offset per row only makes the
  method more cautious.

**The tests themselves.** `validation/mutationCheck.m` breaks the code on purpose in 76 ways. The tests catch 73. One of
the other three makes no difference to any result; the other two remove safeguards that no test input needs.

**The legacy method.** On 20,000 random inputs it finds the same segments as v1.0.0, with the same x, y, n and meanSlope
(`validation/equivalenceToV100.m`). Only `invertible`, now a real check, and the name `fall` differ. The page
`doc/WhyValidatedAgainstR.m` sets it beside R's `MonotonicityTest` package (Huynh & Parast, CRAN, 2025), which implements
Hall & Heckman (2000) and says whether a whole curve is monotonic. It also records what was tried and rejected.

## Testing

```matlab
results = runtests('/path/to/monotonicity/tests');
```

| File | What it tests |
|---|---|
| `testMultiscaleMethod.m` | The default method: against a slow independent version, exact cases, changes of unit, error rates |
| `testSegmentationRule.m` | The legacy rule: cases worked out by hand, an independent version, and its limitations |
| `testFindMonotonicSegments.m` | The legacy method on a line and a peak, its output fields, and R's `MonotonicityTest` |
| `testInputValidation.m` | Bad input stops with an error |
| `testAgainstRPackages.m` | The default method beside SiZer and MSinference |
| `testRHelpers.m` | Finding and running R |
| `testToolboxSelfContained.m` | The toolbox works with only its own folder on the path |

Tests that need R or one of its packages are skipped when it is missing.

## Other tools

Two different questions can be asked of a noisy curve: "is the whole curve monotonic?", or "where does it rise, and where
does it fall?". Statistics has published tests for the first, for example Hall & Heckman (2000), Bowman, Jones & Gijbels
(1998) and Ghosal, Sen & van der Vaart (2000). `monotonicity` answers the second.

It is not the first tool to do so. Up to v1.0.2 this page said that we had found none; that was wrong. SiZer
(Chaudhuri & Marron, 1999) has mapped significant rises and falls since 1999, and the R packages
[`SiZer`](https://cran.r-project.org/package=SiZer) and
[`MSinference`](https://cran.r-project.org/package=MSinference) (Khismatullina & Vogt, 2020) are both on CRAN. This
toolbox uses the same published ideas and adds practical things: MATLAB, repeated draws at each point as input, and a
list of rising and falling segments as output. Like SiZer, and unlike MSinference, it also takes unevenly spaced points
and noise that changes along the curve.

## Help and contributing

Questions, bugs and ideas are welcome. Please [open an issue](https://github.com/dagmarfraser/monotonicity/issues), with
a short example if you can. Pull requests are welcome too; please add a test. To go further, see
`toolbox/doc/GettingStarted.m` and `toolbox/examples/WorkedExample.m`.

## Credits

- Hall, P., & Heckman, N. E. (2000). Testing for monotonicity of a
  regression mean by calibrating for linear functions. The Annals of
  Statistics, 28(1), 20-39.
- Chaudhuri, P., & Marron, J. S. (1999). SiZer for exploration of structures
  in curves. Journal of the American Statistical Association, 94(447),
  807-823. https://doi.org/10.1080/01621459.1999.10474186
- Dümbgen, L., & Spokoiny, V. G. (2001). Multiscale testing of qualitative
  hypotheses. The Annals of Statistics, 29(1), 124-152.
  https://doi.org/10.1214/aos/996986504
- Khismatullina, M., & Vogt, M. (2020). Multiscale inference and long-run
  variance estimation in non-parametric regression with time series errors.
  Journal of the Royal Statistical Society: Series B, 82(1), 5-37.
  https://doi.org/10.1111/rssb.12347
- Zhao, W., & Kaplan, D. M. (2025). Multiple testing of a function's
  monotonicity. TEST, 34(4), 1080-1103.
  https://doi.org/10.1007/s11749-025-00986-6
- Bowman, A. W., Jones, M. C., & Gijbels, I. (1998). Testing monotonicity
  of regression. Journal of Computational and Graphical Statistics,
  7(4), 489-500.
- Ghosal, S., Sen, A., & van der Vaart, A. W. (2000). Testing
  monotonicity of regression. The Annals of Statistics, 28(4), 1054-1082.
- Huynh, D., & Parast, L. MonotonicityTest: An R Package for Efficient
  Nonparametric Monotonicity Testing. CRAN, 2025. (Reference
  implementation for the comparison.)

## Origin

The legacy method was taken from `findBothBranches_v008.m`, an internal function of
[velocity-curvature-power-law-simulation](https://github.com/dagmarfraser/velocity-curvature-power-law-simulation)
(University of Birmingham, School of Psychology). Nothing here depends on that project, and the toolbox is not about
power laws: it works on any curve.

## License

MIT. See `license.txt`.
