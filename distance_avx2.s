	.file	"distance_avx2.cpp"              # GCC 8.1.0  -std=c++17 -O2 -S -masm=intel    四路 Myers 主循环在 .L3，Eq 预处理在 .L37。
	.intel_syntax noprefix
	.text
	.p2align 4,,15
	.def	_ZN5myers12_GLOBAL__N_116compute_preparedERKNS0_13PreparedBatchE;	.scl	3;	.type	32;	.endef
	.seh_proc	_ZN5myers12_GLOBAL__N_116compute_preparedERKNS0_13PreparedBatchE
_ZN5myers12_GLOBAL__N_116compute_preparedERKNS0_13PreparedBatchE:
.LFB6978:
	sub	rsp, 56
	.seh_stackalloc	56
	vmovaps	XMMWORD PTR [rsp], xmm6
	.seh_savexmm	xmm6, 0
	vmovaps	XMMWORD PTR 16[rsp], xmm7
	.seh_savexmm	xmm7, 16
	vmovaps	XMMWORD PTR 32[rsp], xmm8
	.seh_savexmm	xmm8, 32
	.seh_endprologue
	mov	r8, QWORD PTR [rdx]
	mov	r9, QWORD PTR 8[rdx]
	vmovdqu	ymm3, YMMWORD PTR 24[rdx]      # 各 lane 的 last
	vmovdqu	ymm2, YMMWORD PTR 56[rdx]      # 各 lane 的初始 score
	mov	rax, rcx
	cmp	r8, r9
	je	.L2
	vmovdqa	ymm6, YMMWORD PTR .LC0[rip]    # ONE = [1,1,1,1]
	vpcmpeqd	ymm7, ymm7, ymm7              # 自身相等，得到全 1，初始 Pv
	mov	rdx, r8
	vmovdqa	ymm5, ymm7                     # ymm5 始终保留全 1，用于取反
	vpxor	xmm8, xmm8, xmm8                 # 清零 Mv，VEX 编码同时清零 ymm8 上半部
	.p2align 4
.L3:                                    # 本轮入口。ymm7=Pv，ymm8=Mv，ymm2=score，ymm3=last
	vpand	ymm0, ymm7, YMMWORD PTR [rdx]    # Eq & Pv，内存操作数是当前行的 4 个 Eq
	vpaddq	ymm0, ymm0, ymm7                # 每个 64 位 lane 独立执行 (Eq & Pv) + Pv
	vpor	ymm4, ymm8, YMMWORD PTR [rdx]     # ymm4 = Xv = Eq | Mv
	add	rdx, 32                            # 指向下一行，每行 4 × 8 字节
	vpxor	ymm0, ymm0, ymm7                 # sum ^ Pv
	vpor	ymm0, ymm0, YMMWORD PTR -32[rdx]  # ymm0 = Xh，-32[rdx] 仍是当前行
	vpor	ymm1, ymm0, ymm7                  # Xh | Pv
	cmp	r9, rdx                            # 比较循环结束地址，标志保留到 jne
	vpand	ymm0, ymm0, ymm7                 # ymm0 = Mh，旧 Pv 已用完
	vpand	ymm7, ymm0, ymm3                 # Mh & last，复用 ymm7
	vpcmpeqq	ymm7, ymm7, ymm3              # decrease，命中 lane 为全 1 (-1)，其余为 0
	vpxor	ymm1, ymm1, ymm5                 # ~(Xh | Pv)
	vpor	ymm1, ymm1, ymm8                  # ymm1 = Ph
	vpsllq	ymm0, ymm0, 1                   # Mh <<= 1，减分条件已算好
	vpaddq	ymm2, ymm7, ymm2                # score += decrease，命中时减一
	vpand	ymm7, ymm1, ymm3                 # Ph & last
	vpcmpeqq	ymm7, ymm7, ymm3              # increase，命中 lane 为全 1 (-1)，其余为 0
	vpsllq	ymm1, ymm1, 1                   # Ph <<= 1
	vpor	ymm1, ymm1, ymm6                  # Ph |= ONE，每个 lane 补一个 1
	vpand	ymm8, ymm4, ymm1                 # 下一轮 Mv = Xv & Ph
	vpsubq	ymm2, ymm2, ymm7                # score -= increase，命中时加一
	vpor	ymm7, ymm4, ymm1
	vpxor	ymm7, ymm7, ymm5
	vpor	ymm7, ymm7, ymm0                  # 下一轮 Pv = Mh | ~(Xv | Ph)
	jne	.L3                                # 唯一的循环内跳转，四路一起进入下一轮
.L2:
	vmovq	QWORD PTR [rax], xmm2            # 写回四个距离
	vpextrq	QWORD PTR 8[rax], xmm2, 1
	vextracti128	xmm2, ymm2, 0x1
	vpextrq	QWORD PTR 24[rax], xmm2, 1
	vmovq	QWORD PTR 16[rax], xmm2
	vzeroupper
	vmovaps	xmm6, XMMWORD PTR [rsp]
	vmovaps	xmm7, XMMWORD PTR 16[rsp]
	vmovaps	xmm8, XMMWORD PTR 32[rsp]
	add	rsp, 56
	ret
	.seh_endproc
	.p2align 4,,15
	.globl	_ZN5myers14avx2_availableEv
	.def	_ZN5myers14avx2_availableEv;	.scl	2;	.type	32;	.endef
	.seh_proc	_ZN5myers14avx2_availableEv
_ZN5myers14avx2_availableEv:
.LFB6982:
	sub	rsp, 40
	.seh_stackalloc	40
	.seh_endprologue
	call	__cpu_indicator_init
	mov	rax, QWORD PTR .refptr.__cpu_model[rip]
	mov	eax, DWORD PTR 12[rax]
	shr	eax, 10
	and	eax, 1
	add	rsp, 40
	ret
	.seh_endproc
	.section .rdata,"dr"
.LC1:
	.ascii "vector::_M_default_append\0"
	.section	.text$_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy,"x"
	.linkonce discard
	.align 2
	.p2align 4,,15
	.globl	_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy
	.def	_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy;	.scl	2;	.type	32;	.endef
	.seh_proc	_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy
_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy:
.LFB7306:
	push	r13
	.seh_pushreg	r13
	push	r12
	.seh_pushreg	r12
	push	rbp
	.seh_pushreg	rbp
	push	rdi
	.seh_pushreg	rdi
	push	rsi
	.seh_pushreg	rsi
	push	rbx
	.seh_pushreg	rbx
	sub	rsp, 40
	.seh_stackalloc	40
	.seh_endprologue
	test	rdx, rdx
	mov	rdi, rcx
	mov	rbx, rdx
	je	.L8
	mov	rcx, QWORD PTR 8[rcx]
	mov	rax, QWORD PTR 16[rdi]
	sub	rax, rcx
	sar	rax, 5
	cmp	rdx, rax
	ja	.L10
	mov	rax, rcx
	.p2align 4,,10
.L11:
	mov	QWORD PTR [rax], 0
	add	rax, 32
	mov	QWORD PTR -24[rax], 0
	mov	QWORD PTR -16[rax], 0
	mov	QWORD PTR -8[rax], 0
	sub	rdx, 1
	jne	.L11
	sal	rbx, 5
	add	rcx, rbx
	mov	QWORD PTR 8[rdi], rcx
.L8:
	add	rsp, 40
	pop	rbx
	pop	rsi
	pop	rdi
	pop	rbp
	pop	r12
	pop	r13
	ret
	.p2align 4,,10
.L10:
	movabs	rsi, 576460752303423487
	sub	rcx, QWORD PTR [rdi]
	mov	rax, rsi
	sar	rcx, 5
	sub	rax, rcx
	cmp	rax, rdx
	jb	.L27
	cmp	rdx, rcx
	mov	rax, rcx
	cmovnb	rax, rdx
	add	rcx, rax
	cmp	rcx, rsi
	cmovbe	rsi, rcx
	sal	rsi, 5
	mov	rcx, rsi
	call	_Znwy
	mov	r13, QWORD PTR [rdi]
	mov	r12, rax
	mov	rax, QWORD PTR 8[rdi]
	mov	rbp, rax
	sub	rbp, r13
	cmp	rax, r13
	je	.L15
	mov	r8, rbp
	mov	rdx, r13
	mov	rcx, r12
	call	memmove
.L15:
	lea	rcx, [r12+rbp]
	mov	rax, rbx
	mov	rdx, rcx
	.p2align 4,,10
.L16:
	mov	QWORD PTR [rdx], 0
	add	rdx, 32
	mov	QWORD PTR -24[rdx], 0
	mov	QWORD PTR -16[rdx], 0
	mov	QWORD PTR -8[rdx], 0
	sub	rax, 1
	jne	.L16
	sal	rbx, 5
	add	rbx, rcx
	test	r13, r13
	je	.L17
	mov	rcx, r13
	call	_ZdlPv
.L17:
	add	rsi, r12
	mov	QWORD PTR [rdi], r12
	mov	QWORD PTR 8[rdi], rbx
	mov	QWORD PTR 16[rdi], rsi
	add	rsp, 40
	pop	rbx
	pop	rsi
	pop	rdi
	pop	rbp
	pop	r12
	pop	r13
	ret
.L27:
	lea	rcx, .LC1[rip]
	call	_ZSt20__throw_length_errorPKc
	nop
	.seh_endproc
	.text
	.p2align 4,,15
	.def	_ZN5myers12_GLOBAL__N_17prepareERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EESA_;	.scl	3;	.type	32;	.endef
	.seh_proc	_ZN5myers12_GLOBAL__N_17prepareERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EESA_
_ZN5myers12_GLOBAL__N_17prepareERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EESA_:
.LFB6966:
	push	r13
	.seh_pushreg	r13
	push	r12
	.seh_pushreg	r12
	push	rbp
	.seh_pushreg	rbp
	push	rdi
	.seh_pushreg	rdi
	push	rsi
	.seh_pushreg	rsi
	push	rbx
	.seh_pushreg	rbx
	sub	rsp, 2088
	.seh_stackalloc	2088
	.seh_endprologue
	mov	QWORD PTR [rcx], 0
	mov	rdi, rcx
	mov	rbp, rdx
	mov	rbx, r8
	mov	QWORD PTR 8[rcx], 0
	mov	QWORD PTR 16[rcx], 0
	mov	QWORD PTR 24[rcx], 0
	mov	QWORD PTR 32[rcx], 0
	mov	QWORD PTR 40[rcx], 0
	mov	QWORD PTR 48[rcx], 0
	mov	QWORD PTR 56[rcx], 0
	mov	QWORD PTR 64[rcx], 0
	mov	QWORD PTR 72[rcx], 0
	mov	QWORD PTR 80[rcx], 0
	mov	rsi, QWORD PTR 8[r8]
	test	rsi, rsi
	jne	.L29
.L31:
	lea	r9, 32[rsp]
	xor	r13d, r13d
	mov	r12d, 1
.L30:
	mov	r8d, 2048
	xor	edx, edx
	mov	rcx, r9
	call	memset
	mov	r8, QWORD PTR 8[rbp+r13*4]
	mov	r9, rax
	test	r8, r8
	je	.L32
	mov	r10, QWORD PTR 0[rbp+r13*4]
	xor	ecx, ecx
	.p2align 4,,10
.L33:                                   # 为当前 lane 构造 Peq
	movzx	eax, BYTE PTR [r10+rcx]
	mov	rdx, r12
	sal	rdx, cl
	add	rcx, 1
	or	QWORD PTR 32[rsp+rax*8], rdx
	cmp	rcx, r8
	jne	.L33
.L32:
	mov	QWORD PTR 56[rdi+r13], r8          # initial_score[lane] = m
	mov	eax, DWORD PTR 8[rbp+r13*4]
	lea	ecx, -1[rax]
	mov	rax, r12
	sal	rax, cl
	test	rsi, rsi
	mov	QWORD PTR 24[rdi+r13], rax         # last[lane] = 1 << (m-1)
	je	.L36
	mov	rdx, QWORD PTR [rdi]
	xor	eax, eax
	add	rdx, r13
	.p2align 4,,10
.L37:                                   # 逐字符准备当前 lane 的 Eq
	mov	rcx, QWORD PTR [rbx]
	add	rdx, 32
	movzx	ecx, BYTE PTR [rcx+rax]          # ch = texts[lane][j]
	add	rax, 1
	mov	rcx, QWORD PTR 32[rsp+rcx*8]       # Peq[ch]
	mov	QWORD PTR -32[rdx], rcx            # batch.eq[j][lane] = Peq[ch]
	cmp	rax, rsi
	jne	.L37
.L36:
	add	r13, 8                             # 下一 lane 的字节偏移增加 8
	add	rbx, 32
	cmp	r13, 32
	jne	.L30
	mov	rax, rdi
	add	rsp, 2088
	pop	rbx
	pop	rsi
	pop	rdi
	pop	rbp
	pop	r12
	pop	r13
	ret
.L29:
	mov	rdx, rsi
.LEHB0:
	call	_ZNSt6vectorISt5arrayIyLy4EESaIS1_EE17_M_default_appendEy
.LEHE0:
	jmp	.L31
.L40:
	mov	rcx, QWORD PTR [rdi]
	mov	rbx, rax
	test	rcx, rcx
	je	.L39
	call	_ZdlPv
.L39:
	mov	rcx, rbx
.LEHB1:
	call	_Unwind_Resume
	nop
.LEHE1:
	.def	__gxx_personality_seh0;	.scl	2;	.type	32;	.endef
	.seh_handler	__gxx_personality_seh0, @unwind, @except
	.seh_handlerdata
.LLSDA6966:
	.byte	0xff
	.byte	0xff
	.byte	0x1
	.uleb128 .LLSDACSE6966-.LLSDACSB6966
.LLSDACSB6966:
	.uleb128 .LEHB0-.LFB6966
	.uleb128 .LEHE0-.LEHB0
	.uleb128 .L40-.LFB6966
	.uleb128 0
	.uleb128 .LEHB1-.LFB6966
	.uleb128 .LEHE1-.LEHB1
	.uleb128 0
	.uleb128 0
.LLSDACSE6966:
	.text
	.seh_endproc
	.section .rdata,"dr"
	.align 8
.LC2:
	.ascii "Each pattern must have 1..64 bytes.\0"
	.align 8
.LC3:
	.ascii "All four texts must have equal length.\0"
	.align 8
.LC4:
	.ascii "AVX2 is unavailable on this CPU/OS.\0"
	.text
	.p2align 4,,15
	.globl	_ZN5myers20distance_batch4_avx2ERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EES9_
	.def	_ZN5myers20distance_batch4_avx2ERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EES9_;	.scl	2;	.type	32;	.endef
	.seh_proc	_ZN5myers20distance_batch4_avx2ERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EES9_
_ZN5myers20distance_batch4_avx2ERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EES9_:
.LFB6983:
	push	rbp
	.seh_pushreg	rbp
	push	rdi
	.seh_pushreg	rdi
	push	rsi
	.seh_pushreg	rsi
	push	rbx
	.seh_pushreg	rbx
	sub	rsp, 136
	.seh_stackalloc	136
	.seh_endprologue
	mov	eax, 8
	mov	rsi, rdx
	mov	rdx, QWORD PTR 8[r8]
	mov	rdi, rcx
	mov	rbx, r8
.L54:
	mov	rcx, QWORD PTR [rsi+rax]
	sub	rcx, 1
	cmp	rcx, 63
	ja	.L70
	cmp	rdx, QWORD PTR [rbx+rax]
	jne	.L71
	add	rax, 32
	cmp	rax, 136
	jne	.L54
	call	__cpu_indicator_init
	mov	rax, QWORD PTR .refptr.__cpu_model[rip]
	test	BYTE PTR 13[rax], 4
	je	.L72
	lea	rbp, 32[rsp]
	mov	r8, rbx
	mov	rdx, rsi
	mov	rcx, rbp
.LEHB2:
	call	_ZN5myers12_GLOBAL__N_17prepareERKSt5arrayINSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEELy4EESA_
.LEHE2:
	mov	rcx, rdi
	mov	rdx, rbp
	call	_ZN5myers12_GLOBAL__N_116compute_preparedERKNS0_13PreparedBatchE # 调用四路 AVX2 计算函数
	mov	rcx, QWORD PTR 32[rsp]
	test	rcx, rcx
	je	.L48
	call	_ZdlPv
.L48:
	mov	rax, rdi
	add	rsp, 136
	pop	rbx
	pop	rsi
	pop	rdi
	pop	rbp
	ret
.L70:
	mov	ecx, 16
	call	__cxa_allocate_exception
	lea	rdx, .LC2[rip]
	mov	rcx, rax
	mov	rbx, rax
.LEHB3:
	call	_ZNSt16invalid_argumentC1EPKc
.LEHE3:
.L68:
	lea	r8, _ZNSt16invalid_argumentD1Ev[rip]
	mov	rcx, rbx
	lea	rdx, _ZTISt16invalid_argument[rip]
.LEHB4:
	call	__cxa_throw
.LEHE4:
	.p2align 4,,10
.L71:
	mov	ecx, 16
	call	__cxa_allocate_exception
	lea	rdx, .LC3[rip]
	mov	rcx, rax
	mov	rbx, rax
.LEHB5:
	call	_ZNSt16invalid_argumentC1EPKc
.LEHE5:
	jmp	.L68
.L72:
	mov	ecx, 16
	call	__cxa_allocate_exception
	lea	rdx, .LC4[rip]
	mov	rcx, rax
	mov	rbx, rax
.LEHB6:
	call	_ZNSt13runtime_errorC1EPKc
.LEHE6:
	lea	r8, _ZNSt13runtime_errorD1Ev[rip]
	mov	rcx, rbx
	lea	rdx, _ZTISt13runtime_error[rip]
.LEHB7:
	call	__cxa_throw
.L62:
.L69:
	mov	rsi, rax
	mov	rcx, rbx
	call	__cxa_free_exception
	mov	rcx, rsi
	call	_Unwind_Resume
.LEHE7:
.L61:
	jmp	.L69
.L60:
	jmp	.L69
	.seh_handler	__gxx_personality_seh0, @unwind, @except
	.seh_handlerdata
.LLSDA6983:
	.byte	0xff
	.byte	0xff
	.byte	0x1
	.uleb128 .LLSDACSE6983-.LLSDACSB6983
.LLSDACSB6983:
	.uleb128 .LEHB2-.LFB6983
	.uleb128 .LEHE2-.LEHB2
	.uleb128 0
	.uleb128 0
	.uleb128 .LEHB3-.LFB6983
	.uleb128 .LEHE3-.LEHB3
	.uleb128 .L62-.LFB6983
	.uleb128 0
	.uleb128 .LEHB4-.LFB6983
	.uleb128 .LEHE4-.LEHB4
	.uleb128 0
	.uleb128 0
	.uleb128 .LEHB5-.LFB6983
	.uleb128 .LEHE5-.LEHB5
	.uleb128 .L61-.LFB6983
	.uleb128 0
	.uleb128 .LEHB6-.LFB6983
	.uleb128 .LEHE6-.LEHB6
	.uleb128 .L60-.LFB6983
	.uleb128 0
	.uleb128 .LEHB7-.LFB6983
	.uleb128 .LEHE7-.LEHB7
	.uleb128 0
	.uleb128 0
.LLSDACSE6983:
	.text
	.seh_endproc
	.globl	_ZTSSt9exception
	.section	.rdata$_ZTSSt9exception,"dr"
	.linkonce same_size
	.align 8
_ZTSSt9exception:
	.ascii "St9exception\0"
	.globl	_ZTISt9exception
	.section	.rdata$_ZTISt9exception,"dr"
	.linkonce same_size
	.align 8
_ZTISt9exception:
	.quad	_ZTVN10__cxxabiv117__class_type_infoE+16
	.quad	_ZTSSt9exception
	.globl	_ZTSSt11logic_error
	.section	.rdata$_ZTSSt11logic_error,"dr"
	.linkonce same_size
	.align 16
_ZTSSt11logic_error:
	.ascii "St11logic_error\0"
	.globl	_ZTISt11logic_error
	.section	.rdata$_ZTISt11logic_error,"dr"
	.linkonce same_size
	.align 8
_ZTISt11logic_error:
	.quad	_ZTVN10__cxxabiv120__si_class_type_infoE+16
	.quad	_ZTSSt11logic_error
	.quad	_ZTISt9exception
	.globl	_ZTSSt16invalid_argument
	.section	.rdata$_ZTSSt16invalid_argument,"dr"
	.linkonce same_size
	.align 16
_ZTSSt16invalid_argument:
	.ascii "St16invalid_argument\0"
	.globl	_ZTISt16invalid_argument
	.section	.rdata$_ZTISt16invalid_argument,"dr"
	.linkonce same_size
	.align 8
_ZTISt16invalid_argument:
	.quad	_ZTVN10__cxxabiv120__si_class_type_infoE+16
	.quad	_ZTSSt16invalid_argument
	.quad	_ZTISt11logic_error
	.globl	_ZTSSt13runtime_error
	.section	.rdata$_ZTSSt13runtime_error,"dr"
	.linkonce same_size
	.align 16
_ZTSSt13runtime_error:
	.ascii "St13runtime_error\0"
	.globl	_ZTISt13runtime_error
	.section	.rdata$_ZTISt13runtime_error,"dr"
	.linkonce same_size
	.align 8
_ZTISt13runtime_error:
	.quad	_ZTVN10__cxxabiv120__si_class_type_infoE+16
	.quad	_ZTSSt13runtime_error
	.quad	_ZTISt9exception
	.section .rdata,"dr"
	.align 32
.LC0:
	.quad	1
	.quad	1
	.quad	1
	.quad	1
	.ident	"GCC: (x86_64-win32-seh-rev0, Built by MinGW-W64 project) 8.1.0"
	.def	__cpu_indicator_init;	.scl	2;	.type	32;	.endef
	.def	_Znwy;	.scl	2;	.type	32;	.endef
	.def	memmove;	.scl	2;	.type	32;	.endef
	.def	_ZdlPv;	.scl	2;	.type	32;	.endef
	.def	_ZSt20__throw_length_errorPKc;	.scl	2;	.type	32;	.endef
	.def	memset;	.scl	2;	.type	32;	.endef
	.def	_Unwind_Resume;	.scl	2;	.type	32;	.endef
	.def	__cpu_indicator_init;	.scl	2;	.type	32;	.endef
	.def	__cxa_allocate_exception;	.scl	2;	.type	32;	.endef
	.def	_ZNSt16invalid_argumentC1EPKc;	.scl	2;	.type	32;	.endef
	.def	_ZNSt16invalid_argumentD1Ev;	.scl	2;	.type	32;	.endef
	.def	__cxa_throw;	.scl	2;	.type	32;	.endef
	.def	_ZNSt13runtime_errorC1EPKc;	.scl	2;	.type	32;	.endef
	.def	_ZNSt13runtime_errorD1Ev;	.scl	2;	.type	32;	.endef
	.def	__cxa_free_exception;	.scl	2;	.type	32;	.endef
	.section	.rdata$.refptr._ZNSt13runtime_errorD1Ev, "dr"
	.globl	.refptr._ZNSt13runtime_errorD1Ev
	.linkonce	discard
.refptr._ZNSt13runtime_errorD1Ev:
	.quad	_ZNSt13runtime_errorD1Ev
	.section	.rdata$.refptr._ZNSt16invalid_argumentD1Ev, "dr"
	.globl	.refptr._ZNSt16invalid_argumentD1Ev
	.linkonce	discard
.refptr._ZNSt16invalid_argumentD1Ev:
	.quad	_ZNSt16invalid_argumentD1Ev
	.section	.rdata$.refptr.__cpu_model, "dr"
	.globl	.refptr.__cpu_model
	.linkonce	discard
.refptr.__cpu_model:
	.quad	__cpu_model
