BITS 16
ORG 0x7E00

start_kernel:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0xFFFF
    
    ; Değişkenleri Sıfırla
    mov word [mouse_x], 160
    mov word [mouse_y], 100
    mov byte [mouse_btn], 0
    mov byte [prev_btn], 0
    mov byte [np_open], 0
    mov byte [menu_open], 0
    mov byte [file_saved], 0
    mov word [text_ptr], 0
    mov word [saved_ptr], 0
    sti

    mov ax, 0x0013      ; VGA Modu (320x200)
    int 0x10
    call init_mouse

main_loop:
    ; 1. Arka Planı Temizle (Mavi Masaüstü)
    mov ax, 0x8000
    mov es, ax
    xor di, di
    mov al, 1           ; Mavi
    mov cx, 64000
    rep stosb

    ; 2. Masaüstü Kayıtlı Dosya İkonu (Eğer kaydedildiyse)
    cmp byte [file_saved], 1
    jne .skip_file
    ; Dosya Kağıdı (Beyaz)
    mov word [r_x], 20
    mov word [r_y], 20
    mov word [r_w], 20
    mov word [r_h], 25
    mov byte [r_c], 15
    call draw_rect
    ; Dosya Üzerindeki Çizgiler (Temsili Yazı)
    mov word [r_x], 24
    mov word [r_w], 12
    mov word [r_h], 2
    mov byte [r_c], 8
    mov word [r_y], 25
    call draw_rect
    mov word [r_y], 30
    call draw_rect
    mov word [r_y], 35
    call draw_rect
.skip_file:

    ; 3. Görev Çubuğu (Gri)
    mov word [r_x], 0
    mov word [r_y], 185
    mov word [r_w], 320
    mov word [r_h], 15
    mov byte [r_c], 7
    call draw_rect

    ; 4. Notepad Görev Çubuğu İkonu (Sarı)
    mov word [r_x], 5
    mov word [r_y], 187
    mov word [r_w], 11
    mov word [r_h], 11
    mov byte [r_c], 14
    call draw_rect

    ; 5. Girdi İşleme
    call process_inputs

    ; 6. Arayüz ve Pencereler
    call draw_windows

    ; 7. Fare İmleci (Standart Mor Ok)
    call draw_mouse_pointer

    ; 8. Ekrana Bas
    call copy_buffer
    jmp main_loop

; --- UI ÇİZİMLERİ ---
draw_windows:
    ; --- NOTEPAD ---
    cmp byte [np_open], 1
    jne .menu
    ; Ana Gövde
    mov word [r_x], 60
    mov word [r_y], 40
    mov word [r_w], 200
    mov word [r_h], 100
    mov byte [r_c], 15
    call draw_rect
    ; Başlık Çubuğu
    mov word [r_h], 12
    mov byte [r_c], 8
    call draw_rect
    ; Kapat Butonu (Kırmızı)
    mov word [r_x], 248
    mov word [r_y], 41
    mov word [r_w], 10
    mov word [r_h], 10
    mov byte [r_c], 4
    call draw_rect
    ; Kaydet Butonu (Mavi)
    mov word [r_x], 62
    mov word [r_y], 41
    mov word [r_w], 10
    mov word [r_h], 10
    mov byte [r_c], 9
    call draw_rect
    
    ; İçerik Yazısı
    mov si, text_buffer
    mov cx, 65          ; X başlangıç
    mov dx, 55          ; Y başlangıç
    mov al, 0           ; Siyah yazı
    call draw_string

.menu:
    ; --- SAĞ TIK MENÜSÜ ---
    cmp byte [menu_open], 1
    jne .ret
    mov ax, [m_x]
    mov [r_x], ax
    mov ax, [m_y]
    mov [r_y], ax
    mov word [r_w], 70
    mov word [r_h], 30
    mov byte [r_c], 7
    call draw_rect
    
    ; YENILE Yazısı
    mov si, str_yenile
    mov cx, [m_x]
    add cx, 5
    mov dx, [m_y]
    add dx, 5
    mov al, 0
    call draw_string
    
    ; KAPAT Yazısı
    mov si, str_kapat
    mov cx, [m_x]
    add cx, 5
    mov dx, [m_y]
    add dx, 17
    mov al, 0
    call draw_string
.ret:
    ret

; --- ETKİLEŞİM VE MANTIK ---
process_inputs:
    in al, 0x64
    test al, 0x01
    jz .done
    test al, 0x20
    jnz .mouse
    in al, 0x60
    call handle_kb
    jmp .done
.mouse:
    mov al, [mouse_btn]
    mov [prev_btn], al
    in al, 0x60
    mov [mouse_btn], al
    in al, 0x60
    cbw
    add [mouse_x], ax
    in al, 0x60
    cbw
    sub [mouse_y], ax
    call handle_click
.done:
    ret

handle_click:
    mov al, [mouse_btn]
    mov ah, [prev_btn]
    
    ; SOL TIK 
    test al, 0x01
    jz .check_right
    test ah, 0x01
    jnz .done

    ; 1. Menü Kontrolü
    cmp byte [menu_open], 1
    jne .check_np
    mov bx, [m_x]
    mov cx, [m_y]
    mov dx, [mouse_x]
    cmp dx, bx
    jb .close_menu
    add bx, 70
    cmp dx, bx
    ja .close_menu
    mov dx, [mouse_y]
    cmp dx, cx
    jb .close_menu
    add cx, 30
    cmp dx, cx
    ja .close_menu
    
    ; Menüye tıklandı (Yenile mi Kapat mı?)
    mov cx, [m_y]
    add cx, 15
    cmp dx, cx
    ja .do_kapat
    ; Yenile (Menüyü Kapatır ve Ekranı tazeler)
    mov byte [menu_open], 0
    jmp .done
.do_kapat:
    cli
    hlt

.close_menu:
    mov byte [menu_open], 0
    jmp .done

    ; 2. Notepad Buton Kontrolü
.check_np:
    cmp byte [np_open], 1
    jne .check_file
    ; Kapat Butonu
    cmp word [mouse_y], 41
    jb .check_save
    cmp word [mouse_y], 51
    ja .check_save
    cmp word [mouse_x], 248
    jb .check_save
    cmp word [mouse_x], 258
    ja .check_save
    mov byte [np_open], 0
    jmp .done

.check_save:
    ; Kaydet Butonu
    cmp word [mouse_y], 41
    jb .check_np_bounds
    cmp word [mouse_y], 51
    ja .check_np_bounds
    cmp word [mouse_x], 62
    jb .check_np_bounds
    cmp word [mouse_x], 72
    ja .check_np_bounds
    
    ; Dosyayı Kaydet Mantığı
    mov byte [file_saved], 1
    push es
    mov ax, ds
    mov es, ax
    mov cx, 64          ; 128 byte kopyala
    lea si, [text_buffer]
    lea di, [saved_buffer]
    rep movsw
    pop es
    mov cx, [text_ptr]
    mov [saved_ptr], cx
    jmp .done

.check_np_bounds:
    ; Notepad penceresine tıklandıysa arka plan işlemlerini atla
    cmp word [mouse_x], 60
    jb .check_file
    cmp word [mouse_x], 260
    ja .check_file
    cmp word [mouse_y], 40
    jb .check_file
    cmp word [mouse_y], 140
    ja .check_file
    jmp .done

    ; 3. Masaüstü Dosyası Kontrolü
.check_file:
    cmp byte [file_saved], 1
    jne .check_taskbar
    cmp word [mouse_y], 20
    jb .check_taskbar
    cmp word [mouse_y], 45
    ja .check_taskbar
    cmp word [mouse_x], 20
    jb .check_taskbar
    cmp word [mouse_x], 40
    ja .check_taskbar
    
    ; Kayıtlı Dosyayı Aç Mantığı
    mov byte [np_open], 1
    push es
    mov ax, ds
    mov es, ax
    mov cx, 64
    lea si, [saved_buffer]
    lea di, [text_buffer]
    rep movsw
    pop es
    mov cx, [saved_ptr]
    mov [text_ptr], cx
    jmp .done

    ; 4. Görev Çubuğu (Sarı İkon - Yeni Belge Aç)
.check_taskbar:
    cmp word [mouse_y], 185
    jb .done
    cmp word [mouse_x], 20
    ja .done
    ; Yeni ve Temiz Notepad Aç
    mov byte [np_open], 1
    mov word [text_ptr], 0
    mov byte [text_buffer], 0
    jmp .done

    ; SAĞ TIK 
.check_right:
    test al, 0x02
    jz .done
    test ah, 0x02
    jnz .done
    mov byte [menu_open], 1
    mov ax, [mouse_x]
    mov [m_x], ax
    mov ax, [mouse_y]
    mov [m_y], ax
.done:
    ret

; --- KLAVYE ---
handle_kb:
    cmp byte [np_open], 1
    jne .k_done
    test al, 0x80       ; Tuş Bırakma kontrolü
    jnz .k_done
    
    ; Backspace (Silme)
    cmp al, 0x0E
    jne .check_char
    cmp word [text_ptr], 0
    je .k_done
    dec word [text_ptr]
    mov bx, [text_ptr]
    mov byte [text_buffer + bx], 0
    jmp .k_done

.check_char:
    cmp word [text_ptr], 120 ; Sınır
    jge .k_done
    
    lea bx, [scancodes]
    xlat
    cmp al, 0
    je .k_done
    
    mov bx, [text_ptr]
    mov [text_buffer + bx], al
    inc word [text_ptr]
    mov byte [text_buffer + bx + 1], 0
.k_done:
    ret

; --- GÜÇLENDİRİLMİŞ YAZI MOTORU ---
draw_string:
    pusha               ; Tüm yazmaçları koru
    mov bx, cx          ; X başlangıç pozisyonunu sakla
.loop:
    lodsb
    or al, al
    jz .end
    
    ; Satır Atlama (Line wrap)
    push ax
    mov ax, cx
    sub ax, bx          ; Mevcut X - Başlangıç X
    cmp ax, 180         ; 180 Pikseli geçti mi?
    jb .no_wrap
    mov cx, bx          ; X'i başa al
    add dx, 10          ; Y'yi alt satıra indir
.no_wrap:
    pop ax
    
    cmp al, 32          ; Boşluk mu?
    jne .draw_c
    add cx, 6
    jmp .loop
.draw_c:
    call draw_char_manual
    add cx, 8
    jmp .loop
.end:
    popa
    ret

draw_char_manual:
    pusha               ; HATAYI ÇÖZEN KRİTİK NOKTA (SI korunuyor)
    sub al, 65
    cmp al, 25
    ja .skip_char
    
    mov bl, 8
    mul bl
    lea si, [font_data]
    add si, ax
    
    mov ax, 320
    mul dx
    add ax, cx
    mov di, ax
    mov bh, 0           ; Renk
    
    mov bl, 8
.row:
    push ax
    lodsb
    mov cl, 8
.bit:
    rol al, 1
    jnc .no_pixel
    mov [es:di], bh
.no_pixel:
    inc di
    dec cl
    jnz .bit
    add di, 312
    pop ax
    dec bl
    jnz .row
.skip_char:
    popa
    ret

; --- TEMEL ÇİZİM ---
draw_mouse_pointer:
    mov ax, 320
    mul word [mouse_y]
    add ax, word [mouse_x]
    mov di, ax
    mov al, 13          ; Mor İmleç
    mov [es:di], al
    mov [es:di+320], al
    mov [es:di+321], al
    mov [es:di+640], al
    mov [es:di+641], al
    mov [es:di+642], al
    ret

draw_rect:
    pusha
    mov ax, 320
    mul word [r_y]
    add ax, word [r_x]
    mov di, ax
    mov dx, word [r_h]
.lp: mov cx, word [r_w]
    mov al, byte [r_c]
    rep stosb
    add di, 320
    sub di, word [r_w]
    dec dx
    jnz .lp
    popa
    ret

copy_buffer:
    push ds
    mov ax, 0x8000
    mov ds, ax
    mov ax, 0xA000
    mov es, ax
    xor si, si
    xor di, di
    mov cx, 16000
    rep movsd
    pop ds
    ret

init_mouse:
    mov al, 0xA8
    out 0x64, al
    mov al, 0xD4
    out 0x64, al
    mov al, 0xF4
    out 0x60, al
    ret

; --- VERİ BÖLÜMÜ ---
str_yenile db "YENILE", 0
str_kapat  db "KAPAT", 0

mouse_x dw 160
mouse_y dw 100
mouse_btn db 0
prev_btn db 0
np_open db 0
menu_open db 0
file_saved db 0
m_x dw 0
m_y dw 0
r_x dw 0
r_y dw 0
r_w dw 0
r_h dw 0
r_c db 0

text_ptr dw 0
text_buffer times 128 db 0
saved_ptr dw 0
saved_buffer times 128 db 0

scancodes:
    db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
    db 'Q','W','E','R','T','Y','U','I','O','P',0,0,0,0,0,0
    db 'A','S','D','F','G','H','J','K','L',0,0,0,0,0,0,0
    db 'Z','X','C','V','B','N','M',0,0,0,0,0,0,0,0,0
    db 32
    times 64 db 0

font_data:
    db 0x38,0x6C,0xC6,0xC6,0xFE,0xC6,0xC6,0x00 ; A
    db 0xFC,0x66,0x66,0x7C,0x66,0x66,0xFC,0x00 ; B
    db 0x3C,0x66,0xC0,0xC0,0xC0,0x66,0x3C,0x00 ; C
    db 0xF8,0x6C,0x66,0x66,0x66,0x6C,0xF8,0x00 ; D
    db 0xFE,0x60,0x60,0xFC,0x60,0x60,0xFE,0x00 ; E
    db 0xFE,0x60,0x60,0xFC,0x60,0x60,0x60,0x00 ; F
    db 0x3C,0x66,0xC0,0xCE,0xC6,0x66,0x3E,0x00 ; G
    db 0xC6,0xC6,0xC6,0xFE,0xC6,0xC6,0xC6,0x00 ; H
    db 0x7E,0x18,0x18,0x18,0x18,0x18,0x7E,0x00 ; I
    db 0x1E,0x0C,0x0C,0x0C,0x0C,0xCC,0x78,0x00 ; J
    db 0xE6,0x66,0x36,0x1E,0x36,0x66,0xE6,0x00 ; K
    db 0x60,0x60,0x60,0x60,0x60,0x60,0xFE,0x00 ; L
    db 0xC6,0xEE,0xFE,0xD6,0xC6,0xC6,0xC6,0x00 ; M
    db 0xC6,0xE6,0xF6,0xDE,0xCE,0xC6,0xC6,0x00 ; N
    db 0x38,0x6C,0xC6,0xC6,0xC6,0x6C,0x38,0x00 ; O
    db 0xFC,0x66,0x66,0x7C,0x60,0x60,0x60,0x00 ; P
    db 0x38,0x6C,0xC6,0xC6,0xDA,0xCC,0x76,0x00 ; Q
    db 0xFC,0x66,0x66,0x7C,0x6C,0x66,0xE6,0x00 ; R
    db 0x7C,0xC6,0x60,0x38,0x0C,0xC6,0x3E,0x00 ; S
    db 0xFE,0x18,0x18,0x18,0x18,0x18,0x18,0x00 ; T
    db 0xC6,0xC6,0xC6,0xC6,0xC6,0xC6,0x7C,0x00 ; U
    db 0xC6,0xC6,0xC6,0xC6,0xC6,0x6C,0x38,0x00 ; V
    db 0xC6,0xC6,0xC6,0xD6,0xFE,0xEE,0xC6,0x00 ; W
    db 0xC6,0xC6,0x6C,0x38,0x6C,0xC6,0xC6,0x00 ; X
    db 0xC6,0xC6,0xC6,0x7C,0x18,0x18,0x18,0x00 ; Y
    db 0xFE,0x0C,0x18,0x30,0x60,0xC0,0xFE,0x00 ; Z
