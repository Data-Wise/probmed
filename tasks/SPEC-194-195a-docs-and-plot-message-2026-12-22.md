# SPEC: Makarov bound in the sensitivity article; `plot()` error text (#194 item 1, #195)

Status: approved by the author 2026-12-22 (rev 3). Plan tasks T5 and T6, release 0.7.2.

## Problem

1. The sensitivity article does not connect `range_class_a` to the Makarov bound, so a reader cannot match it to the literature. The help page and NEWS do, but loosely: they call the range the Makarov bounds "over all couplings". Item 2 of #194 (the NEWS 0.5.0 sentence) is already fixed.
2. `plot()` on a result with no bootstrap draws suggests bootstrap methods but omits `"model_bootstrap"`. It gives the same advice when a bootstrap ran and produced no finite draws, where the advice is wrong.

## Design

1. **Article,** beside the Class A paragraph: "The infimum over class A equals the Makarov (1982) lower bound for the two nested outcome distributions; it is approached but not attained within class A. In the example it is 0.1151." Begin the sentence with "For a positive mediated effect,".
   - For a negative effect the roles swap: the infimum 0 is attained within class A, and the supremum equals the Makarov upper bound and is approached but not attained. The help page states both signs; the article needs only its own positive example.
   - The qualifier matters. Over **all** couplings the bound is attained: pair F1^-1(u) with F0^-1(u + b) for u < 1 - b, where b = sup(F0 - F1); then Y1 < Y0 except on a set of mass b. Within class A it is not.
   - Correct the same statement in `?pmed_probability_sensitivity` and add a full reference there and in the article (Makarov, G. D., 1982, *Theory of Probability and Its Applications*, 26(4), 803-806; confirm the volume and pages at the source before writing them). Do not call the range itself "the Makarov bounds". NEWS for a shipped release is left alone; the new NEWS entry records the correction.
2. **`plot()` message,** three cases:
   - No draws and a single mediator: name `"parametric_bootstrap"`, `"nonparametric_bootstrap"` and `"model_bootstrap"`.
   - No draws and a parallel result: the same list without `"model_bootstrap"`, which parallel models do not support.
   - A bootstrap ran but no draw is finite: say that, and point to `@diagnostics$failures` and `@diagnostics$n_valid`. Only `"model_bootstrap"` can reach this case; the other bootstraps stop first. Such a run gives no warning today.
   Every case keeps the words "No bootstrap distribution", which a test pins.

## Tests

- One test per message case (the third with `.mb_draw()` mocked to return failed draws, because a separated original fit stops in `.check_original_separation()` first), with a check that `"model_bootstrap"` is absent for parallel results.
- Existing `test-pmed-print.R` test unchanged.
- Article: a text test that the rendered source contains "Makarov (1982)", "For a positive mediated effect" and "not attained within class A", in the file that already tests the site text. The site builds and the paragraph is read once by eye.

## Out of scope

The rest of #195, which is in `SPEC-191-195-nie-and-methods-2026-12-22.md`. The duplicate `.onLoad` item: confirm it is gone before closing #195.

## Commands

```bash
export VECLIB_MAXIMUM_THREADS=1 NOT_CRAN=true
Rscript -e 'devtools::document(); devtools::test(filter = "print|docs-site")'
Rscript -e 'devtools::test()'
Rscript -e 'rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")'
```

## Style and boundaries

- Follow `CLAUDE.md`: native pipe, namespaced non-base calls, dot-prefixed internals, scalar `if`/`else`, US spelling.
- Always: write the failing test first; run a mutation check on each new branch; run the full suite before calling the work done.
- Ask first: a new dependency, a changed default, a changed estimate for any call that runs today (beyond what this spec lists).
- Never: edit medfit or the manuscript repository; release or submit anything.

## Review record

- Rev 1, independent `probmed-reviewer`, 2026-12-22: FAIL. Applied: the attainment statement was false as worded (the counterexample was re-derived here); the third `plot()` case pointed to warnings that do not exist; tests pin the class A qualifier.
- Rev 2, second independent review, 2026-12-22: FAIL on two major findings, applied: the attainment statement held only for a positive effect, and the third `plot()` test could not be built as written.
- Build, two independent reviews, 2026-12-22: PASS (mathematics, code). Applied three minor findings: the bound is for the outcome distributions given covariates; the message says what the bootstrap methods need (a latent mediator or missing data stops them); a test pins that a partly failed bootstrap is still plotted.
