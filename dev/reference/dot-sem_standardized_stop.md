# Stop for a standardized lavaan extract (#241)

`medfit::extract_mediation(standardized = TRUE)` puts standardized paths
and residual SDs in the slots but keeps the raw residual variances,
covariance matrix and data. Every method except the plug-in would mix
the two scales. The extract has no flag for this, so the stored residual
variances (`M~~M`) are compared with the residual SD slots. Labels
replace these names; then
[`.hidden_standardized()`](https://data-wise.github.io/probmed/dev/reference/dot-hidden_standardized.md)
looks further. A single-mediator extract also shows it by lacking
`m_<treatment>`. medfit after 0.30.0 standardizes the estimates and the
covariance matrix too; then nothing is mixed.

## Usage

``` r
.sem_standardized_stop(extract, method)

.same_parameter(extract, alias, name)

.standardized_single(extract)
```

## Arguments

- extract:

  A `MediationData` or `ParallelMediationData` extract.

- alias, name:

  Two names of the estimates.

## Value

`.same_parameter()`: do both have the same value and covariance row?
`TRUE` when one is not stored.

`.standardized_single()`: `TRUE` or `FALSE`, for a one-mediator lavaan
extract.

## Details

With medfit 0.31.0 or later nothing in a standardized extract is mixed,
and a one-mediator extract with the labels `m_X` and `y_M` passes. The
methods that refit the data then need `.standardized_single()`. medfit
adds the names `m_X`, `y_M` and `y_X` after `c_prime` to a raw extract
only. When the model itself has all three as labels, the data decide:
are the paths closer to least squares on the columns or on the
standardized columns? Not exactly, because weights and constraints move
them.
