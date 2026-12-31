	.file	"distance.cpp"                   # GCC 8.1.0  -std=c++17 -O2 -S -masm=intel    单字 Myers 从 .L38 开始读，再看 .L37。
	.intel_syntax noprefix
	.text
	.align 2
	.p2align 4,,15
	.globl	_ZN8Distance7computeERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_
	.def	_ZN8Distance7computeERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_;	.scl	2;	.type	32;	.endef
	.seh_proc	_ZN8Distance7computeERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_
_ZN8Distance7computeERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_:
.LFB1818:
	push	r15
	.seh_pushreg	r15
	mov	eax, 6232
	push	r14
	.seh_pushreg	r14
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
	call	___chkstk_ms
	sub	rsp, rax
	.seh_stackalloc	6232
	.seh_endprologue
	mov	rbp, QWORD PTR 8[rdx]
	mov	rdi, QWORD PTR 8[r8]
	test	rbp, rbp
	mov	r14, rdx
	mov	r12, r8
	je	.L1
	test	rdi, rdi
	je	.L39
	cmp	rbp, 64
	ja	.L79                                # pattern 超过 64 字节时跳转到多字版本
	lea	rcx, 80[rsp]
	mov	r8d, 2048
	xor	edx, edx
	call	memset
	mov	r8, QWORD PTR [r14]
	xor	eax, eax
	mov	r10d, 1
	mov	rcx, rax
	.p2align 4,,10
.L35:                                   # 生成 Peq[pattern[i]]
	movzx	eax, BYTE PTR [r8+rcx]
	mov	rdx, r10
	sal	rdx, cl
	add	rcx, 1
	or	QWORD PTR 80[rsp+rax*8], rdx
	cmp	rcx, rbp
	jne	.L35
	mov	r8, QWORD PTR [r12]
	mov	rax, rcx
	mov	rbx, -1                            # Pv = 全 1
	lea	ecx, -1[rcx]
	sal	r10, cl                            # last = 1 << (m-1)
	xor	ecx, ecx
	mov	rsi, rcx                           # Mv = 0
	lea	r11, [rdi+r8]
	mov	rdi, rax                           # score = m
	jmp	.L38                               # 第一轮从 .L38 开始
	.p2align 4,,10
.L80:                                   # Ph 的最后一个有效 bit 为 1
	add	rdi, 1                             # ++score
.L37:                                   # 两条计分路径在这里汇合，更新下一轮状态
	lea	rcx, 1[rcx+rcx]                    # Ph = 2*Ph + 1，lea 在这里做算术，不访问内存
	mov	rbx, r9
	add	rax, rax                           # Mh = 2*Mh，相当于左移一位
	or	rbx, rcx                            # Xv | Ph
	mov	rsi, r9
	add	r8, 1                              # 指针前进一个 text 字节
	not	rbx
	and	rsi, rcx                           # Mv = Xv & Ph
	or	rbx, rax                            # Pv = Mh | ~(Xv | Ph)
	cmp	r11, r8
	je	.L1                                 # text 读完就返回，否则顺序执行 .L38
.L38:                                   # 本轮入口。rbx=Pv，rsi=Mv，rdi=score，r10=last
	movzx	eax, BYTE PTR [r8]               # 读取当前字符，零扩展
	mov	rax, QWORD PTR 80[rsp+rax*8]       # rax = Eq = Peq[ch]
	mov	rdx, rax
	mov	r9, rax
	and	rdx, rbx                           # rdx = Eq & Pv
	or	r9, rsi                             # r9 = Xv = Eq | Mv
	add	rdx, rbx                           # rdx = (Eq & Pv) + Pv
	xor	rdx, rbx                           # rdx ^= Pv
	or	rax, rdx                            # rax = Xh
	mov	rcx, rax
	and	rax, rbx                           # rax = Mh
	or	rcx, rbx
	not	rcx
	or	rcx, rsi                            # rcx = Ph
	test	r10, rcx                          # 检测 Ph & last，结果只写入标志位
	jne	.L80                               # 非零则跳转到加分路径
	mov	rdx, r10
	and	rdx, rax                           # rdx = Mh & last
	cmp	rdx, 1                             # 无符号比较，只有 rdx 为 0 时 CF=1
	adc	rdi, -1                            # score = score - 1 + CF，命中 Mh 时减一
	jmp	.L37                               # 转到移位和状态更新
	.p2align 4,,10
.L39:
	mov	rdi, rbp
.L1:
	mov	rax, rdi
	add	rsp, 6232
	pop	rbx
	pop	rsi
	pop	rdi
	pop	rbp
	pop	r12
	pop	r13
	pop	r14
	pop	r15
	ret
	.p2align 4,,10
.L79:                                   # 长 pattern 的多字路径，不参与四路对照
	lea	r15, 6224[rsp]
	xor	ebx, ebx
	mov	rax, rbp
	test	bpl, 63
	setne	bl
	shr	rax, 6
	add	rbx, rax
	lea	rax, 80[rsp]
	mov	QWORD PTR 72[rsp], rax
	.p2align 4,,10
.L4:
	mov	QWORD PTR [rax], 0
	add	rax, 24
	mov	QWORD PTR -16[rax], 0
	mov	QWORD PTR -8[rax], 0
	cmp	r15, rax
	jne	.L4
	mov	rdi, QWORD PTR 72[rsp]
	lea	r13, 0[0+rbx*8]
	.p2align 4,,10
.L16:
	mov	rsi, QWORD PTR [rdi]
	mov	rax, QWORD PTR 16[rdi]
	sub	rax, rsi
	sar	rax, 3
	cmp	rbx, rax
	ja	.L81
	mov	rax, QWORD PTR 8[rdi]
	mov	rdx, rax
	sub	rdx, rsi
	sar	rdx, 3
	cmp	rbx, rdx
	jbe	.L40
	cmp	rsi, rax
	je	.L15
	.p2align 4,,10
.L13:
	mov	QWORD PTR [rsi], 0
	add	rsi, 8
	cmp	rax, rsi
	jne	.L13
.L15:
	mov	rcx, rbx
	sub	rcx, rdx
	xor	edx, edx
	.p2align 4,,10
.L14:
	mov	QWORD PTR [rax+rdx*8], 0
	add	rdx, 1
	cmp	rcx, rdx
	jne	.L14
	lea	rax, [rax+rcx*8]
	mov	QWORD PTR 8[rdi], rax
.L11:
	add	rdi, 24
	cmp	r15, rdi
	jne	.L16
	mov	r10, QWORD PTR [r14]
	xor	ecx, ecx
	mov	r9d, 1
	.p2align 4,,10
.L17:
	movzx	eax, BYTE PTR [r10+rcx]
	mov	rdx, rcx
	mov	r8, r9
	sal	r8, cl
	shr	rdx, 6
	add	rcx, 1
	lea	rax, [rax+rax*2]
	mov	rax, QWORD PTR 80[rsp+rax*8]
	or	QWORD PTR [rax+rdx*8], r8
	cmp	rbp, rcx
	jne	.L17
	mov	rcx, r13
.LEHB0:
	call	_Znwy
.LEHE0:
	mov	rsi, rax
	mov	rdx, -1
	xor	eax, eax
	.p2align 4,,10
.L18:
	mov	QWORD PTR [rsi+rax*8], rdx
	add	rax, 1
	cmp	rbx, rax
	jne	.L18
	mov	rcx, r13
.LEHB1:
	call	_Znwy
.LEHE1:
	xor	edx, edx
	.p2align 4,,10
.L20:
	mov	QWORD PTR [rax+rdx*8], 0
	add	rdx, 1
	cmp	rbx, rdx
	jne	.L20
	lea	ecx, -1[rbp]
	mov	edx, 1
	sal	rdx, cl
	mov	QWORD PTR 40[rsp], rdx
	mov	rdx, QWORD PTR 8[r12]
	test	rdx, rdx
	je	.L42
	mov	r14, QWORD PTR [r12]
	lea	rdi, -1[rbx]
	mov	QWORD PTR 56[rsp], rbx
	mov	QWORD PTR 48[rsp], rdi
	mov	rdi, rbp
	add	rdx, r14
	mov	QWORD PTR 64[rsp], rdx
	.p2align 4,,10
.L29:
	movzx	edx, BYTE PTR [r14]
	xor	ecx, ecx
	mov	r11d, 1
	xor	r10d, r10d
	xor	r8d, r8d
	lea	rdx, [rdx+rdx*2]
	mov	r15, QWORD PTR 80[rsp+rdx*8]
	jmp	.L28
	.p2align 4,,10
.L26:
	lea	rdx, [r12+r12]
	lea	rbp, [r9+r9]
	or	r11, rdx
	mov	rdx, rbx
	or	rdx, r11
	and	r11, rbx
	not	rdx
	mov	QWORD PTR [rax+r8*8], r11
	mov	r11, r12
	or	rdx, rbp
	shr	r11, 63
	or	rcx, rdx
	mov	QWORD PTR [rsi+r8*8], rcx
	mov	rcx, r9
	add	r8, 1
	shr	rcx, 63
	cmp	QWORD PTR 56[rsp], r8
	je	.L82
.L28:
	mov	r9, QWORD PTR [rsi+r8*8]
	xor	r13d, r13d
	mov	rbp, QWORD PTR [r15+r8*8]
	mov	r12, QWORD PTR [rax+r8*8]
	mov	rdx, r9
	and	rdx, rbp
	mov	rbx, r12
	or	rbx, rbp
	add	rdx, r9
	setc	r13b
	add	rdx, r10
	setc	r10b
	xor	rdx, r9
	or	rbp, rdx
	mov	rdx, r9
	or	r10d, r13d
	or	rdx, rbp
	and	r9, rbp
	movzx	r10d, r10b
	not	rdx
	or	r12, rdx
	cmp	r8, QWORD PTR 48[rsp]
	jne	.L26
	test	QWORD PTR 40[rsp], r12
	je	.L27
	add	rdi, 1
	jmp	.L26
	.p2align 4,,10
.L40:
	xor	edx, edx
	.p2align 4,,10
.L12:
	mov	QWORD PTR [rsi+rdx*8], 0
	add	rdx, 1
	cmp	rbx, rdx
	jne	.L12
	add	rsi, r13
	cmp	rax, rsi
	je	.L11
	mov	QWORD PTR 8[rdi], rsi
	jmp	.L11
	.p2align 4,,10
.L81:
	mov	rcx, r13
.LEHB2:
	call	_Znwy
.LEHE2:
	lea	rcx, [rax+r13]
	xor	edx, edx
	.p2align 4,,10
.L9:
	mov	QWORD PTR [rax+rdx*8], 0
	add	rdx, 1
	cmp	rbx, rdx
	jne	.L9
	test	rsi, rsi
	mov	QWORD PTR [rdi], rax
	mov	QWORD PTR 8[rdi], rcx
	mov	QWORD PTR 16[rdi], rcx
	je	.L11
	mov	rcx, rsi
	call	_ZdlPv
	jmp	.L11
	.p2align 4,,10
.L27:
	mov	rdx, QWORD PTR 40[rsp]
	and	rdx, r9
	cmp	rdx, 1
	adc	rdi, -1
	jmp	.L26
	.p2align 4,,10
.L82:
	add	r14, 1
	cmp	QWORD PTR 64[rsp], r14
	jne	.L29
.L21:
	mov	rcx, rax
	call	_ZdlPv
	mov	rcx, rsi
	call	_ZdlPv
	mov	rsi, QWORD PTR 72[rsp]
	lea	rbx, 6120[rsi]
	jmp	.L31
	.p2align 4,,10
.L43:
	mov	rbx, rax
.L31:
	mov	rcx, QWORD PTR [rbx]
	test	rcx, rcx
	je	.L30
	call	_ZdlPv
.L30:
	lea	rax, -24[rbx]
	cmp	rsi, rbx
	jne	.L43
	jmp	.L1
.L42:
	mov	rdi, rbp
	jmp	.L21
.L44:
	mov	rbx, rax
	mov	rcx, rsi
	call	_ZdlPv
	mov	rsi, rbx
	lea	rbx, 6224[rsp]
.L34:
	sub	rbx, 24
	mov	rcx, QWORD PTR [rbx]
	test	rcx, rcx
	je	.L33
	call	_ZdlPv
.L33:
	cmp	rbx, QWORD PTR 72[rsp]
	jne	.L34
	mov	rcx, rsi
.LEHB3:
	call	_Unwind_Resume
.LEHE3:
.L45:
.L77:
	lea	rbx, 6224[rsp]
	mov	rsi, rax
	jmp	.L34
.L46:
	jmp	.L77
	.def	__gxx_personality_seh0;	.scl	2;	.type	32;	.endef
	.seh_handler	__gxx_personality_seh0, @unwind, @except
	.seh_handlerdata
.LLSDA1818:
	.byte	0xff
	.byte	0xff
	.byte	0x1
	.uleb128 .LLSDACSE1818-.LLSDACSB1818
.LLSDACSB1818:
	.uleb128 .LEHB0-.LFB1818
	.uleb128 .LEHE0-.LEHB0
	.uleb128 .L45-.LFB1818
	.uleb128 0
	.uleb128 .LEHB1-.LFB1818
	.uleb128 .LEHE1-.LEHB1
	.uleb128 .L44-.LFB1818
	.uleb128 0
	.uleb128 .LEHB2-.LFB1818
	.uleb128 .LEHE2-.LEHB2
	.uleb128 .L46-.LFB1818
	.uleb128 0
	.uleb128 .LEHB3-.LFB1818
	.uleb128 .LEHE3-.LEHB3
	.uleb128 0
	.uleb128 0
.LLSDACSE1818:
	.text
	.seh_endproc
	.align 2
	.p2align 4,,15
	.globl	_ZN8DistanceclERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_
	.def	_ZN8DistanceclERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_;	.scl	2;	.type	32;	.endef
	.seh_proc	_ZN8DistanceclERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_
_ZN8DistanceclERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_:
.LFB1817:
	.seh_endprologue
	jmp	_ZN8Distance7computeERKNSt7__cxx1112basic_stringIcSt11char_traitsIcESaIcEEES7_
	.seh_endproc
	.ident	"GCC: (x86_64-win32-seh-rev0, Built by MinGW-W64 project) 8.1.0"
	.def	memset;	.scl	2;	.type	32;	.endef
	.def	_Znwy;	.scl	2;	.type	32;	.endef
	.def	_ZdlPv;	.scl	2;	.type	32;	.endef
	.def	_Unwind_Resume;	.scl	2;	.type	32;	.endef
