.section .text
.global uart_init
.global debug_break
.global debug_dump
.global uart_putc
.global uart_getc
.global uart_puts
.global uart_getcNB

@ ----------------------------------------------------------------------
@ Constants for Raspberry Pi 4 (BCM2711)
@ ----------------------------------------------------------------------
.equ MMIO_BASE,       0xFE000000        @ Pi 4 IO Base
.equ UART0_BASE,      (MMIO_BASE + 0x201000)
.equ GPIO_BASE,       (MMIO_BASE + 0x200000)

@ UART Registers
.equ UART_DR,         0x00
.equ UART_FR,         0x18
.equ UART_IBRD,       0x24
.equ UART_FBRD,       0x28
.equ UART_LCRH,       0x2C
.equ UART_CR,         0x30
.equ UART_IMSC,       0x38
.equ UART_ICR,        0x44

@ GPIO Registers
.equ GPFSEL1,         0x04              @ GPIO Function Select 1 (Pins 10-19)

@ Flags
.equ UART_FR_TXFF,    (1 << 5)          @ Transmit FIFO full
.equ UART_FR_RXFE,    (1 << 4)          @ Receive FIFO empty

@ ----------------------------------------------------------------------
@ (Usage)
@ ----------------------------------------------------------------------
/*
* include the following two lines at the top of code above global decliration 
    or where ever you prefer to place your externs
*  .extern uart_init
*  .extern debug_break
*  first call bl uart_init to initialize uart
*  after calling uart_init when ever you would like a break point call
*  bl debug_break  this will dump the registers over uart and wait for a response back to continue
*   
*/

hang:
    b hang

@ ----------------------------------------------------------------------
@ THE DEBUGGER ROUTINE
@ ----------------------------------------------------------------------
debug_dump:
    @ SAVE CONTEXT: Push R0-R12 and LR (Link Register/Return Address)
    @ We do not push SP or PC here, though they can be derived.
    push {r0-r12, lr}

    @ Print Header
    ldr r0, =msg_header
    bl uart_puts

    @ We need a pointer to the saved registers on the stack.
    @ Since we just pushed 14 registers (R0-R12 + LR), the current SP
    @ points to R0.
    mov r4, sp          @ R4 now holds the address of saved R0
    mov r5, #0          @ R5 is our register index counter
    mov r12,#0          @using reg 12 as wether to be blocking or not
    b reg_loop

debug_break:
    @ SAVE CONTEXT: Push R0-R12 and LR (Link Register/Return Address)
    @ We do not push SP or PC here, though they can be derived.
    push {r0-r12, lr}

    @ Print Header
    ldr r0, =msg_header
    bl uart_puts

    @ We need a pointer to the saved registers on the stack.
    @ Since we just pushed 14 registers (R0-R12 + LR), the current SP
    @ points to R0.
    mov r4, sp          @ R4 now holds the address of saved R0
    mov r5, #0          @ R5 is our register index counter
    mov r12,#1          @using reg 12 as wether to be blocking or not

reg_loop:
    @ Print "R<Index>: "
    mov r0, #'R'
    bl uart_putc
    
    @ If index < 10, print digit, else print hex (simplified for 0-12)
    cmp r5, #10
    addlt r0, r5, #'0'  @ Make ASCII digit
    subge r0, r5, #10
    addge r0, r0, #'A'  @ Make ASCII letter for R10-R12
    bl uart_putc

    ldr r0, =msg_colon
    bl uart_puts

    @ Load the register value from the stack (at R4 + R5*4)
    ldr r0, [r4, r5, lsl #2] 
    bl uart_hex         @ Print the value

    ldr r0, =msg_newline
    bl uart_puts

    @ Increment loop
    add r5, r5, #1
    cmp r5, #13         @ We have R0-R12 (13 regs)
    blt reg_loop

    @ Print LR (The return address, effectively our "PC" at call time)
    ldr r0, =msg_lr
    bl uart_puts
    ldr r0, [r4, #52]   @ LR is at offset 52 (13 * 4 bytes)
    bl uart_hex
    ldr r0, =msg_newline
    bl uart_puts

    @ WAIT FOR USER
    ldr r0, =msg_wait
    bl uart_puts
    
    cmp r12, #1
    bleq uart_getc        @ Blocking wait for a character
    
    ldr r0, =msg_resume
    bl uart_puts

    @ RESTORE CONTEXT
    pop {r0-r12, lr}    @ Restore everything exactly as it was
    bx lr               @ Return to main code

@ ----------------------------------------------------------------------
@ FIXED Helper: Print 32-bit Hex Value in R0
@ ----------------------------------------------------------------------
uart_hex:
    push {r4, r5, lr}   @ Save r4, r5, and the Link Register
    mov r4, r0          @ Save the value to print into r4
    mov r5, #28         @ Use r5 (safe register) for shift counter

hex_loop:
    mov r0, r4, lsr r5  @ Shift down by r5
    and r0, r0, #0xF    @ Mask lower 4 bits
    cmp r0, #9
    addle r0, r0, #'0'  @ Convert 0-9 to ASCII
    addgt r0, r0, #55   @ Convert 10-15 to ASCII A-F
    bl uart_putc        @ Print it!
    
    subs r5, r5, #4     @ Move to next nibble
    bge hex_loop

    pop {r4, r5, pc}    @ Restore registers and return

@ ----------------------------------------------------------------------
@ UART Primitives (Pi 4 PL011)
@ ----------------------------------------------------------------------
uart_init:
    ldr r0, =UART0_BASE
    
    @ Disable UART first
    mov r1, #0
    str r1, [r0, #UART_CR]

    @ Setup GPIO 14/15 to Alt0 (UART)
    @ On Pi 4, we modify GPFSEL1. 
    ldr r2, =GPIO_BASE
    ldr r1, [r2, #GPFSEL1]
    bic r1, r1, #(7<<12)        @ Clear FSEL14
    bic r1, r1, #(7<<15)        @ Clear FSEL15
    orr r1, r1, #(4<<12)        @ Set FSEL14 to Alt0 (100 binary)
    orr r1, r1, #(4<<15)        @ Set FSEL15 to Alt0 (100 binary)
    str r1, [r2, #GPFSEL1]

    @ NOTE: A full driver would setup Pull-Up/Down resistors here,
    @ but Pi 4 uses different registers than Pi 3. For simplicity,
    @ we assume internal pulls are sufficient or set by bootloader.

   @ Clear interrupts (crucial to write all 1s to clear, not 0)
    ldr r1, =0x7FF
    str r1, [r0, #UART_ICR]

    @ Set Baud Rate to 9600 (Assuming locked 48MHz Clock)
    @ IBRD = 312, FBRD = 32
    mov r1, #312
    str r1, [r0, #UART_IBRD]
    mov r1, #32
    str r1, [r0, #UART_FBRD]

    @ 8 bit, no parity, FIFO enabled
    mov r1, #0x70
    str r1, [r0, #UART_LCRH]

    @ Enable UART, TX, RX
    mov r1, #0x301
    str r1, [r0, #UART_CR]
    
    @ --- ADD THIS AT THE END OF uart_init ---
    @ Enable UART, TX, RX (You already have this)
    mov r1, #0x301
    str r1, [r0, #UART_CR]
    
flush_rx:
    ldr r2, [r0, #UART_FR]
    tst r2, #UART_FR_RXFE      @ Check if RX FIFO is empty
    bne flush_done             @ If empty, we are clean!
    ldr r1, [r0, #UART_DR]     @ Read and discard garbage character
    b flush_rx                 @ Loop until empty
flush_done:
    bx lr
    
uart_putc:
    ldr r1, =UART0_BASE
1:  ldr r2, [r1, #UART_FR]
    tst r2, #UART_FR_TXFF      @ Check if TX FIFO is full
    bne 1b                     @ Wait if full
    str r0, [r1, #UART_DR]     @ Send char
    bx lr

uart_getc:
    ldr r1, =UART0_BASE
1:  ldr r2, [r1, #UART_FR]
    tst r2, #UART_FR_RXFE      @ Check if RX FIFO is empty
    bne 1b                     @ Wait if empty (Blocking)
    ldr r0, [r1, #UART_DR]     @ Read char
    and r0, r0, #0xFF          @ Mask to 8 bits
    bx lr

uart_getcNB:
    ldr r1, =UART0_BASE
    ldr r2, [r1, #UART_FR]
    tst r2, #UART_FR_RXFE      @ Check if RX FIFO is empty
    mov r2, #0
    bne 1f                     @ Wait if empty (Blocking)
    mov r2, #1
1:  ldr r0, [r1, #UART_DR]     @ Read char
    and r0, r0, #0xFF          @ Mask to 8 bits
    mov r1, r2 
    bx lr

uart_puts:
    push {r4, lr}       @ Save r4 and Link Register safely
    mov r4, r0          @ Use r4 (protected!) for string pointer
puts_loop:
    ldrb r0, [r4], #1   @ Load byte and increment address
    cmp r0, #0          @ Check for null terminator
    beq puts_done       @ If zero, we are done
    bl uart_putc        @ Print character
    b puts_loop         @ Loop back
puts_done:
    pop {r4, lr}        @ Restore r4 and return
    bx lr



@ ----------------------------------------------------------------------
@ Data Section
@ ----------------------------------------------------------------------
.section .data
msg_header:  .asciz "\r\n--- DEBUGGER BREAKPOINT ---\r\n"
msg_colon:   .asciz ": 0x"
msg_newline: .asciz "\r\n"
msg_lr:      .asciz "LR: 0x"
msg_wait:    .asciz "Execution Paused. Press any key to continue...\r\n"
msg_resume:  .asciz "Resuming...\r\n"