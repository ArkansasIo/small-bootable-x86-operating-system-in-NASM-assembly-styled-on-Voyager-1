; Object layout: [vtable, status, flags, last_error, name].
; Vtable: [initialize, execute, shutdown, telemetry].
BITS 32

%define OBJ_VTABLE 0
%define OBJ_STATUS 4
%define OBJ_FLAGS  8
%define OBJ_ERROR  12
%define OBJ_NAME   16
%define STATUS_OFFLINE 0
%define STATUS_READY 1
%define AACS_MODE_HOLD  0
%define AACS_MODE_TRACK 1
%define RTG_START_WATTS 249
%define RTG_FLOOR_WATTS 200

subsystem_initialize:
    pushad
    mov eax, [esi + OBJ_VTABLE]
    call [eax]
    popad
    ret

subsystem_report:
    pushad
    mov eax, [esi + OBJ_VTABLE]
    call [eax + 12]
    popad
    ret

subsystem_shutdown:
    pushad
    mov eax, [esi + OBJ_VTABLE]
    call [eax + 8]
    popad
    ret

; Invoke the object's execute slot using the same vtable path as initialization
; and telemetry. Callers pass the object in ESI. CF set on failure.
subsystem_execute:
    pushad
    mov eax, [esi + OBJ_VTABLE]
    call [eax + 4]
    popad
    cmp dword [esi + OBJ_ERROR], 0
    jne .failed
    clc
    ret
.failed:
    stc
    ret

; ---- CCS: command and data handling -------------------------------------
ccs_init:
    mov dword [ccs_object + OBJ_STATUS], STATUS_READY
    mov dword [ccs_object + OBJ_ERROR], 0
    mov esi, msg_ccs
    call console_write
    ret
ccs_execute:
    cmp dword [ccs_object + OBJ_STATUS], STATUS_READY
    jne .offline
    inc dword [ccs_command_count]
    mov esi, msg_ccs_command_ok
    call console_write
    ret
.offline:
    mov dword [ccs_object + OBJ_ERROR], 1
    mov esi, msg_ccs_offline
    call console_write
    ret
ccs_shutdown:
    mov dword [ccs_object + OBJ_STATUS], STATUS_OFFLINE
    ret
ccs_telemetry:
    mov esi, msg_ccs_tlm
    call console_write
    mov eax, [ccs_command_count]
    call console_write_dec
    call console_newline
    ret

; ---- FDS: flight data subsystem -----------------------------------------
fds_init:
    mov dword [fds_object + OBJ_STATUS], STATUS_READY
    mov dword [fds_object + OBJ_ERROR], 0
    mov esi, msg_fds
    call console_write
    ret
fds_execute:
    cmp dword [fds_object + OBJ_STATUS], STATUS_READY
    jne .offline
    inc dword [fds_selftest_count]
    mov dword [fds_object + OBJ_ERROR], 0
    or dword [fds_object + OBJ_FLAGS], 1
    mov esi, msg_fds_selftest_pass
    call console_write
    ret
.offline:
    mov dword [fds_object + OBJ_ERROR], 1
    mov esi, msg_fds_offline
    call console_write
    ret
fds_shutdown:
    mov dword [fds_object + OBJ_STATUS], STATUS_OFFLINE
    ret
fds_telemetry:
    mov esi, msg_fds_tlm
    call console_write
    mov eax, [fds_sample_rate]
    call console_write_dec
    mov esi, msg_fds_tlm_tests
    call console_write
    mov eax, [fds_selftest_count]
    call console_write_dec
    call console_newline
    ret

; ---- AACS: attitude and articulation control ----------------------------
aacs_init:
    mov dword [aacs_object + OBJ_STATUS], STATUS_READY
    mov dword [aacs_object + OBJ_ERROR], 0
    mov esi, msg_aacs
    call console_write
    ret
aacs_execute:
    cmp dword [aacs_object + OBJ_STATUS], STATUS_READY
    jne .offline
    inc dword [aacs_status_reads]
    mov esi, msg_aacs_sampled
    call console_write
    ret
.offline:
    mov dword [aacs_object + OBJ_ERROR], 1
    mov esi, msg_aacs_offline
    call console_write
    ret
aacs_shutdown:
    mov dword [aacs_object + OBJ_STATUS], STATUS_OFFLINE
    ret
aacs_telemetry:
    mov esi, msg_aacs_tlm
    call console_write
    call aacs_mode_name
    call console_write
    call console_newline
    ret

; Returns ESI = name of the current pointing mode.
aacs_mode_name:
    mov esi, msg_mode_hold
    cmp dword [aacs_mode], AACS_MODE_HOLD
    je .done
    mov esi, msg_mode_track
.done:
    ret

; ---- RTG: radioisotope thermoelectric generators (power model) ----------
rtg_init:
    mov dword [rtg_object + OBJ_STATUS], STATUS_READY
    mov dword [rtg_object + OBJ_ERROR], 0
    mov esi, msg_rtg
    call console_write
    ret
rtg_execute:
    cmp dword [rtg_object + OBJ_STATUS], STATUS_READY
    jne .offline
    inc dword [rtg_sample_count]
    mov esi, msg_rtg_sampled
    call console_write
    ret
.offline:
    mov dword [rtg_object + OBJ_ERROR], 1
    mov esi, msg_rtg_offline
    call console_write
    ret
rtg_shutdown:
    mov dword [rtg_object + OBJ_STATUS], STATUS_OFFLINE
    ret
rtg_telemetry:
    mov esi, msg_rtg_tlm
    call console_write
    call rtg_current_watts
    call console_write_dec
    mov esi, msg_rtg_tlm_units
    call console_write
    ret

; Returns EAX = simulated bus power. Decays one watt per eight samples.
rtg_current_watts:
    push ebx
    mov ebx, [rtg_sample_count]
    shr ebx, 3
    mov eax, RTG_START_WATTS
    sub eax, ebx
    cmp eax, RTG_FLOOR_WATTS
    jge .done
    mov eax, RTG_FLOOR_WATTS
.done:
    pop ebx
    ret

; ---- NAV: navigation solution model -------------------------------------
nav_init:
    mov dword [nav_object + OBJ_STATUS], STATUS_READY
    mov dword [nav_object + OBJ_ERROR], 0
    mov esi, msg_nav
    call console_write
    ret
nav_execute:
    cmp dword [nav_object + OBJ_STATUS], STATUS_READY
    jne .offline
    inc dword [nav_fix_count]
    mov esi, msg_nav_fix
    call console_write
    mov eax, [nav_fix_count]
    call console_write_dec
    mov esi, msg_nav_fix_tail
    call console_write
    ret
.offline:
    mov dword [nav_object + OBJ_ERROR], 1
    mov esi, msg_nav_offline
    call console_write
    ret
nav_shutdown:
    mov dword [nav_object + OBJ_STATUS], STATUS_OFFLINE
    ret
nav_telemetry:
    mov esi, msg_nav_tlm
    call console_write
    mov eax, [nav_fix_count]
    call console_write_dec
    call console_newline
    ret

align 4
ccs_vtable:  dd ccs_init, ccs_execute, ccs_shutdown, ccs_telemetry
fds_vtable:  dd fds_init, fds_execute, fds_shutdown, fds_telemetry
aacs_vtable: dd aacs_init, aacs_execute, aacs_shutdown, aacs_telemetry
rtg_vtable:  dd rtg_init, rtg_execute, rtg_shutdown, rtg_telemetry
nav_vtable:  dd nav_init, nav_execute, nav_shutdown, nav_telemetry

ccs_object:  dd ccs_vtable,  STATUS_OFFLINE, 0, 0, name_ccs
fds_object:  dd fds_vtable,  STATUS_OFFLINE, 0, 0, name_fds
aacs_object: dd aacs_vtable, STATUS_OFFLINE, 0, 0, name_aacs
rtg_object:  dd rtg_vtable,  STATUS_OFFLINE, 0, 0, name_rtg
nav_object:  dd nav_vtable,  STATUS_OFFLINE, 0, 0, name_nav

ccs_command_count  dd 0
fds_selftest_count dd 0
aacs_status_reads  dd 0
rtg_sample_count   dd 0
nav_fix_count      dd 0
fds_sample_rate    dd 1
aacs_mode          dd AACS_MODE_HOLD

name_ccs  db 'CCS', 0
name_fds  db 'FDS', 0
name_aacs db 'AACS', 0
name_rtg  db 'RTG', 0
name_nav  db 'NAV', 0

msg_ccs  db '[CCS] Command and data handling: READY', 13, 10, 0
msg_fds  db '[FDS] Flight data and telemetry: READY', 13, 10, 0
msg_aacs db '[AACS] Attitude control model: READY', 13, 10, 0
msg_rtg  db '[RTG] Power model: READY', 13, 10, 0
msg_nav  db '[NAV] Navigation model: READY', 13, 10, 0
msg_ccs_tlm       db '[TLM] CCS status nominal; commands executed: ', 0
msg_fds_tlm       db '[TLM] FDS status nominal; sample rate ', 0
msg_fds_tlm_tests db ' Hz; self-tests: ', 0
msg_aacs_tlm      db '[TLM] AACS status nominal; pointing mode: ', 0
msg_rtg_tlm       db '[TLM] RTG output nominal: ', 0
msg_rtg_tlm_units db ' W (simulated)', 13, 10, 0
msg_nav_tlm       db '[TLM] NAV status nominal; fixes generated: ', 0
msg_mode_hold  db 'HOLD', 0
msg_mode_track db 'TRACK', 0
msg_ccs_command_ok    db '[CCS] Command accepted; sequence counter advanced.', 13, 10, 0
msg_fds_selftest_pass db '[FDS] Self-test PASS (software model).', 13, 10, 0
msg_aacs_sampled      db '[AACS] Attitude solution sampled (simulated).', 13, 10, 0
msg_rtg_sampled       db '[RTG] Power sample acquired (simulated).', 13, 10, 0
msg_nav_fix           db '[NAV] Navigation fix #', 0
msg_nav_fix_tail      db ' generated (simulated).', 13, 10, 0
msg_ccs_offline  db '[CCS] Command rejected: subsystem offline.', 13, 10, 0
msg_fds_offline  db '[FDS] Self-test unavailable: subsystem offline.', 13, 10, 0
msg_aacs_offline db '[AACS] Status unavailable: subsystem offline.', 13, 10, 0
msg_rtg_offline  db '[RTG] Power sample unavailable: subsystem offline.', 13, 10, 0
msg_nav_offline  db '[NAV] Fix unavailable: subsystem offline.', 13, 10, 0
