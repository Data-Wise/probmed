# Effective mediator slope at the held level

Arithmetic only: `slope + inter * h`, or `slope` when `h` is `NA` (an
additive model). `slope` and `inter` are numbers, or vectors of draws,
that the caller has already looked up.

## Usage

``` r
.b_eff(slope, inter, h)
```
