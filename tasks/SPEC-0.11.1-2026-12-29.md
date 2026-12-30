# SPEC: probmed 0.11.1, wrong results that still come back

Status: rev 1. **Approved by the author on 2026-12-29.** Source: Codex's review of the loose ends after 0.11.0 (2026-12-29); each case below was run again on `dev` 039d6c49.

## Problem

| # | Model | `pmed()` today | Right | Message today |
|---|---|---|---|---|
| 1 | covariate `H = X * M + C`, with `C` also in the model; the same model as `X * M + C` | 0.537 | 0.601 | none (formula interface and `lm()`) |
| 2 | mediator model for `log(M)` with `poly(C, 2)`, extract without medfit's record of the equations (medfit before 0.27.0, such as CRAN's 0.21.3) | 0.508 | about 0.59 | weights or offset not checked |
| 3 | lavaan fit with `sampling.weights`, `"nonparametric_bootstrap"` | 0.598, from unweighted refits; the fit itself gives 0.575 | not the same model | weights or offset not checked |

Case 1: the product check looks at one covariate at a time and allows only for `X` and `M`, not for the other covariates. Case 3: the check of the refit compares paths, but not residual SDs; here the SDs differ.

## Changes

1. **Hidden product: stop.** After the check of each covariate alone, a second one asks whether all covariates together contain `X * M`, for each mediator. The message names the covariates that take part and says to write `X * M` in the formula. It applies to all interfaces, to parallel models and to `pmed_probability_sensitivity()`, which share the check.
   **Guard against false stops:** it runs only when the data have at least 10 more distinct rows than the model has coefficients.
2. **`log(M)` without a record: a clear warning, no stop.** When the mediator equation is not recorded and cannot be refitted, the warning also says that `pmed()` could not check whether the model was fitted for `M` itself or for a transformed one such as `log(M)`; that P_med is wrong in that case; and that extracting again with medfit 0.27.0 or later checks it. Not for lavaan extracts, whose response is always a variable.
3. **Sampling weights with `"nonparametric_bootstrap"`:** the existing warning about the refit now compares the whole P_med, with the residual SDs, at the same limit of 0.01, and names the SDs when they differ. A fit without residual SDs is compared with those of the refit, as today. The estimate does not change. The other methods use the weighted fit and keep today's general warning.
4. **Texts.** NEWS of 0.11.0, known problems: parallel `"mbco"` limits can also be too narrow in small samples with strongly correlated mediators, also with status `"ok"`. `CLAUDE.md`: some right fits stop too. `.STATUS`, `next:`. The list of undetected products in `?"pmed-formula"`.

No other number changes.

## Tried in a scratch copy

- Case 1 stops in all three interfaces, and case 3 warns. Change 2 is not tried yet.
- **False stops, change 1:** 49,593 random models without an interaction (8 to 100 rows; binary, five-point and continuous mediators; one to six binary, factor or continuous covariates). Without the guard, 376 stop that pass today, all with at most 20 rows and at most 7 spare distinct rows. With the guard: none, in about 25,500 models that the check then covers.
- **Found:** 2,000 of 2,000 hidden products with 20, 50 or 200 rows and two covariates; also when `H` was stored with 6 decimals, not with 5.
- Suite with medfit 0.30.0, changes 1 and 3: 13,643 passed, 0 failed, 1 error, 1 skipped. The error was a fit without residual SDs (`test-missing-residual-sd.R`): change 3 then uses the refit's SDs, as today. With that repair the files on residual SDs, refits, lavaan and products pass; the full suite was not run again.

## Tests, written first

- Case 1 for the formula interface, `lm()`, lavaan and a parallel model, with one and with two extra covariates; the message names exactly those. A model with the same covariates but without the product gives the same numbers as today. Below the guard nothing stops. Negative control: a covariate correlated with the product at .999 passes.
- Case 2 with the record removed from an extract, so that it runs with every medfit; no new text for lavaan or with the record.
- Case 3, and the same fit without weights, which gives no such warning. A fit whose paths alone differ warns as today.
- Seeded results of models that pass both versions are the same (`compare-builds.R` against 0.11.0).

## Not included

- **Stopping case 2.** Without the record nothing separates it from a right model with `poly()`, so a stop would refuse both. The alternative is to require medfit 0.27.0 or later, which is not on CRAN; that belongs to a minor release.
- Reading the sampling weights or clusters of a lavaan fit: medfit does not record them. It would need a request to medfit, after the author's word.
- `X * M + C` inside another term, such as `poly(H, 2)`; a rounded or noisy product. They stay in the list of undetected cases.
- In a parallel lavaan fit with weights, the check for correlated residuals uses unweighted residuals. Codex reports a case where it misses a strong correlation; not run again here. Goes into #219.
- #248, #193, the leftovers of #195.

## Build and release

This branch, tests first; one review of the code by Codex; suite with medfit 0.30.0 and 0.21.3; `rcmdcheck`. Then a pull request into `dev`. The release pull request into `main` and the release wait for the author's word. #247 can then be closed; #219 stays open.

## Built, 2026-12-29

- As specified. Beyond the text above: the messages say that covariates can match the product by chance; the note on `log(M)` names only mediators whose own refit could not run, and appears for hand-built extracts too; the refit note allows for maximum likelihood dividing by n.
- **Review by Codex (astra 6.3, medium): FAIL, three majors, all fixed with tests.** A covariate named `deparse.level` was lost in `cbind()`; an offset of 1e10 hid the product through rounding; the note on `log(M)` ignored that the mediator equation alone had been verified, and was silent for hand-built extracts. Minor: false warning for unweighted lavaan fits with n = 20, chance matches, help wording. The fixed version was not reviewed again; Codex's scripts now give the right results.
- False stops with the final code: 0 in 37,919 random additive models with 12 to 200 rows. Codex found one by searching seeds, with a three-level factor and rare combinations; so they exist and are rare.
- **Second review by Codex, of the release candidate: FAIL, four majors, all fixed with tests.** The precision allowance accepted a near match at an offset of 1e10; a mediator with a mean of 1e10 hid the product (the covariates are now compared after the treatment and mediators are taken out: all of 1,000 found with a mean up to 1e8 SDs, 92% at 1e9 and 76% at 1e10; the help names this limit); the note on `log(M)` was missing when medfit recorded the weights and not the terms; one missing residual SD switched off the comparison of the other.
- **Recheck by Codex of the last fixes: PASS.** 1,575 additive models without a false stop, 900 hidden products all found. One minor point is left: beside a nearly collinear covariate and a very large offset, the message can name one covariate too many. The stop is right.
