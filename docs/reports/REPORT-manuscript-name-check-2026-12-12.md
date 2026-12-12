# Do the sensitivity names match the manuscripts? (2026-12-12)

*Written before the key rename (grill decision 10): key names in this report are the old ones (`residual_correlation` is now `mediator_outcome_confounding`, `cross_world_mediator` is `mediator_cross_world_independence`, `cross_world_outcome` is `outcome_cross_world_independence`, `unmodeled_offset` is `additive_indirect_bias`). Read-only check of two manuscripts in `~/projects/research/pmed/`: `pmed.qmd` (Psych Methods) and `jrssb/jrssb.qmd` with its supplement (JRSS-B). Nothing was changed. Spelling here is US English; the `jrssb/` folder itself uses UK spelling.*

## TL;DR
- **Most names match** (residual correlation, cross-world, coupling, positivity, `rho_m`/`rho_y`).
- **Two things are wrong in our catalog:** the crosswalk alias for `residual_correlation` and its description.
- **JRSS-B adds a kind of analysis we do not have:** sharp bounds over total-variation radii, relaxing several assumptions at once.

## 1. Assumption labels differ between the two papers
| Assumption | `pmed.qmd` | `jrssb.qmd` |
|---|---|---|
| A1 | one assumption (treatment and within-arm M-Y unconfoundedness) | (i) joint treatment exchangeability; (ii) M-Y exchangeability within arms |
| A2 | cross-world independence | cross-world independence (joint form) |
| A3 | consistency | consistency |
| A4 | positivity | (i) treatment positivity; (ii) directional mediator overlap |
| A5 | (i) mediator values independent; (ii) nested outcomes independent | same two parts |

JRSS-B also states that joint A2 implies A1(ii) under A1(i), A3 and treatment positivity, and that its joint sensitivity theorem relaxes A1(ii), joint A2 and A5.

## 2. Our names against both papers
| Our name | Verdict | Note |
|---|---|---|
| `residual_correlation`, `rho` | name matches | `pmed.qmd`: "residual correlation", section "Sensitivity to Unmeasured Confounding". Not used in JRSS-B. |
| `cross_world_mediator` / `rho_m` | matches | A5(i), mediator coupling, in both papers |
| `cross_world_outcome` / `rho_y` | matches | A5(ii), outcome coupling, in both papers |
| `cross_world_mediator` and `cross_world_outcome` (the two front-door keys), `gaussian_cross_world` (joint method) | matches | "cross-world" and "coupling" are central in both (JRSS-B uses "coupling" about 75 times) |
| `positivity` | matches | A4 in both |
| attainable range slot | matches | JRSS-B: "the attainable Gaussian range" |
| `unmodeled_offset` | no manuscript counterpart | comes from the gauge and incremental papers; "tipping" in `pmed.qmd` means the rho where the NIE crosses zero, a different thing |
| `measurement` | no manuscript counterpart | belongs to medrobust |

## 3. Fixes the catalog needs
1. **Crosswalk alias.** Today `residual_correlation` maps to "A2" only. It should map to **A1 and A2** for `pmed.qmd` and **A1(ii) and A2** for `jrssb.qmd`. The crosswalk needs a row per paper per label, and its test must handle two manuscripts.
2. **Description.** Reword `residual_correlation` as "unmeasured mediator-outcome confounding, indexed by the correlation between the mediator and outcome equation errors" (today it says only "model-level content of cross-world assumption A2").
3. **Tipping note.** Say in the help which "tipping" is meant (rho where the NIE crosses zero, versus the bias that zeroes the indirect effect).

## 4. Something new in JRSS-B: a bounds analysis
- **What:** a sharp joint sensitivity interval [L, U] over three total-variation radii (delta, r_M, r_Y), plus a breakdown frontier. Finite supports only.
- **Relaxes:** A1(ii), joint A2 and A5 together; keeps A1(i), A3, A4.
- **Evidence kind:** bounds (the catalog already reserves "bounds", currently used for medrobust).
- **Parameters:** radii, not correlations. Keep `rho_m`/`rho_y` (Gaussian correlations) distinct from r_M/r_Y.
- **Our catalog spec** listed "joint A2 + A5 analysis" as out of scope; this is that analysis.

## 5. Consequences for the front door
- An analysis can relax several assumptions at once, so mechanism-per-analysis is too narrow. The final design needs no extra column: front-door keys are the catalog's own `relaxes` keys, and a set of keys can name a joint analysis (grill decision 9).
- Suggested placeholder: a `none_yet` row for the JRSS-B joint bounds analysis, so it is visible in the catalog.

## 6. Second pass: full read of the JRSS-B main paper (2026-12-12)
Read in full: `jrssb.qmd`. Read in part: supplement C.5 and D.8. Not read: supplement A, B, D.1-D.7, E (proofs, simulations).

1. **Mechanisms are shared; parametrizations differ.** The three total-variation radii map onto our mechanisms: delta (departures from A1(ii) and joint A2) is `residual_correlation`; r_M is `cross_world_mediator`; r_Y is `cross_world_outcome`. The same mechanism can be analyzed as a Gaussian correlation scenario (probmed today) or as sharp bounds over a radius (JRSS-B, finite supports).
2. **Front-door consequence.** If a bounds analysis is added, one mechanism has two analyses, so `mechanism` alone cannot choose one: the front door needs a tie-break (a `method`/`evidence` argument) or an error that asks the user to choose.
3. **Naming trap: `range_attainable`.** Ours is the range within the Gaussian copula family, [Phi(mu/(2 tau)), 1]. JRSS-B's "attainable Gaussian range" is over all couplings compatible with the retained assumptions (class A): (L_G, 1] with L_G = 2 Phi(|mu|/(2 tau)) - 1, endpoint not attained. The paper's own NHEFS table lists them as separate rows ("Gaussian couplings, all (rho_M, rho_Y)" and "Class A"). Our docs and print line "Attainable range" should say "within the Gaussian dependence family".
4. **The two couplings relax separately.** Supplement C.5 tabulates each part of A5 as retained or dropped (four cells, each a named result). A single `cross_world` key must say how it keeps the other coupling at baseline.
5. **Other points.** Coupling classes B, C, U are nested (I_B within I_C within I_U). A1 and A4 each split into (i) and (ii) parts. "A5 reference value" matches our `@reference`. The estimation section names `probmed` as implementing the estimator, but none of the sensitivity functions. The bounds analyses are for finite supports; ours are Gaussian-only.

## 7. Which assumptions have parts? (checked 2026-12-12)
| Assumption | `jrssb.qmd` | `pmed.qmd` |
|---|---|---|
| A1 sequential ignorability | two labeled parts: (i) joint treatment exchangeability, (ii) mediator-outcome exchangeability within arms | two unlabeled conditions: treatment unconfounded given C; mediator-outcome unconfounded within arms |
| A2 cross-world independence | no parts; a pairwise form (for the NIE) and a joint form (needed for P_med) | same distinction in prose |
| A4 positivity | two labeled parts: (i) treatment positivity, (ii) directional mediator overlap | two unlabeled conditions |
| A5 | two labeled parts (i), (ii) | same |

Consequence: the confounding analysis varies **A1(ii)** and **A2 (joint form)**; A1(i) is retained (JRSS-B says so). The alias for `mediator_outcome_confounding` should be A1(ii) and A2 joint in both papers, not "A1" or "A2" alone. `pmed.qmd` has no part labels for A1 and A4: use a plain description there, or add (i)/(ii) labels to the manuscript.

## Not done / not verified
- No code, catalog or spec was changed.
- I read the sections that bear on names (assumptions, bounds, joint sensitivity, discussion, headings); I did not read every proof.
- Whether `pmed.qmd` and `jrssb.qmd` will keep these labels is not known; the crosswalk records a revision date for that reason.
