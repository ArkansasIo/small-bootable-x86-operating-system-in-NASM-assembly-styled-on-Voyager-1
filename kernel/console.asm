; VGA text-mode console (80x25) with scrolling, colors and a hardware cursor.
BITS 32
VIDEO_MEMORY  equ 0xB8000
CONSOLE_COLS  equ 80
CONSOLE_ROWS  equ 25
CONSOLE_ATTR  equ 0x0A          ; bright green on black (default)
ATTR_PROMPT   equ 0x0E          ; yellow
ATTR_ERROR    equ 0x0C          ; bright red
ATTR_HEADER   equ 0x0B          ; bright cyan

console_clear:
    pushad
    mov edi, VIDEO_MEMORY
    mov ah, [console_attr]
    mov al, ' '
    mov ecx, CONSOLE_COLS * CONSOLE_ROWS
    rep stosw
    mov dword [console_cursor], 0
    call console_update_cursor
    popad
    ret

; Write one character. AL = character. Handles LF, CR (ignored) and BS.
console_putc:
    pushad
    cmp al, 10
    je .newline
    cmp al, 13
    je .done
    cmp al, 8
    je .backspace
    mov ebx, [console_cursor]
    mov ah, [console_attr]
    mov [VIDEO_MEMORY + ebx*2], ax
    inc ebx
    mov [console_cursor], ebx
    jmp .check
.newline:
    mov eax, [console_cursor]
    xor edx, edx
    mov ecx, CONSOLE_COLS
    div ecx
    inc eax
    imul eax, eax, CONSOLE_COLS
    mov [console_cursor], eax
    jmp .check
.backspace:
    mov ebx, [console_cursor]
    test ebx, ebx
    jz .done
    dec ebx
    mov [console_cursor], ebx
    mov ah, [console_attr]
    mov al, ' '
    mov [VIDEO_MEMORY + ebx*2], ax
    jmp .done
.check:
    cmp dword [console_cursor], CONSOLE_COLS * CONSOLE_ROWS
    jb .done
    call console_scroll
.done:
    call console_update_cursor
    popad
    ret

; Move every row up by one and blank the bottom row.
console_scroll:
    pushad
    mov esi, VIDEO_MEMORY + CONSOLE_COLS*2
    mov edi, VIDEO_MEMORY
    mov ecx, CONSOLE_COLS * (CONSOLE_ROWS - 1)
    rep movsw
    mov ah, [console_attr]
    mov al, ' '
    mov ecx, CONSOLE_COLS
    rep stosw
    sub dword [console_cursor], CONSOLE_COLS
    popad
    ret

console_update_cursor:
    pushad
    mov ebx, [console_cursor]
    mov dx, 0x3D4
    mov al, 0x0F
    out dx, al
    inc dx
    mov al, bl
    out dx, al
    dec dx
    mov al, 0x0E
    out dx, al
    inc dx
    mov al, bh
    out dx, al
    popad
    ret

; ESI = zero-terminated string.
console_write:
    pushad
.next:
    lodsb
    test al, al
    jz .done
    call console_putc
    jmp .next
.done:
    popad
    ret

; ESI = string, AL = attribute for this string only.
console_write_attr:
    pushad
    mov bl, [console_attr]
    mov [console_attr], al
    call console_write
    mov [console_attr], bl
    popad
    ret

console_newline:
    push eax
    mov al, 10
    call console_putc
    pop eax
    ret

; EAX = unsigned value, printed in decimal.
console_write_dec:
    pushad
    mov ebx, 10
    xor ecx, ecx
.divide:
    xor edx, edx
    div ebx
    push edx
    inc ecx
    test eax, eax
    jnz .divide
.emit:
    pop eax
    add al, '0'
    call console_putc
    loop .emit
    popad
    ret

; EAX = 0..99, printed as two digits.
console_write_dec2:
    pushad
    xor edx, edx
    mov ebx, 10
    div ebx
    add al, '0'
    call console_putc
    mov al, dl
    add al, '0'
    call console_putc
    popad
    ret

; BL = column. Pads with spaces until the cursor reaches that column.
console_tab_to:
    pushad
    movzx ebx, bl
.pad:
    mov eax, [console_cursor]
    xor edx, edx
    mov ecx, CONSOLE_COLS
    div ecx
    cmp edx, ebx
    jae .done
    mov al, ' '
    call console_putc
    jmp .pad
.done:
    popad
    ret

console_cursor dd 0
console_attr   db CONSOLE_ATTR
