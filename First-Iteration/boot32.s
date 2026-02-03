// Raspberry Pi 4 Bare Metal - Cache & MMU Setup
// Stack: 0x4000000 (64MB) | Load Address: 0x8000

.section .text.boot
.global _start

_start:
    // ----------------------------------------------------------------
    // 1. MODE SWITCH & SMP CONFIGURATION
    // ----------------------------------------------------------------
    
    // Enable SMP Bit (ACTLR[6]) in HYP mode before switching
    // Required for inner-cache coherency
    mrc p15, 0, r0, c1, c0, 1    
    orr r0, r0, #0x40            
    mcr p15, 0, r0, c1, c0, 1    
    isb

    // Switch from HYP to SVC Mode
    mrs r0, cpsr
    and r0, r0, #0x1F
    cmp r0, #0x1A                
    bne .setup_stack             

    adr r1, .in_svc              
    msr ELR_hyp, r1      
    
    mrs r0, cpsr         
    bic r0, r0, #0x1F    
    orr r0, r0, #0x13            // SVC Mode
    orr r0, r0, #0xC0            // Disable Interrupts
    msr SPSR_hyp, r0     
    eret

.in_svc:
.setup_stack:
    // ----------------------------------------------------------------
    // 2. STACK INITIALIZATION
    // ----------------------------------------------------------------
    // Stack placed at 64MB to avoid clashing with code at 0x8000
    ldr sp, =0x4000000

    // ----------------------------------------------------------------
    // 3. CACHE & MMU SETUP
    // ----------------------------------------------------------------
    
    // Disable MMU, Caches, Branch Prediction
    mrc p15, 0, r0, c1, c0, 0
    
    // Use register for mask to prevent invalid constant error
    ldr r1, =0x1005              
    bic r0, r0, r1
    
    bic r0, r0, #0x800           
    mcr p15, 0, r0, c1, c0, 0
    isb

    // Invalidate L1 Instruction Cache
    mov r0, #0
    mcr p15, 0, r0, c7, c5, 0    // ICIALLU
    mcr p15, 0, r0, c7, c5, 6    // BPIALL
    dsb
    isb

    // Invalidate Data Cache
    bl invalidate_dcache_all

    // Invalidate TLB
    mov r0, #0
    mcr p15, 0, r0, c8, c7, 0    // TLBIALL
    dsb
    isb

    // Set Domain Access Control (Client)
    mov r0, #1
    mcr p15, 0, r0, c3, c0, 0    

    // Set Translation Table Base (TTBR0/1)
    ldr r0, =page_table_l1
    orr r0, r0, #0x00            
    mcr p15, 0, r0, c2, c0, 0    
    mcr p15, 0, r0, c2, c0, 1    

    // Set Translation Table Control (TTBCR)
    mov r0, #0
    mcr p15, 0, r0, c2, c0, 2    

    dsb
    isb

    // Enable MMU, Caches, Branch Prediction
    mrc p15, 0, r0, c1, c0, 0
    orr r0, r0, #0x1             // Enable MMU
    orr r0, r0, #0x4             // Enable D-Cache
    orr r0, r0, #0x1000          // Enable I-Cache
    orr r0, r0, #0x800           // Enable Branch Prediction
    mcr p15, 0, r0, c1, c0, 0
    isb

    // Jump to Main
    b main

// ----------------------------------------------------------------
// Helper: Invalidate Data Cache
// ----------------------------------------------------------------
invalidate_dcache_all:
    push {r0-r12, lr}            

    mrc p15, 1, r0, c0, c0, 1    
    mov r3, #0x7000000
    ands r3, r0, r3              
    mov r3, r3, lsr #23          
    beq finished_dcache

    mov r10, #0                  

loop_level:
    add r2, r10, r10, lsl #1     
    mov r1, r0, lsr r2           
    and r1, r1, #7
    cmp r1, #2
    blt skip_level

    mov r2, r10, lsl #1
    mcr p15, 2, r2, c0, c0, 0    
    isb

    mrc p15, 1, r1, c0, c0, 0    

    and r11, r1, #7
    add r11, r11, #4             

    mov r2, #0x7FFF
    and r2, r1, r2, lsl #13
    mov r2, r2, lsr #13          

    mov r4, #0x3FF
    and r4, r1, r4, lsl #3
    mov r4, r4, lsr #3           

    clz r5, r4                   

loop_set:
    mov r6, r4                   

loop_way:
    lsl r7, r6, r5               
    lsl r8, r2, r11              
    orr r7, r7, r8
    lsl r9, r10, #1              
    orr r7, r7, r9

    mcr p15, 0, r7, c7, c6, 2    

    subs r6, r6, #1
    bge loop_way

    subs r2, r2, #1
    bge loop_set

skip_level:
    add r10, r10, #1
    cmp r10, r3
    ble loop_level

finished_dcache:
    dsb
    isb
    pop {r0-r12, pc}

// ----------------------------------------------------------------
// Main 
// ----------------------------------------------------------------
main:
    ldr r0, =0xFE200000

    // Configure GPIO 21 as Output
    ldr r2, [r0, #0x08]
    bic r2, r2, #(0x7 << 3)
    orr r2, r2, #(0x1 << 3)
    str r2, [r0, #0x08]
    dsb

loop:
    // LED ON
    ldr r1, =0x200000
    str r1, [r0, #0x1C]
    dsb

    // Delay
    mov r8, #50000
delay_on_outer:
    mov r9, #0x60000
delay_on_inner:
    subs r9, r9, #1
    bne delay_on_inner
    subs r8, r8, #1
    bne delay_on_outer

    // LED OFF
    ldr r1, =0x200000
    str r1, [r0, #0x28]
    dsb

    // Delay
    mov r8, #50000
delay_off_outer:
    mov r9, #0x60000
delay_off_inner:
    subs r9, r9, #1
    bne delay_off_inner
    subs r8, r8, #1
    bne delay_off_outer

    b loop

// ----------------------------------------------------------------
// Page Table
// ----------------------------------------------------------------
.section .data
.align 14

page_table_l1:
    .macro pte_entry base, count, flags
    .set addr, \base
    .rept \count
    .long addr | \flags
    .set addr, addr + 0x100000
    .endr
    .endm

    // RAM (Normal Cacheable)
    pte_entry 0x00000000, 3072, 0x00000C0E 
    
    // Peripherals (Device Shareable) - Covers 0xC0000000 mapped to 0xC0000000 physical
    // Note: The hardware address 0xFE200000 is covered by this range (starts at 3GB)
    pte_entry 0xC0000000, 1024, 0x00010C06