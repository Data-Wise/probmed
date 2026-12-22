# Re-export extract_mediation from medfit

Generic function to extract mediation structure from fitted models. This
function is provided by the medfit package and re-exported here for
convenience.

## Arguments

- object:

  Fitted model object

- ...:

  Additional arguments passed to methods

## Value

A
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
object

## See also

[`extract_mediation`](https://data-wise.github.io/medfit/reference/extract_mediation.html)
for full documentation.

medfit's articles describe each model route that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
reads:

- [Extraction](https://data-wise.github.io/medfit/articles/extraction.html)
  from fitted models

- [Simple
  mediation](https://data-wise.github.io/medfit/articles/model-simple.html)

- [GLM
  families](https://data-wise.github.io/medfit/articles/model-glm-families.html)
  (binary mediators and outcomes)

- [Treatment-by-mediator
  interaction](https://data-wise.github.io/medfit/articles/model-interaction.html)

- [Parallel
  mediators](https://data-wise.github.io/medfit/articles/model-parallel.html)

- [lavaan
  models](https://data-wise.github.io/medfit/articles/model-lavaan.html)

- [Weighted
  models](https://data-wise.github.io/medfit/articles/model-weights.html)

The probmed article "Using probmed with medfit"
([`vignette("medfit-integration", package = "probmed")`](https://data-wise.github.io/probmed/dev/articles/medfit-integration.md))
states which extracts
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
accepts.
