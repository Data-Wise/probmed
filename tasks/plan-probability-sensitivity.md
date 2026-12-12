# Plan: `pmed_probability_sensitivity()` (#75)

Spec: `docs/specs/SPEC-pmed-probability-sensitivity-2026-12-11.md` (revision 4,
approved 2026-12-11). Approach: vertical slices, test first (the failing oracle,
then the code), one commit per task on this branch. Math is fixed by the spec; a
task never changes a formula without updating the spec first.

## Dependency order

```
T1 scaffold + eligibility
  ├─ T2 Method 1 math ──┐
  └─ T3 Method 2 math ──┤
                        ├─ T4 result object, crossings, ranges, print
                        │     └─ T5 plot()  (needs T4)
                        └─ T6 Monte Carlo oracle + positive controls (needs T2, T3)
T7 docs, NEWS, pkgdown, full check (needs all)
```

T2 and T3 are independent after T1; T6 can start once T2/T3 land.

## Risks

- **Sign and level-set errors** (found in review): every level-root path is
  verified by evaluating `P`; positive controls must fail on the broken variants.
- **Flaky Monte Carlo tests:** fixed seed, `n_draw = 4e6`, tolerances from the
  spec (0.001 / 0.004), control parameters pinned.
- **Eligibility drift:** reuse `.check_supported_extract()`; weights detected only
  through `attr(extract@data, "medfit_weights")`, so the check is unit-tested with
  a synthetic extract.
- **Cross-repo reads:** the manuscript formulas are copied into tests by value; no
  file outside this repo is touched.

## Checkpoints

After T1, T3-T4, T6 and T7: `devtools::test(filter = "sensitivity-probability")`
green. Before the final commit: full `devtools::test()` and
`rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "error")` with counts
recorded in the commit message.
