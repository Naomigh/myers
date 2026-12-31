# Myers 编辑距离实验室 · 从位并行到 AVX2

这个教学仓库用同一个 Levenshtein 编辑距离问题，串起 C++ 位运算、SIMD intrinsics、x86-64 汇编和 CPU 性能测量。你可以从一行公式出发，在汇编中找到它，再用自己的处理器检验四路并行能省下多少 CPU 时间。

两个版本都计算完整字符串之间的距离。插入、删除、替换各计 1，比较单位是字节。比如 `kitten` 到 `sitting` 的距离是 3。UTF-8 字符可能占多个字节。

## 先读哪段代码

1. 从 [标量版的单字循环](distance.cpp#L109) 找到 `Xh = (((Eq & Pv) + Pv) ^ Pv) | Eq`。一个 64 位字用不同的 bit 表示同一个 pattern 的不同位置。超过 64 字节时，[多字实现](distance.cpp#L11) 显式处理加法进位和移位传递。
2. 打开 [AVX2 循环](distance_avx2.cpp#L61)。每个 64 位 lane 独立运行一份单字 Myers，四个 lane 的加法互不传递进位。相邻字符仍有依赖，当前轮产生的 `Pv` 和 `Mv` 会成为下一轮的输入。
3. 对照 [标量汇编的 .L38](distance.s#L84) 和 [AVX2 汇编的 .L3](distance_avx2.s#L31)。两份文件都加了中文注释。先追踪 `Xh` 的四步运算，再看 `score` 更新。

| 要找的操作 | 标量汇编 | AVX2 汇编 |
| --- | --- | --- |
| 取出 Eq | 读字符，索引 Peq | 从预先排好的一行读取四个掩码 |
| 计算 Xh | `and add xor or` | `vpand vpaddq vpxor vpor` |
| 检查最后一位 | `test` 和条件跳转，另一路用 `adc` | `vpcmpeqq` 为每个 lane 生成全 1 或全 0 |
| Ph 左移并补 1 | `lea` 计算 `2*Ph+1` | `vpsllq` 之后用 `vpor` 补 1 |

**读汇编的小练习**  在 [计分代码](distance_avx2.cpp#L86) 中，为什么 `delta = decrease - increase` 的顺序看起来反了？

<details>
<summary>展开看答案</summary>

比较命中时，64 位掩码的每一位都是 1，按补码解释就是 −1。只有增加条件命中时，变化量是 `0 - (-1) = 1`。只有减少条件命中时，变化量是 `-1 - 0 = -1`。两个条件互斥。编译器还可以把表达式重排为先加 `decrease` 再减 `increase`。

</details>

## 调用示例

[标量接口](distance.hpp) 接受任意长度，支持空串。[AVX2 接口](distance_batch.hpp) 一次接收四对字符串，各 pattern 长度为 1～64 字节，四个 text 必须等长，可以全为空串。无效长度会抛出 `std::invalid_argument`，缺少 AVX2 时批量调用会抛出 `std::runtime_error`。

```cpp
#include "distance.hpp"
#include "distance_batch.hpp"
#include <iostream>

int main() {
    std::cout << Distance{}.compute("kitten", "sitting") << '\n';  // 3
    if (!myers::avx2_available()) return 0;
    myers::StringBatch p{"a", "ab", "a", "aa"};
    myers::StringBatch t{"ax", "ab", "xa", "aa"};
    for (auto d : myers::distance_batch4_avx2(p, t))
        std::cout << d << ' ';  // 1 0 1 0
}
```

## 编译与验证

以下命令在项目根目录运行，使用 x86-64、GCC 和 C++17。只有计算函数启用 `target("avx2")`。批量测试与性能实验需要支持 AVX2 的机器。Windows PowerShell 运行时可用 `.\test_scalar.exe` 等路径。

```sh
g++ -std=c++17 -O2 -I. distance.cpp test/test.cpp -o test_scalar
./test_scalar
g++ -std=c++17 -O2 -I. distance.cpp distance_avx2.cpp test/test_batch.cpp -o test_batch
./test_batch
```

[标量测试](test/test.cpp) 包含长模式串和跨字进位。[四路测试](test/test_batch.cpp) 逐 lane 与独立动态规划及标量结果对照，覆盖全部单字节组合、最高位、空 text、不同长度的 pattern、非法输入和 lane 之间的独立性。

两份汇编是 Windows x86-64 下 MinGW-w64 GCC 8.1.0 的输出，采用 Intel 语法。下面的命令会另存新文件，方便和带注释版本比较。编译器版本、优化级别和 ABI 都可能影响寄存器分配和循环标签。

```sh
g++ -std=c++17 -O2 -S -masm=intel distance.cpp -o scalar.generated.s
g++ -std=c++17 -O2 -S -masm=intel distance_avx2.cpp -o avx2.generated.s
```

## 测量 CPU 时间

[基准程序](test/benchmark.cpp) 有两种编译方式，优先看第一组结果。

```sh
g++ -std=c++17 -O2 -I. distance.cpp distance_avx2.cpp test/benchmark.cpp -o bench_full
./bench_full > full.csv
g++ -std=c++17 -O2 -I. -DMYERS_KERNEL_ONLY distance.cpp test/benchmark.cpp -o bench_kernel
./bench_kernel > kernel.csv
```

- **full** 比较四次原始 `Distance::compute` 与一次 `distance_batch4_avx2`。计入各自建表、AVX2 的输入与硬件检查、分配、填充和释放 Eq 缓冲区等工作。输入字符串在计时前生成。
- **kernel** 让两边都提前准备 Eq。标量侧使用测试文件中的单字递推副本，每对顺序读取连续的 Eq。AVX2 侧直接调用原实现的 `compute_prepared`，每行存四个 Eq。为访问私有函数，只有该模式在测试文件中包含 `distance_avx2.cpp`，编译命令里只需单独列出 `distance.cpp`。这里测的是递推阶段的吞吐量，不能代替完整调用结果。

Windows 使用 [GetProcessTimes](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getprocesstimes) 的用户态与内核态时间之和，POSIX 使用 `CLOCK_PROCESS_CPUTIME_ID`。单线程运行，计时单位为进程 CPU 秒。CSV 的每一行记录两边分别处理相同数量字符串对的总 CPU 时间。

每个长度组合使用固定种子，从 `abcd` 等概率独立取样，生成 256 批共 1,024 对字符串。先核对每个 lane 的结果，预热并校准重复次数，再交替先后顺序测六轮。每轮核对累加结果。每对时间取六轮 CPU 时间中位数除以当轮对数，加速比取标量中位数除以 AVX2 中位数。这样能减轻计时粒度带来的误差。

## 一次实测

Intel Core Ultra 9 185H，Windows 11，MinGW-w64 GCC 8.1.0，`-O2`。下表给出每对字符串的摊销 CPU 纳秒数，m 和 n 分别是 pattern 和 text 的字节数。每轮明细见 [完整调用](test/full.csv) 和 [递推计算](test/kernel.csv)。

| m × n | 完整标量 | 完整 AVX2 | 完整加速比 | 递推标量 | 递推 AVX2 | 递推加速比 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 16 × 16 | 149.67 | 85.81 | 1.74× | 88.81 | 22.95 | 3.87× |
| 64 × 64 | 446.91 | 255.38 | 1.75× | 395.79 | 100.11 | 3.95× |
| 64 × 256 | 1730.57 | 688.51 | 2.51× | 1689.51 | 385.79 | 4.38× |
| 64 × 1024 | 5404.15 | 2543.13 | 2.125× | 5404.15 | 1970.93 | 2.74× |

在 64 × 256 这一组中，完整调用每轮处理 419,840 对。六轮 CPU 时间的中位数分别为 0.7265625 秒和 0.2890625 秒，吞吐量约为原来的 2.51 倍。预先准备好 Eq 后，递推部分的比值为 4.38。四个 lane 描述每条指令处理的数据量，实际耗时还受分支、指令组合和内存访问影响。

当前实现为每批保存 `32 × n` 字节的 Eq。完整调用还要分配和填写这块空间。两组实验的数据布局、缓存访问和编译方式也有差异，直接相减无法精确分离预处理耗时。四路吞吐量的提升也不能推断出单独一次比对的延迟改善。

**继续实验**  把 `random_string` 生成的独立随机文本改为与 pattern 高度相似的文本，再观察标量计分分支和两组加速比。保留相同的计时方式，每次只改变一个条件。
