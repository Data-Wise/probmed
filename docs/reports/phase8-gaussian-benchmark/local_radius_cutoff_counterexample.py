"""Exact rational checks for the local-radius Gaussian size counterexample."""
from fractions import Fraction as F

outer = F(52, 100)
inner = F(20, 100)
mean = F(56, 100)
theta = mean * mean
halfwidth = F(35, 100)
norm_bound = F(1415, 1000) * halfwidth  # sqrt(2) < 1.415
product_gap = theta - halfwidth**2
product_change = inner * norm_bound + inner**2 / 2

assert norm_bound < outer
assert product_gap - product_change > F(72, 1000)

# From 1/sqrt(2*pi) > 0.398 and exp(-t^2/2) >= 1-t^2/2.
lo, hi = F(21, 100), F(91, 100)
q_lower = F(398, 1000) * ((hi - lo) - (hi**3 - lo**3) / 6)
size_lower = q_lower**2
assert q_lower > F(229, 1000)
assert size_lower > F(1, 20)

print(f"theta={theta}; mean=({mean},{mean})")
print(f"norm bound={norm_bound}; local radius={inner}; outer radius={outer}")
print(f"product gap after perturbation > {product_gap-product_change}")
print(f"q lower bound={float(q_lower):.12f}")
print(f"rejection probability lower bound={float(size_lower):.12f}")
