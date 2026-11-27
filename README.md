# Voyager-X86 Flight Computer

A small, bootable x86 operating-system experiment written in NASM. It models the *roles* of selected Voyager spacecraft subsystems as software objects; it is not a reproduction of Voyager flight hardware or its original flight software.

## Current milestone

- BIOS boot sector loads a fixed 32-sector kernel image from a 1.44 MB floppy layout.
- Kernel enters 32-bit protected mode and writes directly to VGA text memory.
- CCS, FDS, AACS, and RTG are represented as objects with vtables.
- A bytecode-driven `BOOT_DIAGNOSTICS` interpreter dispatches CCS, FDS, AACS, and RTG telemetry commands.
- The sequence cursor is stored independently of callback registers, preventing console/object routines from corrupting interpreter progress.
- Invalid opcodes terminate the sequence with a diagnostic; the normal end opcode prints a completion message.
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

## Command-sequence format

The diagnostic program is a byte stream. Each opcode indexes a validated dispatch table; `0xFF` ends the program.

| Opcode | Command | Action |
|---:|---|---|
| `0x00` | `CCS.REPORT` | Emit CCS telemetry |
| `0x01` | `FDS.SELF_TEST` | Emit FDS telemetry |
| `0x02` | `AACS.STATUS` | Emit AACS telemetry |
| `0x03` | `RTG.READ_POWER` | Emit simulated RTG telemetry |
| `0xFF` | `END` | Finish the sequence |

The interpreter saves its instruction pointer in kernel memory between callbacks because subsystem and console routines use ESI for their own string/object arguments. Unknown opcodes are rejected instead of indexing beyond the dispatch table.

## Repository layout

- `boot/boot.asm` — BIOS boot sector
- `kernel/kernel.asm` — protected-mode entry and kernel startup
- `kernel/console.asm` — VGA text console
- `kernel/subsystems.asm` — subsystem objects and vtables
- `kernel/sequence.asm` — bytecode diagnostic interpreter
- `Makefile` — image build and QEMU run targets
