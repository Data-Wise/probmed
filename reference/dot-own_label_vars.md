# Variables behind the treatment or mediator label

A stored column `m1` also reads as level `1` of a stored factor `m`. The
factor counts only when the column is constant within each of its
levels, as a dummy column `armB` of `arm` is.

## Usage

``` r
.own_label_vars(label, data)
```
