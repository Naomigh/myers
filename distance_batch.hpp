#pragma once

#include <array>
#include <cstddef>
#include <string>

namespace myers {

constexpr std::size_t batch_lanes = 4;
using StringBatch = std::array<std::string, batch_lanes>;
using DistanceBatch = std::array<std::size_t, batch_lanes>;

// Includes the CPU/OS support required to execute the AVX2 kernel.
bool avx2_available() noexcept;

// Compute four independent global Levenshtein distances over bytes.
// Result lane i is the distance between patterns[i] and texts[i].
//
// Learning version:
//   * Exactly four pairs; each pattern has 1..64 bytes.
//   * All texts have the same length (zero is allowed).
//   * Eq for every text position is prepared before the SIMD loop: 32*n bytes.
//
// Throws std::invalid_argument for invalid lengths, or std::runtime_error if
// AVX2 is unavailable. There is no automatic scalar fallback.
// Build on x86 with GCC/Clang, C++17. The implementation targets only its
// kernel for AVX2. No global -mavx2 flag is needed.
DistanceBatch distance_batch4_avx2(const StringBatch& patterns,
                                  const StringBatch& texts);

} // namespace myers
