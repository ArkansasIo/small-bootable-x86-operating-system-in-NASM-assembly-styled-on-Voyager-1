; Polled PS/2 keyboard driver (scancode set 1). Interrupts stay disabled, so
; the kernel reads the 8042 controller directly instead of installing an IDT.
BITS 32
KBD_DATA    equ 0x60
KBD_STATUS  equ 0x64
KEY_UP      equ 0x80
KEY_DOWN    equ 0x81

; Wait for a key press. Returns AL = ASCII character or a KEY_* code.
kbd_getkey:
    push ebx
.wait:
    in al, KBD_STATUS
    test al, 1
    jz .wait
    test al, 0x20               ; auxiliary (mouse) byte: discard
    jnz .discard
    in al, KBD_DATA
    cmp al, 0xE0                ; extended prefix: decode the next byte normally
    je .wait
    cmp al, 0x2A
    je .shift_down
    cmp al, 0x36
    je .shift_down
    cmp al, 0xAA
    je .shift_up
    cmp al, 0xB6
    je .shift_up
    cmp al, 0x3A
    je .caps
    test al, 0x80               ; other key releases
    jnz .wait
    cmp al, 0x48
    je .up
    cmp al, 0x50
    je .down
    cmp al, KEYMAP_SIZE
    jae .wait
    movzx ebx, al
    mov al, [keymap_normal + ebx]
    cmp byte [kbd_shift], 0
    je .caps_check
    mov al, [keymap_shift + ebx]
.caps_check:
    cmp byte [kbd_caps], 0
    je .have
    mov bl, al
    or bl, 0x20
    cmp bl, 'a'
    jb .have
    cmp bl, 'z'
    ja .have
    xor al, 0x20                ; Caps Lock inverts letter case
.have:
    test al, al
    jz .wait
    pop ebx
    ret
.discard:
    in al, KBD_DATA
    jmp .wait
.shift_down:
    mov byte [kbd_shift], 1
    jmp .wait
.shift_up:
    mov byte [kbd_shift], 0
    jmp .wait
.caps:
    xor byte [kbd_caps], 1
    jmp .wait
.up:
    mov al, KEY_UP
    pop ebx
    ret
.down:
    mov al, KEY_DOWN
    pop ebx
    ret

kbd_shift db 0
kbd_caps  db 0

; Scancodes 0x00-0x39.
keymap_normal:
    db 0, 27, '1234567890-=', 8, 9
    db 'qwertyuiop[]', 10, 0
    db 'asdfghjkl;', 39, '`', 0, '\'
    db 'zxcvbnm,./', 0, '*', 0, ' '
KEYMAP_SIZE equ $ - keymap_normal
keymap_shift:
    db 0, 27, '!@#$%^&*()_+', 8, 9
    db 'QWERTYUIOP{}', 10, 0
    db 'ASDFGHJKL:"~', 0, '|'
    db 'ZXCVBNM<>?', 0, '*', 0, ' '
