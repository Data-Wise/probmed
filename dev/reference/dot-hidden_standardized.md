# Does an extract hold paths or residual SDs on another scale than its estimates?

Two signs that do not depend on labels, the estimator or the data:

## Usage

``` r
.hidden_standardized(extract, sds)
```

## Arguments

- sds:

  The residual SDs of the extract.

## Details

- medfit gives the names `a`, `b` and `c_prime` (`a1`, `b1`, ...) an
  exact copy of the covariance row of the path they stand for. That row
  finds the path under any label. In a standardized extract it has
  another value. Parameters tied by a constraint can share a row too, so
  it counts only when no parameter with that row has the value.

- No residual SD belongs to an estimate, although the extract has at
  least as many labels that name no path. When a model fixes all its
  residual variances, those labels are missing.

Values alone are not compared across parameters: an unrelated one can
match by chance. What stays hidden: a model whose paths are all exactly
0 or all have medfit's own names, and whose variances are labeled, some
of them fixed.
