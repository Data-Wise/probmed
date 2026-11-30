// Exact rectangle certificate for the adjusted Gaussian product interval.
// Coordinates are in hundredths and density weights in trillionths.
#include <algorithm>
#include <cassert>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <string_view>
#include <utility>
#include <vector>

using Integer = std::int64_t;
using Mass = __int128_t;

struct Interval {
    Integer lo;
    Integer hi;
};

constexpr Integer radius_lo = 195;
constexpr Integer radius_hi = 196;
constexpr Integer scale = 1000000000000LL;
constexpr Integer exp_step_lo = 1010050167083LL;
constexpr Integer exp_step_hi = 1010050167085LL;
constexpr Integer cap = 10000 * scale;

Integer square(Integer x) { return x * x; }

Integer gap(Interval x, Interval y) {
    return std::max({Integer{0}, x.lo - y.hi, y.lo - x.hi});
}

Integer span(Interval x, Interval y) {
    return std::max(x.hi - y.lo, y.hi - x.lo);
}

Integer floor_root(Integer x) {
    Integer root = static_cast<Integer>(std::sqrt(static_cast<double>(x)));
    while (square(root) > x) --root;
    while (square(root + 1) <= x) ++root;
    return root;
}

Integer ceil_root(Integer x) {
    Integer root = floor_root(x);
    return root + (square(root) < x);
}

struct ExponentialBounds {
    std::vector<Integer> positive_lower{scale};
    std::vector<Integer> negative_lower{scale};
    std::vector<Integer> negative_upper{scale};

    ExponentialBounds() {
        while (positive_lower.back() < cap) {
            Mass next = static_cast<Mass>(positive_lower.back()) * exp_step_lo / scale;
            positive_lower.push_back(std::min<Mass>(cap, next));
        }
        while (negative_lower.back() > 0) {
            negative_lower.push_back(static_cast<Mass>(negative_lower.back()) * scale / exp_step_hi);
            Mass numerator = static_cast<Mass>(negative_upper.back()) * scale;
            negative_upper.push_back((numerator + exp_step_lo - 1) / exp_step_lo);
        }
    }

    // For integer Delta, bound exp(Delta / 20000) with exp(0.01)^m.
    Integer lower(Integer delta) const {
        if (delta >= 0) {
            return positive_lower[std::min<Integer>(delta / 200, positive_lower.size() - 1)];
        }
        Integer index = (-delta + 199) / 200;
        return index < static_cast<Integer>(negative_lower.size()) ? negative_lower[index] : 0;
    }

    Integer upper_nonpositive(Integer delta) const {
        assert(delta <= 0);
        return negative_upper[std::min<Integer>(-delta / 200, negative_upper.size() - 1)];
    }
};

// On the left of (u,v), a decreases and b increases with chord length.
// At coordinates a and b, respectively, squared chord lengths are
// (u-a)^2(1+(v/a)^2) and (b-v)^2(1+(u/b)^2).
Interval left_a(Integer u, Integer v, Integer length) {
    if (length == 0) return {u, u};
    Integer lo = 0, hi = u;
    while (hi - lo > 1) {
        Integer a = (lo + hi) / 2;
        if (square(u - a) * (square(a) + square(v)) > square(length * a)) lo = a;
        else hi = a;
    }
    return {lo, hi};
}

Interval left_b(Integer u, Integer v, Integer length) {
    Integer lo = v, hi = v + length;
    while (hi - lo > 1) {
        Integer b = (lo + hi) / 2;
        if (square(b - v) * (square(b) + square(u)) < square(length * b)) lo = b;
        else hi = b;
    }
    return {lo, hi};
}

struct ChordBounds {
    Interval a;
    Interval b;
};

ChordBounds left_chord(Interval u, Interval v, Integer length) {
    // The a coordinate increases in both means. The b coordinate
    // decreases in u and increases in v. Include axis limits by continuity.
    return {{left_a(u.lo, v.lo, length).lo, left_a(u.hi, v.hi, length).hi},
            {left_b(u.hi, v.lo, length).lo, left_b(u.lo, v.hi, length).hi}};
}

bool within_tube(Interval x, Interval y, Interval target) {
    for (Integer a : {(x.lo + x.hi) / 2, x.lo, x.hi,
                      Integer{15}, Integer{30}, Integer{60}, Integer{90},
                      Integer{120}, Integer{150}, Integer{180}, Integer{210}, Integer{240},
                      Integer{-15}, Integer{-30}, Integer{-60}, Integer{-90},
                      Integer{-120}, Integer{-150}, Integer{-180}, Integer{-210}, Integer{-240}}) {
        if (!a) continue;
        Integer dx = span(x, {a, a});
        Interval projected{std::min(a * y.lo, a * y.hi), std::max(a * y.lo, a * y.hi)};
        Integer dy_scaled = span(projected, target);
        if (square(dx * a) + square(dy_scaled) <= square(radius_lo * a)) return true;
    }
    return false;
}

bool extra_acceptance(Interval x, Interval y, Interval u, Interval v, Interval target,
                      const std::vector<ChordBounds>& left,
                      const std::vector<ChordBounds>& right_swapped) {
    Integer r_lo_sq = square(gap(x, u)) + square(gap(y, v));
    if (r_lo_sq <= square(radius_hi)) return false;
    Integer r_hi_sq = square(span(x, u)) + square(span(y, v));
    Integer lo = floor_root(r_lo_sq - square(radius_hi));
    Integer hi = ceil_root(r_hi_sq - square(radius_lo));
    auto outside = [lo, hi](Interval first, Interval second,
                            const std::vector<ChordBounds>& chord) {
        Interval a{chord[hi].a.lo, chord[lo].a.hi};
        Interval b{chord[lo].b.lo, chord[hi].b.hi};
        return square(gap(first, a)) + square(gap(second, b)) > square(radius_hi);
    };
    return outside(x, y, left) && outside(y, x, right_swapped) &&
           (within_tube(x, y, target) || within_tube(y, x, target));
}

Mass loss_upper(Interval u, Interval v, Interval target, const ExponentialBounds& exp,
                Integer window, bool sign_truncation) {
    Integer u_ref_sq = square(gap(u, {-window, window}));
    Integer v_ref_sq = square(gap(v, {-window, window}));
    Mass loss = 0;
    for (Integer i = -window; i < window; ++i) {
        Interval x{i, i + 1};
        Integer wx = exp.upper_nonpositive(u_ref_sq - square(gap(x, u)));
        for (Integer j = -window; j < window; ++j) {
            Interval y{j, j + 1};
            Integer x_max = span(x, {0, 0});
            Integer y_max = span(y, {0, 0});
            bool same_sign = (x.lo >= 0 && y.lo >= 0) || (x.hi <= 0 && y.hi <= 0);
            // Same-sign truncation keeps every positive target at or above
            // the largest observed product in this rectangle.
            if (sign_truncation && same_sign && target.lo >= x_max * y_max) continue;
            Integer norm_sq = square(x_max) + square(y_max);
            Integer difference = 2 * target.lo - square(radius_hi) - norm_sq;
            if (difference > 0 && square(difference) > 4 * square(radius_hi) * norm_sq) continue;
            Integer wy = exp.upper_nonpositive(v_ref_sq - square(gap(y, v)));
            loss += static_cast<Mass>(wx) * wy;
        }
    }
    return loss;
}

bool certify(Interval u, Interval v, const ExponentialBounds& exp,
             Integer window, bool sign_truncation) {
    Interval target{u.lo * v.lo, u.hi * v.hi};
    Mass loss = loss_upper(u, v, target, exp, window, sign_truncation);
    if (loss == 0) return true;

    std::vector<ChordBounds> left, right_swapped;
    Integer max_length = ceil_root(square(u.hi + 500) + square(v.hi + 600));
    for (Integer length = 0; length <= max_length; ++length) {
        left.push_back(left_chord(u, v, length));
        right_swapped.push_back(left_chord(v, u, length));
    }

    Integer u_ref_sq = square(gap(u, {-window, window}));
    Integer v_ref_sq = square(gap(v, {-window, window}));
    Mass gain = 0;
    for (Integer i = -500; i < 500; i += 5) {
        Interval x{i, i + 5};
        Integer wx = exp.lower(u_ref_sq - square(span(x, u)));
        if (!wx) continue;
        for (Integer j = -600; j < 600; j += 5) {
            Interval y{j, j + 5};
            if (!gap(x, {-window, window}) && !gap(y, {-window, window})) continue;
            Integer wy = exp.lower(v_ref_sq - square(span(y, v)));
            if (wy && extra_acceptance(x, y, u, v, target, left, right_swapped)) {
                gain += 25 * static_cast<Mass>(wx) * wy;
                if (gain >= loss) return true;
            }
        }
    }
    return false;
}

int main(int argc, char** argv) {
    if (argc > 2 || (argc == 2 && std::string_view(argv[1]) != "27")) return 2;
    bool sign_truncation = argc == 2;
    Integer window = sign_truncation ? 27 : 21;
    Integer max_target = sign_truncation ? 27500 : 26500;
    ExponentialBounds exp;
    int count = 0;
    int unresolved = 0;
    int refined = 0;
    for (Integer u = 0; u < 2000; u += 10) {
        for (Integer v = 0; v <= u && u * v <= max_target; v += 10) {
            if (square(u + 10) + square(v + 10) <= 20000) continue;
            ++count;
            if (certify({u, u + 10}, {v, v + 10}, exp, window, sign_truncation)) continue;
            bool good = false;
            if (sign_truncation) {
                ++refined;
                good = true;
                for (Integer a = u; a < u + 10; a += 5) {
                    for (Integer b = v; b < v + 10; b += 5) {
                        good &= certify({a, a + 5}, {b, b + 5}, exp, window, sign_truncation);
                    }
                }
            }
            if (!good) {
                ++unresolved;
                std::cout << "Unresolved box lower corner (hundredths): " << u << ' ' << v << '\n';
            }
        }
    }
    std::cout << "Compact boxes: " << count << ", unresolved: " << unresolved << '\n';
    if (sign_truncation) std::cout << "Refined parent boxes: " << refined << '\n';
    return count == (sign_truncation ? 850 : 827) && unresolved == 0 ? 0 : 1;
}
