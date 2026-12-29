# Count resamples whose separation check reached its time limit; stop at the third

Without this, each of a thousand resamples could wait for the limit.

## Usage

``` r
.count_slow_separation(slow, status)
```

## Arguments

- slow:

  The count so far.

- status:

  The answers of
  [`.detect_separation()`](https://data-wise.github.io/probmed/dev/reference/dot-detect_separation.md)
  for one resample.
