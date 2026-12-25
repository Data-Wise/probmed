# Proposal: probmed 0.7.5, results that are wrong with no clear warning

2026-12-25, for the author's review. **Not approved; no package code has changed.** A patch release: no exported function, argument or data
set is added or removed.

## 1. What would change

| # | Problem in 0.7.4 | Fix | Codex |
|---|---|---|---|
| 1 | Parallel `lm`/`glm` models: the check for correlated mediator residuals is skipped with no warning for a factor or logical covariate and a factor treatment (#247), and adds an intercept the model does not have | Rebuild the columns with the model's own intercept, at full rank. Whenever the check cannot run, warn | accepts this scope |
| 2 | One mediator, `mbco`: P_med limits can be missing, or wrong and marked verified, when the mediator's residual variance is close to 1. This includes standardized data with a weak treatment-to-mediator path and many rows | The same first optimizer step for both coordinates, and a starting point in the units of the data | ready as written |
| 3 | One mediator, `mbco`: indirect-effect limits can be cut short, missing or wrong (#248) | Exact limits, checked by a second calculation; no interval if the two disagree or the fit is perfect | ready with a change, applied except for ties (section 4) |
| 4 | `nonparametric_bootstrap` refits another model than the lavaan or `fit_sem()` one: sampling weights (#219), fixed intercepts or paths (#243) | Warn and give the a and b paths of both, when the paths alone move P_med by more than 0.01. Results do not change | ready with a change, applied |

Examples:

1. A factor covariate: 0.767 reported with no warning; 0.977 once the correlation is counted.
2. n = 8: lower limit 0.670 instead of 0.623. Standardized data with 5,000 and 20,000 rows: no interval in 2 of 16 data sets.
3. Paths of 0.001, n = 100: [-0.0017, 0.0017] instead of [-0.0195, 0.0198].
4. Intercepts fixed at 0: a = 0.44 and b = 0.55 in the refit, 1.47 and 1.20 in the SEM.

## 2. Why the exact limits are right (item 3)

With the variances and covariates profiled out, the likelihood ratio (LR) rises strictly along every ray from the estimate. So the smallest LR for a
given indirect effect rises strictly on each side of the estimate, the accepted values always form one interval, and each limit is a single root.
The smallest LR itself comes from a quartic (van Giersbergen 2014; the mbco-lrt paper). Codex derived this independently and agrees.
It assumes one mediator, independent Gaussian errors, full rank and positive residual variances. It says nothing about coverage.

## 3. What stays wrong or undetected

NEWS must say so.

- **Parallel `mbco` intervals are unchanged.** Limits for P_med can be slightly off with status "ok" (0.0007 and 0.0008 are the largest errors seen), and those for the indirect effect can be cut short or missing near zero. #248 stays open for this.
- **Parallel SEM extracts keep the 0.7.4 residual check**, which can pass on the residuals of a model without the fixed terms.
- **SEM without a direct effect:** `nonparametric_bootstrap` still fails on every draw. A repair was dropped: it gave an interval of [0.160, 0.322] for a model whose effect is fixed at 0.
- The path warning misses fixed residual variances, clusters, constant weights, and anything that moves P_med by less than 0.01.
- `model_bootstrap` intervals for SEMs still come from unconstrained, unweighted refits.
- The three cases listed in #247 need a separate design. This proposal covers only the parallel residual check.
- One-mediator P_med limits still rest on a local optimizer: no error found, no proof.

## 4. Reviews

Four reviewers, four more who tried to refute them, and three Codex rounds. **Codex rejected all three versions it saw.** This one applies its named
changes and drops the fix it refused; it has not reviewed the result. Two of its points are not taken up:

- An outcome that is an exact copy of the treatment: P_med stays near 0.5 instead of exactly 0.5. The intervals are now withheld.
- Data shifted or scaled so far that rounding dominates (such as 2^48).

## 5. Evidence for this version

| Check | Result |
|---|---|
| 3,360 one-mediator cases (480 data sets in 7 unit sets), against another reviewer's reference | indirect-effect limits: none withheld, largest difference 6e-15 of the width; P_med likelihood: none wrong |
| The same cases on 0.7.4 (that reviewer's run) | 11 with a wrong indirect-effect limit, 11 with a wrong P_med likelihood value |
| 24 standardized data sets, up to 20,000 rows | all have an interval (0.7.4: two do not) |
| Parallel `mbco`, 6 data sets | identical to 0.7.4 |
| Codex's third set of counterexamples | the GLS correlation is kept; the refused interval is no longer produced; perfect fits give no interval and one consistent reason |
| Test suite without the site and release files | 38 of 41 files, 630 tests: 628 pass, none skipped; the two failures require the #247 check to be skipped |
| Manuscript check | 0 accuracy FAIL, 0 DRIFT |

The 3,360 cases test the indirect-effect limits directly and the P_med likelihood at 6 fixed targets each; they are not 3,360 full `pmed()` runs.

## 6. Tests (no coverage simulations)

**Fail on 0.7.4, pass with the fix**

- #247 warning for a factor, a logical and a factor treatment; the parallel model without an intercept (r = -0.692).
- P_med limits: review case 376 (Y x 0.01), Codex's seed 4 (residual variance 1 + 1e-9), standardized seeds 915 and 917.
- Indirect-effect limits: exact double null (closed form); paths of 0.001; paths of 0.2 with S = 99 (0.000221); cases 280 and 406.
- Path warning: weights, both intercepts at 0, b fixed.

**Guard against the rejected versions**

- Parallel `mbco` identical to 0.7.4; the GLS fit keeps its correlation warning; an SEM with b fixed at 0 and no direct effect gives no interval.
- A perfect fit gives no interval, keeps the estimate and reports one consistent reason.
- No path warning for ML, GLS, a second outcome with modest correlation, or 30 covariates with n = 50.
- Seeded draws and the final random-number state identical to 0.7.4.

Two old tests that pin the skipped check for a factor covariate move to a `poly()` covariate.

## 7. Work, if approved

One branch from `dev`, tests first, one commit per item in the order 1, 2, 3, 4; then one review, the full checks, and a pull request into `dev`. Items are independent, so any can be left out.
An issue is needed for item 2, which has none.

## 8. As built

Codex reviewed the finished code three times and rejected it each time; every named regression was reproduced, fixed and
tested. Its counterexamples were rerun on the final code by the author's session, not by Codex. Changes from sections 1 to 3:

- `mbco` stops for an SEM with one mediator that fixes the a or b path. The refit check missed this when the free estimate was almost
  equal to the fixed value, and the new limits would then have been marked verified for another model.
- The parallel check accepts a rebuilt `lm()` model only when the a path and the residual SD agree, with the model's own intercept,
  and only for a complete set of default dummies. Other cases are reported as not checked.
- Still wrong, and in NEWS: an offset that changes no coefficient and no residual SD, and parallel SEMs that fix or equate slopes.

**Fix 1 was reduced before the release.** Section 1, row 1, and the parallel points above describe code that did not ship. The extract keeps
only column names, so a rebuilt factor design can be the wrong one, and an a path can be a group mean; each of five reviews found another
ordinary case. 0.7.5 keeps the 0.7.4 check and warns when it cannot run. A real fix needs the design, the residuals and the treatment
contrast in the extract (medfit).
