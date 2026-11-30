#!/usr/bin/env python3
"""Exact-grid lower bound for a one-sided signed-LR Gaussian test.

No random draws, fits, or saved simulation rows are used. Each retained square
is proved to lie in {xy < 5, dist((x,y), H_5) > Phi^{-1}(.95)}. A rational
Sturm calculation certifies the distance condition at each square center; the
1-Lipschitz property of distance extends it to the whole square.
"""

from decimal import Decimal, localcontext, ROUND_FLOOR
from fractions import Fraction as Q


def trim(poly):
    poly = list(poly)
    while len(poly) > 1 and poly[-1] == 0:
        poly.pop()
    return poly


def derivative(poly):
    return trim([Q(i) * poly[i] for i in range(1, len(poly))] or [Q(0)])


def remainder(dividend, divisor):
    work, divisor = trim(dividend[:]), trim(divisor[:])
    while len(work) >= len(divisor) and any(work):
        shift = len(work) - len(divisor)
        factor = work[-1] / divisor[-1]
        for i, value in enumerate(divisor):
            work[i + shift] -= factor * value
        work = trim(work)
    return work


def variations(signs):
    signs = [sign for sign in signs if sign]
    return sum(left != right for left, right in zip(signs, signs[1:]))


def sign_at_infinity(poly, negative):
    sign = 1 if poly[-1] > 0 else -1
    if negative and (len(poly) - 1) % 2:
        sign = -sign
    return sign


def has_no_real_roots(poly):
    sturm = [trim(poly), derivative(poly)]
    while len(sturm[-1]) > 1:
        next_poly = trim([-value for value in remainder(sturm[-2], sturm[-1])])
        if not any(next_poly):
            break
        sturm.append(next_poly)
    left = variations([sign_at_infinity(poly, True) for poly in sturm])
    right = variations([sign_at_infinity(poly, False) for poly in sturm])
    return left == right


def as_decimal(value):
    return Decimal(value.numerator) / Decimal(value.denominator)


def main():
    theta = Q(5)
    cutoff = Q(1663, 1000)
    width = Q(1, 40)
    half = width / 2
    mu_lo, mu_hi = Q(22360679, 10_000_000), Q(22360680, 10_000_000)
    assert mu_lo * mu_lo < theta < mu_hi * mu_hi

    tested = certified = 0
    with localcontext() as context:
        context.prec = 80
        # 3.141593 is an upper bound for pi; Decimal.exp is correctly rounded.
        pi_upper = Decimal("3.141593")
        area = Decimal(1) / Decimal(1600)
        probability_lower = Decimal(0)

        # Exact 1/40 grid covering [-1.5, 3.5] x [-0.5, 4].
        for ix in range(200):
            x0 = Q(-3, 2) + ix * width
            for iy in range(180):
                y0 = Q(-1, 2) + iy * width
                corners = ((x0, y0), (x0 + width, y0),
                           (x0, y0 + width), (x0 + width, y0 + width))
                if max(x * y for x, y in corners) >= theta:
                    continue

                tested += 1
                x, y = x0 + half, y0 + half
                # For s != 0, this is s^2 times
                # ||(x,y) - (s,theta/s)||^2 - cutoff^2.
                # No real roots and value 25 at s=0 imply strict positivity.
                distance_poly = trim([
                    theta * theta,
                    -2 * theta * y,
                    x * x + y * y - cutoff * cutoff,
                    -2 * x,
                    Q(1),
                ])
                if not has_no_real_roots(distance_poly):
                    continue
                certified += 1

                # Upper-bound the squared distance from every point in the
                # square to mean (sqrt(5), sqrt(5)); then lower-bound density.
                squared_distance_upper = max(
                    max(abs(a - mu_lo), abs(a - mu_hi)) ** 2
                    + max(abs(b - mu_lo), abs(b - mu_hi)) ** 2
                    for a, b in corners
                )
                exponent = -as_decimal(squared_distance_upper) / 2
                density_lower = (exponent.exp() / (2 * pi_upper)) * (
                    Decimal(1) - Decimal("1e-70")
                )
                probability_lower += area * density_lower

    reported = probability_lower.quantize(
        Decimal("0.000000000001"), rounding=ROUND_FLOOR
    )
    assert tested == 29738
    assert certified == 16852
    assert reported > Decimal("0.05")
    print("candidate squares tested:", tested)
    print("certified distance squares:", certified)
    print("Gaussian rejection-probability lower bound:", reported)


if __name__ == "__main__":
    main()
