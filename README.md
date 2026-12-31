# Learning SIMD with Myers Edit Distance

This C++17 project uses Myers' bit-vector algorithm to show how SIMD speeds up Levenshtein distance calculations. Both implementations compare strings byte by byte and count each insertion, deletion, or substitution as one edit.

- [Scalar](distance.cpp#L109) packs up to 64 pattern positions into one word and links multiple words for longer patterns.
- [AVX2](distance_avx2.cpp#L61) processes four independent string pairs at once, one per 64-bit lane. Patterns must be 1–64 bytes long, and all four texts must have the same length.

To see how intrinsics translate to instructions, trace `Xh` in the annotated [scalar loop](distance.s#L84) and [AVX2 loop](distance_avx2.s#L31). Then look at how `vpcmpeqq` lets each lane update its score without branching.

## Build and test

Run from the repository root with GCC. The batch test and benchmarks require AVX2.

```sh
g++ -std=c++17 -O2 -I. distance.cpp test/test.cpp -o test_scalar
./test_scalar
g++ -std=c++17 -O2 -I. distance.cpp distance_avx2.cpp test/test_batch.cpp -o test_batch
./test_batch
```

## CPU benchmarks

The [benchmark](test/benchmark.cpp) compares four scalar calls with one AVX2 batch. The full run includes preprocessing and allocation. The kernel run uses precomputed match masks for both versions.

```sh
g++ -std=c++17 -O2 -I. distance.cpp distance_avx2.cpp test/benchmark.cpp -o bench_full
./bench_full
g++ -std=c++17 -O2 -I. -DMYERS_KERNEL_ONLY distance.cpp test/benchmark.cpp -o bench_kernel
./bench_kernel
```

On an Intel Core Ultra 9 185H running Windows 11 with GCC 8.1.0, AVX2 achieved **1.74–2.51× higher throughput** [end to end](test/full.csv) and **2.74–4.38×** [in the kernel](test/kernel.csv). These ratios use median process CPU time over six rounds on random strings drawn from `abcd`.
