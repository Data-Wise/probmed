## Design

Standardize what a result says. Let each function own how it computes. Keep the two S7 classes and the incremental data frame. Give users one `?sensitivity_analyses` page to choose an analysis, then let them call the existing function directly. An A-number alone cannot select an estimand, input type, or parameterization.

Add `sensitivity_info(x)`, a plain accessor for an `analysis` list property on both S7 classes and a `probmed_analysis` attribute on the incremental data frame. The list contains `id`, `estimand`, `varied`, `held`, `parameters`, `model_scope`, and `outputs`. `parameters` records each parameter’s name, meaning, scale, and domain. `outputs` records which summaries the result actually supplies. Each computational path sets its own metadata. A shared validator checks its shape. Legacy objects without metadata produce an explicit error from the accessor.

| Analysis ID | Estimand and assumption record |
|---|---|
| `ratio_numerator_bias` | Indirect-to-total effect ratio. An A4 mediator–outcome bias scenario adds `b` in numerator units and holds the denominator fixed. This specifies an offset, with no explicit confounding model. |
| `incremental_ratio_numerator_bias` | Derivative-scale mediated share indexed by `delta`. The same A4 offset acts in derivative-numerator units at each `delta`. |
| `residual_correlation` | Tie-adjusted `P_med`. Varies A2 through the between-equation residual correlation `rho` in `(-1, 1)`. Holds both parts of A5 in the two-draw evaluation. |
| `gaussian_cross_world` | The same `P_med` functional with fitted marginals held fixed. Varies A5(i) through mediator correlation `rho_m` and A5(ii) through outcome-error correlation `rho_y`, each in `[-1, 1]`. |

Both probability paths use one local `P_med` estimand record and declare their own varied and held assumptions. Document their additive Gaussian, unweighted `lm` scope and that neither specifies a joint sensitivity analysis varying A2 and A5 together. Use manuscript assumption IDs and part IDs as keys. Put their definitions on the help page with the manuscript revision and section, so a prose rename takes one edit.

```r
?probmed::sensitivity_analyses
s <- probmed::pmed_probability_sensitivity(
  fit, method = "residual_correlation", rho = c(-0.2, 0, 0.2)
)
probmed::sensitivity_info(s)$held  # c("A5(i)", "A5(ii)")
```

## Incident coverage

| Incident | Assessment |
|---|---|
| 1. A5 relaxation labeled a different estimand | **Made cheap.** Both probability paths share one estimand ID. A test asserts that equality across public calls. |
| 2. A2 parameter with A5 evaluation | **Made cheap.** The result exposes both facts. A fixture asserts `varied = "A2"` and both A5 parts in `held`. |
| 3. Same naming for ratio and probability | **Made cheap.** Help and print headings lead with the estimand. The index shows the exact call. |
| 4. Incremental delegation hides the scale | **Prevented.** The outer function attaches incremental metadata after assembling the rows. |
| 5. Manuscript label drift | **Made cheap.** One versioned glossary owns the wording. A semantic change still needs review. |
| 6. Unsupported modern estimands | **Prevented for the current set.** The index explicitly marks `ward_residual`, `sobol_pmed`, `wasserstein_pmed`, and `rg_flow_contrast` as having no analysis. |
| 7. Review findings inside one function | **Not addressed.** Metadata tests cannot establish numerical correctness. |

## Criteria 1–7

1. The accessor exposes assumption IDs (including `parametric` for future model checks), estimand, parameter scales, and available output kinds.
2. Test the metadata on actual calls. Probability-method fixtures check the A2/A5 distinction. Ratio fixtures check that the score is labeled as a ratio.
3. A future analysis adds its own function, metadata, tests, and one help-table row. Existing signatures stay intact.
4. The help table groups by assumption and estimand, shows supported inputs and exact calls, and lists gaps. Link it from all three help topics and the pkgdown sensitivity article.
5. Use the same summary labels for target, parameter coordinates, and crossing status. Record empty and whole-domain level sets explicitly. Compare tipping values only when estimand, contrast, parameter meaning and units, target, and domain align. Keep attainable and evaluated ranges distinct. Label the optional ratio E-value with its `exp(indirect)` approximation.
6. Preserve signatures, defaults, and result shapes on the experimental line. If a clearer name later earns its place, add an alias with identical behavior, then deprecate the old name through a documented release cycle. Keep the entire surface off `production`.
7. Refuse a registry, generic runner, sensitivity superclass, combined A2/A5 engine, or universal robustness score. The help page routes readers and the existing functions run the analyses.

## Two weakest points

1. The help table is maintained by hand. A new analysis can ship undiscoverable if review misses its index row.
2. Data-frame transformations can drop or invalidate incremental metadata. The accessor can reject a missing attribute, but arbitrary transformations can preserve a stale one.