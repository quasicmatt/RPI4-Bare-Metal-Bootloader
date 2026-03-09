// Raspberry Pi 4 Bare Metal Cache Setup - FIXED
.section .text.boot
.global _start

_start:
    MRS x0, CurrentEL
    AND x0, x0, #0xC
    CMP x0, #8
    B.NE hang

    // Linker symbol for safe stack placement
    LDR x0, =__stack_start
    ADD x0, x0, #0x4000   // 16KB Stack
    MOV sp, x0

    // 1. Disable MMU and caches
    MRS x0, SCTLR_EL2
    BIC x0, x0, #(1 << 0)   // M
    BIC x0, x0, #(1 << 2)   // C
    BIC x0, x0, #(1 << 12)  // I
    MSR SCTLR_EL2, x0
    ISB

    // 2. Invalidate I-Cache
    IC IALLU
    DSB SY
    ISB

    // 3. Invalidate D-Cache (Standard ARMv8 Loop)
    BL invalidate_dcache_all

    // 4. Invalidate TLB
    TLBI ALLE2
    DSB SY
    ISB

    // 5. Set up MAIR_EL2 (FIXED)
    // Attr0 (bits 7:0)   = 0xFF (Normal, Write-Back Cacheable) -> RAM
    // Attr1 (bits 15:8)  = 0x04 (Device-nGnRnE) -> Peripherals
    // Attr2 (bits 23:16) = 0x44 (Normal, Non-Cacheable)
    LDR x0, =0x00000000004404FF  // <--- FIXED ORDER
    MSR MAIR_EL2, x0

    // 6. Set up page tables (Uses Linker Script Origin)
    LDR x0, =page_tables
    MSR TTBR0_EL2, x0

    // 7. Configure TCR_EL2
    MOV x0, #(64 - 32)       // T0SZ
    ORR x0, x0, #(0b01 << 8) // IRGN0 (WB WA)
    ORR x0, x0, #(0b01 << 10)// ORGN0 (WB WA)
    ORR x0, x0, #(0b11 << 12)// SH0 (Inner Shareable)
    ORR x0, x0, #(1 << 23)   // TBI
    MSR TCR_EL2, x0
    ISB

    // 8. Enable MMU and caches
    MRS x0, SCTLR_EL2
    ORR x0, x0, #(1 << 0)    // M (MMU)
    ORR x0, x0, #(1 << 2)    // C (Data Cache)
    ORR x0, x0, #(1 << 12)   // I (Instruction Cache)
    MSR SCTLR_EL2, x0
    DSB SY
    ISB

    // 9. Clear BSS
    LDR x0, =__bss_start
    LDR x1, =__bss_end
    SUB x1, x1, x0
    BL memzero

    B main

// --- STANDARD ARMV8 CACHE INVALIDATION ---
invalidate_dcache_all:
    MRS x0, CLIDR_EL1
    AND x3, x0, #0x07000000  // Get LoC
    LSR x3, x3, #23
    CBZ x3, finished_dcache

    MOV x10, #0              // Level Iterator

loop_level:
    ADD x2, x10, x10, LSR #1 // x2 = 3 * level
    LSR x1, x0, x2
    AND x1, x1, #7
    CMP x1, #2
    B.LT skip_level          // Skip if no data cache

    LSL x2, x10, #1
    MSR CSSELR_EL1, x2       // Select Level
    ISB

    MRS x1, CCSIDR_EL1       // Read Size/Ways/Sets
    
    // Extract Ways (Bits 3-12 on A72)
    AND x2, x1, #0x1FF8 
    LSR x2, x2, #3           // x2 = Ways - 1

    // Calculate Way Shift (CLZ logic)
    ADD x5, x2, #1           // Ways
    MOV w4, #32
    CLZ w5, w5               // 32-bit CLZ
    SUB w5, w4, w5           // x5 = Bit position of Way

    // Extract Sets (Bits 13-27 on A72)
    AND x4, x1, #0x0FFFE000 
    LSR x4, x4, #13          // x4 = Sets - 1

loop_set:
    MOV x6, x2               // Reset Way Counter (Start at Ways-1)

loop_way:
    // Construct DC ISW Value
    // Way (shifted) | Set (shifted) | Level
    LSL x8, x6, x5           // Position Way
    LSL x9, x4, #6           // Position Set (Log2(64)=6)
    ORR x9, x9, x8
    LSL x11, x10, #1         // Position Level
    ORR x9, x9, x11

    DC ISW, x9

    SUBS x6, x6, #1          // Decrement Way
    B.PL loop_way

    SUBS x4, x4, #1          // Decrement Set
    B.PL loop_set

skip_level:
    ADD x10, x10, #1
    CMP x10, x3
    B.LE loop_level

finished_dcache:
    DSB SY
    ISB
    RET

memzero:
    CMP x1, #0
    B.EQ memzero_done
    STR xzr, [x0], #8
    SUB x1, x1, #8
    B memzero
memzero_done:
    RET

hang:
    WFE
    B hang

// --- MAIN & PAGE TABLES ---
main:
    // GPIO Setup
    LDR x0, =0xFE200000
    LDR w2, [x0, #0x08]      // GPFSEL2
    BIC w2, w2, #(0x7 << 3)
    ORR w2, w2, #(0x1 << 3)
    STR w2, [x0, #0x08]
    
    // Delay
    MOV w9, #0x10000
config_delay:
    SUB w9, w9, #1
    CBNZ w9, config_delay

loop:
    // LED ON
    MOV w1, #(1 << 21)
    STR w1, [x0, #0x1C]      // GPSET0

    MOV w8, #5
delay_on_outer:
    MOV w9, #60
delay_on_inner:
    SUB w9, w9, #1
    CBNZ w9, delay_on_inner
    SUB w8, w8, #1
    CBNZ w8, delay_on_outer
    
    // LED OFF
    MOV w1, #(1 << 21)
    STR w1, [x0, #0x28]      // GPCLR0
    
    MOV w8, #5
delay_off_outer:
    MOV w9, #60
delay_off_inner:
    SUB w9, w9, #1
    CBNZ w9, delay_off_inner
    SUB w8, w8, #1
    CBNZ w8, delay_off_outer
    
    B loop

.section .data
.align 12
page_tables:
    // 0x00000000 - RAM (AttrIdx=0 -> Normal Cacheable)
    .quad 0x00000000 | (1 << 0) | (1 << 10) | (0 << 2) | (0b11 << 8)
    // 0x40000000 - RAM (AttrIdx=0)
    .quad 0x40000000 | (1 << 0) | (1 << 10) | (0 << 2) | (0b11 << 8)
    // 0x80000000 - RAM (AttrIdx=0)
    .quad 0x80000000 | (1 << 0) | (1 << 10) | (0 << 2) | (0b11 << 8)
    // 0xC0000000 - Peripherals (AttrIdx=1 -> Device-nGnRnE)
    // Matches Attr1 in MAIR (0x04)
    .quad 0xC0000000 | (1 << 0) | (1 << 10) | (1 << 2) | (0b00 << 8)
    
    .rept 508
    .quad 0
    .endr