# Stop when the mediator or outcome is not a continuous Gaussian variable

[`medfit::extract_mediation()`](https://data-wise.github.io/medfit/reference/extract_mediation.html)
already rejects a non-Gaussian or non-identity family with an
interaction, but a hand-built or modified `InteractionMediationData`
carries no family slot. This is probmed's own check on the data: the
mediator and outcome columns must be numeric with more than two distinct
non-missing values, and both residual scales must be finite and
positive. A linear-probability fit of a binary mediator or outcome with
an interaction passes medfit but is not a Gaussian model, so it stops
here (GitHub \#192).

## Usage

``` r
.xm_check_continuous(ix)
```
