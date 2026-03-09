.extern uart_init
.extern debug_break
.extern timer_init
.extern timer_wait_msec
.extern gpio_clear
.extern debug_dump
.extern uart_getc
.extern uart_getcNB 
.extern uart_putc
.extern uart_puts

.global main

.equ GPIO_BASE, 0xFE200000
.equ GPFSEL2, 0x08

.equ GPIO_21_OUTPUT, 0x8 ;//# 1 << 3

.equ GPFSET0, 0x1c
.equ GPFCLR0, 0x28

.equ GPIOVAL, 0x200000 ;//# 1 << 21

main:
	bl timer_init
	bl uart_init
	bl clear_timer
	
timer_stopped:
	bl uart_getc
	cmp r0,#'s'	
	beq timer_going
	cmp r0, #'c'
	bleq clear_timer
	b timer_stopped

timer_going:
	mov r0,#10
	bl timer_wait_msec
	add r12,r12,#1
	cmp r12,#10
	bne doneadd
	mov r12,#0
	add r11,r11,#1
	cmp r11,#10
	bne doneadd
	mov r11,#0
	add r10,r10,#1
	cmp r10,#10
	bne doneadd
	mov r10,#0
	add r9,r9,#1
	cmp r9,#6
	bne doneadd
	mov r9,#0
	add r8,r8,#1
	cmp r8,#10
	bne doneadd
	mov r8,#0
	add r7,r7,#1
	cmp r7,#6
	bne doneadd
	mov r7,#0	 
doneadd:	
	bl print_timer
	bl uart_getcNB
	cmp r1,#1
	bne timer_going
	cmp r0, #'s'
	beq timer_stopped
	cmp r0, #'c'
	bleq clear_timer
	b timer_going

print_timer:
	//mins
	push {lr}
	mov r0,r7
	add r0, r0, #'0'
	bl uart_putc
	add r0, r0, #'0'
	mov r0,r8
	bl uart_putc
	mov r0,#':'
	bl uart_putc
	//seconds
	mov r0,r9
	add r0, r0, #'0'
	bl uart_putc
	mov r0,r10
	add r0, r0, #'0'
	bl uart_putc
	mov r0,#':'
	bl uart_putc
	//Mseconds
	mov r0,r11
	add r0, r0, #'0'
	bl uart_putc
	mov r0,r12
	add r0, r0, #'0'
	bl uart_putc
    ldr r0, =msg_newline
    bl uart_puts
	pop {lr}
	bx lr

clear_timer:
	mov r6,#0
	mov r7,#0
	mov r8,#0
	mov r9,#0
	mov r10,#0
	mov r11,#0
	mov r12,#0
	bx lr


.section .data
msg_newline: .asciz "\r\n"