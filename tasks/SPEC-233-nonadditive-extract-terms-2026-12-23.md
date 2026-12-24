# SPEC: stop on non-additive terms whose coefficient names do not parse (#233)

Status: rev 7, approved by the author 2026-12-24 (contrast columns, logical columns and missing values, below); rev 6 (which variables count as behind the treatment or mediator), rev 5 (rule 1 extended) and rev 4 were approved 2026-12-23, with the added "also still stops" case. Review of rev 3 passed. Target 0.7.3. Built after the 0.7.2 work lands on `dev`, because it reuses that work's label reader (`.label_parts()`, `.coef_label_vars()`, `.label_factor()`).

## Problem

`pmed()` supports additive single-mediator models, plus `X:M` in a Gaussian outcome model. An extract passed directly must stop on any other term that uses the treatment or the mediator. The check, `.offending_terms()` (`R/support-guard.R`), reads **coefficient names** with `str2lang()` and treats a name that does not parse as harmless. `X:poly(C, 2)1`, `X:factor(G)b` and `I(M > 0)TRUE` do not parse, so those models run on the main-effect coefficient alone.

Exact values against the plug-in (simulated, n = 4000, default `n_sim`, seed 1; v0.7.1 and `dev` `77096e0` agree; the plug-in is itself Monte Carlo, SD about 0.005). Exact P_med averages the covariate-specific P_med over the covariates, with the same covariate values in both potential outcomes; a reviewer reproduced all six values by quadrature.

| Model | Exact | `pmed()` |
|---|---|---|
| additive control | 0.5803 | 0.5893 |
| `M ~ X * poly(C, 2)` | 0.6935 | 0.7500 |
| `M ~ X * factor(G)` | 0.6158 | 0.5033 |
| `Y ~ X + M * poly(C, 2)` | 0.5303 | 0.6297 |
| `Y ~ X + M * factor(G)` | 0.6125 | 0.5118 |
| `Y ~ X + M + I(M > 0)` | 0.6690 | 0.5515 |

What happens today, by call (extract with stored data, 0.7.1 and the 0.7.2 branch identical):

| Call | Result |
|---|---|
| Gaussian, plug-in and parametric bootstrap | returns a value, with only the general refit warning |
| Gaussian, nonparametric bootstrap, MBCO, `model_bootstrap` | stops: "cannot rebuild the model column" |
| binary outcome, every method | stops with the same message |
| `pmed_probability_sensitivity()` | returns a value for `M * factor(G)`, `I(M > 0)`, and `X * factor(G)` in the outcome model or in both models; stops for the others with an unrelated message |
| `X:M` together with `X:poly(C, 2)` | stops in the strict refit check, with a message about weights |
| formula interface | stops correctly, naming the term, with two exceptions: `arm * factor(N)` with treatment `armB` returns a value when the data also hold a numeric column `armB`, and a covariate level containing `:X` or `:M` is wrongly stopped |

The same reader also stops **valid** models: a factor covariate with a level whose text contains `:X` or `:M` is reported as an interaction.

## Design

1. **New check `.offending_columns(extract, labels)`** for every extract, including those the formula interface makes. It skips the intercept, the treatment and the mediator, then applies these rules in order. `vars` is the treatment, the mediator and the variables behind their labels (`.coef_label_vars()`); without stored data and with a treatment `o.L`, also `o` and `o.Q`. A stored column `m1` also reads as level `1` of a stored factor `m`; such a factor counts only when the column is constant within each of its levels, as the dummy column `armB` of `arm` is (rev 6, `.own_label_vars()`). The same test applies to a logical column, and it ignores missing values (rev 7).
   1. A label is *unread* when a component of `.label_parts(label, data)` has two readings (`clash`), or has no value, no factor and is not a plain term. An unread label is flagged when its text, split at `:`, contains the treatment or mediator label (`X:...`, `...:X`, `...:X:...`), or when the text after any `:` uses a variable in `vars` (rev 5: an open bracket in a level hid `I(M^2)` in `mkb(C)a(b:I(M^2)`).
   2. Another level of the treatment's own factor (`.label_factor()`), such as `armC` beside `armB`, is not flagged.
   3. A label is flagged when a variable behind it is in `vars`.
   4. After the refit check, when the refit could not run (status `NA`), a label whose text after a `:` uses a variable in `vars` is flagged as well: `G1:X` is a level `1:X` of `G`, or with other contrasts the column `G1` times `X`, and only a refit can tell (rev 7, `.unverified_level_stop()`; also in `pmed_probability_sensitivity()`). An extract whose refit agrees runs.
2. **No exception for a saved design.** Rev 2 skipped extracts from the formula interface; that lost stops 0.7.1 makes, because a formula term `arm:C` does not mention the treatment label `armB`.
3. **Callers:** `.check_supported_extract()` (used by `pmed()` and `pmed_probability_sensitivity()`) and `.xm_as_mediation()`. `.offending_terms()` stays for formulas.
4. **`.parallel_terms_stop()` does not change.** It checks the outcome model for mediators only and leaves out aliased terms, so one shared rule would change parallel results. The two share only the label readers.
5. **Outcome-side `X * covariate` stops too** (author's decision, 2026-12-23), so that extracts and formulas follow one rule. For a Gaussian outcome its P_med is not biased, because the direct effect cancels. For a binary outcome it does not cancel (reviewer's probit example: 0.665 with a zero `X:G` coefficient, 0.606 with 3).
6. **Order and random numbers.** The check runs where the old one did, before the refit check. Reading a label can evaluate a term, so it runs under `.with_preserved_rng()`.
7. **Message.** Both callers keep their present first sentence, including "Unsupported term(s)". Both add: "Covariates may be transformed or interact with each other, but not with the treatment or the mediator. If a listed term is only a factor level, rename the level, or store a factor made in the formula as a column of `data`."

## Prototype evidence

Built in a scratch copy of the uncommitted 0.7.2 branch and run with `method = "plugin"`: 17 non-additive models as extracts with and without data, binary outcomes, sensitivity calls and formulas; six factor or transformed treatments; 16 additive models as extracts, formulas and formula results fed back in. A stop counts only when the message says "Unsupported term(s)".

| Build | Right | Wrong |
|---|---|---|
| v0.7.1 | 71 | 64 |
| proposed | 131 | 4 |

- The 41 additive calls that run in both builds give identical estimates.
- `X * M + factor(N)` as a bare extract stops in both, because the strict refit check cannot rebuild `factor(N)`. Not changed here.
- **Accepted new stops** (three of the four): a covariate made in the formula by the user's own function, with a level whose text ends in `:X`, as an extract, a formula, and a formula result fed back in. Its name, `rec(N)q:X`, reads the same as an interaction. Storing the factor as a column makes it run. Also, without stored data, a numeric treatment named `dose.L` beside a covariate `dose`.
- **Still stops, as today:** a stored factor with a level such as `:X` or `1:M` that interacts with a term whose columns cannot be rebuilt by value (`K * poly(C, 2)`, `ns()`, an ordered factor, `I(C > 0)`, a matrix column, the user's own function, a `contr.sum` factor), as an extract or a formula. `K` alone and `K * C` run. Renaming the level makes it run; storing the factor does not help, because it is already stored.
- **Also still stops, as today** (found in the plan review): an additive factor with a level `a` listed before a level `a:X`, as in the default alphabetical order. The name `Ga:X` could be either reading. With `a:X` as the reference level it runs; otherwise rename the level.
- **Accepted stops with treatment `armB`, a dummy column of a stored factor `arm`** (rev 6): `I(arm == "C")`, which runs as a stored column `armC`, and `armC * C`, which has no simple workaround while `arm` is in the data. Both models are additive; the check cannot tell them from terms that use the treatment.
- **Remaining gap** (rev 6; the same in 0.7.2): with treatment `armB`, after `ex@data <- NULL`, a term such as `factor(arm):C`, `I(arm == "B"):C` or `ifelse(arm == "B", 1, 0):C` still runs, because nothing links `armB` to `arm`. The same holds for a logical or character treatment (`XTRUE`). It needs an extract whose data were removed by hand or never stored.
- Fifteen further cases from the reviews (a factor treatment beside its own dummy column, a copied design, unbalanced parentheses in a level, `C:hyhi-dose`, a stored `rec()` factor) all behave as this spec says.
- The related existing tests (support guard, labels, product column, refit, `X:M`, sensitivity, estimand, standardization, separation) give 6387 passes and no failures on both the branch copy and the prototype. The full suite was not run.

## This is a behavior change

Calls that return a value today will stop. The value is wrong for the stated estimand, except for a Gaussian outcome when the only such terms use the treatment in the outcome model. Most additive models with a level that contains `:X` or `:M` will start to run; the exceptions are the accepted new stops and the two "still stops" cases above. NEWS says all of this.

## Tests

Every stop test matches "Unsupported term(s)" **and** the label. Matching the label alone passes before the fix, because "cannot rebuild the model column" names it too.

- Each non-additive model in the first table, and `X * factor(G)` in the outcome model, stops under all five methods for a Gaussian outcome, and for a binary outcome with stored data. A binary fit without data keeps its standardization stop, which comes first.
- `pmed_probability_sensitivity()` stops on the same models with a Gaussian outcome. A binary outcome and `X:M` keep their own earlier messages.
- `cut()`, `splines::ns()`, `stats::poly()`, `base::factor()`, `I(C > 0)`, a reversed interaction and a three-way interaction stop.
- `X:M` alone runs; with `X:poly(C, 2)` it stops with the `.xm_as_mediation()` wording.
- Levels `a:X` and `a`: `G * X` stops. Levels `:X`, `1:M`, `X` and `M` in an additive model run.
- Factor treatment `armB`: `arm * factor(N)` stops on this check. Without stored data, `arm + C` runs; with data it keeps its present "needs a numeric" stop, so it is not a must-run case. Treatment `log(dose)`: `log(dose) * C` and an added `dose` stop.
- No stored data: `hyhi-dose:C`, `C:hyhi-dose` and `o.Q` beside `o.L` stop; `factor(arm) + C` with treatment `factor(arm)B` runs.
- Unreadable level: with levels `p` and `a(b`, `G * M` stops with the factor stored, without data, and made by a user function; the additive model runs.
- Formula interface, with a factor `arm` and a dummy column `armB` in the data: `arm * C` and `arm * factor(N)` stop, also when the outcome model uses `armB`; `arm + C` runs. A copied `probmed_design` with `@data <- NULL` does not bypass the stop.
- Every additive formula runs, as does its result fed back through `@source_extract`. The accepted new stop for `rec()` is pinned, and so is its stored-column workaround. For `K` with levels `p`, `:X` and `1:M`: `K` and `K * C` run, `K * poly(C, 2)` stops, and it runs once the levels are renamed.
- No stored data, levels `a(b` and `c(d`: `Y ~ X + G + M + C + G:M:C` stops (only the middle match finds `Ga(b:M:C`). Mediator `log(M1)` with an added `M1` stops, and without it runs.
- Additive models give estimates, draws and intervals identical to 0.7.1 under each method that accepts them, with the same seed.
- `.Random.seed` is unchanged after a stop when a term draws random numbers.
- Parallel: existing tests pass unedited.
- Mutation checks, each of which must be caught: the fail-open behavior restored; `data` not passed to the reader; `clash` dropped from *unread*; the no-value case dropped from *unread*; rule 1 without the treatment, without the mediator, and matching only the start, only the end, or both but not the middle; the treatment-factor exemption removed; the variables behind the treatment label dropped, and those behind the mediator label; the `o.L` addition removed; the random-number wrapper removed; each caller reverted.

## Documentation

NEWS; the troubleshooting article ("Unsupported term(s)"); `?pmed`. The 0.7.2 NEWS should list #233 as a known limitation, if the author agrees; that edit belongs to the 0.7.2 work.

## Out of scope

Estimating P_med with treatment-by-covariate or mediator-by-covariate interactions. A hand-built numeric column (`XC <- X * C`, `M2 <- M^2`): its name does not show what it holds, and #219 covers only the `X * M` product. A term that names the variable in a string, such as `I(get("M")^2)` or `I(dd[["M"]]^2)`: it still runs, with the general warning. The troubleshooting article says so.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "support-guard|xm|parallel|label-text|sensitivity-probability")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
Rscript scripts/parity-manuscript.R
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call beyond what this spec lists.
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, two independent `probmed-reviewer` runs, 2026-12-23: both FAIL. Applied: a correct stop was lost for levels `a:X` and `a` (blocker, reproduced by the author's session); a valid formula with a user function stopped (reproduced); sharing one rule with the parallel stop would change parallel results, so it is not shared; the no-data rules, the binary-outcome bias under item 5, the formula row, tests that could not pass or that passed before the fix, and more mutation checks. Recorded as out of scope: variables named in strings (reproduced). Confirmed: the exact values, the estimand, the Gaussian cancellation and the "today" table, apart from the rows corrected here.
- Rev 2, one independent `probmed-reviewer`, 2026-12-23: FAIL. Applied: the saved-design skip is removed (blocker: `arm * C` with a dummy column `armB` returned a value; also a copied design without data); the text rule covers any unread label (an unbalanced parenthesis hid `:M`); the formula row; three tests and the matching mutation checks; the `dose.L` stop is listed.
- Rev 3, the same reviewer as rev 2, 2026-12-23: PASS, no blocker or major finding; 280 non-additive extracts and 20 formula calls all stop. Two minor findings, applied in rev 4 by the author's session: the "still stops" case is listed (reproduced) and the message leads with renaming; the middle match and the mediator label now have a test and a mutation check. The rule that also read an unread label from its text alone was removed: no result changed in the 135-case matrix, the fifteen further cases, or the reviewer's two case sets, and the 6387 related checks still pass. Rev 4 itself was not sent for another review.
- Rev 5, 2026-12-23, from the blind `probmed-reviewer` pass on the code (`32ab1b15`, FAIL): a factor whose levels all have an open bracket, times a transformed treatment or mediator, still ran as an extract (0.5353; truth about 0.568). The text-only reading dropped in rev 4 returns in a wider form: the text after each `:`. In 22 such extracts the misses went from 17 to 0; none of 44 additive extracts changed. The author approved the change.
- Rev 6, 2026-12-23, from a second blind `probmed-reviewer` pass on the code (`1987ac06`, FAIL): valid models stopped when an unrelated factor's name and level spelled a column name (mediator `m1`, covariate `m2`, factor `m` with levels `1` to `3`). One major finding, reproduced; two minor ones, the accepted stops and the NEWS list. Rule changed as in design item 1. The author approved the change and, in place of a third review, a rerun of the reviewer's 14,766-case comparison (result in the plan).
- Rev 7, 2026-12-24, from two reviews of the release branch (`0767b1d`). Codex: `lm(M ~ G * X, contrasts = list(G = "contr.sum"))` with a level `1:X` returned 0.7063 (exact 0.688) where 0.7.2 stops, and a logical `eligible` stopped a valid model with mediator `eligibleTRUE`. `probmed-reviewer`: one missing value in `armB` hid `factor(arm):C`; three NEWS corrections. All reproduced by the author's session. A miscoded row in `armB` still hides the term (the same wrong value in 0.7.2) and is documented. The author approved the changes. Codex then reviewed the fix (`fa0a198`): `M ~ G:X + X + poly(C, 2)` with `contr.sum` still returned a value (0.5877; 0.7.2 stops), because no coefficient `G1` stands beside `G1:X`. The first rule, which looked for that coefficient, was replaced by design item 4. Two lower findings are accepted: a miscoded logical dummy column behaves like the documented `armB` case (wrong in 0.7.2 too), and a valid model stops when an unused, partly missing column has the treatment's coefficient name and happens to match another factor. A second Codex pass (`637e9e1`) added two more accepted cases: contrast weights chosen so that the interaction fit has the same coefficients and residual SD as the additive refit (0.5090, fitted interaction 0.5494; 0.7.2 stops), and a valid extract with a level such as `a-:X` beside `poly(C, 2)`, which 0.7.2 ran and which now stops (in NEWS; the formula interface runs).
