# SPEC: detect weighted or offset fits in bare additive extracts (#209)

Status: rev2 approved 2026-12-21 (rev1 revised after a Codex adversarial review, verdict NOT READY; triage
below). Decisions: Q1 (b), Q2 medfit issue opened (Data-Wise/medfit#750), Q3 (b). Target: patch release 0.7.1 (bug fix: wrong P_med without an error).

## Problem

`pmed()` on a bare additive `medfit::MediationData` accepts an outcome model fitted with `weights =` or an
`offset()` and returns a P_med for a different model. Reproduction in #209: `offset(0.5 * M)` with a factor
covariate gives b = -0.192 in the extract against an effective slope of about 0.40 (plug-in 0.4843).

Facts established for this spec (`_agents_workspace/209/probe1.R`, `math.R`, `math2.R`, `verify-codex.R`;
installed medfit 0.21.3.9000):

1. The additive path has no weights or offset check. `.pps_unweighted_check()` runs only in
   `pmed_probability_sensitivity()` and in the interaction converter.
2. medfit does not set the `medfit_weights` attribute on an additive extract, even for a weighted
   mediator model; a weighted mediator fit was accepted (plug-in 0.5337). (Corrected 2026-12-21: medfit
   does set it on an `InteractionMediationData` with a weighted mediator, so the check in
   `R/xm-interaction.R` is live for a weighted mediator model; the one in
   `R/sensitivity-probability.R` does not fire for extracts from medfit's additive `lm`/`glm`
   extractor.) For those extracts, and for outcome-only weights on either path, only the refit check
   catches weights.
3. `MediationData` stores no formula, terms, weights, offset or row index: only coefficient names
   (`mediator_predictors`, `outcome_predictors`), `estimates`, `vcov`, the two sigmas, families, `data`,
   `n_obs` and `source_package`.
4. The current refit check returns NA for a factor covariate (`Fb` is not a column), FALSE for a valid
   binary-mediator `glm` extract (it refits with `lm()` and recycles a zero-length `sigma_m`, with a
   warning) and FALSE for a valid lavaan extract (ML sigma 1.000944 against the OLS 1.004297).
5. **Agreement is not provenance** (Codex blocker 1, confirmed). Constant weights of 4 leave every
   coefficient unchanged in both `lm()` and `glm(binomial)` (max difference 0 and 4e-13). For `lm()` the
   residual SD doubles, so the Gaussian SD comparison catches it. For `glm(binomial)` only the covariance
   changes (ratio 0.25), so a coefficient-only check passes a weighted binary fit whose parametric
   bootstrap interval is too narrow. Codex also built a Bernoulli offset that leaves every coefficient
   unchanged (the two score equations can share a root); I did not rebuild it, but the argument is sound.
   A refit check can therefore detect weights and offsets that change what it compares, never prove their
   absence.
6. **Name collisions** (Codex blocker 2, confirmed). `model.matrix(~ X + F)` names the dummy `Fb`, and a
   raw numeric column `Fb` can sit in the same data. `.design_column()` (`R/standardize.R:46`) already
   stops on that ambiguity, but only the methods that rebuild the design call it (binary standardization,
   MBCO, model bootstrap). The Gaussian plug-in and parametric bootstrap never rebuild the design, so a
   check that resolves names its own way could validate a different design from the one the user fitted.

## Math, by method (replaces rev1 fact 5)

For a Gaussian identity-link mediator and outcome without `X:M`, the target is
P_med = Phi(a b Delta / sqrt(2 (b^2 sigma_m^2 + sigma_y^2))). What each method takes from the extract:

| Method | Uses from the extract | Effect of an undetected offset or weights |
|---|---|---|
| plug-in | a, b, sigma_m, sigma_y (checked numerically: intercepts, c' and covariate coefficients moved by 0.7 gave max difference 0) | wrong estimate when a, b or a sigma is wrong |
| parametric bootstrap | a, b, the (a, b) block of `vcov`, the sigmas | as above, plus a wrong interval when `vcov` is scaled |
| nonparametric bootstrap | reports the mean of refits on `@data` (`R/compute-bootstrap.R:281`) | refits are unweighted, so estimate and interval disagree with the extract |
| model bootstrap | the full design, simulated and refit (`R/compute-model-bootstrap.R:196`) | as above |
| MBCO | its own refit on `@data` (`R/compute-mbco.R:138`) | interval centered on the unweighted fit |

With a binary mediator or outcome, P_med depends on more of the extract. A Gaussian mediator's covariate
terms matter when the outcome is binary; a Gaussian outcome's covariate terms cancel when the mediator is
binary; a binary outcome's c' drops out once treatment is held. Binary standardization averages over one
shared covariate row per pair (`R/compute-core.R:173`). So for binary equations every coefficient counts,
and so does the covariance for the parametric bootstrap.

## Proposed design (rev2)

D1. **Agreement check on bare additive extracts in `pmed(<MediationData>)`**, run before any method, for
`source_package` starting with `"stats"`. It is documented as an agreement check: it finds weights,
offsets and edits that change the fitted quantities it compares, not every possible weighted fit. Per
equation:
- Build the design with the same resolver the computing methods use (`.design_column()`, so factors,
  logical dummies and the existing collision stop come with it). Do not write a second name resolver.
  Align columns by coefficient name, including `M:X` versus `X:M` order.
- Gaussian identity: `stats::lm.fit()` on that design. Compare every coefficient and the residual SD.
- Binomial (canonical or probit link, as recorded): `stats::glm.fit()` with the recorded family. Compare
  every coefficient and that equation's model-based covariance block. The binary covariance comparison is
  open question Q3.
- Read weights and offsets from the refit's model frame (`$prior.weights`), never `glm()`'s `$weights`,
  which are working weights even for unweighted fits.
- A mismatch stops: "an unweighted refit from the stored data does not reproduce this extract (weights,
  an offset, or a modified model?). Use the formula interface of pmed()."

D2. **Unverifiable, not mismatched.** Return NA, never FALSE, when:
- `@data` is NULL or lacks a model variable (medfit can store only the mediator frame when `data =` was
  omitted).
- The complete-case row count for an equation's variables differs from `@n_obs` (a `subset`, or different
  missing-data patterns across equations). A valid subset fit must not be called weighted.
- The design cannot be rebuilt: `poly()`, splines, non-default contrasts, a name with more than one
  possible source.
- Gaussian sigma is not the OLS sigma (non-`stats` sources).

D3. **Unverifiable extracts** proceed with `@diagnostics$refit_verified = NA` and one warning naming the
reason and the formula interface (Q1 (b)).

D4. **Unchecked sources**: lavaan, lme4 and medfit's SEM route are not checked. A lavaan ML sigma differs
from OLS by design, and constraints, FIML or latent variables make an OLS refit the wrong reference. The
help page lists them as unchecked.

D5. **Interaction path**: `.xm_as_mediation()` keeps its strict check (coefficients, covariance blocks,
zero cross-block). It switches to the D1 design builder so a bare `InteractionMediationData` with a factor
covariate becomes verifiable (it stops today). `pmed_probability_sensitivity()` keeps its non-strict
a/b/SD check.

## Decisions (author, 2026-12-21)

- **Q1. Unverifiable additive extracts.** (a) Proceed and record `@diagnostics$refit_verified = NA`, shown
  by `print()`; (b) as (a) plus a warning that names the reason and the formula interface; (c) stop, as the
  interaction path does. Codex recommends (b). Recommendation: (b), because the check is not proof and the
  user should hear about the gap once. Under (c), `poly()` covariates and extracts without data would stop.
- **Q2. medfit provenance.** Real provenance means medfit records weights, offsets and the row index for
  each equation. That is cross-repo work in medfit and needs permission. Recommendation: open a medfit
  issue now, and ship D1 to D5 in probmed without waiting for it.
- **Q3. Binary covariance comparison.** Comparing the model-based covariance catches constant binary
  weights (fact 5), but it would also stop a valid binary extract that carries a robust covariance.
  (a) Compare it and stop, telling the user to drop the robust matrix; (b) a covariance mismatch alone
  warns and does not stop. Recommendation: (b). A robust matrix is a legitimate choice, and coefficient
  mismatches still stop.

## Codex review triage (rev1 → rev2)

| Finding | Verdict | Where in rev2 |
|---|---|---|
| B1 agreement is not provenance | accepted; reproduced for constant weights | fact 5, D1 wording, Q2, Q3 |
| B2 factor-name collision | accepted; reproduced the name clash | fact 6, D1 shared resolver |
| M1 subset / NA rows / missing Y frame → false stop | accepted | D2 |
| M2 per-equation canonical refit, model-frame weights, logical dummies, contrasts, `M:X` order | accepted | D1, D2 |
| M3 math holds for the plug-in only | accepted | Math section |
| m1 list unchecked sources | accepted | D4 |
| Q1 → (b) | adopted as the recommendation | Q1 |

## Tests (written first)

- #209 reproduction (factor + `offset(0.5 * M)`) and factor + outcome weights: stop.
- Mediator-only weights, Gaussian: stop (positive control for fact 2).
- Constant weights of 4, Gaussian: stop on the SD. Binary: per Q3.
- Binary mediator with non-constant weights or an offset: stop. Valid binary extract: passes, estimate
  unchanged.
- `(weights)` and `(offset)` reserved columns: stop.
- Name collision (`F` plus a raw `Fb`): NA with the warning (D2), never verified.
- Valid extracts pass with seeded estimates identical to before: covariates, factor covariate, logical
  covariate, `I(C^2)`, `log(C)`, numeric `C1:C2`, robust `vcov_fun`, binary mediator, binary outcome.
- NA cases (Q1 behavior, never a stop as "weighted"): `subset =`, different NA rows per equation, no
  `data =`, `poly()`, `contr.sum`, lavaan.
- Binary MBCO still refuses as today.
- Interaction path: bare extract with a factor covariate now passes and equals the formula interface;
  factor + weights still stops.
- Assertions match the guard-specific message, not a generic error.
- Mutation checks, each must fail a test: remove the additive call; a resolver that picks the raw column
  first; always-NA; `lm()` for a binary equation; skip the SD compare; compare the covariance in the
  Gaussian path (must break the robust-`vcov_fun` test).
- Invariance: the 0.7.0 comparison script (five methods, binary M) gives identical results.

## Out of scope

Parallel extracts (separate path; nonparametric and MBCO already refit), #210, CRAN, and medfit changes
(Q2).

## Implementation notes (2026-12-21, feature/209-additive-refit-check)

- **Deviation from D2: `subset` and different rows stop.** medfit stores the full supplied data with
  `n_obs` equal to its row count for a `subset =` fit, so the row-count test cannot see the subset. The
  refit then mismatches and stops. That is kept on purpose: the nonparametric bootstrap, MBCO and the
  model bootstrap refit on `@data`, so such an extract already gives a point estimate and an interval
  for different samples. The stop message names `subset` and different rows.
- The "could not check" warning is issued after the computation succeeds, so a later guard's error
  (MBCO without data, an ambiguous design) is not preceded by it.
- Strict mode (X:M) also requires an intercept in both equations, as before (#211).
- `.factor_dummy_sources()` now treats a logical column `L` as the source of `LTRUE`, for the check and
  for the methods that rebuild the design.
- `.pps_unweighted_check()` is unchanged; its `strict` branch is no longer called by the X:M converter.

