# Counterexample to a radial Wald ordering

**Result:** this candidate lowers origin coverage enough to meet the 97%
ceiling, but violates the uniform 5% size condition on the null axis. It is
rejected as a Phase 8 candidate. This does not rule out other orderings.

## Candidate

In the ideal experiment, let `(X,Y) ~ N_2((u,v), I)` and test the product
target `theta = uv`. Consider the non-profile score

$$S_\theta(x,y)=\frac{|xy-\theta|}{\sqrt{x^2+y^2}},$$

with any value assigned at `(x,y)=(0,0)`, a probability-zero observation.
Use cutoff `c(r)=0.95` for `r=sqrt(x^2+y^2) <= 2.5` and
`c(r)=sqrt(chi^2_{1,.95})=1.959963984540054` otherwise. Inverting gives the
connected, nonempty interval

$$[xy-c(r)r,\;xy+c(r)r].$$

At the null target `theta=0`, the rejection event in the inner disk is
`|xy|/sqrt(x^2+y^2) > 0.95`. The lower cutoff is intended to reduce origin
coverage; the outer cutoff matches the usual one-sided normal limit along a
strong path.

## Deterministic counterexample

An exact rational grid partitions `[-2.5,2.5]^2` into disjoint squares of
side `1/200`. The calculation retains only squares wholly inside the disk and
wholly inside the rejection set. For each retained square it adds its area
times the minimum Gaussian density on that square. The geometric predicates
use integer arithmetic; density exponentials and sums are rounded downward,
and `pi` is bounded above. The result is therefore a lower bound, not a grid
estimate of the whole rejection probability.

| Null mean `(u,v)` | Retained squares | Rejection probability lower bound |
|---|---:|---:|
| `(0,0)` | 104,824 | 0.0333918289221 |
| `(1.5,0)` | 104,824 | 0.0604612527416 |

Both means lie on `H_0={uv=0}`. At the origin, the lower bound alone implies
coverage at most `0.966609`, below the required 97% ceiling. But at
`(1.5,0)`, size is at least `0.060461`, above 0.05. Thus the proposed test
does not provide 95% uniform coverage, despite having a connected inversion
and the intended origin rejection. This single counterexample is sufficient
to reject this cutoff rule.

Reproduce with:

```sh
python3 docs/reports/phase8-gaussian-benchmark/wald-ordering-counterexample.py
```

The script uses only Python's standard library and no random numbers, fits,
or saved simulation rows. The result is confined to this specific score and
cutoff. No probability-scale width calculation or signed saved-data replay
was done. In particular, it is not a proof that every non-LR ordering fails.
The frozen T5 archive still lacks the signed path summaries needed to score
this candidate empirically. The [run output](wald-ordering-run.txt) and
[validated computation manifest](wald-ordering-manifest.json) record
provenance for the deterministic bound.

**Disposition:** continue P8-R3 with a different test family; Phase 8 remains
NO-GO. I7, package release, and pmed submission remain on hold.
