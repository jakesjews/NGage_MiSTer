@ SPDX-License-Identifier: GPL-3.0-or-later
@ Keep a load or store with write-back in W while two younger writes
@ occupy M and the skid slot. The first instruction entering S during
@ the wait must see the updated base, even if it misses W's live bypass.
@ Check every distance across that boundary, an overwritten destination,
@ a failed conditional producer and a fault that must cancel both slots.
	.include "test.inc"
	.include "mmu.inc"
	.text
	.arm
	.global test_main

	.macro PAIR gap
	mov	r10, #4
.Lagain\@:
	mov	r0, r8
	mov	r1, #0
	mov	r2, #1
	mov	r3, #3
	cmp	r3, #3
	ldr	r1, [r0], #4
	add	r2, r3, #8
	add	r3, r2, #5
	.rept	\gap
	nop
	.endr
	add	r4, r0, r2
	sub	r5, r0, r8
	add	r6, r1, r3
	ldr	r7, [r0], #4
	sub	r4, r4, r8
	CHECK	r4, 15
	CHECK	r5, 4
	CHECK	r6, 0x51
	CHECK	r7, 0x72
	sub	r0, r0, r8
	CHECK	r0, 8

	mov	r0, r8
	mov	r1, #0x39
	cmp	r1, #0x39
	str	r1, [r0], #8
	add	r2, r1, #1
	addne	r2, r1, #2
	.rept	\gap
	nop
	.endr
	sub	r3, r0, r8
	str	r2, [r0], #4
	ldr	r4, [r0, #-4]
	ldr	r5, [r8]
	mov	r6, #0x41
	str	r6, [r8]
	CHECK	r2, 0x3a
	CHECK	r3, 8
	CHECK	r4, 0x3a
	CHECK	r5, 0x39
	sub	r0, r0, r8
	CHECK	r0, 12
	subs	r10, r10, #1
	bne	.Lagain\@
	.endm

test_main:
	stmfd	sp!, {r4-r11, lr}
	bl	mmu_on
	@ Cache the instructions. The original test words stay uncached.
	SECT	r1, 0, 3, 0, 3
	SETL1	0, r1
	SECT	r1, 0x00500000, 3, 0, 3
	SETL1	0x00500000, r1
	SECT	r1, 0x00500000, 3, 0, 0
	SETL1	0x20000000, r1
	TLBFLUSH
	mrc	p15, 0, r0, c1, c0, 0
	orr	r0, r0, #CR_C
	orr	r0, r0, #CR_I
	mcr	p15, 0, r0, c1, c0, 0
	ldr	r8, =SCRATCH
	mov	r0, #0x41
	str	r0, [r8]
	mov	r0, #0x72
	str	r0, [r8, #4]
	.irp n, 0, 1, 2, 3, 4, 5
	PAIR	\n
	.endr
	CHECKPOINT
	b	.Lbase
	.ltorg
.Lbase:
	@ A load in W supplies a new address in S. The older load can
	@ still miss or block. The dependent operation must wait in A
	@ for the same address in the ALU and cache address registers.
	@ Each pointer occupies a fresh line, then runs warm as well.
	.macro BASEUSE gap
	.rept 4
	str	r8, [r5], #16
	.endr
	mov	r10, #2
.Lpass\@:
	mov	r0, #0
	ldr	r0, [r9]
	.rept \gap
	nop
	.endr
	ldr	r0, [r0, #4]
	CHECK	r0, 0x72
	mov	r0, #0
	ldr	r0, [r9, #16]
	.rept \gap
	nop
	.endr
	ldmia	r0!, {r1-r2}
	CHECK	r1, 0x41
	CHECK	r2, 0x72
	sub	r3, r0, r8
	CHECK	r3, 8
	mov	r0, #0
	mov	r1, #0x39
	ldr	r0, [r9, #32]
	.rept \gap
	nop
	.endr
	str	r1, [r0], #4
	sub	r2, r0, r8
	CHECK	r2, 4
	ldr	r3, [r8]
	CHECK	r3, 0x39
	mov	r0, #0
	mov	r1, #0x41
	ldr	r0, [r9, #48]
	.rept \gap
	nop
	.endr
	swp	r2, r1, [r0]
	CHECK	r2, 0x39
	ldr	r3, [r8]
	CHECK	r3, 0x41
	subs	r10, r10, #1
	bne	.Lpass\@
	add	r9, r9, #64
	b	.Lpool\@
	.ltorg
.Lpool\@:
	.endm
	@ The upper alias populates RAM without warming the read path.
	mov	r9, #0x00500000
	mov	r5, #0x20000000
	.irp n, 0, 1, 2, 3, 4, 5
	BASEUSE	\n
	.endr
	CHECKPOINT
	@ The faulting instruction must leave its base and destination
	@ unchanged. The handler skips that instruction and retries the
	@ younger ones using the committed values.
	ldr	r0, =0x30000000
	mov	r1, #13
	mov	r2, #15
	ldr	r1, [r0], #4
	add	r2, r2, #1
	add	r3, r1, r2
	sub	r4, r0, #0x30000000
	CHECK	r0, 0x30000000
	CHECK	r1, 13
	CHECK	r2, 16
	CHECK	r3, 29
	CHECK	r4, 0
	DABT	5, 0x30000000
	CHECKPOINT
	ldmfd	sp!, {r4-r11, pc}
	.ltorg
