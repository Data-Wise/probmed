# Validate an extracted single-mediator model before computation

Checks the response families and links, the term structure, and that
every coefficient was estimated (rank deficiency leaves aliased
coefficients `NA`).

## Usage

``` r
.check_supported_extract(extract, method = NULL)
```
