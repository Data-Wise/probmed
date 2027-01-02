# Which residual covariance of the mediators an SEM extract gives

The mediators covary or not by the user's model. medfit records what a
lavaan or `fit_sem()` model says about each pair
(`extract@residual_cov`, medfit after 0.31.0). All pairs come from one
source, never from two (tasks/SPEC-0.14.0-2027-01-01.md):

## Usage

``` r
.covariance_record(extract)

.pair_lines(pairs, zero = "")

.partial_covariances_stop(extract)

.latent_covariance_stop(extract)

.model_covariance(extract, from_data)

.observed_correlation(extract, from_data)

.zero_test(observed, at)

.ordinary_errors(extract)

.standardized_parallel(extract)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

- pairs:

  From `.covariance_record()`.

- from_data:

  From
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md).

- observed:

  From `.observed_correlation()`.

- at:

  Two-column matrix: the positions of the pairs.

## Value

`.covariance_record()`: `NULL` without a record of an SEM fit. Else the
record's `pairs` with `i` and `j`, the positions of the mediators,
`said`, whether the model says something about the pair (a latent cause
can, without the line), and `held`, whether it holds the pair at 0 or
another number.

`.model_covariance()`: `from_data`, or a list like it with
`recorded = TRUE`: the correlation matrix `r` is the one of the record,
and the draws use the covariance matrix of the fit, also for the
covariances where medfit's record has their place
([`.draw_recorded_variance()`](https://data-wise.github.io/probmed/dev/reference/residual-sd.md)).
`source` is `"model"`, `"data"` or `"fitted"`.

`.observed_correlation()`: a list with `r` and `shared` of
[`.mediator_correlation()`](https://data-wise.github.io/probmed/dev/reference/dot-mediator_correlation.md),
or the `reason` why not.

`.standardized_parallel()`: `TRUE` or `FALSE`.

## Details

- every pair stated: the model's values (each as 0:
  [`.stated_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-stated_zero_covariance.md));

- a pair left out and none held at a value: the data. Where least
  squares reproduces the fit,
  [`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md)
  has the correlation; otherwise medfit's `sample_correlation`. Without
  one (FIML), the fitted values, with a warning;

- a pair left out and another one held at 0 or a number: a stop, because
  the rest of the model would be a guess.

`.partial_covariances_stop()` is the stop.

`.latent_covariance_stop()`: a latent variable that several mediators
load on adds to their residual variances. The extract's residual SDs
leave that part out, so P_med would be wrong. The record's `reason`
names it.

`.observed_correlation()` checks the pairs stated as 0. It needs the
mediators' predictors in the data only, not a fit that least squares
reproduces: constraints, weights and another estimator move the fit, and
standardization changes its units.

`.zero_test()` tests all zeros together: the sum of `T r^2` against a
chi-square distribution with one degree of freedom for each pair, where
`T` is the number of residual degrees of freedom that the two models
share. It rejected true zeros in 3.4% to 5.5% of simulated data sets
with 20 to 300 rows; the likelihood-ratio test in up to 13%.

`.ordinary_errors()`: does medfit's record name ordinary standard
errors, those that follow from the model? `NA` without a record.
Sampling weights and clusters come with robust ones in lavaan.
[`lm()`](https://rdrr.io/r/stats/lm.html) and
[`glm()`](https://rdrr.io/r/stats/glm.html) fits have `"n - p"` or
`"model-based"`; the other labels there are `"HC3"` and
`"custom vcov_fun"`.

`.standardized_parallel()` recognizes a standardized lavaan extract with
several mediators. medfit's record (`residual_params`) says it. Without
it: `residual_cov` keeps `covariance` in the units of the data while the
residual SDs are standardized: an exact sign. When no pair has a
correlation, the `a` paths and the mediators' residual SDs must be five
times closer to least squares on the standardized columns than on the
columns, and more than 1% away from the latter. What neither shows
counts as raw, as with columns that have an SD of about 1.
