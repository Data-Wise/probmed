"""Exact constants, origin tuning, weak means, and strong-tail inequalities."""
from fractions import Fraction as F
from math import ceil, factorial
import sys

from certify_weak import WEIGHT, bound, density_upper, gaussian_integral_partial_sum


def atan_partial(x, degree):
    return sum((-1)**j * x**(2*j + 1) / (2*j + 1) for j in range(degree + 1))


# Machin's identity and alternating remainders bound the normalizer.
pi_lower = 16 * atan_partial(F(1, 5), 9) - 4 * atan_partial(F(1, 239), 4)
pi_upper = 16 * atan_partial(F(1, 5), 8) - 4 * atan_partial(F(1, 239), 3)
normalizer_lo, normalizer_hi = F('0.39894228'), F('0.39894229')
assert 2 * pi_upper * normalizer_lo**2 < 1 < 2 * pi_lower * normalizer_hi**2
k_lo, k_hi = F('1.95'), F('1.96')
series = gaussian_integral_partial_sum
assert normalizer_hi * series(k_lo, 20) < F('0.475')
assert normalizer_lo * series(k_hi, 21) > F('0.475')

# Integer density weights for the compact certificate use these bounds on exp(.01).
step = F(1, 100)
partial = sum(step**j / factorial(j) for j in range(6))
remainder = step**6 / factorial(6) / (1 - step / 7)
assert F('1.010050167083') < partial < partial + remainder < F('1.010050167085')

if sys.argv[1:] not in ([], ['27']):
    raise SystemExit('usage: certify_local_weak.py [27]')
larger = sys.argv[1:] == ['27']
b = F('0.27') if larger else F('0.21')
origin_increment = F(17 if larger else 11, 400)
inner_lo, inner_hi = (F('0.008377'), F('0.008378')) if larger else (F('0.000628'), F('0.000629'))
product_cap = F('2.75') if larger else F('2.65')
band_lo = 2 * normalizer_lo * (series(b, 7) - series(inner_lo, 8))
band_hi = 2 * normalizer_hi * (series(b, 8) - series(inner_hi, 7))
assert band_hi**2 < origin_increment < band_lo**2
window_mass_cap = 2 * b * normalizer_hi
assert window_mass_cap**2 / F('0.95') < F('0.05')
assert (k_hi + b * F('1.415'))**2 < 2 * product_cap
assert F('1.415')**2 > 2
# Ratio of the adjusted width to the original width inside the square.
if not larger:
    assert window_mass_cap**2 / (F('0.95') - window_mass_cap) < F('0.05')
    assert (2 * inner_hi * F('1.415') * b + inner_hi**2) / k_lo**2 < F('0.0001')

# Strong-path rectangle and density comparison at u = 20. The margins
# grow with u. Products are between zero and product_cap here.
u = F(20)
assert product_cap / u < F('4.1')
assert product_cap / F('4.1') < F('1.7')
assert F('1.8') < k_lo and u - F('1.8') > k_hi
assert (u - F('1.3'))**2 > (u - F('1.7'))**2 + F('4.2')**2 - k_lo**2
assert F('4.1') - product_cap / F('1.3') > k_hi
exponent = ((u - b)**2 - (u - F('1.7'))**2 - F('4.2')**2) / 2
assert exponent > 0
assert 1 + exponent + (exponent**2 / 2 if larger else 0) > (2 * b)**2 / F('0.01')


def window_upper(mu):
    """Upper integer numerator on scale WEIGHT for P_mu(|X| <= b)."""
    window = int(100 * b)
    return ceil(WEIGHT / F(100) * sum(
        density_upper(F(max(mu - j - 1, j - mu, 0), 100)) for j in range(-window, window)
    ))


def rectangle_rejection_upper(u, v):
    """Bound original rejection using the upper means of one weak box."""
    upper_u, upper_v = F(u + 10, 100), F(v + 10, 100)
    assert (1 + upper_u)**2 + (1 + upper_v)**2 < k_lo**2
    threshold = k_lo - upper_u * upper_v
    tail_bound = F(1)
    for mu in (upper_u, upper_v):
        assert threshold > mu
        tail_bound *= 1 - normalizer_lo * (series(threshold - mu, 21) + series(threshold + mu, 21))
    return ceil(tail_bound * WEIGHT**2)


if __name__ == "__main__":
    corners = [(u, v) for u in range(0, 150, 10) for v in range(0, u + 10, 10)
               if u*u + v*v <= 20000]
    masses = {u: window_upper(u) for u in range(0, 150, 10)}
    original = {corner: bound(*corner) for corner in corners}
    baseline = max(original.values())
    adjusted = 0
    refined = 0
    for u, v in corners:
        loss = masses[u] * masses[v]
        rejection = original[u, v] + loss
        if larger and rejection * 20 >= WEIGHT**2:
            rejection = rectangle_rejection_upper(u, v) + loss
            refined += 1
        adjusted = max(adjusted, rejection)
    assert len(corners) == 92 and baseline == 264990180241388
    assert adjusted * 20 < WEIGHT**2
    if larger:
        assert refined == 7
        print(f"Weak boxes with rectangle bound: {refined}")
    else:
        assert adjusted == 372339051399263
    print(f"Weak boxes: {len(corners)}, worst rejection bound: {adjusted}/{WEIGHT**2}")
    print("Exact constants, origin tuning, axes, large products, and tail bounds passed.")
