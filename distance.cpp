#include "distance.hpp"

#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace {

// Called with a nonempty pattern longer than one word and nonempty text.
std::size_t compute_multiword(const std::string& pattern,
                              const std::string& text) {
    constexpr std::size_t w = 64;
    const std::size_t m = pattern.size();
    const std::size_t blocks = m / w + (m % w != 0);

    // Each character has one matching mask per block.
    std::array<std::vector<std::uint64_t>, 256> Peq;
    for (auto& row : Peq) row.assign(blocks, 0);
    for (std::size_t i = 0; i < m; ++i) {
        const auto ch = static_cast<unsigned char>(pattern[i]);
        Peq[ch][i / w] |= std::uint64_t{1} << (i % w);
    }

    std::vector<std::uint64_t> Pv(blocks, ~std::uint64_t{0});
    std::vector<std::uint64_t> Mv(blocks, 0);
    std::size_t score = m;
    const std::uint64_t last = std::uint64_t{1} << ((m - 1) % w);

    for (std::size_t j = 0; j < text.size(); ++j) {
        const auto ch = static_cast<unsigned char>(text[j]);

        // Three independent carry chains; restart for every DP column.
        std::uint64_t add_carry = 0;
        std::uint64_t ph_carry = 1; // Global boundary D(0,j) = j.
        std::uint64_t mh_carry = 0;

        for (std::size_t b = 0; b < blocks; ++b) {
            const std::uint64_t pv = Pv[b];
            const std::uint64_t mv = Mv[b];
            const std::uint64_t Eq = Peq[ch][b];
            const std::uint64_t Xv = Eq | mv;

            // Multiword ((Eq & Pv) + Pv), including incoming carry.
            // Unsigned wraparound is intentional. Either addition can overflow.
            const std::uint64_t a = Eq & pv;
            const std::uint64_t partial = a + pv;
            const std::uint64_t sum = partial + add_carry;
            const bool carry1 = partial < a;
            const bool carry2 = sum < partial;
            add_carry = static_cast<std::uint64_t>(carry1 || carry2);

            const std::uint64_t Xh = (sum ^ pv) | Eq;
            std::uint64_t Ph = mv | ~(Xh | pv);
            std::uint64_t Mh = pv & Xh;

            // Only the actual last pattern position changes the final score.
            if (b == blocks - 1) {
                if (Ph & last) ++score;
                else if (Mh & last) --score;
            }

            // Save outgoing bits BEFORE shifting or overwriting the vectors.
            const std::uint64_t next_ph = Ph >> (w - 1);
            const std::uint64_t next_mh = Mh >> (w - 1);
            Ph = (Ph << 1) | ph_carry;
            Mh = (Mh << 1) | mh_carry;
            ph_carry = next_ph;
            mh_carry = next_mh;

            Pv[b] = Mh | ~(Xv | Ph);
            Mv[b] = Ph & Xv;
        }
    }

    // Padding above bit m-1 cannot propagate downwards into valid positions.
    return score;
}

} // namespace

std::size_t Distance::operator()(const std::string& s1, const std::string& s2) {
    return compute(s1, s2);
}

std::size_t Distance::compute(const std::string& s1, const std::string& s2) {
    constexpr std::size_t w = 64;

    const std::size_t l1 = s1.size();
    const std::size_t l2 = s2.size();

    if (l1 == 0) return l2;
    if (l2 == 0) return l1;
    if (l1 > w) return compute_multiword(s1, s2);

    std::array<std::uint64_t, 256> Peq{};

    for (std::size_t i = 0; i < l1; ++i) {
        const auto ch = static_cast<unsigned char>(s1[i]);
        Peq[ch] |= std::uint64_t{1} << i;
    }

    std::uint64_t Pv = ~std::uint64_t{0};
    std::uint64_t Mv = 0;

    std::size_t score = l1;
    const std::uint64_t last = std::uint64_t{1} << (l1 - 1);

    for (std::size_t j = 0; j < l2; ++j) {
        const auto ch = static_cast<unsigned char>(s2[j]);

        const std::uint64_t Eq = Peq[ch];
        const std::uint64_t Xv = Eq | Mv;
        const std::uint64_t Xh = (((Eq & Pv) + Pv) ^ Pv) | Eq;

        std::uint64_t Ph = Mv | ~(Xh | Pv);
        std::uint64_t Mh = Pv & Xh;

        if (Ph & last) {
            ++score;
        } else if (Mh & last) {
            --score;
        }

        Ph = (Ph << 1) | std::uint64_t{1};
        Mh <<= 1;

        Pv = Mh | ~(Xv | Ph);
        Mv = Ph & Xv;
    }

    return score;
}
