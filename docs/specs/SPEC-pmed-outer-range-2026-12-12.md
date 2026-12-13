# Spec Delta: outer (class 𝒜) range for `gaussian_cross_world` — V1 (revision 1, approved 2026-12-12)

Status: **approved by the author 2026-12-12**, including the new `range_outer` property (the ask-first item below). Statistical-methods delta, **no code written**; the `mu = 0` case stays open for the statistical review. Delta on `SPEC-pmed-probability-sensitivity-2026-12-11.md` (built, #76/#79). Author's choice (2026-12-12): spec this before the relabel and coupling-spec fixes. Independent of the front-door proposal.

## Why
Within the Gaussian dependence family, raising either cross-world correlation moves P_med weakly away from 1/2 in the direction of the NIE (`jrssb.qmd:161`). The range `gaussian_cross_world` reports, `[Phi(mu / (2 tau)), 1]` for `mu > 0` (`R/sensitivity-probability.R:583-597`), therefore always lies on one side of 0.5, and the print line "No scenario in the domain reaches 0.500" (`:878-879`) is true by construction for every fit with `mu != 0`. The recommendation to "report where the range lies relative to 0.5" (`pmed.qmd:714`) is uninformative inside the Gaussian family.

Class 𝒜 (`jrssb.qmd:182`) keeps the identified mediator margins, joint A2 and the conditional distribution equalities for the nested outcomes, and drops both parts of A5. In the Gaussian model its range has a closed form (`jrssb.qmd:184`; supplement Proposition S1, `jrssb/supplementary-material.qmd:136`, proof `:144-148`).

| Example | Gaussian family | Class 𝒜 |
|---|---|---|
| `mu / tau = 0.5` | [0.5987, 1] | (0.1974, 1] |
| JOBS II, held at offer (`pmed.qmd:407`) | [0.5049, 1] | (0.0098, 1] |
| NHEFS, `mu = -0.843`, `tau = 17.13` (supplement `:176`) | (not used) | [0, 0.980) |

In the first two rows the Gaussian analysis suggests the direction is robust; the class-𝒜 range shows it is not.

## Definition
Notation as in the method help: `beta = b * sM`, `s` the outcome residual SD, `mu = a * b * Delta`, `tau = sqrt(beta^2 + s^2)`.

- `x = |mu| / (2 tau)`, `L_G = 2 Phi(x) - 1`, computed as `stats::pchisq(x^2, df = 1)` (equal in exact arithmetic; keeps relative precision when `x` is below about 1e-16, where `2 * pnorm(x) - 1` returns 0).
- Higher outcome favorable: `mu > 0` gives `(L_G, 1]`; `mu < 0` gives `[0, 1 - L_G)`.
- Lower outcome favorable: the mirror on the reported scale (`mu > 0` gives `[0, 1 - L_G)`, `mu < 0` gives `(L_G, 1]`), computed directly, never as `1 - P`, as in `.pps_m2_range()`.
- Flags: the `L_G` (or `1 - L_G`) end is open (not attained, Proposition S1); the other end is closed.
- **`mu = 0`: open question.** Proposition S1 assumes `beta_1 theta_2 != 0`. The coupling bound of `jrssb.qmd:173` gives `[0, 1]` as an outer bound; attainment within 𝒜 is not established. Until the review settles it, `range_outer` is `NULL`-valued (`lower = NA`, `upper = NA`) with a note, never a guess.

## Result and catalog
- New property `range_outer` on `PmedProbabilitySensitivity`, same list shape as `range_attainable` (`lower`, `upper`, `lower_closed`, `upper_closed`), plus `class = "A"`. Empty `list()` for `method = "residual_correlation"`. `.pps_validate_slots()` checks the shape when non-empty. Existing slots and values unchanged. **Ask first:** a new property changes the class definition.
- Catalog: `outputs` of `pmed_probability_sensitivity:gaussian_cross_world` becomes `tipping;trace;range;outer_range`. Not a frozen field; `tests/testthat/_sens_ids.txt` unchanged.

## Print, plot, help
- Print: "Attainable range (Gaussian dependence family): …" and "Range over all couplings keeping joint A2 (class A, both A5 parts dropped): …; the open end is not attained". When the class-𝒜 range contains the level 0.5, add: "Dropping A5 can reverse the direction of the mediated shift."
- `plot(type = "range")`: a third bar for class 𝒜, open marker at the `L_G` end.
- Help: state what is retained (joint A2, nested-outcome equalities, fitted margins) and dropped (both parts of A5); cite JRSS-B Proposition S1; say the Gaussian range is a subset of the class-𝒜 range.

## Tests (written first)
- Positive control `mu / tau = 0.5`: Gaussian lower end 0.5987 > 0.5, class-𝒜 lower end 0.1974 < 0.5.
- NHEFS oracle: `L_G = 0.0196`, range `[0, 0.980)`.
- Negative `mu` mirror; `outcome_order = "lower"`; open/closed flags; `x` near 1e-17 (`pchisq` path nonzero); `residual_correlation` returns empty `range_outer`; `mu = 0` returns the NA form with its note; print line and the reversal line appear exactly when 0.5 is inside.
- Gaussian range is contained in the class-𝒜 range on a grid of `(a, b, sM, s, Delta)`.
- Mutants that must fail a test: `Phi(x)` in place of `2 Phi(x) - 1`; `tau` without the factor 2; closed `L_G` end; sign mirror dropped; `1 - P` used for the lower order.

## Out of scope
Class 𝒜 for the proposed one-coupling slices (one A5 part retained: a different set, needs its own derivation); finite-support bounds `I_B`, `I_C`, `I_U`; the joint total-variation analysis; the front door; the relabel of `residual_correlation` (A1(ii) and pairwise A2, `pmed.qmd:337`).

## Verification record (2026-12-12)
`Rscript` check of the table values: `mu/tau = 0.5`: Gaussian lower 0.5987, `L_G` 0.1974; NHEFS `L_G` 0.0196, upper 0.980; JOBS `L_G` 0.0098.

## Open questions
1. The `mu = 0` range within 𝒜 (statistical review).
2. Whether the vignette should lead with the class-𝒜 range for A5.
3. Exact print wording.
