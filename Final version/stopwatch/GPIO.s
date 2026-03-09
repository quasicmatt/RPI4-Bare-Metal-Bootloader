/*
 * gpio.s - GPIO Helper Functions for Raspberry Pi 4 (32-bit ARM)
 * 
 * Provides functions for:
 * - Setting GPIO pin function (input/output)
 * - Setting pin high/low
 * - Reading pin state
 * 
 * GPIO Memory Map (BCM2711):
 * Base: 0xFE200000 (note: different from Pi 3!)
 * GPFSEL0-5: Function select (0x00-0x14)
 * GPSET0-1: Set pins (0x1C-0x20)
 * GPCLR0-1: Clear pins (0x28-0x2C)
 * GPLEV0-1: Read pin level (0x34-0x38)
 */

.global gpio_set_function
.global gpio_set
.global gpio_clear
.global gpio_read

// GPIO base address for Raspberry Pi 4
.equ GPIO_BASE, 0xFE200000

/*
 * gpio_set_function - Set GPIO pin function
 * Parameters:
 *   r0 = pin number (0-53)
 *   r1 = function code (0=input, 1=output, etc.)
 */
gpio_set_function:
    push    {r4, r5, r6, r7, lr}
    
    // Calculate GPFSEL register: pin / 10
    mov     r2, #10
    // r3 = pin / 10 (register number)
    mov     r3, r0
    mov     r4, #0              // quotient
div_loop1:
    cmp     r3, r2
    blt     div_done1
    sub     r3, r3, r2
    add     r4, r4, #1
    b       div_loop1
div_done1:
    // r4 = register number, r3 = pin % 10
    
    // Calculate bit position: (pin % 10) * 3
    mov     r5, #3
    mul     r3, r3, r5          // r3 = bit position

    // Load GPFSEL register address
    ldr     r5, =GPIO_BASE
    lsl     r4, r4, #2          // r4 = register offset (multiply by 4)
    add     r5, r5, r4          // r5 = register address

    // Read, modify, write
    ldr     r6, [r5]
    mov     r7, #7              // Mask for 3 bits
    lsl     r7, r7, r3
    bic     r6, r6, r7          // Clear bits
    lsl     r1, r1, r3
    orr     r6, r6, r1          // Set new function
    str     r6, [r5]

    pop     {r4, r5, r6, r7, pc}

/*
 * gpio_set - Set GPIO pin high
 * Parameters:
 *   r0 = pin number (0-53)
 */
gpio_set:
    push    {r1, r2, lr}
    
    ldr     r1, =GPIO_BASE
    
    // Determine which register (GPSET0 or GPSET1)
    cmp     r0, #32
    bge     gpio_set_high
    
    // GPSET0 (pins 0-31)
    add     r1, r1, #0x1C       // GPSET0 offset
    mov     r2, #1
    lsl     r2, r2, r0
    str     r2, [r1]
    pop     {r1, r2, pc}

gpio_set_high:
    // GPSET1 (pins 32-53)
    add     r1, r1, #0x20       // GPSET1 offset
    sub     r0, r0, #32
    mov     r2, #1
    lsl     r2, r2, r0
    str     r2, [r1]
    pop     {r1, r2, pc}

/*
 * gpio_clear - Set GPIO pin low
 * Parameters:
 *   r0 = pin number (0-53)
 */
gpio_clear:
    push    {r1, r2, lr}
    
    ldr     r1, =GPIO_BASE
    
    // Determine which register (GPCLR0 or GPCLR1)
    cmp     r0, #32
    bge     gpio_clear_high
    
    // GPCLR0 (pins 0-31)
    add     r1, r1, #0x28       // GPCLR0 offset
    mov     r2, #1
    lsl     r2, r2, r0
    str     r2, [r1]
    pop     {r1, r2, pc}

gpio_clear_high:
    // GPCLR1 (pins 32-53)
    add     r1, r1, #0x2C       // GPCLR1 offset
    sub     r0, r0, #32
    mov     r2, #1
    lsl     r2, r2, r0
    str     r2, [r1]
    pop     {r1, r2, pc}

/*
 * gpio_read - Read GPIO pin state
 * Parameters:
 *   r0 = pin number (0-53)
 * Returns:
 *   r0 = pin state (0 or 1)
 */
gpio_read:
    push    {r1, r2, lr}
    
    ldr     r1, =GPIO_BASE
    
    // Determine which register (GPLEV0 or GPLEV1)
    cmp     r0, #32
    bge     gpio_read_high
    
    // GPLEV0 (pins 0-31)
    add     r1, r1, #0x34       // GPLEV0 offset
    ldr     r2, [r1]
    lsr     r2, r2, r0
    and     r0, r2, #1
    pop     {r1, r2, pc}

gpio_read_high:
    // GPLEV1 (pins 32-53)
    add     r1, r1, #0x38       // GPLEV1 offset
    sub     r0, r0, #32
    ldr     r2, [r1]
    lsr     r2, r2, r0
    and     r0, r2, #1
    pop     {r1, r2, pc}
