NASM ?= nasm
QEMU ?= qemu-system-i386
PYTHON ?= python3
BUILD := build
IMAGE := $(BUILD)/voyager-x86.img
SEQUENCE ?= sequences/BOOT_DIAGNOSTICS.seq
KERNEL_SECTORS := 32
KERNEL_BYTES := 16384

.PHONY: all run clean check FORCE
all: $(IMAGE)

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/boot.bin: boot/boot.asm | $(BUILD)
	$(NASM) -f bin $< -o $@
	test $$(wc -c < $@) -eq 512

$(BUILD)/boot_diagnostics.inc: $(SEQUENCE) tools/assemble_sequence.py FORCE | $(BUILD)
	$(PYTHON) tools/assemble_sequence.py $(SEQUENCE) $@

FORCE:

$(BUILD)/kernel.bin: kernel/kernel.asm kernel/console.asm kernel/subsystems.asm kernel/sequence.asm $(BUILD)/boot_diagnostics.inc | $(BUILD)
	$(NASM) -I./ -f bin $< -o $@
	test $$(wc -c < $@) -le $(KERNEL_BYTES)

$(IMAGE): $(BUILD)/boot.bin $(BUILD)/kernel.bin
	dd if=/dev/zero of=$@ bs=512 count=2880 status=none
	dd if=$(BUILD)/boot.bin of=$@ conv=notrunc status=none
	dd if=$(BUILD)/kernel.bin of=$@ bs=512 seek=1 conv=notrunc status=none

check: all
	@echo "Image built: $(IMAGE)"
	@echo "Boot sector: 512 bytes; kernel limit: $(KERNEL_BYTES) bytes"

run: all
	$(QEMU) -drive format=raw,file=$(IMAGE),if=floppy

clean:
	rm -rf $(BUILD)
