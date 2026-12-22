# Check a marked `X:M` extract before computing (#211, \#216)

Every extract carrying the `probmed_xm` marker reaches computation
through
[`.pmed_compute()`](https://data-wise.github.io/probmed/dev/reference/dot-pmed_compute.md),
which calls this once: the marker itself is not trusted. Both models
must be Gaussian with an identity link and pass
[`.xm_check_continuous()`](https://data-wise.github.io/probmed/dev/reference/dot-xm_check_continuous.md),
and an unweighted refit of both equations (on the saved design when
there is one) must reproduce every coefficient, both residual SDs and
both covariance blocks, with a zero cross-equation block. A mismatch or
a check that cannot run stops.

## Usage

``` r
.xm_refit_stop(extract)
```

## Arguments

- extract:

  A marked
  [`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html).

## Value

The list from
[`.refit_agreement()`](https://data-wise.github.io/probmed/dev/reference/refit-check.md)
(status `TRUE`).
