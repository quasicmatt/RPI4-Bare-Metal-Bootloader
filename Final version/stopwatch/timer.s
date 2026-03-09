/*
 * timer.s - ARM Generic Timer Functions for Raspberry Pi 4 (32-bit ARM)
 * 
 * The Raspberry Pi 4 has an ARM Generic Timer that runs at a fixed
 * frequency (typically 54 MHz on Pi 4). This file provides functions
 * to read the timer and create delays.
 * 
 * Timer registers (accessed via CP15 coprocessor):
 * - CNTFRQ: Counter frequency (read-only)
 * - CNTPCT: Physical counter value (64-bit)
 * - CNTP_TVAL: Timer value (counts down)
 * - CNTP_CTL: Timer control
 */

.global timer_init
.global timer_get_ticks
.global timer_wait_ticks
.global timer_wait_msec

/*
 * timer_init - Initialize the timer
 * No parameters required
 */
timer_init:
    push    {r0, lr}
    
    // Enable timer
    mov     r0, #1              // Enable bit
    mcr     p15, 0, r0, c14, c2, 1  // Write CNTP_CTL
    
    pop     {r0, pc}

/*
 * timer_get_ticks - Get current timer value
 * Returns:
 *   r0 = lower 32 bits of tick count
 *   r1 = upper 32 bits of tick count
 */
timer_get_ticks:
    push    {r2, lr}
    
    // Read 64-bit counter (CNTPCT)
    mrrc    p15, 0, r0, r1, c14     // Read CNTPCT into r0 (low) and r1 (high)
    
    pop     {r2, pc}

/*
 * timer_wait_ticks - Wait for specified number of ticks
 * Parameters:
 *   r0 = number of ticks to wait (32-bit)
 */
timer_wait_ticks:
    push    {r1, r2, r3, r4, lr}
    
    // Save target tick count
    mov     r4, r0
    
    // Get current tick count (64-bit)
    mrrc    p15, 0, r0, r1, c14     // r0=low, r1=high
    
    // Calculate target = current + delay
    adds    r2, r0, r4              // Add with carry
    adc     r3, r1, #0              // Add carry to high word
    // r2:r3 now contains target time

timer_wait_loop:
    mrrc    p15, 0, r0, r1, c14     // Get current time
    // Compare: if current < target, keep waiting
    cmp     r1, r3                  // Compare high words
    blt     timer_wait_loop
    bgt     timer_wait_done
    cmp     r0, r2                  // High words equal, compare low
    blt     timer_wait_loop
    
timer_wait_done:
    pop     {r1, r2, r3, r4, pc}

/*
 * timer_wait_msec - Wait for specified milliseconds
 * Parameters:
 *   r0 = milliseconds to wait
 * 
 * Assumes 54 MHz timer frequency (54000 ticks per millisecond)
 */
timer_wait_msec:
    push    {r1, r2, r3, r4, lr}
    
    // Save milliseconds
    mov     r4, r0
    
    // Get timer frequency
    mrc     p15, 0, r1, c14, c0, 0  // Read CNTFRQ
    
    // Calculate ticks per millisecond: freq / 1000
    mov     r2, #1000
    // Integer division r1 / r2
    mov     r3, #0                  // quotient
div_loop_ms:
    cmp     r1, r2
    blt     div_done_ms
    sub     r1, r1, r2
    add     r3, r3, #1
    b       div_loop_ms
div_done_ms:
    // r3 = ticks per millisecond
    
    // Calculate total ticks: msec * ticks_per_msec
    mul     r0, r4, r3
    
    // Wait for ticks
    bl      timer_wait_ticks
    
    pop     {r1, r2, r3, r4, pc}

/*
 * System Timer (alternative to Generic Timer)
 * Base address: 0xFE003000 (BCM2711)
 * CS: Control/Status (0x00)
 * CLO: Counter Lower 32 bits (0x04)
 * CHI: Counter Higher 32 bits (0x08)
 * C0-C3: Compare registers (0x0C-0x18)
 */

.equ SYSTIMER_BASE, 0xFE003000
.equ SYSTIMER_CLO,  0x04
.equ SYSTIMER_C1,   0x10

/*
 * systimer_wait_usec - Wait using system timer (microseconds)
 * Parameters:
 *   r0 = microseconds to wait
 * 
 * System timer runs at 1 MHz, so 1 tick = 1 microsecond
 */
.global systimer_wait_usec
systimer_wait_usec:
    push    {r1, r2, r3, lr}
    
    // Save delay
    mov     r2, r0
    
    // Read current timer value
    ldr     r1, =SYSTIMER_BASE
    ldr     r3, [r1, #SYSTIMER_CLO]
    
    // Calculate target
    add     r2, r3, r2

systimer_wait_loop:
    ldr     r3, [r1, #SYSTIMER_CLO]
    cmp     r3, r2
    blt     systimer_wait_loop
    
    pop     {r1, r2, r3, pc}
