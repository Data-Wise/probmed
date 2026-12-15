# Rebuild the mediator and outcome design matrices of an extracted model

Column names match the coefficient names without their `m_` / `y_`
prefix. When the formula method attached the fitted model matrices
(private attribute `probmed_design`), they require unchanged analysis
data. Bare extracts can reconstruct namespace-qualified transformations.
Use the formula interface for custom or locally redefined
transformations.

## Usage

``` r
.design_matrices(extract)
```
