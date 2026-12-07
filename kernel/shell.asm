; Interactive command console. Reads a line from the keyboard, looks the first
; word up in command_table and calls its handler. Commands are
; case-insensitive; the rest of the line is passed to handlers in cmd_arg.
BITS 32

LINE_MAX       equ 70
TOKEN_MAX      equ 31
CMD_ENTRY_SIZE equ 16
GROUP_GENERAL  equ 0
GROUP_CCS      equ 1
GROUP_FDS      equ 2
GROUP_AACS     equ 3
GROUP_RTG      equ 4
GROUP_NAV      equ 5
HELP_GROUPS    equ 5
GROUP_HIDDEN   equ 0xFF

; CMD "NAME", handler, "help text", group
; Strings go to a separate section so the table stays contiguous.
%macro CMD 4
[section .cmdstr]
%%name: db %1, 0
%%help: db %3, 0
__SECT__
    dd %%name, %2, %%help, %4
%endmacro

; Generic INIT / SHUTDOWN / TLM / primary handlers for one subsystem object.
%macro SUBSYSTEM_COMMANDS 2
cmd_%1_init:
    mov esi, %2
    jmp shell_subsystem_init
cmd_%1_shutdown:
    mov esi, %2
    jmp shell_subsystem_shutdown
cmd_%1_tlm:
    mov esi, %2
    jmp shell_subsystem_tlm
cmd_%1_primary:
    mov esi, %2
    jmp shell_subsystem_primary
%endmacro

shell_run:
    mov esi, msg_shell_welcome
    call console_write
.loop:
    mov esi, msg_prompt
    mov al, ATTR_PROMPT
    call console_write_attr
    call shell_read_line
    call shell_execute
    jmp .loop

; ---- Line editor ----------------------------------------------------------
; Printable keys insert, Backspace deletes, Esc clears the line, Up arrow
; recalls the previous command, Enter submits.
shell_read_line:
    pushad
    xor ecx, ecx
.key:
    call kbd_getkey
    cmp al, 10
    je .enter
    cmp al, 8
    je .backspace
    cmp al, 27
    je .escape
    cmp al, KEY_UP
    je .recall
    cmp al, ' '
    jb .key
    cmp al, '~'
    ja .key
    cmp ecx, LINE_MAX
    jae .key
    mov [line_buffer + ecx], al
    inc ecx
    call console_putc
    jmp .key
.backspace:
    test ecx, ecx
    jz .key
    dec ecx
    mov al, 8
    call console_putc
    jmp .key
.escape:
    call .erase_line
    jmp .key
.recall:
    call .erase_line
    mov esi, history_buffer
.recall_copy:
    mov al, [esi]
    test al, al
    jz .key
    mov [line_buffer + ecx], al
    inc ecx
    inc esi
    call console_putc
    jmp .recall_copy
.enter:
    mov byte [line_buffer + ecx], 0
    call console_newline
    test ecx, ecx
    jz .done
    mov esi, line_buffer
    mov edi, history_buffer
    inc ecx
    rep movsb
.done:
    popad
    ret
.erase_line:
    test ecx, ecx
    jz .erased
    dec ecx
    mov al, 8
    call console_putc
    jmp .erase_line
.erased:
    ret

; ---- Dispatcher -----------------------------------------------------------
shell_execute:
    pushad
    mov esi, line_buffer
    call skip_spaces
    cmp byte [esi], 0
    je .done
    mov edi, cmd_token
    call read_token_upper
    call skip_spaces
    mov [cmd_arg], esi
    mov ebx, command_table
.search:
    mov edi, [ebx]
    test edi, edi
    jz .unknown
    mov esi, cmd_token
    call str_equal
    je .found
    add ebx, CMD_ENTRY_SIZE
    jmp .search
.found:
    call [ebx + 4]
    jmp .done
.unknown:
    mov byte [console_attr], ATTR_ERROR
    mov esi, msg_unknown
    call console_write
    mov esi, cmd_token
    call console_write
    mov esi, msg_unknown_tail
    call console_write
    mov byte [console_attr], CONSOLE_ATTR
.done:
    popad
    ret

; ---- String helpers -------------------------------------------------------
skip_spaces:
    cmp byte [esi], ' '
    jne .done
    inc esi
    jmp skip_spaces
.done:
    ret

; Copy one word from ESI to EDI, upper-cased, at most TOKEN_MAX characters.
; ESI is left after the word.
read_token_upper:
    push eax
    push ecx
    xor ecx, ecx
.next:
    mov al, [esi]
    test al, al
    jz .end
    cmp al, ' '
    je .end
    inc esi
    cmp ecx, TOKEN_MAX
    jae .next
    cmp al, 'a'
    jb .store
    cmp al, 'z'
    ja .store
    sub al, 32
.store:
    mov [edi + ecx], al
    inc ecx
    jmp .next
.end:
    mov byte [edi + ecx], 0
    pop ecx
    pop eax
    ret

; Compare strings at ESI and EDI. ZF set when equal.
str_equal:
    push eax
    push esi
    push edi
.compare:
    mov al, [esi]
    cmp al, [edi]
    jne .out
    test al, al
    jz .out
    inc esi
    inc edi
    jmp .compare
.out:
    pop edi
    pop esi
    pop eax
    ret

; Parse an unsigned decimal at ESI (trailing spaces allowed). EAX = value,
; CF set if missing, malformed or too large.
parse_uint:
    push ecx
    push edx
    push esi
    xor eax, eax
    xor ecx, ecx
.digit:
    movzx edx, byte [esi]
    sub edx, '0'
    cmp edx, 9
    ja .end
    cmp eax, 100000
    jae .bad
    imul eax, eax, 10
    add eax, edx
    inc ecx
    inc esi
    jmp .digit
.end:
    test ecx, ecx
    jz .bad
.trail:
    cmp byte [esi], ' '
    jne .tail
    inc esi
    jmp .trail
.tail:
    cmp byte [esi], 0
    jne .bad
    clc
    jmp .out
.bad:
    stc
.out:
    pop esi
    pop edx
    pop ecx
    ret

print_error:
    push eax
    mov al, ATTR_ERROR
    call console_write_attr
    pop eax
    ret

; Print "[NAME] " for the object in ESI.
print_tag:
    pushad
    mov al, '['
    call console_putc
    mov esi, [esi + OBJ_NAME]
    call console_write
    mov esi, msg_tag_close
    call console_write
    popad
    ret

; CF clear if the object in ESI is READY; otherwise prints a rejection.
require_ready:
    cmp dword [esi + OBJ_STATUS], STATUS_READY
    je .ready
    mov byte [console_attr], ATTR_ERROR
    call print_tag
    push esi
    mov esi, msg_rejected_offline
    call console_write
    pop esi
    mov byte [console_attr], CONSOLE_ATTR
    stc
    ret
.ready:
    clc
    ret

; ---- Generic subsystem handlers (ESI = object) ----------------------------
shell_subsystem_init:
    call subsystem_initialize
    ret

shell_subsystem_shutdown:
    cmp dword [esi + OBJ_STATUS], STATUS_READY
    jne .already
    call subsystem_shutdown
    call print_tag
    mov esi, msg_shutdown_done
    call console_write
    ret
.already:
    call print_tag
    mov esi, msg_already_offline
    call console_write
    ret

shell_subsystem_tlm:
    call require_ready
    jc .done
    call subsystem_report
.done:
    ret

shell_subsystem_primary:
    call subsystem_execute
    jc .done
    call subsystem_report
.done:
    ret

SUBSYSTEM_COMMANDS ccs, ccs_object
SUBSYSTEM_COMMANDS fds, fds_object
SUBSYSTEM_COMMANDS aacs, aacs_object
SUBSYSTEM_COMMANDS rtg, rtg_object
SUBSYSTEM_COMMANDS nav, nav_object

; ---- Subsystem-specific handlers -------------------------------------------
cmd_fds_set_rate:
    mov esi, fds_object
    call require_ready
    jc .done
    mov esi, [cmd_arg]
    call parse_uint
    jc .usage
    cmp eax, 1
    jb .usage
    cmp eax, 10
    ja .usage
    mov [fds_sample_rate], eax
    mov esi, msg_rate_set
    call console_write
    call console_write_dec
    mov esi, msg_rate_units
    call console_write
.done:
    ret
.usage:
    mov esi, msg_rate_usage
    call print_error
    ret

cmd_aacs_hold:
    mov eax, AACS_MODE_HOLD
    jmp aacs_set_mode
cmd_aacs_track:
    mov eax, AACS_MODE_TRACK
aacs_set_mode:
    mov esi, aacs_object
    call require_ready
    jc .done
    mov [aacs_mode], eax
    mov esi, msg_mode_set
    call console_write
    call aacs_mode_name
    call console_write
    mov esi, msg_period_nl
    call console_write
.done:
    ret

; ---- General commands ------------------------------------------------------
cmd_help:
    mov esi, [cmd_arg]
    cmp byte [esi], 0
    je .general
    mov edi, arg_token
    call read_token_upper
    mov esi, arg_token
    mov edi, str_all
    call str_equal
    je .all
    mov ebx, 1
.find:
    cmp ebx, HELP_GROUPS
    ja .unknown
    mov edi, [help_group_names + ebx*4 - 4]
    call str_equal
    je .show
    inc ebx
    jmp .find
.all:
    mov ebx, -1
    jmp .show
.general:
    xor ebx, ebx
.show:
    mov esi, msg_help_header
    mov al, ATTR_HEADER
    call console_write_attr
    mov edx, command_table
.entry:
    cmp dword [edx], 0
    je .footer
    mov eax, [edx + 12]
    cmp eax, GROUP_HIDDEN
    je .skip
    cmp ebx, -1
    je .print
    cmp eax, ebx
    jne .skip
.print:
    mov esi, msg_indent
    call console_write
    mov esi, [edx]
    call console_write
    push ebx
    mov bl, 25
    call console_tab_to
    pop ebx
    mov esi, [edx + 8]
    call console_write
    call console_newline
.skip:
    add edx, CMD_ENTRY_SIZE
    jmp .entry
.footer:
    test ebx, ebx
    jnz .done
    mov esi, msg_help_footer
    call console_write
.done:
    ret
.unknown:
    mov esi, msg_help_unknown
    call print_error
    ret

cmd_clear:
    call console_clear
    ret

cmd_ver:
    mov esi, msg_ver
    call console_write
    ret

cmd_echo:
    mov esi, [cmd_arg]
    call console_write
    call console_newline
    ret

cmd_status:
    mov esi, msg_status_header
    mov al, ATTR_HEADER
    call console_write_attr
    mov ebx, status_rows
.row:
    mov esi, [ebx]
    test esi, esi
    jz .extras
    push esi
    mov esi, msg_indent
    call console_write
    mov esi, [esp]
    mov esi, [esi + OBJ_NAME]
    call console_write
    pop esi
    push ebx
    mov bl, 12
    call console_tab_to
    pop ebx
    cmp dword [esi + OBJ_STATUS], STATUS_READY
    jne .offline
    push esi
    mov esi, msg_state_ready
    call console_write
    pop esi
    jmp .error
.offline:
    push esi
    mov esi, msg_state_offline
    call print_error
    pop esi
.error:
    push ebx
    mov bl, 22
    call console_tab_to
    pop ebx
    mov eax, [esi + OBJ_ERROR]
    call console_write_dec
    push ebx
    mov bl, 30
    call console_tab_to
    pop ebx
    mov eax, [ebx + 4]
    mov eax, [eax]
    call console_write_dec
    call console_newline
    add ebx, 8
    jmp .row
.extras:
    mov esi, msg_status_mode
    call console_write
    call aacs_mode_name
    call console_write
    mov esi, msg_status_rate
    call console_write
    mov eax, [fds_sample_rate]
    call console_write_dec
    mov esi, msg_status_power
    call console_write
    call rtg_current_watts
    call console_write_dec
    mov esi, msg_status_watts
    call console_write
    ret

cmd_run:
    mov esi, sequence_text
    call console_write
    call run_boot_sequence
    ret

cmd_seq:
    mov esi, msg_seq_header
    call console_write
    mov ebx, boot_diagnostics_program
    mov ecx, 1
.step:
    mov esi, msg_indent
    call console_write
    mov eax, ecx
    call console_write_dec
    mov esi, msg_seq_dot
    call console_write
    movzx eax, byte [ebx]
    cmp eax, OP_END
    je .end
    cmp eax, command_count
    jae .invalid
    mov esi, [seq_op_names + eax*4]
    call console_write
    call console_newline
    inc ebx
    inc ecx
    jmp .step
.invalid:
    mov esi, msg_seq_invalid
    call print_error
    ret
.end:
    mov esi, msg_seq_end
    call console_write
    ret

; Read the CMOS real-time clock as the spacecraft clock.
cmd_time:
.wait_update:
    mov al, 0x0A
    call cmos_read
    test al, 0x80
    jnz .wait_update
    mov al, 0x0B
    call cmos_read
    mov [rtc_regb], al
    mov al, 0x00
    call cmos_read
    call rtc_to_binary
    mov [rtc_sec], al
    mov al, 0x02
    call cmos_read
    call rtc_to_binary
    mov [rtc_min], al
    mov al, 0x07
    call cmos_read
    call rtc_to_binary
    mov [rtc_day], al
    mov al, 0x08
    call cmos_read
    call rtc_to_binary
    mov [rtc_month], al
    mov al, 0x09
    call cmos_read
    call rtc_to_binary
    mov [rtc_year], al
    mov al, 0x04
    call cmos_read
    mov [rtc_raw_hour], al
    and al, 0x7F
    call rtc_to_binary
    test byte [rtc_regb], 2         ; 24-hour mode?
    jnz .store_hour
    cmp al, 12
    jne .pm
    xor al, al
.pm:
    test byte [rtc_raw_hour], 0x80
    jz .store_hour
    add al, 12
.store_hour:
    mov [rtc_hour], al

    mov esi, msg_time
    call console_write
    movzx eax, byte [rtc_year]
    call console_write_dec2
    mov al, '-'
    call console_putc
    movzx eax, byte [rtc_month]
    call console_write_dec2
    mov al, '-'
    call console_putc
    movzx eax, byte [rtc_day]
    call console_write_dec2
    mov al, ' '
    call console_putc
    movzx eax, byte [rtc_hour]
    call console_write_dec2
    mov al, ':'
    call console_putc
    movzx eax, byte [rtc_min]
    call console_write_dec2
    mov al, ':'
    call console_putc
    movzx eax, byte [rtc_sec]
    call console_write_dec2
    call console_newline
    ret

; AL = CMOS register -> AL = value.
cmos_read:
    out 0x70, al
    in al, 0x71
    ret

; Convert AL from BCD unless the RTC reports binary mode.
rtc_to_binary:
    test byte [rtc_regb], 4
    jnz .done
    push ecx
    mov cl, al
    shr al, 4
    mov ch, 10
    mul ch
    and cl, 0x0F
    add al, cl
    pop ecx
.done:
    ret

cmd_reboot:
    mov esi, msg_reboot
    call console_write
.wait:
    in al, KBD_STATUS
    test al, 2
    jnz .wait
    mov al, 0xFE                    ; pulse the CPU reset line
    out KBD_STATUS, al
    lidt [null_idt]                 ; fallback: force a triple fault
    int3
    jmp $

cmd_halt:
    mov esi, msg_halt
    call console_write
    cli
.stop:
    hlt
    jmp .stop

; ---- Command table ---------------------------------------------------------
align 4
command_table:
    CMD "HELP",   cmd_help,   "List commands; HELP CCS|FDS|AACS|RTG|NAV|ALL", GROUP_GENERAL
    CMD "?",      cmd_help,   "Alias for HELP", GROUP_HIDDEN
    CMD "STATUS", cmd_status, "Show subsystem states, errors and counters", GROUP_GENERAL
    CMD "RUN",    cmd_run,    "Run the stored BOOT_DIAGNOSTICS sequence", GROUP_GENERAL
    CMD "SEQ",    cmd_seq,    "List the steps of the stored sequence", GROUP_GENERAL
    CMD "TIME",   cmd_time,   "Read the spacecraft clock (CMOS RTC)", GROUP_GENERAL
    CMD "VER",    cmd_ver,    "Show flight software version", GROUP_GENERAL
    CMD "ECHO",   cmd_echo,   "Print text: ECHO <text>", GROUP_GENERAL
    CMD "CLEAR",  cmd_clear,  "Clear the screen", GROUP_GENERAL
    CMD "CLS",    cmd_clear,  "Alias for CLEAR", GROUP_HIDDEN
    CMD "REBOOT", cmd_reboot, "Restart the flight computer", GROUP_GENERAL
    CMD "HALT",   cmd_halt,   "Halt the processor", GROUP_GENERAL

    CMD "CCS.REPORT",   cmd_ccs_primary,  "Execute a CCS command and report telemetry", GROUP_CCS
    CMD "CCS.TLM",      cmd_ccs_tlm,      "Read CCS telemetry", GROUP_CCS
    CMD "CCS.INIT",     cmd_ccs_init,     "Initialize CCS (clears errors)", GROUP_CCS
    CMD "CCS.SHUTDOWN", cmd_ccs_shutdown, "Take CCS offline", GROUP_CCS

    CMD "FDS.SELF_TEST",       cmd_fds_primary,  "Run the FDS self-test", GROUP_FDS
    CMD "FDS.SET_SAMPLE_RATE", cmd_fds_set_rate, "Set telemetry rate: <1-10> Hz", GROUP_FDS
    CMD "FDS.TLM",             cmd_fds_tlm,      "Read FDS telemetry", GROUP_FDS
    CMD "FDS.INIT",            cmd_fds_init,     "Initialize FDS (clears errors)", GROUP_FDS
    CMD "FDS.SHUTDOWN",        cmd_fds_shutdown, "Take FDS offline", GROUP_FDS

    CMD "AACS.STATUS",   cmd_aacs_primary,  "Sample the attitude solution", GROUP_AACS
    CMD "AACS.HOLD",     cmd_aacs_hold,     "Set pointing mode to HOLD", GROUP_AACS
    CMD "AACS.TRACK",    cmd_aacs_track,    "Set pointing mode to TRACK", GROUP_AACS
    CMD "AACS.TLM",      cmd_aacs_tlm,      "Read AACS telemetry", GROUP_AACS
    CMD "AACS.INIT",     cmd_aacs_init,     "Initialize AACS (clears errors)", GROUP_AACS
    CMD "AACS.SHUTDOWN", cmd_aacs_shutdown, "Take AACS offline", GROUP_AACS

    CMD "RTG.READ_POWER", cmd_rtg_primary,  "Acquire a simulated power sample", GROUP_RTG
    CMD "RTG.TLM",        cmd_rtg_tlm,      "Read RTG telemetry", GROUP_RTG
    CMD "RTG.INIT",       cmd_rtg_init,     "Initialize RTG (clears errors)", GROUP_RTG
    CMD "RTG.SHUTDOWN",   cmd_rtg_shutdown, "Take RTG offline", GROUP_RTG

    CMD "NAV.SOLVE",    cmd_nav_primary,  "Generate a simulated navigation fix", GROUP_NAV
    CMD "NAV.TLM",      cmd_nav_tlm,      "Read NAV telemetry", GROUP_NAV
    CMD "NAV.INIT",     cmd_nav_init,     "Initialize NAV (clears errors)", GROUP_NAV
    CMD "NAV.SHUTDOWN", cmd_nav_shutdown, "Take NAV offline", GROUP_NAV
    dd 0

help_group_names: dd name_ccs, name_fds, name_aacs, name_rtg, name_nav

status_rows:
    dd ccs_object,  ccs_command_count
    dd fds_object,  fds_selftest_count
    dd aacs_object, aacs_status_reads
    dd rtg_object,  rtg_sample_count
    dd nav_object,  nav_fix_count
    dd 0

seq_op_names: dd seq_name_ccs, seq_name_fds, seq_name_aacs, seq_name_rtg

null_idt:
    dw 0
    dd 0

; ---- Shell state -----------------------------------------------------------
cmd_arg        dd 0
line_buffer    times LINE_MAX + 1 db 0
history_buffer times LINE_MAX + 1 db 0
cmd_token      times TOKEN_MAX + 1 db 0
arg_token      times TOKEN_MAX + 1 db 0
rtc_regb       db 0
rtc_raw_hour   db 0
rtc_sec        db 0
rtc_min        db 0
rtc_hour       db 0
rtc_day        db 0
rtc_month      db 0
rtc_year       db 0

; ---- Messages --------------------------------------------------------------
msg_shell_welcome db 13, 10, '[CCS] Interactive command console online. Type HELP for commands.', 13, 10
                  db '      Up arrow recalls the last command; Esc clears the line.', 13, 10, 0
msg_prompt        db 'VGR-1> ', 0
msg_unknown       db '[CCS] Unknown command: ', 0
msg_unknown_tail  db ' (type HELP)', 13, 10, 0
msg_tag_close     db '] ', 0
msg_indent        db '  ', 0
msg_period_nl     db '.', 13, 10, 0
msg_rejected_offline db 'Command rejected: subsystem OFFLINE.', 13, 10, 0
msg_shutdown_done db 'Shutdown complete; subsystem OFFLINE.', 13, 10, 0
msg_already_offline db 'Already OFFLINE.', 13, 10, 0
msg_rate_set      db '[FDS] Telemetry sample rate set to ', 0
msg_rate_units    db ' Hz.', 13, 10, 0
msg_rate_usage    db '[FDS] Usage: FDS.SET_SAMPLE_RATE <1-10>', 13, 10, 0
msg_mode_set      db '[AACS] Pointing mode set to ', 0
msg_help_header   db '  COMMAND                DESCRIPTION', 13, 10, 0
msg_help_footer   db 'Subsystem commands: HELP CCS | FDS | AACS | RTG | NAV | ALL', 13, 10, 0
msg_help_unknown  db 'Unknown help topic. Try HELP CCS | FDS | AACS | RTG | NAV | ALL', 13, 10, 0
str_all           db 'ALL', 0
msg_ver           db 'Voyager-X86 Flight Computer MK-I', 13, 10
                  db '  Kernel: 32-bit protected mode, flat memory, VGA text console', 13, 10
                  db '  Subsystems: CCS FDS AACS RTG NAV (software models; simulation only)', 13, 10, 0
msg_status_header db '  SUBSYSTEM STATE     ERROR   COUNT', 13, 10, 0
msg_state_ready   db 'READY', 0
msg_state_offline db 'OFFLINE', 0
msg_status_mode   db '  AACS mode: ', 0
msg_status_rate   db '   FDS rate: ', 0
msg_status_power  db ' Hz   RTG: ', 0
msg_status_watts  db ' W (simulated)', 13, 10, 0
msg_seq_header    db '[CCS] Stored sequence BOOT_DIAGNOSTICS:', 13, 10, 0
msg_seq_dot       db '. ', 0
msg_seq_end       db 'END', 13, 10, 0
msg_seq_invalid   db 'INVALID OPCODE', 13, 10, 0
seq_name_ccs      db 'CCS.REPORT', 0
seq_name_fds      db 'FDS.SELF_TEST', 0
seq_name_aacs     db 'AACS.STATUS', 0
seq_name_rtg      db 'RTG.READ_POWER', 0
msg_time          db '[CCS] Spacecraft clock (CMOS RTC, UTC): 20', 0
msg_reboot        db '[CCS] Commanded restart. Rebooting flight computer...', 13, 10, 0
msg_halt          db '[CCS] Flight computer halted. Power-cycle to restart.', 13, 10, 0
