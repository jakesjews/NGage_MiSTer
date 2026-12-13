@ SPDX-License-Identifier: GPL-3.0-or-later
@ Forward the shifted register and both operands together. Compare each
@ result with the register-shift form, including a zero and an overflow.
	.include "test.inc"
	.text
	.arm
	.global test_main
	.macro	PAIR op, n
	mov	r6, #\n
	cmp	r5, r5
	add	r2, r4, #1
	\op	r3, r5, r2, lsl #\n
	mrs	r9, cpsr
	\op	r7, r5, r2, lsl r6
	mrs	r10, cpsr
	CHECKR	r9, r10
	CHECKR	r3, r7

	ldr	r2, [r8]
	\op	r3, r2, r2, lsl #\n
	\op	r7, r4, r4, lsl r6
	CHECKR	r3, r7

	mov	r2, r4
	\op	r2, r2, r2, lsl #\n
	\op	r2, r2, r2, lsl #\n
	\op	r3, r7, r7, lsl r6
	CHECKR	r2, r3
	cmp	r2, r2
	\op\()ne	r2, r4, r4, lsl #\n
	CHECKR	r2, r3
	add	r11, r11, #1
	.endm
test_main:
	stmfd	sp!, {r4-r11,lr}
	ldr	r4, =0x7fffffff
	ldr	r5, =0x80000003
	ldr	r8, =SCRATCH
	mov	r11, #0
	b	1f
	.ltorg
1:	str	r4, [r8]
	.irp	n, 1,2,3,4,5,6,7,8,31
	PAIR	add, \n
	PAIR	rsb, \n
	.endr
	mov	r4, r4, lsl #1
	cmp	r11, #576
	bls	1b
	STORE_RESULT r11, 0
	CHECKPOINT
	ldmfd	sp!, {r4-r11,pc}
