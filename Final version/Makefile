# Makefile for Raspberry Pi 4 Bare Metal

# Toolchain - use bare metal toolchain
# Try aarch64-none-elf first, fall back to aarch64-elf
#PREFIX ?= aarch64-none-elf-
PREFIX ?= arm-none-eabi-
# Uncomment the line below if you have aarch64-elf instead
# PREFIX = aarch64-elf-

AS = $(PREFIX)as
LD = $(PREFIX)ld
OBJCOPY = $(PREFIX)objcopy
OBJDUMP = $(PREFIX)objdump

# Target
TARGET = kernel8

# Source files
ASM_SOURCES = bootstrap32.S debugger.S MainProgram.S gpio.S timer.S 
OBJECTS = $(ASM_SOURCES:.S=.o)

# Flags
ASFLAGS = -mcpu=cortex-a72
LDFLAGS = -T linker.ld

# Build rules
all: $(TARGET).img

$(TARGET).img: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@
	@echo "Created kernel image: $(TARGET).img"
	@ls -lh $(TARGET).img

$(TARGET).elf: $(OBJECTS) linker.ld
	$(LD) $(LDFLAGS) $(OBJECTS) -o $@
	$(OBJDUMP) -D $@ > $(TARGET).list
	@echo "Created ELF file and disassembly listing"

%.o: %.S
	$(AS) $(ASFLAGS) $< -o $@



# Deploy to SD card (adjust /media/sdcard to your mount point)
deploy: $(TARGET).img
	@echo "Copy $(TARGET).img to your SD card boot partition as kernel8.img"
	@echo "Example: cp $(TARGET).img /media/sdcard/kernel8.img"

# Clean build artifacts
clean:
	rm -f $(OBJECTS) $(TARGET).elf $(TARGET).img $(TARGET).list

# Show information about the built binary
info: $(TARGET).elf
	@echo "=== Sections ==="
	$(PREFIX)size $<
	@echo ""
	@echo "=== Symbol Table ==="
	$(PREFIX)nm -n $< | head -20

.PHONY: all clean deploy info
