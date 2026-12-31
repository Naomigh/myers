#include "distance_batch.hpp"

#include <cstdint>
#include <immintrin.h>
#include <stdexcept>
#include <vector>

#if !(defined(__GNUC__) || defined(__clang__)) || \
    !(defined(__i386__) || defined(__x86_64__))
#error "This learning implementation requires GCC/Clang on x86."
#endif

namespace myers {
namespace {

using LaneWords = std::array<std::uint64_t, batch_lanes>;
static_assert(sizeof(LaneWords) == 32, "One Eq row must contain four words.");

// 普通内存里的数据。row[i] 总是对应第 i 组比对。
struct PreparedBatch {
    std::vector<LaneWords> eq;
    LaneWords last{};
    LaneWords initial_score{};
};

void validate(const StringBatch& patterns, const StringBatch& texts) {
    const std::size_t n = texts[0].size();
    for (std::size_t lane = 0; lane < batch_lanes; ++lane) {
        if (patterns[lane].empty() || patterns[lane].size() > 64)
            throw std::invalid_argument("Each pattern must have 1..64 bytes.");
        if (texts[lane].size() != n)
            throw std::invalid_argument("All four texts must have equal length.");
    }
}

PreparedBatch prepare(const StringBatch& patterns, const StringBatch& texts) {
    PreparedBatch batch;
    const std::size_t n = texts[0].size();
    batch.eq.resize(n);

    for (std::size_t lane = 0; lane < batch_lanes; ++lane) {
        const auto& pattern = patterns[lane];
        std::array<std::uint64_t, 256> Peq{};
        for (std::size_t i = 0; i < pattern.size(); ++i) {
            const auto ch = static_cast<unsigned char>(pattern[i]);
            Peq[ch] |= std::uint64_t{1} << i;
        }

        batch.initial_score[lane] = pattern.size();
        batch.last[lane] = std::uint64_t{1} << (pattern.size() - 1);
        for (std::size_t j = 0; j < n; ++j) {
            const auto ch = static_cast<unsigned char>(texts[lane][j]);
            batch.eq[j][lane] = Peq[ch];
        }
    }
    return batch;
}

// 函数级启用 AVX2，保留独立函数以便在汇编中定位主循环。
__attribute__((target("avx2"), noinline))
DistanceBatch compute_prepared(const PreparedBatch& batch) {
    const __m256i ONES = _mm256_set1_epi64x(-1); // 每个 bit 都是 1，用于按位取反。
    const __m256i ONE = _mm256_set1_epi64x(1);   // 每个 lane 的整数值都是 1。
    const __m256i last = _mm256_loadu_si256(
        reinterpret_cast<const __m256i*>(batch.last.data()));
    __m256i score = _mm256_loadu_si256(
        reinterpret_cast<const __m256i*>(batch.initial_score.data()));
    __m256i Pv = ONES;
    __m256i Mv = _mm256_setzero_si256();

    for (const auto& row : batch.eq) {
        const __m256i Eq = _mm256_loadu_si256(
            reinterpret_cast<const __m256i*>(row.data()));
        const __m256i Xv = _mm256_or_si256(Eq, Mv);

        // Xh = (((Eq & Pv) + Pv) ^ Pv) | Eq;
        // add_epi64 的进位只存在于各自的 64 位 lane 内。
        const __m256i sum = _mm256_add_epi64(_mm256_and_si256(Eq, Pv), Pv);
        const __m256i Xh = _mm256_or_si256(_mm256_xor_si256(sum, Pv), Eq);

        // Ph = Mv | ~(Xh | Pv)，Mh = Pv & Xh。
        __m256i Ph = _mm256_or_si256(
            Mv, _mm256_xor_si256(_mm256_or_si256(Xh, Pv), ONES));
        __m256i Mh = _mm256_and_si256(Pv, Xh);

        // 每个 last 只有一位为 1。移位前比较，命中得到全 1 (-1)，否则为 0。
        // Ph 和 Mh 在相同位置互斥，因此同一 lane 不会同时加分和减分。
        const __m256i increase = _mm256_cmpeq_epi64(_mm256_and_si256(Ph, last), last);
        const __m256i decrease = _mm256_cmpeq_epi64(_mm256_and_si256(Mh, last), last);
        // score += decrease - increase，每个 lane 的变化为 +1、-1 或 0。
        const __m256i delta = _mm256_sub_epi64(decrease, increase);
        score = _mm256_add_epi64(score, delta);

        // 每个 lane 独立左移；每个 Ph lane 都补入边界 bit 1。
        Ph = _mm256_or_si256(_mm256_slli_epi64(Ph, 1), ONE);
        Mh = _mm256_slli_epi64(Mh, 1);

        Pv = _mm256_or_si256(
            Mh, _mm256_xor_si256(_mm256_or_si256(Xv, Ph), ONES));
        Mv = _mm256_and_si256(Ph, Xv);
    }

    LaneWords scores{};
    _mm256_storeu_si256(reinterpret_cast<__m256i*>(scores.data()), score);
    DistanceBatch result{};
    for (std::size_t lane = 0; lane < batch_lanes; ++lane)
        result[lane] = static_cast<std::size_t>(scores[lane]);
    return result;
}

} // namespace

bool avx2_available() noexcept {
    __builtin_cpu_init();
    return __builtin_cpu_supports("avx2") != 0;
}

DistanceBatch distance_batch4_avx2(const StringBatch& patterns,
                                  const StringBatch& texts) {
    validate(patterns, texts);
    if (!avx2_available())
        throw std::runtime_error("AVX2 is unavailable on this CPU/OS.");
    return compute_prepared(prepare(patterns, texts));
}

} // namespace myers
