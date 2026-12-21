# Treatment-by-mediator interaction (`X:M`) support

A Gaussian outcome model `E[Y | X, M] = i + c'X + bM + dXM` has the
mediator slope `theta_M(h) = b + d * h` at treatment level `h`. P_med
holds the treatment at `h` (the treated value by default,
`outcome_treatment = "x_value"`, or the control value, `"x_ref"`) for
both potential outcomes, so only the mediator input varies and the
direct effect still cancels. Every
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
method supports the interaction; MBCO centers the interaction column at
`h`, so its outcome M coefficient is `theta_M(h)`.

## Details

[`medfit::InteractionMediationData`](https://data-wise.github.io/medfit/reference/InteractionMediationData.html)
cannot reach the compute paths as is (it has no family slots and its
estimates carry derived entries), so
[`.xm_as_mediation()`](https://data-wise.github.io/probmed/dev/reference/dot-xm_as_mediation.md)
turns it into an ordinary
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
with the raw coefficients and a marker attribute, `probmed_xm`. The
marker holds the interaction label and the hold rule but no numeric
level: the level is resolved at every compute call from the contrast, so
an extract reused with a different `x_value` cannot carry a stale level.
