BITS 16
ORG 0x7C00

start:
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    mov [BOOT_DRIVE], dl

    mov bx, 0x7E00
    mov ah, 0x02
    mov al, 10
    mov ch, 0
    mov cl, 2
    mov dh, 0
    mov dl, [BOOT_DRIVE]
    int 0x13

    jnc jump_to_kernel
    jmp $

jump_to_kernel:
    jmp 0x0000:0x7E00

BOOT_DRIVE db 0
times 510-($-$$) db 0
dw 0xAA55
