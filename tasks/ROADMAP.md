# probmed roadmap

**Reviewed 2026-11-25.** This roadmap records the package's current priorities.
[.STATUS](../.STATUS) owns the current state, and the [task checklist](todo.md)
links to the acceptance rules and evidence for each phase.

## Current position

- **Package.** `dev` integrates through `main` for releases. Version
  [0.4.1](https://github.com/Data-Wise/probmed/releases/tag/v0.4.1) is the
  latest GitHub release. The integrated 0.4.2 candidate (`898ffe1` on `dev`)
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

## Recent closeouts

| Item | Disposition |
| --- | --- |
| [#38](https://github.com/Data-Wise/probmed/issues/38) | Closed after the Gauge and Sobol manuscript fixes and PDF verification in pmed-modern at `d29215f` and `dc8b25b`. |
| [PR #71](https://github.com/Data-Wise/probmed/pull/71) | Merged into `dev` as `bc16bfd`. The vignette and sensitivity help corrections are live and verified from `gh-pages` commit `9d4ba50`. See the [claims audit plan](PLAN-research-workflow-enhancements-2026-10-20.md). |
| [mediationverse compatibility T6](todo-mediationverse-compat.md) | Closed using the saved test evidence. The README records the existing medfit floor and the missing-value guard's release. |

## Next work and holds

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

I7 and #47 remain stopped under the I6 decision. Phase 8 remains NO-GO.
Package publishing and pmed submission remain on hold.
