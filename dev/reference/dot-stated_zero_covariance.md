# Did the user state that the mediators' residuals are not correlated?

medfit records `residual_cov = M1 ~~ 0*M2` (medfit after 0.31.0). It
counts only when every pair has it. No property and `NULL` mean "not
recorded", and `"not_computed"` is not a statement. An SEM that leaves
`M1 ~~ M2` out has a covariance of 0 too, but with `stated = FALSE`
(tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md).

## Usage

``` r
.stated_zero_covariance(extract)

.stated_covariance(extract)
```

## Arguments

- extract:

  A
  [`medfit::ParallelMediationData`](https://data-wise.github.io/medfit/reference/ParallelMediationData.html).

## Value

`TRUE` or `FALSE`.

`.stated_covariance()`: a list like that of
[`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md),
with `stated`, `sem` and, for an SEM, the degrees of freedom `df` of the
mediators and the outcome (`NA` when unknown).

## Details

`.stated_covariance()` takes the place of
[`.parallel_covariance()`](https://data-wise.github.io/probmed/dev/reference/dot-parallel_covariance.md)
with a stated 0. For [`lm()`](https://rdrr.io/r/stats/lm.html) fits the
draws need nothing more: the extract's matrix has zeros between the
mediators. For an SEM it depends on the fit. With ordinary standard
errors that least squares reproduces, the matrix is that of least
squares, with zeros between the `a` paths. Robust and bootstrap standard
errors do not rely on the stated 0, so their matrix stays as it is;
medfit's record names them, also in data where their values look
ordinary. Both draw each residual variance with the least-squares
degrees of freedom. If least squares does not reproduce the fit (FIML,
constraints), the extract's matrix is used and the variances are fixed.
None of this needs the correlation in the data.
