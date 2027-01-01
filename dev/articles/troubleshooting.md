# Troubleshooting: common errors and what to do

[Home](https://data-wise.github.io/probmed/dev/) › Troubleshooting:
common errors and what to do

**Use this when:**
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stopped with an error, or returned an estimate with missing interval
bounds.

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
checks the model and the data before it computes anything, so most
problems stop with a message that names the cause. Each section gives
the message, the cause and the fix. The examples use the simulated data
from the
[Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.md)
(`d`, with treatment `X`, mediator `M`, outcome `Y` and covariate `C`).
Chunks are not evaluated when the site is built.

## Missing values

> pmed() found missing values in the model variables (`M`). Use complete
> cases before fitting; the bootstrap would otherwise resample rows the
> fit dropped.

**Cause:** a variable in either model has `NA`. **Fix:** drop the
incomplete rows yourself, then fit.

``` r

d_complete <- d[stats::complete.cases(d[, c("X", "M", "Y", "C")]), ]
```

Columns that neither model uses may contain missing values.

## The model structure is not supported

> pmed() supports additive single-mediator models only: the treatment
> `X` and mediator `M` must enter as main effects. Unsupported term(s):
> `X:C`. Covariate interactions and transformed treatment/mediator terms
> are not implemented; …

> pmed() supports additive single-mediator models only. Unsupported
> term(s): `X:factor(G)b`. Covariates may be transformed or interact
> with each other, but not with the treatment or the mediator. If a
> listed term is only a factor level, rename the level, or store a
> factor made in the formula as a column of `data`.

> pmed() supports exactly one treatment-by-mediator term (`X:M`) on the
> outcome side and no other term involving `X` or `M` beyond their main
> effects. Unsupported term(s): `X:C`. …

The first message is from the formula interface, the second from an
extract, and the third from an extract that also has `X:M`.

**Cause:** the formula has an interaction involving the treatment or
mediator, or a transformed treatment or mediator such as `I(M^2)`. A
treatment-by-mediator interaction `X:M` in the outcome model of a
Gaussian mediator and outcome is accepted by every method; a binary
model with that interaction, and every other interaction, stops with
this message or with the message below that names GitHub \#192. **Fix:**
fit the additive model `Y ~ X + M + C` with `M ~ X + C`. Covariates may
be transformed (for example `stats::poly(C, 2)`); the treatment and
mediator may not.

An extract holds coefficient names, not model terms, so a factor level
that looks like an interaction, such as `a:X`, can be listed too. This
happens when a refit of the model cannot settle which it is, for example
beside `poly(C, 2)`. Rename the level, or use the formula interface. If
your own function makes the factor inside the formula, store it as a
column of `data` first. Three kinds of term are not found, and can give
a wrong \\P\_{med}\\: a column that you computed yourself, such as
`XC <- X * C` (for a product of `X` and `M`, see the [next
section](#a-covariate-contains-the-product-of-treatment-and-mediator));
a term that names the variable in a string, such as `I(get("M")^2)`;
and, in an extract without stored data, a covariate interaction built
from the factor behind the treatment, such as `I(arm == "B"):C` with
treatment `armB` (extract with `data =`, and check that `armB` agrees
with `arm` in every row).

An ordered treatment `ord` with three or more levels also stops, because
its other contrasts, such as `ord.Q`, use the treatment. Store the
contrasts as numeric columns `ord.L` and `ord.Q` and use those.

The formula interface handles one mediator; for several, see [Parallel
mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.md).
A formula with [`offset()`](https://rdrr.io/r/stats/offset.html) stops
for a similar reason:

> pmed() does not support
> [`offset()`](https://rdrr.io/r/stats/offset.html) terms: the
> calculation would ignore them.

## A covariate contains the product of treatment and mediator

> pmed() cannot use this model: in these data, the covariate `XM` equals
> the product of `X` and `M` up to a linear function of them, so it
> would be held fixed while `M` varies and the result would be wrong. …

> pmed() cannot use this model: in these data, the covariates `H` and
> `C` together contain the product of `X` and `M`, so they would be held
> fixed while `M` varies and the result would be wrong. …

**Cause:** you computed a column from the treatment and the mediator,
such as `XM <- X * M` or `H <- X * M + C`, and entered it as a
covariate. The model then has an interaction, but
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
cannot see it in the formula. **Fix:** for a continuous mediator and
outcome, leave the column out and write the interaction in the formula:
`Y ~ X * M + C`. For a binary or parallel model the interaction is not
supported.

The second message is new in version 0.11.1. **Rerun earlier results**
of models with such a column: they were wrong without a message. Rarely,
covariates match the product by chance, in a small sample or when some
combinations of their values are rare.

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
does not find every such column. In particular, it does not find one
that also contains a variable that is not in the outcome model, or one
that needs other covariates to give the product, when the data have
fewer than 10 more distinct rows than the model has coefficients.
[`` ?`pmed-formula` ``](https://data-wise.github.io/probmed/dev/reference/pmed-formula.md)
has the list.

## An interaction with a binary mediator or outcome

> pmed() supports a treatment-by-mediator interaction only for a
> continuous Gaussian mediator and outcome: the outcome `Y` has at most
> two distinct values. A linear-probability fit of a binary mediator or
> outcome with an interaction is not supported (GitHub \#192).

> pmed() supports a treatment-by-mediator interaction (`X:M`) only for a
> gaussian(identity) mediator and outcome; got gaussian(identity) for
> the mediator and binomial(logit) for the outcome. …

**Cause:** the mediator or outcome is not numeric, uses a binary family,
or has two or fewer distinct values. As a package restriction,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
fits the interaction model only to a continuous Gaussian mediator and
outcome, and a linear model for a variable with two or fewer values does
not satisfy that model. **Fix:** remove the interaction, or use a
continuous mediator and outcome.

## The outcome or mediator family is not supported

> pmed() does not support a poisson(log) outcome. Supported:
> gaussian(identity), binomial(logit), binomial(probit). Count, ordinal
> and other families are not implemented.

**Cause:** the outcome or mediator uses another family. **Fix:** none
within
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
The supported models are Gaussian and binary with a logit or probit
link.

## The treatment is a factor or character

> Assertion on ‘treatment in mediator model’ failed: Must be element of
> set {‘(Intercept)’,‘armtreated’,‘C’}, but is ‘arm’.

> pmed() needs a numeric `armtreated` (code a binary variable as 0/1).

**Cause:** the treatment is a factor or character column, so the model
has a coefficient for a level (`armtreated`) and not for `arm`. **Fix:**
code the treatment as a numeric 0/1 column and use that column in both
models:

``` r

d$arm <- ifelse(d$X > 0, "treated", "control")   # a two-group label, for illustration
d$X <- as.integer(d$arm == "treated")
```

## A binary variable is not coded 0/1

> Binary responses must be numeric or logical and coded 0/1. Convert
> factor labels explicitly before fitting.

> y values must be 0 \<= y \<= 1

**Cause:** the binary outcome or mediator is a factor (first message),
or it is a character column or uses other codes, such as 1/2 (second
message, from [`glm()`](https://rdrr.io/r/stats/glm.html)). **Fix:**
recode it before fitting.

``` r

d$Y_label <- ifelse(d$Y > 0, "yes", "no")        # a label, for illustration
d$Y_bin <- as.integer(d$Y_label == "yes")
```

Proportions and successes-and-failures responses are not supported; a
binomial variable must be 0 or 1.

## Separation

> pmed() detected complete or quasi-complete separation in the outcome
> model; its maximum-likelihood estimates do not exist, so P_med cannot
> be estimated from this fit.

**Cause:** a predictor (or a combination of predictors) perfectly
predicts a binary variable, so the maximum-likelihood estimates are
infinite. **Fix:** find the predictor that separates the outcome, then
collapse its categories, drop it, or collect more data.
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops rather than report an estimate built on estimates that do not
exist.

## The coefficients are not accurate

> pmed() stopped: the variables of the outcome model are so nearly
> dependent, or so far from 0, that its coefficients are not accurate.
> Center them, or remove a predictor that repeats another.

**Cause:** a predictor nearly repeats another, or a variable has a mean
very far from 0 compared with its spread, such as a time stamp in
seconds. The computer then loses the digits that the coefficients need.
**Fix:** center the variable before you form squares or products, for
example days since the start of the study, or remove the predictor that
repeats another. The error has the class `probmed_error_inaccurate_fit`.

[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
cannot check a model whose variables the extract does not store. Use the
formula interface, or pass `data =` to
[`extract_mediation()`](https://data-wise.github.io/probmed/dev/reference/extract_mediation.md).

> pmed() stopped: the predictors of this model are so nearly dependent,
> or so far from 0, that its covariance matrix is not accurate enough
> for the parametric bootstrap, and pmed() cannot confirm that it is the
> model’s own (…). …

**Cause:** the same kind of predictor, in a binary model or a model with
`X:M`. The default method then draws the coefficients from the data and
not from the covariance matrix. It stops when the extract has a robust
or edited covariance matrix, because that one would be ignored. **Fix:**
as above, or use the formula interface.

## A binary model did not converge

> pmed() stopped: a model of this fit did not converge, so its
> coefficients can be wrong. …

**Cause:** [`glm()`](https://rdrr.io/r/stats/glm.html) ran out of
iterations. (Beside a continuous mediator, medfit versions before 0.29.0
do not record this; then only
[`glm()`](https://rdrr.io/r/stats/glm.html) warns.) **Fix:** center
predictors with a mean far from 0. Otherwise fit the model with more
iterations, `glm(control = list(maxit = 100))`, and pass it through
`extract_mediation(..., data = )`. The error has the class
`probmed_error_not_converged`.

## The separation check could not decide

> The separation check could not decide whether the predictors of the
> outcome model separate its responses, and a bootstrap that refits
> needs that. …

> pmed() gives no limits: the separation check could not decide for 6 of
> 100 resamples, which were left out. …

**Cause:** one value of a predictor is about ten million times the
others or more, or the outcomes overlap only slightly while two
predictors are nearly equal. **Fix:** check that value (centering does
not remove it), center a predictor with a mean far from 0, or remove one
that nearly repeats another. The default method,
`"parametric_bootstrap"`, does not need the check to decide.

## The interval is missing

A missing `ci_lower` and `ci_upper` means the method could not report a
trustworthy interval. The estimate is still returned.

**Bootstrap methods.** The nonparametric and model bootstraps report an
interval only when at least 99% of the requested draws are valid.
Otherwise the bounds are missing and the diagnostics say why.

``` r

# Y_bin is the 0/1 outcome coded as in the previous section
fit <- pmed(Y_bin ~ X + M + C, formula_m = M ~ X + C, data = d, treatment = "X",
            mediator = "M", family_y = binomial(),
            method = "nonparametric_bootstrap", n_boot = 1000, seed = 1)
fit@diagnostics$interval_status   # "ok" or "bootstrap_incomplete"
fit@diagnostics$n_valid           # valid draws out of n_requested
fit@diagnostics$failures          # separated, unchecked, nonconvergence, rank_loss, nonfinite, fit_error
```

A large count under `separated` or `nonconvergence` points to a small
sample or a sparse category. Simplify the model, merge sparse categories
or collect more data. If no draw is valid,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops with “produced no valid draws”.

**MBCO.** Only verified endpoints set `converged = TRUE`.
`method = "mbco"` returns missing bounds when a profile fails or the
confidence set is disconnected. The interval status is in
`fit@diagnostics$pmed$status`. When
`fit@diagnostics$pmed$near_double_null` is `TRUE` the fit is near the
double null, with both paths close to zero; the interval is then
conservative, as the [confidence-interval
guide](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md)
explains.

**Parallel mediation.** The parallel bootstraps use the same 99% rule:
fewer valid draws return `converged = FALSE` and
`interval_status = "bootstrap_incomplete"`. In the nonparametric
bootstrap an aliased coefficient in a resample counts under `rank_loss`.
Parallel MBCO returns missing bounds when its search cannot rule out
values beyond the limits, with the reason in
`fit@diagnostics$pmed$reason`; it has no `near_double_null` flag. A
warning from `"mbco"` that the mediators’ residuals are correlated means
that its assumption does not hold: use another method. A warning that
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
could not check the correlation applies to every method: include the
data in the extract, enter transformed covariates as columns of the
data, or fit the equations with
[`lm()`](https://rdrr.io/r/stats/lm.html). A warning about a covariance
of 0 that the model states says what the data show and what would
change. Whether the 0 stays is your decision: `M1 ~~ M2` in the model
estimates the covariance instead. A stop that names missing lines means
that the model holds some pairs of mediators at a value and does not
mention others. See [Parallel
mediation](https://data-wise.github.io/probmed/dev/articles/parallel-mediation.html#correlated-mediators).

## `n_sim` is not used

> `n_sim` is not used: P_med is now computed without simulation. …

**Cause:** the call sets `n_sim`, which matters only with
`evaluator = "simulate"`. The result is exact. **Fix:** remove `n_sim`.
`evaluator = "simulate"` simulates as versions before 0.9.0 did; see the
[Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.html#simulate-p_med-as-earlier-versions-did).

> evaluator = “simulate” does not apply: method = “mbco” and models with
> several mediators compute P_med from a formula, so this call never
> simulates P_med. Leave `evaluator` out.

**Cause:** `evaluator = "simulate"` with a method that never simulated
P_med. **Fix:** remove `evaluator`.

## P_med cannot be computed from the fit

> pmed() cannot compute P_med from this fit: P_med or the product of the
> paths is not finite. …

**Cause:** a coefficient or a residual SD is extremely large. **Fix:**
rescale the treatment, the mediator or the outcome, and check the fitted
models.

## An argument is out of range

> `n_boot` must be a single whole number of at least 2 for bootstrap
> methods.

Bootstrap methods need `n_boot` of at least 2; the examples in this
guide use 500 to 1000. The other arguments have similar checks:
`ci_level` must be strictly between 0 and 1, `n_sim` a positive whole
number, `seed` `NULL` or one finite number, and `x_ref` and `x_value`
single finite numbers.

## MBCO has extra requirements

> method = “mbco” requires a Gaussian outcome and mediator. Use method =
> “parametric_bootstrap” or “nonparametric_bootstrap” for non-Gaussian
> models.

> method = “mbco” requires x_ref != x_value (a non-degenerate treatment
> contrast).

> MBCO requires the nloptr package. Install nloptr before fitting.

MBCO needs Gaussian models, a treatment contrast with different
reference and treated values, and the `nloptr` package. It also needs
the source data to refit constrained models:

> method = “mbco” needs the source data to refit constrained models, but
> extract@data is NULL.

Fit from a formula with `data =`, or extract the model with its data
attached. The same applies to `method = "model_bootstrap"` and to the
nonparametric bootstrap.

## The extract does not match its data

Since version 0.7.1,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
checks an extracted model (a
[`medfit::MediationData`](https://data-wise.github.io/medfit/reference/MediationData.html)
passed directly, or the models behind a formula result) against an
unweighted refit of the data stored with it. Each equation is refitted
with its own family, and every coefficient and each Gaussian residual
standard deviation is compared with the extract. The check exists
because an extract may have been edited, and because medfit before
0.27.0 does not record case weights, an offset or a `subset`. The
resampling methods refit on the stored data, so an extract that the
stored data do not reproduce would otherwise yield \\P\_{med}\\ for a
different model.

### The extract records weights or an offset

> pmed() cannot use this extract: the outcome model was fitted with
> weights, as medfit recorded. Only unweighted fits without an offset
> are supported (the trial counts of a two-column binomial response are
> weights too). Fit the models again without them (GitHub \#209).

**Cause:** medfit 0.27.0 and later record the weights and the offset of
each [`lm()`](https://rdrr.io/r/stats/lm.html) or
[`glm()`](https://rdrr.io/r/stats/glm.html) model, and this model has
some. **Fix:** fit the models again without them. \\P\_{med}\\ for a
weighted fit is not supported. Weights that are all 1 and an offset that
is 0 in every row are accepted.

### The model would give a wrong P_med

> pmed() cannot use this model: the factor covariate `G` in the outcome
> model is not coded by level indicators, … (GitHub \#247).

**Cause:**
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
reads the coefficients of an extract by their names, and in five kinds
of model that usually gives a wrong \\P\_{med}\\. The message says which
one it is. **Fix:**

| The message says | What to do |
|----|----|
| a factor covariate is not coded by level indicators (binary mediator or outcome) | fit again with the default contrasts, or use the formula interface |
| a term of the outcome model, such as `poly(XM, 2)`, uses the product of the treatment and a mediator | for a linear interaction in a Gaussian model, use `Y ~ X * M` in the formula interface; other functions of the product, and parallel models, are not supported |
| the mediator model was fitted for `log(M)`, not for `M` | write the name of the mediator alone as the response (another spelling, such as `factor(M)`, stops only when a refit cannot confirm the model); a transformed mediator is not supported; if both models are meant to use `log(M)`, store it as a column |
| the treatment coefficient of a parallel mediator model is not the difference between an active and a reference level | fit again with treatment contrasts (for an ordered factor, `factor(arm, ordered = FALSE)`), or with a numeric treatment coded 0 and 1 |
| a parallel mediator model has no intercept and a coefficient for every arm | fit again with an intercept |

Without that record, a warning says when
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
could not tell whether the mediator model was fitted for `M` itself; see
[The check could not be run](#the-check-could-not-be-run). The
transformed mediator, and contrasts that came from `lm(contrasts = )`,
`options(contrasts = )` or [`C()`](https://rdrr.io/r/stats/zC.html), are
found only when medfit 0.27.0 or later made the extract.

### The refit differs

> pmed() cannot use this extract: the outcome model’s refitted
> coefficients differ from the extract. An unweighted refit of the
> stored data does not reproduce it (weights, an offset, a `subset`,
> models fitted to different rows, non-default contrasts, a function
> such as log() redefined when the model was fitted, or an edited
> extract?). Use the formula interface of pmed(), which fits both models
> itself (GitHub \#209).

**Cause:** the models were fitted with `weights =`, an
[`offset()`](https://rdrr.io/r/stats/offset.html) or `subset =`, to
different rows, or while a function used in the formula (such as
[`log()`](https://rdrr.io/r/base/Log.html)) was redefined; or the
extract was edited. **Fix:** fit through the formula interface,
`pmed(Y ~ X + M + C, formula_m = M ~ X + C, data = d, ...)`, which fits
both models on the same rows and stores the design it used. \\P\_{med}\\
for a weighted fit is not supported. To analyze a subset, pass that
subset as `data`.

### The check could not be run

> pmed() could not check this extract for weights or an offset: extracts
> from “lavaan” are not checked. The estimate assumes unweighted fits
> without offsets; the formula interface of pmed() checks this (GitHub
> \#209).

**Cause:** the check could not be run, so
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
computed the estimate and then warned once. The reason after the colon
names why: an extract from lavaan or another non-`stats` source, an
extract without stored data (extract with `data =`), or terms the check
cannot rebuild ([`poly()`](https://rdrr.io/r/stats/poly.html), an
unqualified non-base function such as
[`plogis()`](https://rdrr.io/r/stats/Logistic.html), or a coefficient
name that matches two design columns). **Fix:** none is needed if the
models were fitted without weights, an offset or a `subset`, and for the
mediator itself. The estimate assumes such fits, and the warning records
that this assumption was not verified. To have the check run, extract
with `data =` or use the formula interface.
[`print()`](https://rdrr.io/r/base/print.html) repeats the reason on a
line beginning “Refit check: not run”.

If the warning includes “pmed() also could not check that the mediator
model was fitted for `M` itself”, look at the response of your mediator
model. For `lm(M ~ ...)` the result stands. For `lm(log(M) ~ ...)` it is
wrong: store `log(M)` as a column, and use that column in both models.

If medfit recorded no offset and no weights other than 1, the warning
begins “pmed() could not check this extract against its stored data” and
says so.

### The covariance of a binary equation differs

> The covariance matrix of a binary equation differs from its
> model-based covariance (a robust covariance, or weights?).
> Coefficients agree, so pmed() continues; check the fit if no robust
> covariance was intended (GitHub \#209).

**Cause:** the coefficients of a binary equation agree with the refit
but its stored covariance does not. Constant case weights in a logistic
model change only the covariance; if medfit recorded them,
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
stops instead. **Fix:** refit without weights if none were intended.

### Parallel extracts

> pmed() cannot use this parallel extract: the outcome model’s refitted
> coefficients differ from the extract. An unweighted refit of the
> stored data does not reproduce it (weights, an offset, …?).

> pmed() could not check this parallel extract for weights or an offset:
> extracts from “lavaan” are not checked. The estimate assumes
> unweighted fits without offsets (GitHub \#218).

**Cause:** the same check, made for each mediator model and the outcome
model of a parallel extract. The reason names the mediator when one
mediator model is at fault. **Fix:** as above, but there is no formula
interface for parallel mediators: refit every model with
[`lm()`](https://rdrr.io/r/stats/lm.html), without weights, on the same
complete rows. A model with a transformed response such as `log(Y)`
stops here too: add the transformed variable to `data` and use its name.

### Extracts with a treatment-by-mediator interaction

> pmed() does not support weighted fits with a treatment-by-mediator
> interaction in v1: an unweighted refit of both equations from the
> stored data does not reproduce this extract (…).

> pmed() cannot check this treatment-by-mediator extract for weights or
> an offset: an unweighted refit from the stored data could not be run:
> …

**Cause:** a model with an `X:M` term gets a stricter check, which also
compares the covariance matrix, and an extract that cannot be checked
stops instead of running with a warning. The text in parentheses or
after the last colon gives the reason. **Fix:** use the formula
interface, `pmed(Y ~ X * M + C, ...)`.

### Where the result is recorded

The result records the outcome of the check:
`res@diagnostics$refit_verified` is `TRUE` when it passed and `NA` when
it could not be run (a failed check stops instead),
`res@diagnostics$refit_reason` gives the reason, and
`res@diagnostics$refit_vcov_agrees` reports the covariance comparison
for binary equations. `res@diagnostics$refit_recorded` is `TRUE` when
medfit recorded no offset and no weights other than 1.
[`pmed_probability_sensitivity()`](https://data-wise.github.io/probmed/dev/reference/pmed_probability_sensitivity.md)
applies the same check and records `diagnostics$unweighted_verified`.

Two related stops come from the formula interface and the saved design:

> The mediator and outcome models were not both fitted to every row of
> the data (a term that returns NA for some rows?). Remove those rows
> from the data first.

> The saved design of this extract does not match its predictors or
> data. Refit with the formula interface of pmed().

The first appears when a term drops rows from a fit, for example
[`log()`](https://rdrr.io/r/base/Log.html) of a negative value, which
returns `NaN`; remove those rows before calling
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md).
The second appears when a formula result’s `@source_extract` was
altered.

## The design or the data changed

> The fitted design has duplicate column names. Rename the conflicting
> variables.

Two variables produce the same design column. Rename one of them.

> The data have changed since the design was fitted. Refit with the
> formula interface.

The data frame was modified after the model was fitted, so the stored
design no longer matches. Refit with `pmed(formula, data = ...)`.
Messages that begin “pmed() cannot tell whether the model column” or
“pmed() cannot rebuild the model column” appear when the model is passed
as an extracted object and
[`pmed()`](https://data-wise.github.io/probmed/dev/reference/pmed.md)
cannot trace a column back to the data. Use the formula interface, which
keeps the fitted design, or rename the data column.

## A warning that the score left \[0, 1\]

> P_med outside \[0,1\]. Check model specification.

P_(med) is a probability, so a value outside 0 to 1 signals a problem in
the fitted models. Check the formulas, the coding of binary variables
and the supported family.

## Still stuck

Open an issue with the code, the full message and
[`sessionInfo()`](https://rdrr.io/r/utils/sessionInfo.html) at
[github.com/Data-Wise/probmed/issues](https://github.com/Data-Wise/probmed/issues).

**Next:** back to the
[Cookbook](https://data-wise.github.io/probmed/dev/articles/cookbook.md)
or [Choosing a confidence
interval](https://data-wise.github.io/probmed/dev/articles/confidence-intervals.md).
