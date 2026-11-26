# Gaussian benchmark for the Phase 8 interval

Archived 2026-11-25 from the reviewed `probmed-chi1.apqI1p` scratch
directory. The proof and the two certificate sources are byte-identical
to the reviewed versions. The certificate covers a continuum of means
by bounding each parameter box.

- [Sharp 95% calibration proof](proof.md) for the independent Gaussian
  shift experiment with known unit variances.
- [Fitted-model result](fitted-model.md) for the exact Gaussian profile
  LR on bounded local path regions.
- [Radial rejection pilot](test-family.md) for every Gaussian product
  target, with a deterministic check and bounds on the cost of meeting
  the ideal-origin coverage target.
- [Local disk adjustments](local-adjustment.md) with the half-standard-error
  counterexample and the exact 0.21-standard-error coverage certificate.
- [Wider one-sided truncation](larger-adjustment.md) with the 0.27-square
  certificate, frozen origin replay, and obstruction to shrinking alone.
- [Saved-data feasibility](saved-widening-feasibility.md) for the coverage
  gates and paired-width reconstruction before designing a widening rule.
- [Frozen widening design](frozen-widening-design.md) with the cutoff,
  endpoint representation, and numerical requirements for one saved replay.
- [Frozen widening screen](frozen-widening-screen.md) with the saved
  coverage results and stopping decision.
- [Blanket widening width bound](blanket-widening-width.md) for the
  cutoff required by saved coverage.
- [Single-band width bound](radial-band-width.md) for a constant cutoff
  on a bounded interval of fitted radii.
- [Endpoint replay](radial-band-endpoint-bounds.md) closing the
  remaining constant-cutoff single-band cases.

## Reproduce the certificate

Run from this directory. The Python script uses the standard library,
and the C++ check requires a C++17 compiler.

```sh
python3 -B certify_weak.py
work=$(mktemp -d)
c++ -O2 -std=c++17 verify_corners.cpp -o "$work/verify_corners"
python3 -B - <<'PY' > "$work/bins.txt"
from certify_weak import BINS, SHIFTS, TAIL_WEIGHT

print(len(BINS), len(SHIFTS), TAIL_WEIGHT)
for lower, weight in BINS:
    print(lower, weight)
for first, second in SHIFTS:
    print(first, second)
PY
"$work/verify_corners" < "$work/bins.txt"
```

Both implementations give 92 parameter boxes and largest numerator
`264990180241388` on scale `10^16`. The resulting rejection upper bound
is `0.0264990180241388` in the certified region. The C++ check enumerates
all 16 vertices directly using the exact bin weights. The geometric
argument in the proof covers the remaining parameter region.

Phase 8 remains NO-GO. T5 is closed. The existing χ²₁ interval and the
`near_double_null` diagnostic remain in use. The result is a research
benchmark. Novelty review and verification of numerical inversion are
separate tasks.
