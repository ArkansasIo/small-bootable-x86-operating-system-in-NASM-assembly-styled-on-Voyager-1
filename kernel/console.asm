; VGA text-mode console (80x25, color text memory).
BITS 32
VIDEO_MEMORY equ 0xB8000
CONSOLE_ATTR equ 0x0A

console_clear:
    pushad
    mov edi, VIDEO_MEMORY
    mov ax, (CONSOLE_ATTR << 8) | ' '
    mov ecx, 80*25
    rep stosw
    mov dword [console_cursor], 0
    popad
    ret

console_write:
    pushad
.next:
    lodsb
    test al, al
    jz .done
    cmp al, 10
    je .newline
    cmp al, 13
    je .next
    mov edi, VIDEO_MEMORY
    mov ebx, [console_cursor]
    lea edi, [edi + ebx*2]
    mov ah, CONSOLE_ATTR
    mov [edi], ax
    inc dword [console_cursor]
    cmp dword [console_cursor], 80*25
    jb .next
    mov dword [console_cursor], 0
    jmp .next
.newline:
    mov eax, [console_cursor]
    xor edx, edx
    mov ebx, 80
    div ebx
    inc eax
    imul eax, 80
    mov [console_cursor], eax
    cmp eax, 80*25
    jb .next
    mov dword [console_cursor], 0
    jmp .next
.done:
    popad
    ret

console_cursor dd 0
