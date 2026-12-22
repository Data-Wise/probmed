# Require each formula's response to be a column of the data

The computing methods read the mediator and the outcome from the stored
data by name, so a transformed response (`log(Y) ~ ...`), `d$Y ~ ...` or
a variable from the calling environment would be refitted on the wrong
column or not found (GitHub \#216). The response must be a name,
backticked or not, of a column of `data`.

## Usage

``` r
.check_formula_responses(formula_y, formula_m, data)
```
