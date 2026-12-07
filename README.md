# Voyager-X86 Flight Computer

A small, bootable x86 operating-system experiment written in NASM and styled after Voyager 1. It models selected spacecraft subsystem roles as software objects; it is not a reproduction of Voyager flight hardware or original flight software.

## Current milestone

- BIOS boot sector loads a fixed 32-sector kernel from a 1.44 MB floppy image.
- Kernel enters 32-bit protected mode and writes to VGA text memory.
- CCS, FDS, AACS, RTG, and NAV are represented by objects with vtables.
- A readable command sequence compiles into an embedded bytecode program. Commands invoke each subsystem's execute and telemetry vtable slots; failures abort the sequence.
- After the boot sequence, an interactive command console accepts keyboard commands (polled PS/2 driver, scrolling VGA console, hardware cursor).
- All telemetry is simulated. This project runs on a PC emulator.

## Requirements

- NASM
- Python 3, to compile the readable sequence source
- QEMU (`qemu-system-i386`) to boot the image
- GNU Make for Makefile builds, or PowerShell on Windows

On Debian/Ubuntu:

```sh
sudo apt-get install nasm make python3 qemu-system-x86
```

## Build and run

On Linux or macOS with GNU Make:

```sh
make
make check
make run
```

On Windows PowerShell (this command-line session blocks unsigned scripts, so pass a process-only execution-policy override):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\run.ps1
```

The Windows build also creates `output/Voyager-X86.exe` when MinGW GCC is installed, and copies the boot disk beside it as `output/voyager-x86.img`. Run the EXE to launch the image in QEMU; keep both files together and install QEMU. The bootable OS itself is the disk image, not a Windows executable.

## Ground-control companion

`ground_control/` contains a separate localhost API and browser GUI with a MySQL schema, configuration files, and per-subsystem command handlers for modeled CCS, FDS, AACS, RTG, and navigation systems. Its controls are simulation-only and do not communicate with the bare-metal kernel. See [ground_control/README.md](ground_control/README.md) for setup and API details.

To build a different command sequence, pass its `.seq` file on Windows or set `SEQUENCE` with GNU Make. The selected sequence is compiled into the boot image; runtime disk upload is not implemented yet.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\build.ps1 -SequencePath .\sequences\BOOT_DIAGNOSTICS.seq
```

```sh
make SEQUENCE=sequences/BOOT_DIAGNOSTICS.seq
```

The raw 1.44 MB image is written to `build/voyager-x86.img`. `run.ps1` builds the image and starts the launcher; QEMU can be on `PATH` or installed in its standard Windows folder.

## Boot layout and limits

The boot sector is at LBA 0. It reads sectors 2 onward using legacy floppy CHS geometry (18 sectors per track, two heads), loading 32 sectors to physical address `0x10000`. The flat kernel is assembled for that address and must remain at or below 16 KiB. This small loader is a development baseline, not a general-purpose disk driver.

## Object model

Each subsystem object has five 32-bit fields:

| Offset | Field | Meaning |
|---:|---|---|
| 0 | vtable | Pointer to four callback addresses |
| 4 | status | Offline or ready |
| 8 | flags | Reserved capability/status bits |
| 12 | last_error | Nonzero after a failed execute; cleared by initialize |
| 16 | name | Pointer to the subsystem's display name |

Each vtable contains initialize, execute, shutdown, and telemetry callbacks.

## Command-sequence language

Write one command per line in `sequences/BOOT_DIAGNOSTICS.seq`. Lines beginning with `#` are comments. The compiler validates the source and emits the bytecode include consumed by the kernel.

```text
# Boot telemetry sequence
CCS.REPORT
FDS.SELF_TEST
AACS.STATUS
RTG.READ_POWER
END
```

Supported commands are `CCS.REPORT`, `FDS.SELF_TEST`, `AACS.STATUS`, `RTG.READ_POWER`, and `END`. Every program must terminate with `END`, and commands after `END` are rejected.

## Interactive console

When the boot sequence finishes, the kernel starts a command console at the `VGR-1>` prompt. Commands are case-insensitive. Up arrow recalls the previous command, Esc clears the line, and Backspace edits. Errors are shown in red.

General commands:

| Command | Action |
|---|---|
| `HELP` (or `?`) | List general commands. `HELP CCS`, `HELP FDS`, `HELP AACS`, `HELP RTG`, `HELP NAV` list one subsystem; `HELP ALL` lists everything |
| `STATUS` | Table of every subsystem's state, error code, and counter, plus AACS mode, FDS rate, and RTG power |
| `RUN` | Re-run the stored BOOT_DIAGNOSTICS sequence |
| `SEQ` | List the steps of the stored sequence |
| `TIME` | Read the spacecraft clock from the CMOS real-time clock |
| `VER` | Show flight software version |
| `ECHO <text>` | Print text |
| `CLEAR` (or `CLS`) | Clear the screen |
| `REBOOT` | Restart the flight computer |
| `HALT` | Halt the processor |

Subsystem commands (every subsystem also has `.TLM`, `.INIT`, and `.SHUTDOWN`):

| Command | Action |
|---|---|
| `CCS.REPORT` | Execute a CCS command and report telemetry |
| `FDS.SELF_TEST` | Run the FDS self-test |
| `FDS.SET_SAMPLE_RATE <1-10>` | Set the telemetry sample rate in Hz |
| `AACS.STATUS` | Sample the attitude solution |
| `AACS.HOLD` / `AACS.TRACK` | Set the pointing mode |
| `RTG.READ_POWER` | Acquire a power sample (output decays slowly with use) |
| `NAV.SOLVE` | Generate a navigation fix |
| `<SYS>.TLM` | Read that subsystem's telemetry |
| `<SYS>.INIT` | Bring the subsystem online and clear its error code |
| `<SYS>.SHUTDOWN` | Take the subsystem offline |

Commands sent to an offline subsystem are rejected, and its error code is set by a failed execute. `RUN` aborts if any subsystem in the sequence is offline. The command set matches the ground-control companion's `config/commands.json`. The console is simulation-only and does not talk to ground control.

## Repository layout

- `boot/boot.asm` - BIOS boot sector
- `kernel/kernel.asm` - protected-mode entry and startup
- `kernel/console.asm` - VGA text console (scrolling, colors, cursor, number output)
- `kernel/keyboard.asm` - polled PS/2 keyboard driver
- `kernel/shell.asm` - interactive command console and command table
- `kernel/subsystems.asm` - subsystem objects and vtables
- `kernel/sequence.asm` - bytecode interpreter
- `sequences/BOOT_DIAGNOSTICS.seq` - readable example command sequence
- `tools/assemble_sequence.py` - sequence validator and compiler
- `build.ps1` and `run.ps1` - Windows build and QEMU launch scripts
- `Makefile` - GNU Make build and run targets
