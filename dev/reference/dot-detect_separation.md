# Deterministic separation check for a binary-response design

Complete or quasi-complete separation exists exactly when some nonzero
`beta` satisfies `s_i * x_i' beta >= 0` for every row, with
`s_i = 2 y_i - 1`, and strict inequality for at least one row (Albert
and Anderson, 1984). This solves the linear program

## Usage

``` r
.detect_separation(X, y)
```

## Arguments

- X:

  Numeric design matrix (including any intercept column).

- y:

  0/1 response.

## Value

`"separated"`, `"ok"`, `"timeout"` when the linear programs together
take more than 10 seconds, or `"unchecked"` when `lpSolve` is not
installed or too old to have a limit, or when neither answer can be
proved.

## Details

maximize sum_i s_i x_i' beta subject to s_i x_i' beta \>= 0 for all i,
-1 \<= beta_j \<= 1,

(Konis, 2007) with `lpSolve`, splitting `beta = u - v`, `u, v >= 0`.
Fitted probabilities near 0/1 or glm warnings are not used: they are not
proof either way.

Separation depends only on the space that the columns span, so the
program runs on an orthonormal basis of it (`Q` of a QR decomposition).
On the columns themselves it fails, does not finish, or gives a wrong
answer when they are nearly dependent or far from 0 compared with their
spread. On `Q` the optimum is 0 without separation. With it, `beta` can
be scaled until its largest entry is 1, and then the sum of the margins
is at least their length, which is the length of `beta`, so at least 1.

Most data need no program: a logistic fit proves that they overlap or
are completely separated
([`.separation_from_fit()`](https://data-wise.github.io/probmed/dev/reference/dot-separation_from_fit.md)),
or the program without an allowance finds a direction that separates
them.

Rounding in `Q` breaks exact ties, so a margin may be a little below 0.
The program then allows for that. The allowance adds up over rows that
overlap only slightly, so a large optimum does not prove separation; see
[`.separation_bound()`](https://data-wise.github.io/probmed/dev/reference/dot-separation_bound.md)
for what rules it out and
[`.direction_separates()`](https://data-wise.github.io/probmed/dev/reference/dot-direction_separates.md)
for what proves it. The allowance steps down until one of the two
succeeds. Without a proof the answer is `"unchecked"`
(tasks/SPEC-dependent-predictors-2026-12-29.md).
