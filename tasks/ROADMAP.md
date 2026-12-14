# probmed roadmap

**Updated 2026-12-14.** This roadmap records the package's current priorities.
[.STATUS](../.STATUS) owns the current state, and the [task checklist](todo.md)
links to the acceptance rules and evidence for each phase.

## Current position

- **Public distribution.** [ADR-003](../docs/decisions/ADR-003-core-and-experimental.md) proposes a core-only policy for CRAN and
  current public channels, with the author's decisions recorded. The
  extensions remain public today. Creating a local research backup and
  verifying an independent restore come first. Public cleanup remains pending.
- **Package.** `dev` integrates through `main` for releases. Version
  [0.4.2](https://github.com/Data-Wise/probmed/releases/tag/v0.4.2) is the
  latest GitHub release (2026-11-30). The 0.4.2 release candidate (`898ffe1` on `dev`)
  passed all five hosted R-CMD-check jobs with `medfit v0.20.0` and `S7 1.0.0`.
  Each job reported 914 passing test expectations, 4 skips, and zero
  failures or warnings. medfit provides model extraction, and probmed owns
  its P_med computation and bootstrap.
  [GitHub Actions run 45694007920](https://github.com/Data-Wise/probmed/actions/runs/45694007920)
- **Phase 7.** I5 is complete and the revised pmed Results wording was
  approved. I6 failed the prespecified coverage and width gates at s6,
  N = 1,000, so **I7 is stopped**. The separate pmed exact-Gaussian follow-up
  passed its own six-cell rule. [Issue #47](https://github.com/Data-Wise/probmed/issues/47)
  is the only open probmed issue as of this review and remains held with I7.
  See the [Phase 7 plan](plan-mc-bootstrap.md).
- **Phase 8 remains NO-GO.** Retain the chi-square interval with one degree
  of freedom and the `near_double_null` diagnostic. The offline T5 audit
  closed [#50](https://github.com/Data-Wise/probmed/issues/50) after
  [PR #70](https://github.com/Data-Wise/probmed/pull/70) (`dbb4292`).
  No candidate passed both gates. `MC21_t_05` was inconclusive, and
  `MC21_t_all` was excluded from interval evidence. The
  [Phase 8 research follow-up](plan-phase8-follow-up.md) established
  a 95% coverage guarantee in the ideal Gaussian shift experiment.
  The frozen widening rule passed all four saved origin ceilings and
  left 11 of 100 minimum-coverage gates inconclusive. The screen ended
  before paired-width verification.
  [Saved coverage replay](../docs/reports/phase8-gaussian-benchmark/frozen-widening-screen.md)

## Since the 2026-11-25 review

| Date | Item | Status |
| --- | --- | --- |
| 2026-11-30 | v0.4.2 GitHub release | Published. Not on CRAN. |
| 2026-11-30 | `production` branch: core-only CRAN build (`pmed()` only, version 0.5.0) from `scripts/make-cran-core.sh` | Built and checked locally and on hosted CI. **No CRAN submission is authorized.** Waiting on CRAN's Windows binary of medfit 0.21.3 and a win-builder re-run, the arXiv reference, and the author's approval. See `tasks/plan-cran-production.md`. |
| 2026-12-11 | `pmed_probability_sensitivity()` ([#75](https://github.com/Data-Wise/probmed/issues/75)) and the review fixes | Merged to `dev` (#76, #79, #80). |
| 2026-12-12 | `sensitivity_catalog()` and `sensitivity_info()` | Merged to `dev` ([#82](https://github.com/Data-Wise/probmed/pull/82)); decision record `docs/decisions/ADR-001-sensitivity-catalog.md`. |
| 2026-12-12 | `sensitivity_run()` front door | **On hold for the author's study; nothing built.** Proposal, specs, review records and [ADR-002](../docs/decisions/ADR-002-sensitivity-front-door.md) are in `dev`. Entry point: [the proposal](../docs/specs/PROPOSAL-sensitivity-front-door-2026-12-12.md). |

The following sensitivity work remains subject to the existing research
holds. Public development distribution of unpublished extensions is
superseded by the core-only policy.

1. Statistical review of the two one-coupling analyses in the
   [coupling-methods spec](../docs/specs/SPEC-pmed-coupling-methods-2026-12-12.md).
   The front door waits on it.
2. Production strip list: `scripts/make-cran-core.sh` and `test-core-only.R` on
   `production` do not list `R/sensitivity-probability.R` or
   `R/sensitivity-catalog.R`, so regenerating production would ship them into
   the CRAN core. Not fixed; needs the author's go-ahead (different branch).
3. [Issue #84](https://github.com/Data-Wise/probmed/issues/84): align catalog
   names and docs with the pmed and JRSS-B manuscripts (crosswalk aliases,
   description, tipping note, `range_attainable` wording).
4. Rename the catalog keys and the `relaxes` argument to the plain-word names
   and `mechanism` when the front door is built (code still uses the old
   names).
5. A later JRSS-B bounds analysis would add a `method` argument and a
   `bounds` evidence kind.

Open probmed issues: #84 and [#47](https://github.com/Data-Wise/probmed/issues/47)
(held with I7). Phase 7 and Phase 8 holds below are unchanged.

## Recent closeouts

| Item | Disposition |
| --- | --- |
| [#38](https://github.com/Data-Wise/probmed/issues/38) | Closed after the Gauge and Sobol manuscript fixes and PDF verification in pmed-modern at `d29215f` and `dc8b25b`. |
| [PR #71](https://github.com/Data-Wise/probmed/pull/71) | Merged into `dev` as `bc16bfd`. The vignette and sensitivity help corrections are live and verified from `gh-pages` commit `9d4ba50`. See the [claims audit plan](PLAN-research-workflow-enhancements-2026-10-20.md). |
| [mediationverse compatibility T6](todo-mediationverse-compat.md) | Closed using the saved test evidence. The README records the existing medfit floor and the missing-value guard's release. |

## Next work and holds

Verify a restore of the standalone local research repository before
preparing the public core cleanup. Carry the reviewed core fixes from
[PR #116](https://github.com/Data-Wise/probmed/pull/116) into the candidate
and verify its archive and public surfaces. Keep the CRAN archive frozen
and retain the win-builder and submission holds.

The integration at `786060a` passed a clean install and deterministic checks
on R 4.1.3 and R 4.6.2. Its hosted matrix found a stale Procedure B assertion.
The follow-up `898ffe1` updated the assertion and passed the full matrix on
Ubuntu (release, oldrel-1, devel), macOS (release), and Windows (release).
If release work resumes on a later revision, verify its hosted checks before
opening the release PR.
See the [compatibility plan](plan-mediationverse-compat.md#2026-11-25-v042-integration)
for the dependency versions and local verification scope.

The saved lattice requires at least 9.897% more cutoff room in the same
profile LR family. Blanket widening can pass the saved coverage gates
with clipping, but exceeds the 1% width budget in the limiting cell.
Sharper endpoint bounds exclude all remaining constant-cutoff single
radial bands at N=100 under the saved width budget. Several bands and
cutoffs that vary within a band remain open. [Endpoint replay](../docs/reports/phase8-gaussian-benchmark/radial-band-endpoint-bounds.md)

The first changed-ordering screen also failed: a radial Wald score with a
lower inner cutoff has null rejection at least 0.06046 at `(1.5,0)` under a
deterministic rectangle lower bound. This rejects that rule only; P8-R3
remains open. A target-indexed disk test has a uniform 5% size bound but
inverts to the full `[0,1]` hull; replacing it locally while retaining LR
tests outside preserves the LR endpoints and cannot reduce width.
[Wald counterexample](../docs/reports/phase8-gaussian-benchmark/wald-ordering-counterexample.md),
[disk-test derivation](../docs/reports/phase8-gaussian-benchmark/disk-test-obstruction.md),
[hybrid width bound](../docs/reports/phase8-gaussian-benchmark/hybrid-disk-lr-width-obstruction.md)

A central-disk augmentation reaches 97% origin coverage, with a 2.75% empty-set
probability there, but it makes the inversion empty on that event. The frozen
scoring contract disqualifies empty inversions, so this candidate is stopped.
A wider grid found no counterexample; a compact-region certificate attempt
remains inconclusive at a 5.547% upper bound.
[Central-disk pilot](../docs/reports/phase8-gaussian-benchmark/central-disk-ordering-screen.md)

A bounded local-radius adjustment kept every inversion nonempty and achieved
96.886% origin coverage, but a rational square proves rejection probability
above 5.25% at `mu=(0.56,0.56)`. This candidate also fails. The result is
specific to the tested rule.
[Counterexample](../docs/reports/phase8-gaussian-benchmark/local-radius-cutoff-counterexample.md)

A smaller local disk (`R=0.30`) with an origin-tuned radius remains a
candidate: its interval is nonempty, and the finite deterministic screen
found no undercoverage, but one integration failed and no uniform certificate
exists. [Pilot](../docs/reports/phase8-gaussian-benchmark/small-disk-local-radius-screen.md)

I7 and #47 remain stopped under the I6 decision. Phase 8 remains NO-GO.
Package publishing and pmed submission remain on hold.
