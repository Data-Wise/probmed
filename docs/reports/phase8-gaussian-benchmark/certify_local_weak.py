"""Exact constants, origin tuning, weak means, and strong-tail inequalities."""
from fractions import Fraction as F
from math import ceil, factorial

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

b = F('0.21')
origin_increment = F(11, 400)
inner_lo, inner_hi = F('0.000628'), F('0.000629')
band_lo = 2 * normalizer_lo * (series(b, 7) - series(inner_lo, 8))
band_hi = 2 * normalizer_hi * (series(b, 8) - series(inner_hi, 7))
assert band_hi**2 < origin_increment < band_lo**2
window_mass_cap = 2 * b * normalizer_hi
assert window_mass_cap**2 / (F('0.95') - window_mass_cap) < F('0.05')
assert (k_hi + b * F('1.415'))**2 < 2 * F('2.65')
assert F('1.415')**2 > 2
# Ratio of the adjusted width to the original width inside the square.
assert (2 * inner_hi * F('1.415') * b + inner_hi**2) / k_lo**2 < F('0.0001')

# Strong-path rectangle and density comparison at u = 20. The margins
# grow with u. Products are between zero and 2.65 in this part of the proof.
u = F(20)
assert F('2.65') / u < F('4.1')
assert F('2.65') / F('4.1') < F('1.7')
assert F('1.8') < k_lo and u - F('1.8') > k_hi
assert (u - F('1.3'))**2 > (u - F('1.7'))**2 + F('4.2')**2 - k_lo**2
assert F('4.1') - F('2.65') / F('1.3') > k_hi
exponent = ((u - b)**2 - (u - F('1.7'))**2 - F('4.2')**2) / 2
assert 1 + exponent > (2 * b)**2 / F('0.01')


def window_upper(mu):
    """Upper integer numerator on scale WEIGHT for P_mu(|X| <= .21)."""
    return ceil(WEIGHT / F(100) * sum(
        density_upper(F(max(mu - j - 1, j - mu, 0), 100)) for j in range(-21, 21)
    ))


if __name__ == "__main__":
    corners = [(u, v) for u in range(0, 150, 10) for v in range(0, u + 10, 10)
               if u*u + v*v <= 20000]
    masses = {u: window_upper(u) for u in range(0, 150, 10)}
    bounds = [(bound(u, v), masses[u] * masses[v]) for u, v in corners]
    baseline = max(original for original, _ in bounds)
    adjusted = max(original + increment for original, increment in bounds)
    assert len(corners) == 92 and baseline == 264990180241388
    assert adjusted == 372339051399263 and adjusted * 20 < WEIGHT**2
    print(f"Weak boxes: {len(corners)}, worst rejection bound: {adjusted}/{WEIGHT**2}")
    print("Exact constants, origin tuning, axes, large products, and tail bounds passed.")
