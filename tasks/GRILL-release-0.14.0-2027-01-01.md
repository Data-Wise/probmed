# GRILL: scope and spec of 0.14.0

Date: 2027-01-01. Target: `tasks/SPEC-stated-zero-covariance-sem-2027-01-01.md` (built, merged into `dev` as `b4f6f45e`, not released). Answers are the author's.

## Findings of the adversarial review

Runs with medfit `dcccd603`; coverage of 95% intervals of P_med from 800 simulated data sets per row, true correlation .5, a stated 0, 300 rows unless given.

| # | Finding | Evidence |
|---|---|---|
| 1 | The warning about a wrong 0 looks only at the shift of P_med (0.01). With a small or no effect of the treatment on the mediators P_med does not move, but the interval is too narrow. Also in 0.13.0 for `lm()` fits: same code | a = 0, b = .5: coverage 89% with two mediators (warned 0%), 77% with four (warned 28%), 78% with four and 1,000 rows (warned 3%). The formula for the variance gives 89% and 79%. With `M1 ~~ M2` in the model: 95% |
| 2 | `"mbco"` loses its warning "interval is probably too narrow" when the 0 is stated | limits identical, warning gone |
| 3 | Where least squares does not reproduce the fit (missing data with FIML) and for standardized extracts, the stated 0 is not checked and nothing says so | FIML, a = b = 1: coverage 58%, warned 0% |
| 4 | With FIML or a standardized extract the correlation is not used even when the user writes `M1 ~~ M2`. `pmed()` warns that it "could not check". medfit's record has the estimated correlation | one data set, FIML: P_med .807, with the recorded correlation .768 (complete data: .765). Coverage 71% with `M1 ~~ M2` written |
| 5 | Two articles say that the warning means the 0 is "probably wrong". With a true 0 and a = b = 1 it appears in 33% of data sets with 50 rows and 46% with 30 | `vignettes/troubleshooting.qmd`, `vignettes/parallel-mediation.qmd` |
| 6 | With medfit 0.31.0 (the released one) and 0.21.3 `M1 ~~ 0*M2` in a lavaan model is replaced by the correlation in the data without a message | NEWS says it, `pmed()` does not |
| 7 | NEWS gives 80% and 61% without the setting (two mediators, a = b = 1); the spec says standardized extracts allow only `"plugin"`, but the default method runs with medfit 0.31.0 | text only |

Not broken: the plug-in P_med equals the one implied by lavaan for FIML, MLR, clustered, Wishart, GLS, weights, equal or fixed paths, listwise deletion, `c == 0`, duplicate lines and a parameter table; `start(0)` and `orthogonal = TRUE` do not count as stated; a contradicting `residual_cov` stops. Not tested: WLS, DWLS, several groups, `pmed_sensitivity()`.

## Decisions

1. **0.14.0 uses the mediator correlation that medfit records from the lavaan model,** for fits with missing data (FIML) and for standardized extracts (finding 4). This also repairs the known problem in NEWS. Not chosen: standardized extracts only; a later version. Accepted cost: a spec, and changed results for these models.
2. **A second trigger for a wrong stated 0:** the rule `"mbco"` already uses (`se_ratio` above 1.05 and `z` above 2.33), for every method and also for `lm()` fits (findings 1 and 2). In the review it appeared in 100% of data sets in three settings with a wrong 0 and in at most 0.5% in two with a right one. No number changes. Not chosen: a stop; documentation only.
3. **The existing trigger (P_med moves by more than 0.01) warns only when the correlation is beyond chance** (finding 5). The recommendation was to keep it and correct the text; the author chose otherwise. Accepted cost: some wrong zeros go unnoticed in small samples, and the behavior of 0.13.0 for `lm()` fits changes.
4. **A stated 0 that cannot be checked gets a short warning** that it was used unchecked (finding 3). This reverses part of change 5 of the approved spec. Not chosen: diagnostics only; a check on complete rows.
5. **0.14.0 requires medfit's next release** (finding 6). Not chosen: keep 0.21.3, with or without a message. Accepted cost: a CRAN release of probmed needs that medfit on CRAN first.
6. **probmed relies mainly on medfit, and lavaan stays supported** (the author's words: "I want to mainly rely on medfit; Keep lavaan too"). 0.14.0 reads from medfit's record wherever it exists and keeps its own calculation for the rest. The record of the variance sources is used if it is on medfit's `dev` in time; 0.14.0 does not wait for it. Not chosen: wait until medfit supplies everything.

## Open Questions

- Decision 1, for the spec: a model that leaves `M1 ~~ M2` out has a recorded covariance of 0 that nobody stated. There `correlation` must not be used: take `sample_correlation`, and keep the present warning where it is `NA` (FIML), with the advice to write `M1 ~~ M2`.
- Decision 1, for the spec: with FIML and `M1 ~~ M2` the default method keeps lavaan's matrix, and the residual SDs stay fixed without the variance record. The coverage must be simulated.
- Decision 3, for the spec: the test and its level. Proposal: one joint test of all pairs at 5%, with its miss rates for correlations of .2, .3 and .5 and 30 to 100 rows.
- Decision 5: medfit's next version has no number and no date. `DESCRIPTION` can change only when it is released; until then the development version names medfit's `dev`.
- Findings 5 and 7: the text of the two articles, NEWS and the spec.
- A message about the units of standardized results still waits for medfit's record.

## Answers from medfit's session (2027-01-01, for `dcccd603`)

- **The planned reading is right:** `"estimated"`: `correlation`; not stated and `"zero"`: `sample_correlation`, never the 0; stated and `"zero"`: 0.
- **Two additions.** `"fixed"` (held at another number): `correlation` is the model's value there too. `correlation` can be `NA` with any status (no positive residual variance, or a fit that does not meet its own constraint); `reason` says so.
- `correlation` does not depend on standardization. With tied residual variances it can differ from the data; that is the model's value.
- `sample_correlation` uses each equation's own covariates and the rows of the fit. It is `NA` on purpose for FIML (also with complete data), pairwise data, `conditional.x = TRUE`, the theta parameterization, and latent mediators or predictors.
- No record: two-level, one mediator, serial, and objects saved by medfit 0.30.0 or older, where the property is missing. Several groups stop in medfit.
- The extract does not say that it is standardized. A flag is planned with the variance-source record, without a name yet.
- Next release: probably 0.32.0, not decided; do not name it in `DESCRIPTION` before it is published. The variance-source record is still planned for it. Before it, a new check stops some lavaan extracts that are not identified (`medfit_error_not_identified`).

## Clarified with the author (2027-01-01): residual covariance, sampling variability, identification

The author's principle: whether the mediators covary or are independent is a design decision; `pmed()` follows it and notes what the data show. Answered by derivation and runs, and independently by Gemini Carbon (high), which agrees.

- **Meant is always `Cov(e1, e2)`,** the covariance of the mediators after their own predictors, never the covariance of the mediators themselves.
- **It is identified from the data.** Two mediators, one covariate, lavaan: free, 0 degrees of freedom; fixed at 0, 1 (in general `k(k-1)/2`), so the 0 is a testable restriction. Freeing a covariance with the outcome's error as well: -1, information matrix singular. That one is the untestable assumption of no unmeasured mediator-outcome confounding.
- **Joint indirect effect and joint P_med stay identified with correlated errors,** from a common cause of the mediators or an effect of one on another. Effects through single mediators need more, and `pmed()` does not report them.
- **Sampling variability:** with a true correlation of 0 the estimate has a standard error of about `1/sqrt(df)`, `df` = rows minus coefficients of a mediator model: .24, .14, .10 and .06 for 20, 50, 100 and 300 rows with the treatment only. So the note must separate "differs from 0 beyond chance" from "differs from 0 in this sample" (decision 3).
- **Texts** state what was assumed, what the data show and what changes. They do not call a stated 0 wrong, and do not present it as an identification assumption.
- **Decided by the author (2027-01-01):** for a lavaan model without the line, `pmed()` uses the covariance from the data, and the output says so. medfit keeps the fitted 0 and warns; the difference is deliberate.
- **Decided by the author (2027-01-01):** for standardized lavaan extracts with several mediators every method except `"plugin"` stops. Their default intervals in 0.13.0 with medfit 0.31.0 are too narrow (88% coverage against 97% for the same data unstandardized). The recommendation was to repair them.

## Second round (2027-01-01), after the review of spec rev 3

7. **Some pairs stated as 0 or fixed, others not mentioned: stop and name the missing lines.** Not chosen: all from the data with a warning (94% to 96% coverage, but overrides the 0); the 0 kept and the rest from the data; the fitted model as it is.
8. **Known problems of 0.13.0 go into its release notes on GitHub now:** lavaan models whose mediators have different covariates, and default intervals for standardized extracts with several mediators. The author sees the text first. Not chosen: a patch release; only in 0.14.0.
9. **Build now, add medfit's flag for standardized extracts when it lands.** Not chosen: wait for it and the variance record; build without both for good.
10. **Clustered or weighted data: warn by the same test, with a caveat.** Not chosen: no warning; a cluster-robust test.
