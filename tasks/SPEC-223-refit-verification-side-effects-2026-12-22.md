# SPEC: refit verification: `L`/`LTRUE` columns and the random-number stream (#223)

Status: approved by the author 2026-12-22 (rev 3), implemented. Plan task T3, release 0.7.2. Delta to `SPEC-216-marked-xm-refit-2026-12-22.md`.

## Problem

Both cases in the issue reproduce (local build of this branch, seeded Gaussian data).

1. **False stop.** The model is fitted with a logical covariate `L`, and the stored data also hold an unrelated numeric column `LTRUE`. The coefficient label `LTRUE` resolves to the numeric column, the refit disagrees, and `pmed()` on a bare extract stops with "does not reproduce it (weights, an offset, a `subset`, ...)", which is not the cause. A second *logical* column named `LTRUE` does the same. The formula interface is correct because it saves the design.
2. **Verification moves the random-number stream.** With a term such as `I(C + 0 * stats::rnorm(length(C)))`, rebuilding the column draws random numbers. After `set.seed(5)`, an unseeded plug-in gives a different estimate than the same model written with plain `C`. This is wider than the issue says: `.check_original_separation()`, the parallel path and the MBCO computation itself (`.design_matrices()`, `.mbco_prep_parallel()`) do it too.

## Current paths

| Path | Code that evaluates model terms outside a resampling loop |
|---|---|
| `.pmed_compute()` | `.xm_refit_stop()` (marked `X:M`), `.refit_agreement()`, `.check_original_separation()`; the design rebuild in `.pmed_mbco()` |
| `pmed()` on `ParallelMediationData` | parallel refit check (#218); reproducibility check; the design rebuild in `.mbco_prep_parallel()`; the residual-correlation check, which runs after the computation |
| `pmed_probability_sensitivity()` | `.pps_check_eligible()`, which calls `.refit_agreement()` directly |

`seed` is applied inside each method, after the checks that precede the computation, so a seeded call is unaffected.

## Design

1. **Keep the numeric `LTRUE` preference and keep the stop; correct the message.** When the check fails, no saved design exists, and a coefficient label `<v>TRUE` or `<v>FALSE` (the latter appears in a fit without an intercept) names a numeric or logical column while `<v>` is itself a logical column, the stop names the pair and advises renaming one of them.
   - Factor and character sources are excluded: they make the design unbuildable, so the call already runs and warns.
   - One helper builds the hint, and all five stops append it: `.refit_stop()`, `.xm_refit_stop()`, `.parallel_refit_stop()`, `.pmed_parallel_require_reproducible()` (reached first by parallel nonparametric and MBCO) and `.pps_check_eligible()`.
   - The formula interface is offered as a remedy only on the single-mediator paths.
   - **This departs from plan T3**, which proposed "unverifiable, warn and run"; approved, and that acceptance line is amended. Running would be unsafe for the refitting methods and for standardization with a binary model, which rebuild the same wrong column. The Gaussian plug-in and parametric bootstrap use the stored coefficients and would be right, but one rule for all methods is simpler and the remedy is a rename. It would also downgrade a correct numeric `LTRUE` fit from verified to unverified.
   - The message must not claim the pair is certainly the cause: "may be the cause".
2. **Preserve the stream.** One helper, `.with_preserved_rng(expr)`, saves `.Random.seed` from the global environment, evaluates `expr`, and restores it on exit, including on error. If no `.Random.seed` existed, it removes the one created. It returns the value of `expr` and lets warnings through.
3. **Where it applies:** every check in the table, and the whole MBCO computation (single and parallel), which is deterministic. Checked 2026-12-22: neither MBCO path receives `seed`, so wrapping changes no seeded behavior. The only `set.seed()` is in `.mbco_parallel_starts()`, which already saves and restores the stream; it should use the new helper. The helper does not wrap the bootstrap, the simulation, refits inside a bootstrap, or the design rebuilds inside the binary plug-in (`.std_for()`) and the bootstraps. Those are part of the seeded computation, and wrapping them would change seeded results. A binary plug-in whose model has a random term can therefore still differ from the same model with plain `C`; this is excluded on purpose. Restoring `.Random.seed` also restores the generator kind; nested use must be safe.
4. Terms that draw random numbers are not otherwise detected or refused. A term whose random part changes the fit still fails the agreement check.

## Tests

The first and fourth items must fail before the change; the others are regression controls.

- Logical `L` fit with a numeric `LTRUE` column: all five methods stop and the message names `L` and `LTRUE`. Repeat with a logical `LTRUE` column, with a no-intercept fit and a numeric `LFALSE` column, and once through each of the other four stops.
- Numeric `LTRUE` fit with a logical `L` present: runs, `refit_verified` is `TRUE`, estimate identical to 0.7.1.
- A weighted fit with no such pair keeps the present message (negative control).
- RNG term: with `.Random.seed` set, and with it absent, the stream after each check equals the stream before it. Cases: Gaussian, binary outcome (separation), marked `X:M`, parallel, and the sensitivity function.
- Parallel plug-in, parallel MBCO and single-mediator MBCO, unseeded, leave `.Random.seed` unchanged for the whole call.
- The stream is restored when the check stops.

## Success criteria

Seeded results are identical to 0.7.1 for all five methods. Unseeded results change only for models whose terms draw random numbers. NEWS says so.

## Out of scope

Refusing random terms; changing `.design_column()` lookup order.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "refit|separation|parallel-refit|sensitivity-probability")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today (beyond what this spec lists).
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL. Applied: MBCO's own design rebuild moves the stream, so the whole computation is wrapped (blocker); the hint is specified at all five stops; the trigger is a logical source with a numeric or logical `LTRUE`; the reason for departing from the plan is narrowed; the path table, quoted message and test labels are corrected. The reviewer judged the departure from the plan justified.
- Rev 2, second independent review, 2026-12-22: ready, with two minor edits, applied: `LFALSE`, and the excluded rebuilds.
- Rev 3 and the code, independent `probmed-reviewer`, 2026-12-22: PASS, six minor findings. Five fixed; among them, the name hint is now given only when the refitted coefficients or residual SDs disagree. A term such as `C > 0` or `factor(L)` gets no hint; this is documented in the roxygen block.
