; Object layout: [vtable, status, flags, last_error].
; Vtable: [initialize, execute, shutdown, telemetry].
BITS 32

%define OBJ_VTABLE 0
%define OBJ_STATUS 4
%define OBJ_FLAGS  8
%define OBJ_ERROR  12
%define STATUS_OFFLINE 0
%define STATUS_READY 1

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

; Invoke the object's execute slot using the same vtable path as initialization
; and telemetry. Callers pass the object in ESI.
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
    ret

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
    ret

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
    ret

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
    ret

align 4
ccs_vtable: dd ccs_init, ccs_execute, ccs_shutdown, ccs_telemetry
fds_vtable: dd fds_init, fds_execute, fds_shutdown, fds_telemetry
aacs_vtable: dd aacs_init, aacs_execute, aacs_shutdown, aacs_telemetry
rtg_vtable: dd rtg_init, rtg_execute, rtg_shutdown, rtg_telemetry

ccs_object: dd ccs_vtable, STATUS_OFFLINE, 0, 0
fds_object: dd fds_vtable, STATUS_OFFLINE, 0, 0
aacs_object: dd aacs_vtable, STATUS_OFFLINE, 0, 0
rtg_object: dd rtg_vtable, STATUS_OFFLINE, 0, 0

ccs_command_count dd 0
fds_selftest_count dd 0
aacs_status_reads dd 0
rtg_sample_count dd 0

msg_ccs db '[CCS] Command and data handling: READY', 13, 10, 0
msg_fds db '[FDS] Flight data and telemetry: READY', 13, 10, 0
msg_aacs db '[AACS] Attitude control model: READY', 13, 10, 0
msg_rtg db '[RTG] Power model: READY', 13, 10, 0
msg_ccs_tlm db '[TLM] CCS status nominal', 13, 10, 0
msg_fds_tlm db '[TLM] FDS status nominal', 13, 10, 0
msg_aacs_tlm db '[TLM] AACS status nominal', 13, 10, 0
msg_rtg_tlm db '[TLM] RTG output nominal (simulated)', 13, 10, 0
msg_ccs_command_ok db '[CCS] Command accepted; sequence counter advanced.', 13, 10, 0
msg_fds_selftest_pass db '[FDS] Self-test PASS (software model).', 13, 10, 0
msg_aacs_sampled db '[AACS] Attitude solution sampled (simulated).', 13, 10, 0
msg_rtg_sampled db '[RTG] Power sample acquired (simulated).', 13, 10, 0
msg_ccs_offline db '[CCS] Command rejected: subsystem offline.', 13, 10, 0
msg_fds_offline db '[FDS] Self-test unavailable: subsystem offline.', 13, 10, 0
msg_aacs_offline db '[AACS] Status unavailable: subsystem offline.', 13, 10, 0
msg_rtg_offline db '[RTG] Power sample unavailable: subsystem offline.', 13, 10, 0
