; Voyager-inspired x86 boot sector. Loads 32 kernel sectors from floppy CHS.
BITS 16
ORG 0x7C00

KERNEL_SEG     equ 0x1000
KERNEL_SECTORS equ 32

start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    mov [boot_drive], dl

    mov si, boot_message
    call print_string

    ; Read sectors 2..18 on head 0, then head 1, then cylinder 1.
    mov ax, KERNEL_SEG
    mov es, ax
    xor bx, bx
    mov byte [track], 0
    mov byte [head], 0
    mov byte [sector], 2
    mov byte [sectors_left], KERNEL_SECTORS

.read_next:
    mov ah, 0x02
    mov al, 1
    mov ch, [track]
    mov cl, [sector]
    mov dh, [head]
    mov dl, [boot_drive]
    int 0x13
    jc disk_error

    add bx, 512
    dec byte [sectors_left]
    jz .loaded
    inc byte [sector]
    cmp byte [sector], 19
    jb .continue
    mov byte [sector], 1
    inc byte [head]
    cmp byte [head], 2
    jb .continue
    mov byte [head], 0
    inc byte [track]
.continue:
    jmp .read_next

.loaded:
    cli
    jmp KERNEL_SEG:0x0000

disk_error:
    mov si, error_message
    call print_string
    xor ah, ah
    int 0x16
    int 0x19

print_string:
    lodsb
    test al, al
    jz .done
    mov ah, 0x0E
    mov bx, 0x0007
    int 0x10
    jmp print_string
.done:
    ret

boot_drive db 0
track db 0
head db 0
sector db 2
sectors_left db KERNEL_SECTORS
boot_message db 'VOYAGER-X86: loading flight computer...', 13, 10, 0
error_message db 'Disk read error. Press a key to reboot.', 13, 10, 0

times 510-($-$$) db 0
dw 0xAA55
