"""Compact-region certificate attempt for the central-disk LR augmentation."""
from certify_weak import BINS, END, STEP, TAIL_WEIGHT, all_accepted

# The actual disk radius is 0.2361576. Use radius 0.24 as an outward
# rational enclosure (in hundredths) when marking possibly rejected bins.
DISK_RADIUS = 24


def interval_gap_to_zero(lo, hi):
    if lo <= 0 <= hi:
        return 0
    return min(abs(lo), abs(hi))


def intersects_central_disk(z1, z2, u, v):
    xlo, xhi = u + z1, u + z1 + STEP
    ylo, yhi = v + z2, v + z2 + STEP
    dx = interval_gap_to_zero(xlo, xhi)
    dy = interval_gap_to_zero(ylo, yhi)
    return dx * dx + dy * dy <= DISK_RADIUS * DISK_RADIUS


def bound(u, v):
    """Upper-bound union rejection over a full parameter box."""
    return TAIL_WEIGHT + sum(
        w1 * w2
        for z1, w1 in BINS
        for z2, w2 in BINS
        if intersects_central_disk(z1, z2, u, v)
        or not all_accepted(z1, z2, u, v)
    )


if __name__ == "__main__":
    corners = [
        (u, v)
        for u in range(0, 150, STEP)
        for v in range(0, u + STEP, STEP)
        if u * u + v * v <= 2 * 100**2
    ]
    upper, corner = max((bound(*point), point) for point in corners)
    print(f"Parameter boxes checked: {len(corners)}")
    print(f"Gaussian bins per axis: {len(BINS)}")
    print(f"Outward disk radius: {DISK_RADIUS}/100")
    print(f"Upper bound numerator: {upper}, denominator: {10**16}")
    print(f"Largest compact-region rejection bound: {upper / 10**16:.12f}")
    print(f"Lower parameter corner: {tuple(x / 100 for x in corner)}")
    print(f"Tail allowance: {TAIL_WEIGHT / 10**16:.12g}")
    print(f"Certifies rejection <= 0.05: {upper * 20 < 10**16}")
