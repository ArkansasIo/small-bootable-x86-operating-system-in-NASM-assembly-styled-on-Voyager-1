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

ccs_init:
    mov dword [ccs_object + OBJ_STATUS], STATUS_READY
    mov esi, msg_ccs
    call console_write
    ret
ccs_execute:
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
    mov esi, msg_fds
    call console_write
    ret
fds_execute:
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
    mov esi, msg_aacs
    call console_write
    ret
aacs_execute:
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
    mov esi, msg_rtg
    call console_write
    ret
rtg_execute:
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

msg_ccs db '[CCS] Command and data handling: READY', 13, 10, 0
msg_fds db '[FDS] Flight data and telemetry: READY', 13, 10, 0
msg_aacs db '[AACS] Attitude control model: READY', 13, 10, 0
msg_rtg db '[RTG] Power model: READY', 13, 10, 0
msg_ccs_tlm db '[TLM] CCS status nominal', 13, 10, 0
msg_fds_tlm db '[TLM] FDS status nominal', 13, 10, 0
msg_aacs_tlm db '[TLM] AACS status nominal', 13, 10, 0
msg_rtg_tlm db '[TLM] RTG output nominal (simulated)', 13, 10, 0
