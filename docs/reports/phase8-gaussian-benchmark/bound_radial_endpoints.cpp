// Directed interval arithmetic for the saved N=100 endpoint check.
#include <algorithm>
#include <array>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>
#include <mpfr.h>

struct Interval {
    double lo;
    double hi;
    explicit Interval(double point) : lo(point), hi(point) {}
    Interval(double lower, double upper) : lo(lower), hi(upper) {}
};

class Directed {
    mpfr_t lhs, rhs, value;

public:
    Directed() { mpfr_inits2(53, lhs, rhs, value, (mpfr_ptr) nullptr); }
    ~Directed() { mpfr_clears(lhs, rhs, value, (mpfr_ptr) nullptr); }

    double binary(int (*op)(mpfr_ptr, mpfr_srcptr, mpfr_srcptr, mpfr_rnd_t),
                  double a, double b, mpfr_rnd_t direction) {
        mpfr_set_d(lhs, a, MPFR_RNDN);
        mpfr_set_d(rhs, b, MPFR_RNDN);
        op(value, lhs, rhs, direction);
        return mpfr_get_d(value, direction);
    }

    double unary(int (*op)(mpfr_ptr, mpfr_srcptr, mpfr_rnd_t),
                 double a, mpfr_rnd_t direction) {
        mpfr_set_d(lhs, a, MPFR_RNDN);
        op(value, lhs, direction);
        return mpfr_get_d(value, direction);
    }

    double decimal(const std::string& text, mpfr_rnd_t direction) {
        if (mpfr_set_str(value, text.c_str(), 10, direction) != 0 || !mpfr_number_p(value)) {
            throw std::runtime_error("invalid input: " + text);
        }
        return mpfr_get_d(value, direction);
    }
} directed;

Interval decimal(const std::string& text) {
    return {directed.decimal(text, MPFR_RNDD), directed.decimal(text, MPFR_RNDU)};
}

Interval operator+(Interval a, Interval b) {
    return {directed.binary(mpfr_add, a.lo, b.lo, MPFR_RNDD),
            directed.binary(mpfr_add, a.hi, b.hi, MPFR_RNDU)};
}

Interval operator-(Interval a, Interval b) {
    return {directed.binary(mpfr_sub, a.lo, b.hi, MPFR_RNDD),
            directed.binary(mpfr_sub, a.hi, b.lo, MPFR_RNDU)};
}

Interval operator-(Interval a) { return {-a.hi, -a.lo}; }

Interval operator*(Interval a, Interval b) {
    if (a.lo >= 0 && b.lo >= 0) {
        return {directed.binary(mpfr_mul, a.lo, b.lo, MPFR_RNDD),
                directed.binary(mpfr_mul, a.hi, b.hi, MPFR_RNDU)};
    }
    double lo = directed.binary(mpfr_mul, a.lo, b.lo, MPFR_RNDD);
    double hi = directed.binary(mpfr_mul, a.lo, b.lo, MPFR_RNDU);
    for (double x : {a.lo, a.hi}) {
        for (double y : {b.lo, b.hi}) {
            lo = std::min(lo, directed.binary(mpfr_mul, x, y, MPFR_RNDD));
            hi = std::max(hi, directed.binary(mpfr_mul, x, y, MPFR_RNDU));
        }
    }
    return {lo, hi};
}

Interval operator/(Interval a, Interval b) {
    if (!(b.lo > 0)) throw std::runtime_error("denominator is not positive");
    if (a.lo >= 0) {
        return {directed.binary(mpfr_div, a.lo, b.hi, MPFR_RNDD),
                directed.binary(mpfr_div, a.hi, b.lo, MPFR_RNDU)};
    }
    return a * Interval(directed.binary(mpfr_div, 1, b.hi, MPFR_RNDD),
                        directed.binary(mpfr_div, 1, b.lo, MPFR_RNDU));
}

Interval square(Interval a) {
    if (a.hi <= 0) return (-a) * (-a);
    if (a.lo >= 0) return a * a;
    const Interval magnitude(std::max(-a.lo, a.hi));
    return {0, (magnitude * magnitude).hi};
}

Interval increasing(int (*op)(mpfr_ptr, mpfr_srcptr, mpfr_rnd_t), Interval a) {
    return {directed.unary(op, a.lo, MPFR_RNDD), directed.unary(op, a.hi, MPFR_RNDU)};
}

Interval root(Interval a) {
    if (!(a.lo >= 0)) throw std::runtime_error("square root of a negative bound");
    return increasing(mpfr_sqrt, a);
}

const Interval n(100), one(1), two(2);

Interval f(Interval r) { return increasing(mpfr_log, r) + one / r - one; }

Interval target(Interval u, Interval v, Interval rm, Interval ry) {
    return u * v / root(two * (n * ry + square(v) * rm));
}

Interval cdf(Interval z) {
    const Interval argument = -z / root(two);
    return Interval(directed.unary(mpfr_erfc, argument.hi, MPFR_RNDD),
                    directed.unary(mpfr_erfc, argument.lo, MPFR_RNDU)) / two;
}

Interval read_interval() {
    std::string text;
    if (!(std::cin >> text)) throw std::runtime_error("incomplete input row");
    return decimal(text);
}

Interval witness(Interval x, Interval y, double cutoff_lower) {
    Interval rm = read_interval();
    Interval ry = read_interval();
    Interval du = read_interval();
    Interval dv = read_interval();
    const Interval loss = n * (f(rm) + f(ry)) + square(du) / rm + square(dv) / ry;
    if (!(loss.hi <= cutoff_lower)) throw std::runtime_error("infeasible endpoint witness");
    return target(x + du, y + dv, rm, ry);
}

double minimum_f(Interval r) {
    const double near_one = std::clamp(1.0, r.lo, r.hi);
    static std::map<double, double> cache;
    auto found = cache.find(near_one);
    if (found != cache.end()) return found->second;
    return cache.emplace(near_one, std::max(0.0, f(Interval(near_one)).lo)).first->second;
}

long enclose_baseline(Interval x, Interval y, double cutoff_upper, double target_upper) {
    using Box = std::array<Interval, 3>;
    const Interval variance(0.75, 1.375);
    if ((n * f(Interval(variance.lo))).lo <= cutoff_upper ||
        (n * f(Interval(variance.hi))).lo <= cutoff_upper) {
        throw std::runtime_error("baseline variance box too small");
    }
    std::vector<Box> pending{{variance, variance, Interval(0, 1)}};
    long checked = 0;
    while (!pending.empty()) {
        Box box = pending.back();
        pending.pop_back();
        if (++checked > 1000000) throw std::runtime_error("baseline enclosure exhausted box budget");
        const auto [rm, ry, sine] = box;
        const Interval budget = Interval(cutoff_upper) -
            n * (Interval(minimum_f(rm)) + Interval(minimum_f(ry)));
        if (budget.hi < 0) continue;
        const Interval h(budget.hi);
        const Interval u = x + root(Interval(rm.hi) * h) * root(one - square(Interval(sine.lo)));
        const Interval v = y + root(Interval(ry.hi) * h) * Interval(sine.hi);
        if (target(Interval(u.hi), Interval(v.hi), Interval(rm.lo), Interval(ry.lo)).hi <= target_upper) {
            continue;
        }
        const auto largest = std::max_element(box.begin(), box.end(), [](Interval a, Interval b) {
            return a.hi - a.lo < b.hi - b.lo;
        });
        const auto axis = largest - box.begin();
        const double mid = (largest->lo + largest->hi) / 2;
        if (!(largest->lo < mid && mid < largest->hi)) throw std::runtime_error("cannot subdivide box");
        Box right = box;
        box[axis].hi = mid;
        right[axis].lo = mid;
        pending.push_back(right);
        pending.push_back(box);
    }
    return checked;
}

int main(int argc, char** argv) {
    int row = 0;
    try {
        const Interval baseline_cutoff(3.84145, 3.84146);
        const Interval coverage = decimal("0.95");
        if ((two * cdf(root(Interval(baseline_cutoff.lo))) - one).hi >= coverage.lo ||
            (two * cdf(root(Interval(baseline_cutoff.hi))) - one).lo <= coverage.hi) {
            throw std::runtime_error("baseline cutoff bracket does not contain the chi-square quantile");
        }
        std::vector<double> widened_cutoffs;
        for (int i = 1; i < argc; ++i) widened_cutoffs.push_back(decimal(argv[i]).lo);
        if (widened_cutoffs.empty()) widened_cutoffs.push_back(decimal("4.5497").lo);
        if (std::any_of(widened_cutoffs.begin(), widened_cutoffs.end(), [&](double cutoff) {
            return cutoff <= baseline_cutoff.hi;
        })) throw std::runtime_error("widened cutoff must exceed the baseline cutoff");
        const Interval epsilon = decimal("0.0000001");
        std::cout << std::setprecision(17);
        while (std::cin >> row) {
            const Interval lr_a = read_interval();
            const Interval lr_b = read_interval();
            const Interval archived_lo = read_interval();
            const Interval archived_hi = read_interval();
            const Interval q_lower = read_interval();
            const Interval q_upper = read_interval();
            const Interval x = root(n * increasing(mpfr_expm1, lr_a / n));
            const Interval y = root(n * increasing(mpfr_expm1, lr_b / n));
            const auto baseline = witness(x, y, baseline_cutoff.lo);
            const Interval reflected_lo = one - archived_lo;
            const Interval p_max(std::max(reflected_lo.lo, archived_hi.lo),
                                 std::max(reflected_lo.hi, archived_hi.hi));
            if (q_lower.lo <= 0 || cdf(q_lower).hi > (p_max - epsilon).lo ||
                cdf(q_upper).lo < (p_max + epsilon).hi || baseline.lo <= 0) {
                throw std::runtime_error("cannot bound the positive probit scale");
            }
            const double target_upper = (Interval(baseline.lo) * decimal("1.01")).hi;
            const long checked = enclose_baseline(x, y, baseline_cutoff.hi, target_upper);
            const Interval scale = Interval(q_lower.lo, q_upper.hi) /
                Interval(baseline.lo, target_upper);
            const Interval baseline_width = archived_hi - archived_lo + Interval(-epsilon.hi, epsilon.hi) * two;
            for (const double cutoff : widened_cutoffs) {
                const auto lower = witness(x, y, cutoff);
                const auto upper = witness(x, y, cutoff);
                if (!(upper.lo > 0)) throw std::runtime_error("upper endpoint witness must be positive");
                const Interval width = cdf(scale * upper) - cdf(scale * lower);
                std::cout << row << ' ' << width.lo << ' ' << baseline_width.lo << ' '
                          << baseline_width.hi << ' ' << checked << '\n';
            }
        }
        if (!std::cin.eof()) throw std::runtime_error("invalid row identifier");
    } catch (const std::exception& error) {
        std::cerr << "row " << row << ": " << error.what() << '\n';
        return 1;
    }
}
