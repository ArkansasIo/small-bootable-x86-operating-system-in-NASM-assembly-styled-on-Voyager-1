; Minimal 32-bit protected-mode kernel, loaded at physical 0x10000.
BITS 16
ORG 0x10000

kernel_entry:
    cli
    mov ax, 0x1000
    mov ds, ax
    lgdt [gdt_descriptor - 0x10000]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    ; Flat code segment: far-jump with a 32-bit offset to the absolute entry.
    jmp dword CODE_SEG:protected_entry

BITS 32
protected_entry:
    mov ax, DATA_SEG
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x90000
    cld

    call console_clear
    mov esi, banner
    call console_write
    mov esi, boot_text
    call console_write

    ; Bring up the five modeled spacecraft subsystems.
    mov esi, ccs_object
    call subsystem_initialize
    mov esi, fds_object
    call subsystem_initialize
    mov esi, aacs_object
    call subsystem_initialize
    mov esi, rtg_object
    call subsystem_initialize
    mov esi, nav_object
    call subsystem_initialize

    mov esi, sequence_text
    call console_write
    call run_boot_sequence

    ; Hand control to the interactive command console (never returns).
    call shell_run
.halt:
    hlt
    jmp .halt

%include "kernel/console.asm"
%include "kernel/subsystems.asm"
%include "kernel/sequence.asm"
%include "kernel/keyboard.asm"
%include "kernel/shell.asm"

BITS 32
align 8
gdt_start:
    dq 0
gdt_code:
    dw 0xFFFF, 0
    db 0, 0x9A, 0xCF, 0
gdt_data:
    dw 0xFFFF, 0
    db 0, 0x92, 0xCF, 0
gdt_end:
gdt_descriptor:
    dw gdt_end - gdt_start - 1
    dd gdt_start

CODE_SEG equ gdt_code - gdt_start
DATA_SEG equ gdt_data - gdt_start

banner db 13, 10, '========================================', 13, 10
       db '  VOYAGER-X86 FLIGHT COMPUTER / MK-I', 13, 10
       db '========================================', 13, 10, 0
boot_text db '[BOOT] Protected mode active. Kernel online.', 13, 10, 0
sequence_text db 13, 10, '[CCS] Executing BOOT_DIAGNOSTICS sequence...', 13, 10, 0
