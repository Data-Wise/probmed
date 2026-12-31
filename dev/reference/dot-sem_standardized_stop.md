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
```

## Arguments

- extract:

  A `MediationData` or `ParallelMediationData` extract.
