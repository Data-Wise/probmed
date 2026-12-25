# Stop for a standardized lavaan extract (#241)

`medfit::extract_mediation(standardized = TRUE)` puts standardized paths
and residual SDs in the slots but keeps the raw residual variances,
covariance matrix and data. Every method except the plug-in would mix
the two scales. The extract has no flag for this, so the stored residual
variances (`M~~M`) are compared with the residual SD slots. A labeled
variance has another name and is not compared; a single-mediator extract
then shows it by lacking `m_<treatment>`.

## Usage

``` r
.sem_standardized_stop(extract, method)
```

## Arguments

- extract:

  A `MediationData` or `ParallelMediationData` extract.
