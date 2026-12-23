# Stop for model terms that the joint closed form cannot represent

The closed form moves each mediator by its `a` path and the outcome by
its `b` paths only. Another function of the treatment in a mediator
model, a function of a mediator in the outcome model, or one mediator in
another's model carries part of the effect outside those paths, so P_med
would be wrong. A function of the treatment in the outcome model
cancels.

## Usage

``` r
.parallel_terms_stop(extract)
```
