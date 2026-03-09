/* Linker script for Raspberry Pi 4 bare metal */

/* Entry point */
ENTRY(_start)

/* Memory layout for RPi4 */
MEMORY
{
    /* RPi4 loads kernel at 0x80000 by default */
    ram : ORIGIN = 0x8000, LENGTH = 0x3F000000  /* ~1GB - 0x80000 */
}

SECTIONS
{
    /* Start at load address */
    . = 0x8000;

    /* Boot code section - must come first */
    .text.boot : {
        KEEP(*(.text.boot))
    } > ram

    /* Main code section */
    .text : {
        *(.text)
        *(.text.*)
    } > ram

    /* Read-only data */
    .rodata : {
        *(.rodata)
        *(.rodata.*)
    } > ram

    /* Initialized data */
    .data : {
        *(.data)
        *(.data.*)
    } > ram

    /* Uninitialized data (BSS) */
    .bss (NOLOAD) : {
        __bss_start = .;
        *(.bss)
        *(.bss.*)
        *(COMMON)
        . = ALIGN(16);
        __bss_end = .;
    } > ram

    /* Heap (optional, for dynamic allocation) */
    .heap (NOLOAD) : {
        . = ALIGN(16);
        __heap_start = .;
        . += 0x100000;  /* 1MB heap */
        __heap_end = .;
    } > ram

    /* Stack grows downward from here */
    . = ALIGN(16);
    __stack_start = .;

    /* Discard unwanted sections */
    /DISCARD/ : {
        *(.comment)
        *(.gnu*)
        *(.note*)
        *(.eh_frame*)
    }
}

/* Provide symbols for stack */
__stack_end = ORIGIN(ram) + LENGTH(ram);