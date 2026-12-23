# Why a result has no bootstrap distribution

Two reasons need different advice: no bootstrap was run (name the
methods that run one; a parallel model has no `"model_bootstrap"`), or
one ran and every draw failed, which only `"model_bootstrap"` can
return.

## Usage

``` r
.no_draws_message(x)
```

## Arguments

- x:

  A
  [PmedResult](https://data-wise.github.io/probmed/dev/reference/PmedResult.md)
  without a finite bootstrap draw.

## Value

The message, one string.
