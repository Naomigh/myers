// Build commands and the two timing scopes are described in README.md.
#include "distance.hpp"
#include "distance_batch.hpp"

#ifdef MYERS_KERNEL_ONLY
// Only this diagnostic build needs the private prepare/compute_prepared functions.
// Compile this translation unit without linking a second copy of distance_avx2.cpp.
#include "distance_avx2.cpp"
#endif

#include <algorithm>
#include <array>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <random>
#include <stdexcept>
#include <vector>

#ifdef _WIN32
#ifndef NOMINMAX
#define NOMINMAX
#endif
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#else
#include <time.h>
#endif

namespace {
using myers::DistanceBatch;
using myers::StringBatch;
constexpr std::size_t lanes = myers::batch_lanes;
constexpr int rounds = 6;

// CPU time consumed by this process, in seconds. Never use wall time as a fallback.
double cpu_seconds() {
#ifdef _WIN32
    FILETIME created, exited, kernel, user;
    if (!GetProcessTimes(GetCurrentProcess(), &created, &exited, &kernel, &user))
        throw std::runtime_error("GetProcessTimes failed");
    auto ticks = [](FILETIME t) {
        return (std::uint64_t{t.dwHighDateTime} << 32) | t.dwLowDateTime;
    };
    return (ticks(user) + ticks(kernel)) * 1e-7;
#else
    timespec t{};
    if (clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t) != 0)
        throw std::runtime_error("clock_gettime failed");
    return t.tv_sec + t.tv_nsec * 1e-9;
#endif
}

struct Input {
    StringBatch patterns, texts;
#ifdef MYERS_KERNEL_ONLY
    myers::PreparedBatch batch;
    std::array<std::vector<std::uint64_t>, lanes> scalar_eq;
#endif
};

#ifdef MYERS_KERNEL_ONLY
constexpr auto scope = "kernel";
// Diagnostic scalar recurrence with contiguous precomputed Eq for ONE pair.
// The unmodified public Distance::compute is measured in the default build.
__attribute__((noinline))
std::size_t scalar_kernel(const std::vector<std::uint64_t>& eq, std::size_t m) {
    std::uint64_t Pv = ~std::uint64_t{0}, Mv = 0;
    const auto last = std::uint64_t{1} << (m - 1);
    std::size_t score = m;
    for (auto Eq : eq) {
        const auto Xv = Eq | Mv;
        const auto Xh = (((Eq & Pv) + Pv) ^ Pv) | Eq;
        auto Ph = Mv | ~(Xh | Pv);
        auto Mh = Pv & Xh;
        if (Ph & last) ++score;
        else if (Mh & last) --score;
        Ph = (Ph << 1) | 1;
        Mh <<= 1;
        Pv = Mh | ~(Xv | Ph);
        Mv = Ph & Xv;
    }
    return score;
}
#else
constexpr auto scope = "full";
#endif

DistanceBatch scalar(const Input& data) {
    DistanceBatch out{};
    for (std::size_t i = 0; i < lanes; ++i) {
#ifdef MYERS_KERNEL_ONLY
        out[i] = scalar_kernel(data.scalar_eq[i], data.patterns[i].size());
#else
        out[i] = Distance{}.compute(data.patterns[i], data.texts[i]);
#endif
    }
    return out;
}

DistanceBatch avx2(const Input& data) {
#ifdef MYERS_KERNEL_ONLY
    return myers::compute_prepared(data.batch);
#else
    return myers::distance_batch4_avx2(data.patterns, data.texts);
#endif
}

using Run = DistanceBatch (*)(const Input&);
struct Sample { double seconds; std::uint64_t sum; };

__attribute__((noinline))
Sample measure(Run run, const std::vector<Input>& inputs, std::size_t passes) {
    std::uint64_t sum = 0;
    const double start = cpu_seconds();
    for (std::size_t pass = 0; pass < passes; ++pass)
        for (const auto& input : inputs)
            for (auto value : run(input)) sum += value;
    return {cpu_seconds() - start, sum};
}

double median(std::array<double, rounds> values) {
    std::sort(values.begin(), values.end());
    return (values[rounds/2 - 1] + values[rounds/2]) / 2;
}

void benchmark(std::size_t m, std::size_t n) {
    std::mt19937_64 rng(42 + m * 65536 + n);
    auto random_string = [&](std::size_t length) {
        std::string s(length, 'a');
        for (char& ch : s) ch = "abcd"[rng() % 4];
        return s;
    };
    std::vector<Input> inputs(256);
    std::uint64_t expected = 0;
    for (auto& input : inputs) {
        DistanceBatch reference{};
        for (std::size_t i = 0; i < lanes; ++i) {
            input.patterns[i] = random_string(m);
            input.texts[i] = random_string(n);
            reference[i] = Distance{}.compute(input.patterns[i], input.texts[i]);
            expected += reference[i];
        }
#ifdef MYERS_KERNEL_ONLY
        input.batch = myers::prepare(input.patterns, input.texts);
        for (const auto& row : input.batch.eq)
            for (std::size_t i = 0; i < lanes; ++i)
                input.scalar_eq[i].push_back(row[i]);
#endif
        if (scalar(input) != reference || avx2(input) != reference)
            throw std::runtime_error("per-lane mismatch");
    }

    // Warm up and calibrate both sides with equal work. CPU accounting can
    // advance in coarse steps, so time many passes between clock reads.
    std::size_t passes = 1;
    for (;;) {
        auto a = measure(scalar, inputs, passes);
        auto b = measure(avx2, inputs, passes);
        if (a.sum != expected * passes || b.sum != a.sum)
            throw std::runtime_error("warm-up checksum mismatch");
        const double fastest = std::min(a.seconds, b.seconds);
        if (fastest >= 0.0625) {
            passes = static_cast<std::size_t>(passes * 0.35 / fastest) + 1;
            break;
        }
        if (passes >= (1u << 22)) throw std::runtime_error("CPU timer stalled");
        passes *= 2;
    }

    const std::size_t pairs = passes * inputs.size() * lanes;
    std::array<double, rounds> s{}, v{};
    for (int i = 0; i < rounds; ++i) {
        const bool scalar_first = i % 2 == 0;
        const auto first = measure(scalar_first ? scalar : avx2, inputs, passes);
        const auto second = measure(scalar_first ? avx2 : scalar, inputs, passes);
        if (first.sum != expected * passes || first.sum != second.sum)
            throw std::runtime_error("timed checksum mismatch");
        s[i] = scalar_first ? first.seconds : second.seconds;
        v[i] = scalar_first ? second.seconds : first.seconds;
        std::cout << scope << ',' << m << ',' << n << ',' << i+1 << ',' << pairs
                  << ',' << s[i] << ',' << v[i] << ',' << first.sum << '\n';
    }
    std::cout.flush();
    std::cerr << scope << " m=" << m << " n=" << n << " pairs/round=" << pairs
              << std::fixed << std::setprecision(2)
              << " scalar=" << median(s)*1e9/pairs << " avx2=" << median(v)*1e9/pairs
              << " ns/pair speedup=" << median(s)/median(v) << "x\n";
}
} // namespace

int main() {
    try {
        if (!myers::avx2_available()) throw std::runtime_error("AVX2 unavailable");
        std::cout << std::fixed << std::setprecision(7)
                  << "scope,m,n,round,pairs,scalar_cpu_s,avx2_cpu_s,checksum\n";
        benchmark(16, 16);
        benchmark(64, 64);
        benchmark(64, 256);
        benchmark(64, 1024);
    } catch (const std::exception& e) {
        std::cerr << e.what() << '\n';
        return 1;
    }
}
