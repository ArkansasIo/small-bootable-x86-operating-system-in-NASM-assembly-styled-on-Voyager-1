; Compact bytecode interpreter for uploaded-style command sequences.
; Each byte is an opcode; 0xFF terminates the sequence.
BITS 32

%define OP_CCS_REPORT   0
%define OP_FDS_SELFTEST 1
%define OP_AACS_STATUS  2
%define OP_RTG_POWER    3
%define OP_END          0xFF

run_boot_sequence:
    pushad
    mov dword [sequence_ip], boot_diagnostics_program
    mov byte [sequence_failed], 0
.dispatch:
    mov esi, [sequence_ip]
    movzx eax, byte [esi]
    inc esi
    mov [sequence_ip], esi
    cmp eax, OP_END
    je .finished
    cmp eax, command_count
    jae .bad_opcode

    ; Callbacks use ESI for console strings and object pointers. Keep the
    ; bytecode cursor in memory so callback register use cannot corrupt it.
    call [command_dispatch + eax*4]
    cmp byte [sequence_failed], 0
    jne .aborted
    jmp .dispatch

.bad_opcode:
    mov esi, msg_bad_opcode
    call console_write
    jmp .exit

.finished:
    mov esi, msg_sequence_done
    call console_write
    jmp .exit
.aborted:
    mov esi, msg_sequence_aborted
    call console_write
.exit:
    popad
    ret

cmd_ccs_report:
    mov esi, msg_step_ccs
    call console_write
    mov esi, ccs_object
    call subsystem_execute
    jc .failed
    mov esi, ccs_object
    call subsystem_report
    ret
.failed:
    mov byte [sequence_failed], 1
    ret

cmd_fds_selftest:
    mov esi, msg_step_fds
    call console_write
    mov esi, fds_object
    call subsystem_execute
    jc .failed
    mov esi, fds_object
    call subsystem_report
    ret
.failed:
    mov byte [sequence_failed], 1
    ret

cmd_aacs_status:
    mov esi, msg_step_aacs
    call console_write
    mov esi, aacs_object
    call subsystem_execute
    jc .failed
    mov esi, aacs_object
    call subsystem_report
    ret
.failed:
    mov byte [sequence_failed], 1
    ret

cmd_rtg_power:
    mov esi, msg_step_rtg
    call console_write
    mov esi, rtg_object
    call subsystem_execute
    jc .failed
    mov esi, rtg_object
    call subsystem_report
    ret
.failed:
    mov byte [sequence_failed], 1
    ret

align 4
command_dispatch:
    dd cmd_ccs_report
    dd cmd_fds_selftest
    dd cmd_aacs_status
    dd cmd_rtg_power
command_count equ ($ - command_dispatch) / 4

sequence_ip dd 0
sequence_failed db 0

boot_diagnostics_program:
    %include "build/boot_diagnostics.inc"

msg_step_ccs db '  SEQUENCE: CCS.REPORT', 13, 10, 0
msg_step_fds db '  SEQUENCE: FDS.SELF_TEST', 13, 10, 0
msg_step_aacs db '  SEQUENCE: AACS.STATUS', 13, 10, 0
msg_step_rtg db '  SEQUENCE: RTG.READ_POWER', 13, 10, 0
msg_bad_opcode db '[CCS] Sequence aborted: invalid opcode.', 13, 10, 0
msg_sequence_done db '[CCS] BOOT_DIAGNOSTICS complete.', 13, 10, 0
msg_sequence_aborted db '[CCS] Sequence aborted: subsystem command failed.', 13, 10, 0
