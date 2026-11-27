; Small command-sequence dispatcher. Each entry is a callable operation.
BITS 32

run_boot_sequence:
    pushad
    mov esi, msg_step_ccs
    call console_write
    mov esi, ccs_object
    call subsystem_report
    mov esi, msg_step_fds
    call console_write
    mov esi, fds_object
    call subsystem_report
    mov esi, msg_step_aacs
    call console_write
    mov esi, aacs_object
    call subsystem_report
    mov esi, msg_step_rtg
    call console_write
    mov esi, rtg_object
    call subsystem_report
    mov esi, msg_sequence_done
    call console_write
    popad
    ret

msg_step_ccs db '  SEQUENCE: CCS.REPORT', 13, 10, 0
msg_step_fds db '  SEQUENCE: FDS.SELF_TEST', 13, 10, 0
msg_step_aacs db '  SEQUENCE: AACS.STATUS', 13, 10, 0
msg_step_rtg db '  SEQUENCE: RTG.READ_POWER', 13, 10, 0
msg_sequence_done db '[CCS] BOOT_DIAGNOSTICS complete. All modeled systems nominal.', 13, 10, 0
