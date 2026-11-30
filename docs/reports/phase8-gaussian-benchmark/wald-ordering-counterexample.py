#!/usr/bin/env python3
"""Downward-rounded rectangle bounds for one ideal-Gaussian P8 candidate.

Pure deterministic calculation; no random numbers, fitted models, or saved
simulation rows are used. Run from any directory with Python 3:

    python3 docs/reports/phase8-gaussian-benchmark/wald-ordering-counterexample.py
"""
from decimal import Decimal, ROUND_FLOOR, localcontext


GRID = 200  # coordinates are integer multiples of 1 / GRID
RADIUS = 500  # observed radius cutoff is 2.5
CUTOFF_NUM = 19  # local score cutoff is 19 / 20 = 0.95


def max_sq(i):
    return max(i * i, (i + 1) * (i + 1))


def min_abs(i):
    return min(abs(i), abs(i + 1))


def main():
    # Decimal.exp is correctly rounded; next_minus makes every exponential
    # a lower bound. FLOOR is used for subsequent positive arithmetic.
    with localcontext() as ctx:
        ctx.prec = 60
        ctx.rounding = ROUND_FLOOR
        pi_upper = Decimal("3.141592653589793238462643383279503")
        cell_area = Decimal(1) / Decimal(GRID * GRID)
        density_scale = cell_area / (Decimal(2) * pi_upper)
        exp_cache = {}

        def exp_lower(numerator):
            # exp(-d^2 / 2), where d^2 has denominator GRID^2.
            key = numerator
            if key not in exp_cache:
                x = -Decimal(numerator) / Decimal(2 * GRID * GRID)
                exp_cache[key] = Decimal(x).exp().next_minus(ctx)
            return exp_cache[key]

        origin_sum = Decimal(0)
        axis_sum = Decimal(0)
        cells = 0
        axis_mean = 3 * GRID // 2  # mean (1.5, 0)

        for i in range(-RADIUS, RADIUS):
            ax = min_abs(i)
            x_radius_sq = max_sq(i)
            x_axis_sq = max((i - axis_mean) ** 2, (i + 1 - axis_mean) ** 2)
            for j in range(-RADIUS, RADIUS):
                ay = min_abs(j)
                y_sq = max_sq(j)
                # Every point in the rectangle lies in r <= 2.5.
                if x_radius_sq + y_sq > RADIUS * RADIUS:
                    continue
                # The minimum of |xy| / hypot(x,y) on the rectangle exceeds
                # 0.95 exactly when this integer inequality holds.
                if ax == 0 or ay == 0 or 400 * ax * ax * ay * ay <= CUTOFF_NUM**2 * GRID**2 * (ax * ax + ay * ay):
                    continue
                cells += 1
                origin_sum += density_scale * exp_lower(x_radius_sq + y_sq)
                axis_sum += density_scale * exp_lower(x_axis_sq + y_sq)

        print(f"grid: {GRID} subdivisions per unit; qualifying rectangles: {cells}")
        print(f"origin N((0,0), I): rejection probability >= {origin_sum}")
        print(f"axis N((1.5,0), I): rejection probability >= {axis_sum}")
        print("Both bounds use disjoint rectangles wholly inside the rejection region.")


if __name__ == "__main__":
    main()
