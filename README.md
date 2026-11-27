# Voyager-X86 Flight Computer

A small, bootable x86 operating-system experiment written in NASM. It models the *roles* of selected Voyager spacecraft subsystems as software objects; it is not a reproduction of Voyager flight hardware or its original flight software.

## Current milestone

- BIOS boot sector loads a fixed 32-sector kernel image from a 1.44 MB floppy layout.
- Kernel enters 32-bit protected mode and writes directly to VGA text memory.
- CCS, FDS, AACS, and RTG are represented as objects with vtables.
- A bytecode-driven `BOOT_DIAGNOSTICS` interpreter dispatches CCS, FDS, AACS, and RTG telemetry commands.
- RTG telemetry is explicitly simulated; this project runs on a PC emulator.

## Requirements

- NASM
- GNU Make
- QEMU system emulator (`qemu-system-i386`)

On Debian/Ubuntu:

```sh
sudo apt-get install nasm make qemu-system-x86
```

## Build and run

```sh
make
make check
make run
```

The disk image is written to `build/voyager-x86.img`. It is a raw 1.44 MB floppy image suitable for QEMU.

## Boot layout and limits

The boot sector is at LBA 0. It reads sectors 2 onward using legacy floppy CHS geometry (18 sectors/track, two heads), loading 32 sectors to physical address 0x10000. The flat kernel is assembled for that address and must remain at or below 16 KiB. This intentionally small loader is a development baseline, not a general-purpose disk driver.

## Object model

Each subsystem object has four 32-bit fields:

| Offset | Field | Meaning |
|---:|---|---|
| 0 | vtable | Pointer to four callback addresses |
| 4 | status | Offline or ready |
| 8 | flags | Reserved capability/status bits |
| 12 | last_error | Reserved error code |

Each vtable contains initialize, execute, shutdown, and telemetry callbacks.

## Command-sequence direction

The current diagnostic sequence is compiled into the kernel as a small opcode stream. The interpreter validates each opcode and dispatches through a function table. The next milestone is a text sequence parser supporting commands such as `CCS.INIT`, `FDS.SELF_TEST`, `AACS.STATUS`, `RTG.READ_POWER`, `WAIT`, and `END`, followed by serial-console input and interrupt-driven timing.

## Repository layout

- `boot/boot.asm` — BIOS boot sector
- `kernel/kernel.asm` — protected-mode entry and kernel startup
- `kernel/console.asm` — VGA text console
- `kernel/subsystems.asm` — subsystem objects and vtables
- `kernel/sequence.asm` — initial diagnostic sequence
- `Makefile` — image build and QEMU run targets
