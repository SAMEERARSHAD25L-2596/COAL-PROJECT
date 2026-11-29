[org 0x100]
jmp start

; ==============================================================================
; DATA SECTION (Original Variables Preserved)
; ==============================================================================
time_str:       db 'Time',0
dist_str:       db 'DIST',0
dist_unit_st:   db '/1000m',0
score_str:      db 'SCORE',0
kmh_str:        db 'km/h',0
fuel_str:       db 'FUEL',0
e_str:          db 'E',0
f_str:          db 'F',0

key_state:      db 0
key_down:       db 0
oldisr:         dd 0

player_lane:    dw 1          ; 0=left, 1=center, 2=right
road_shift:     dw 0          ; +72=left lane, 0=center, -72=right lane
player_speed:   dw 0
player_col:     dw 156
distance:       dw 0
score:          dw 0
fuel:           dw 100
time_left:      dw 100
in_reverse:     dw 0
end_flag:       dw 0
tick_count:     dw 0
road_scroll:    dw 0
crash_flash:    dw 0

; Highway traffic cars (staggered rows across all 3 lanes)
car1_row:       dw 88
car1_lane:      dw 0
car1_col:       dw 160
car2_row:       dw 115
car2_lane:      dw 2
car2_col:       dw 188
car3_row:       dw 126
car3_lane:      dw 0
car3_col:       dw 114

win_str:        db 'YOU WIN! 1000m COMPLETE',0
lose_time_st:   db 'TIME UP! GAME OVER',0
lose_fuel_st:   db 'OUT OF FUEL! GAME OVER',0
crash_str:      db 'CRASH! -50',0

; Menu & Parking Data
menu_title_st:  db '=== DR. DRIVING ===',0
menu_opt1_st:   db '1. HIGHWAY',0
menu_opt2_st:   db '2. PARKING',0
menu_esc_st:    db 'ESC. EXIT',0

banner_str:     db 'PARKING - LEVEL 2',0
sensor_lbl_st:  db 'SENSOR ',0
sensor_dist_st: db '6.0 m',0
park_win_st:    db 'PARKED SUCCESSFULLY!',0
park_hit_st:    db 'YOU LOST!',0
park_bay_st:    db 'IN BAY! SPACE TO PARK ',0
park_align_st:  db 'ALIGN CAR WITH BAY',0
park_rev_lbl:   db 0
park_fwd_lbl:   db '   ',0

park_z:         dw 0          ; 0 (6.0m) .. 120 (0.0m); fully onto slot = 114..128
park_x:         dw 160        ; Center alignment (126..194 clears cones & vans)
park_tick:      dw 0


; ---- data for the original Dr. Driving layout (bonus) ----
bz_plane:       dw 0xFFFF
bz_indshown:    dw 0xFFFF
bz_gear:        dw 0xFFFF
bz_ind:         dw 0
bz_oldspd:      dw 0
bz_oldfuel:     dw 0
bz_panelx:      dw 206
bz_D:           db 'D',0
bz_R:           db 'R',0
bz_S:           db 'S',0
bz_ticks:       dw -15, 15, -21, 4, -19, -8, -12, -17, 0, -21, 12, -17, 19, -8, 21, 4, 15, 15
bz_ntab:        dw -11, 11, -13, 10, -14, 8, -15, 7, -15, 5, -16, 3, -16, 1, -16, -1, -16, -3, -15, -4, -15, -6, -14, -8, -13, -9, -12, -11, -10, -12, -9, -13, -7, -14, -6, -15, -4, -16, -2, -16, 0, -16, 2, -16, 4, -16, 6, -15, 7, -14, 9, -13, 10, -12, 12, -11, 13, -9, 14, -8, 15, -6, 15, -4, 16, -3, 16, -1, 16, 1, 16, 3, 15, 5, 15, 7, 14, 8, 13, 10, 11, 11

; ==============================================================================
; CORE PRIMITIVES (Fast 16-bit Direct 0A000h VRAM)
; ==============================================================================

wait_vsync:
push ax
push dx
mov dx, 0x03DA
vsync_w1:
in al, dx
test al, 8
jnz vsync_w1
vsync_w2:
in al, dx
test al, 8
jz vsync_w2
pop dx
pop ax
ret

clear_screen:
pusha
push es
mov ax, 0A000h
mov es, ax
xor di, di
xor ax, ax
mov cx, 32000
cld
rep stosw
pop es
popa
ret

; push x, push y, push colour
put_pixel:
push bp
mov bp, sp
pusha
push es
mov ax, 0A000h
mov es, ax
mov ax, [bp+6]
mov bx, 320
mul bx
add ax, [bp+8]
mov di, ax
mov al, [bp+4]
mov [es:di], al
pop es
popa
pop bp
ret 6

; push x, push y, push width, push height, push colour
fill_rect:
push bp
mov bp, sp
pusha
push es
mov ax, 0A000h
mov es, ax
mov ax, [bp+10]
mov bx, 320
mul bx
add ax, [bp+12]
mov di, ax
mov bx, [bp+6]
mov al, [bp+4]
mov ah, al
cld
rect_row:
cmp bx, 0
je rect_done
mov cx, [bp+8]
push di
shr cx, 1
rep stosw
jnc rect_even
stosb
rect_even:
pop di
add di, 320
dec bx
jmp rect_row
rect_done:
pop es
popa
pop bp
ret 10

; Safe clipped rectangle inside viewport (x: 20..319, y: 68..149)
fill_rect_clip:
push bp
mov bp, sp
sub sp, 8
pusha
push es

mov ax, [bp+12]        ; x1
mov dx, ax
add dx, [bp+8]         ; x2
cmp ax, 20
jge frc_x1_ok
mov ax, 20
frc_x1_ok:
cmp dx, 319
jle frc_x2_ok
mov dx, 319
frc_x2_ok:
cmp ax, dx
jge frc_done
mov [bp-2], ax
mov [bp-4], dx

mov ax, [bp+10]        ; y1
mov cx, ax
add cx, [bp+6]         ; y2
cmp ax, 68
jge frc_y1_ok
mov ax, 68
frc_y1_ok:
cmp cx, 150
jle frc_y2_ok
mov cx, 150
frc_y2_ok:
cmp ax, cx
jge frc_done
mov [bp-6], ax
mov [bp-8], cx

mov bx, ax
mov ax, 320
mul bx
mov si, ax

mov ax, 0A000h
mov es, ax
mov al, [bp+4]
mov ah, al
mov dx, bx
cld

frc_loop:
cmp dx, [bp-8]
jge frc_done

mov cx, [bp-4]
cmp dx, 132
jl frc_no_wclip
cmp cx, 238
jle frc_no_wclip
mov cx, 238
frc_no_wclip:
sub cx, [bp-2]
cmp cx, 0
jle frc_next_row

mov di, si
add di, [bp-2]
shr cx, 1
rep stosw
jnc frc_next_row
stosb

frc_next_row:
add si, 320
inc dx
jmp frc_loop

frc_done:
pop es
popa
mov sp, bp
pop bp
ret 10

; push text-row, push text-col, push string, push colour
print_str:
push bp
mov bp, sp
pusha
push ds
mov ah, 02h
mov bh, 0
mov dh, [bp+10]
mov dl, [bp+8]
int 10h
mov si, [bp+6]
mov bl, [bp+4]
push cs
pop ds
print_next:
lodsb
cmp al, 0
je print_done
mov ah, 0Eh
mov bh, 0
int 10h
jmp print_next
print_done:
pop ds
popa
pop bp
ret 8

; push number, push text-row, push text-col, push colour
print_num:
push bp
mov bp, sp
pusha
mov ax, [bp+10]
mov bx, 10
xor cx, cx
pnum_div:
xor dx, dx
div bx
push dx
inc cx
cmp ax, 0
jne pnum_div

mov ah, 02h
mov bh, 0
mov dh, [bp+8]
mov dl, [bp+6]
int 10h

pnum_print:
pop ax
add al, '0'
mov ah, 0Eh
mov bl, [bp+4]
mov bh, 0
int 10h
loop pnum_print
popa
pop bp
ret 8

; push number (0..999), push row, push col, push colour -> 3 digits
print_num3:
push bp
mov bp, sp
pusha
mov ah, 02h
mov bh, 0
mov dh, [bp+8]
mov dl, [bp+6]
int 10h

mov ax, [bp+10]
cmp ax, 999
jle pn3_ok
mov ax, 999
pn3_ok:
xor dx, dx
mov bx, 100
div bx
add al, '0'
mov ah, 0Eh
mov bl, [bp+4]
mov bh, 0
int 10h

mov ax, dx
xor dx, dx
mov bx, 10
div bx
add al, '0'
mov ah, 0Eh
mov bl, [bp+4]
mov bh, 0
int 10h

mov al, dl
add al, '0'
mov ah, 0Eh
mov bl, [bp+4]
mov bh, 0
int 10h

popa
pop bp
ret 8

; ==============================================================================
; SCENE DRAWING ROUTINES (HIGHWAY PHASE 1 & 2)
; ==============================================================================

draw_background:
pusha
push word 0
push word 0
push word 320
push word 88
push word 9
call fill_rect

push word 0
push word 88
push word 320
push word 78
push word 2
call fill_rect

push word 0
push word 166
push word 320
push word 34
push word 0
call fill_rect
popa
ret

; Input: AX = (si + 24), Output: AX = signed road shift offset (no imul)
calc_road_offset:
cmp word [player_lane], 1
je cro_zero
push bx
push dx
mov bx, 72
mul bx
shr ax, 7
pop dx
pop bx
cmp word [player_lane], 0
je cro_done
neg ax
cro_done:
ret
cro_zero:
xor ax, ax
ret

; Single-pass scanline road drawer (left grass -> grey road -> right grass)
draw_road:
push bp
mov bp, sp
sub sp, 10                 ; [bp-2]=y, [bp-4]=cx_row, [bp-6]=left_x, [bp-8]=right_x, [bp-10]=max_x
pusha
push es
mov ax, 0A000h
mov es, ax
cld

mov si, 0
road_loop:
cmp si, 62                 ; rows 88..149
je road_done

mov ax, 88
add ax, si
mov [bp-2], ax             ; y

; max_x = 238 if y >= 132 (protects steering wheel), else 319
mov cx, 319
cmp ax, 132
jl rd_mx_ok
mov cx, 238
rd_mx_ok:
mov [bp-10], cx

mov bx, 320
mul bx
push ax                    ; [sp] = row_offset

; Perspective road center = 160 + ((si + 24) * road_shift) / 128
mov ax, si
add ax, 24
call calc_road_offset
add ax, 160
mov [bp-4], ax             ; cx_row

; Road width = si * 3 + 24
mov ax, si
mov bx, 3
mul bx
add ax, 24                 ; ax = width
mov dx, ax
shr ax, 1                  ; half width
mov cx, [bp-4]
sub cx, ax
mov [bp-6], cx             ; unclipped left_x
add cx, dx
mov [bp-8], cx             ; unclipped right_x

pop dx                     ; dx = row_offset

; 1. Clipped left/right road bounds
mov ax, [bp-6]
cmp ax, 20
jge rd_cl_ok
mov ax, 20
rd_cl_ok:
mov bx, [bp-8]
cmp bx, [bp-10]
jle rd_cr_ok
mov bx, [bp-10]
rd_cr_ok:

; Left grass: 20 .. ax
mov cx, ax
sub cx, 20
cmp cx, 0
jle rd_no_lgrass
mov di, dx
add di, 20
push ax
mov ax, 0202h
shr cx, 1
rep stosw
jnc rd_lg_even
stosb
rd_lg_even:
pop ax
rd_no_lgrass:

; Grey road: ax .. bx
mov cx, bx
sub cx, ax
cmp cx, 0
jle rd_no_road
mov di, dx
add di, ax
mov ax, 0808h
shr cx, 1
rep stosw
jnc rd_rd_even
stosb
rd_rd_even:
rd_no_road:

; Right grass: bx .. [bp-10]
mov cx, [bp-10]
sub cx, bx
cmp cx, 0
jle rd_no_rgrass
mov di, dx
add di, bx
mov ax, 0202h
shr cx, 1
rep stosw
jnc rd_rg_even
stosb
rd_rg_even:
rd_no_rgrass:

; Max safe X for 2-byte word writes
mov ax, [bp-10]
sub ax, 2

; Left white border
mov bx, [bp-6]
cmp bx, 20
jl rd_chk_rb
cmp bx, ax
jg rd_chk_rb
mov di, dx
add di, bx
mov word [es:di], 0F0Fh

rd_chk_rb:
mov bx, [bp-8]
sub bx, 2
cmp bx, 20
jl rd_chk_dash
cmp bx, ax
jg rd_chk_dash
mov di, dx
add di, bx
mov word [es:di], 0F0Fh

rd_chk_dash:
mov bx, si
sub bx, [road_scroll]
test bx, 8
jz road_next

mov bx, si
shr bx, 1
add bx, 4

mov di, [bp-4]
sub di, bx
cmp di, 20
jl rd_r_dash
cmp di, ax
jg rd_r_dash
add di, dx
mov word [es:di], 0F0Fh

rd_r_dash:
mov di, [bp-4]
add di, bx
sub di, 2
cmp di, 20
jl road_next
cmp di, ax
jg road_next
add di, dx
mov word [es:di], 0F0Fh

road_next:
inc si
jmp road_loop

road_done:
pop es
popa
mov sp, bp
pop bp
ret

; Full-width car bonnet across entire bottom of viewport (steering wheel sits on top)
draw_full_bonnet:
pusha
push word 0
push word 150
push word 9
push word 16
push word 6
call fill_rect

push word 0
push word 150
push word 9
push word 1
push word 42
call fill_rect

push word 16
push word 150
push word 304
push word 16
push word 6
call fill_rect

push word 16
push word 150
push word 304
push word 1
push word 42
call fill_rect
popa
ret

draw_bonnet:
pusha
call draw_full_bonnet
call draw_wheel
popa
ret

draw_car:
push bp
mov bp, sp
sub sp, 6
pusha

mov ax, [bp+6]
sub ax, 88
cmp ax, 0
jge dc_si_ok
xor ax, ax
dc_si_ok:
mov dx, ax
shr dx, 1
add dx, 12
mov [bp-2], dx

mov cx, ax
shr cx, 2
add cx, 7
mov [bp-4], cx

mov bx, [bp+8]
mov ax, dx
shr ax, 1
sub bx, ax
mov [bp-6], bx

push word [bp-6]
push word [bp+6]
push word [bp-2]
push word [bp-4]
push word [bp+4]
call fill_rect_clip

mov ax, [bp-2]
shl ax, 1
xor dx, dx
mov bx, 3
div bx
mov cx, [bp-6]
mov dx, [bp-2]
sub dx, ax
shr dx, 1
add cx, dx

mov si, [bp-4]
shr si, 1
cmp si, 3
jge dc_rh_ok
mov si, 3
dc_rh_ok:
mov di, [bp+6]
sub di, si
inc di

push cx
push di
push ax
push si
push word [bp+4]
call fill_rect_clip

add cx, 2
inc di
sub ax, 4
cmp ax, 4
jge dc_ww_ok
mov ax, 4
dc_ww_ok:
dec si
cmp si, 2
jge dc_wh_ok
mov si, 2
dc_wh_ok:
push cx
push di
push ax
push si
push word 0
call fill_rect_clip

mov ax, [bp-2]
shr ax, 2
cmp ax, 2
jge dc_tw_ok
mov ax, 2
dc_tw_ok:
mov bx, [bp+6]
add bx, [bp-4]
sub bx, 4

push word [bp-6]
push bx
push ax
push word 3
push word 12
call fill_rect_clip

mov cx, [bp-6]
add cx, [bp-2]
sub cx, ax
push cx
push bx
push ax
push word 3
push word 12
call fill_rect_clip

popa
mov sp, bp
pop bp
ret 6

draw_circle:
push bp
mov bp, sp
sub sp, 8
pusha
push es
mov ax, 0A000h
mov es, ax

mov ax, [bp+8]
mul ax
mov [bp-2], ax
mov ax, [bp+6]
mul ax
mov [bp-4], ax

mov si, [bp+8]
neg si
circle_y_loop:
cmp si, [bp+8]
jg circle_done
mov bx, [bp+10]
add bx, si
cmp bx, 0
jl circle_next_y
cmp bx, 199
jg circle_next_y

mov ax, bx
mov dx, 320
mul dx
mov [bp-8], ax

mov ax, si
cmp ax, 0
jge dy_positive
neg ax
dy_positive:
mul ax
mov [bp-6], ax

mov di, [bp+8]
neg di
circle_x_loop:
cmp di, [bp+8]
jg circle_next_y
mov cx, [bp+12]
add cx, di
cmp cx, 0
jl circle_next_x
cmp cx, 319
jg circle_next_x

mov ax, di
cmp ax, 0
jge dx_positive
neg ax
dx_positive:
mul ax
add ax, [bp-6]
cmp ax, [bp-4]
jb circle_next_x
cmp ax, [bp-2]
ja circle_next_x

mov bx, [bp-8]
add bx, cx
mov al, [bp+4]
mov [es:bx], al

circle_next_x:
inc di
jmp circle_x_loop
circle_next_y:
inc si
jmp circle_y_loop
circle_done:
pop es
popa
mov sp, bp
pop bp
ret 10

draw_wheel:
pusha
push word 272
push word 165
push word 32
push word 25
push word 0
call draw_circle

push word 242
push word 163
push word 60
push word 5
push word 0
call fill_rect

push word 270
push word 165
push word 5
push word 34
push word 0
call fill_rect

push word 272
push word 165
push word 10
push word 0
push word 8
call draw_circle
popa
ret

draw_dashboard:
pusha
push word 0
push word 166
push word 320
push word 34
push word 0
call fill_rect

push word 96
push word 170
push word 64
push word 28
push word 7
call fill_rect
push word 98
push word 172
push word 60
push word 24
push word 0
call fill_rect

push word 174
push word 178
push word 62
push word 11
push word 7
call fill_rect
push word 175
push word 179
push word 60
push word 9
push word 0
call fill_rect

push word 10
push word 24
push word 5
push word 120
push word 0
call fill_rect

push word 1
push word 0
push word time_str
push word 15
call print_str

push word 21
push word 22
push word fuel_str
push word 15
call print_str

push word 24
push word 22
push word e_str
push word 15
call print_str

push word 24
push word 29
push word f_str
push word 15
call print_str

push word 23
push word 14
push word kmh_str
push word 7
call print_str
popa
ret

; ==============================================================================
; LIVE HUD UPDATES
; ==============================================================================

update_speed_display:
pusha
push word 98
push word 172
push word 60
push word 24
push word 0
call fill_rect

push word [player_speed]
push word 22
push word 14
push word 14
call print_num3
popa
ret

update_fuel_display:
pusha
push word 176
push word 180
push word 58
push word 7
push word 0
call fill_rect

mov ax, [fuel]
mov bx, 58
mul bx
xor dx, dx
mov bx, 100
div bx
cmp ax, 0
je ufuel_done
push word 176
push word 180
push ax
push word 7
cmp word [fuel], 20
jl ufuel_red
push word 10
jmp ufuel_drw
ufuel_red:
push word 4
ufuel_drw:
call fill_rect
ufuel_done:
popa
ret

update_time_display:
pusha
push word 10
push word 25
push word 5
push word 118
push word 0
call fill_rect

mov ax, [time_left]
mov bx, 118
mul bx
xor dx, dx
mov bx, 100
div bx
cmp ax, 0
je utime_done
push word 10
mov bx, 143
sub bx, ax
push bx
push word 5
push ax
push word 4
call fill_rect
utime_done:
popa
ret

update_dist_display:
pusha
push word 40
push word 0
push word 160
push word 16
push word 9
call fill_rect

push word 0
push word 5
push word dist_str
push word 15
call print_str

push word [distance]
push word 0
push word 10
push word 15
call print_num3

push word 0
push word 14
push word dist_unit_st
push word 15
call print_str

push word 1
push word 5
push word score_str
push word 14
call print_str

push word [score]
push word 1
push word 11
push word 14
call print_num
popa
ret

; ==============================================================================
; KEYBOARD INTERRUPT HOOK (INT 9)
; ==============================================================================

hooking_routine:
pusha
push es
xor ax, ax
mov es, ax
mov ax, [es:9*4]
mov [oldisr], ax
mov ax, [es:9*4+2]
mov [oldisr+2], ax
cli
mov word [es:9*4], kb_handler
mov [es:9*4+2], cs
sti
pop es
popa
ret

kb_handler:
push ax
in al, 0x60
test al, 0x80
jnz kb_break
cmp al, 0x01
je store
cmp al, 0x48
je store
cmp al, 0x50
je store
cmp al, 0x4B
je store
cmp al, 0x4D
je store
cmp al, 0x39
je store
jmp done5
store:
mov [cs:key_state], al
mov byte [cs:key_down], 1
mov al, 0x20
out 0x20, al
pop ax
iret

kb_break:
and al, 0x7F
cmp al, 0x01
je key_released
cmp al, 0x48
je key_released
cmp al, 0x50
je key_released
cmp al, 0x4B
je key_released
cmp al, 0x4D
je key_released
cmp al, 0x39
je key_released
jmp done5
key_released:
mov byte [cs:key_down], 0
mov al, 0x20
out 0x20, al
pop ax
iret

done5:
pop ax
jmp far [cs:oldisr]

restore_hook:
pusha
push es
xor ax, ax
mov es, ax
cli
mov ax, [oldisr]
mov [es:9*4], ax
mov ax, [oldisr+2]
mov [es:9*4+2], ax
sti
pop es
popa
ret

read_keys:
mov al, [cs:key_state]
mov byte [cs:key_state], 0
ret

wait_any_key:
    push ax
    push bx
    push cx

    mov bx, 20
wak_vis_delay:
    mov cx, 0xFFFF
wak_vis_inner:
    dec cx
    jnz wak_vis_inner
    dec bx
    jnz wak_vis_delay

    mov byte [key_state], 0
wak_flush:
    mov ah, 01h
    int 16h
    jz wak_wait_press
    mov ah, 00h
    int 16h
    jmp wak_flush

wak_wait_press:
    call read_keys
    cmp al, 0
    jne wak_done

    mov ah, 01h
    int 16h
    jz wak_wait_press

    mov ah, 00h
    int 16h

wak_done:
    pop cx
    pop bx
    pop ax
    ret

; ==============================================================================
; HIGHWAY LOGIC (PHASE 2)
; ==============================================================================

update_speed:
pusha
cmp al, 0x48
je toaccelerate
cmp al, 0x39
je todecelerate
cmp al, 0x50
je toreverse
jmp done

toaccelerate:
mov word [in_reverse], 0
cmp word [player_speed], 120
jge done
add word [player_speed], 5
jmp done

todecelerate:
cmp word [player_speed], 0
je done
cmp word [player_speed], 5
jge dec_5
mov word [player_speed], 0
jmp done
dec_5:
sub word [player_speed], 5
jmp done

toreverse:
cmp word [player_speed], 0
jnz done
mov word [in_reverse], 1
done:
popa
ret

update_lane:
pusha
cmp al, 0x4B
je moveleft
cmp al, 0x4D
je moveright
jmp done1
moveleft:
cmp word [player_lane], 0
jle done1
dec word [player_lane]
jmp ul_apply
moveright:
cmp word [player_lane], 2
jge done1
inc word [player_lane]

ul_apply:
cmp word [player_lane], 0
je ul_s_left
cmp word [player_lane], 2
je ul_s_right
mov word [road_shift], 0
jmp ul_redraw
ul_s_left:
mov word [road_shift], 72
jmp ul_redraw
ul_s_right:
mov word [road_shift], -72

ul_redraw:
call update_traffic
done1:
popa
ret

update_fuel_time:
pusha
inc word [tick_count]
mov ax, [tick_count]
and ax, 7
cmp ax, 0
jne todone2

cmp word [time_left], 0
je toset
dec word [time_left]

cmp word [player_speed], 0
je todone2
cmp word [fuel], 0
je toset
dec word [fuel]
jmp todone2

toset:
mov word [end_flag], 1
todone2:
popa
ret

update_distance_score:
pusha
cmp word [player_speed], 0
je todone3
mov ax, [player_speed]
shr ax, 4                  ; Doubled highway length (displays up to 1000m)
cmp ax, 0
ja ds_add
test word [tick_count], 1
jnz todone3
mov ax, 1
ds_add:
add [distance], ax
add [score], ax
cmp word [distance], 1000
jb todone3
mov word [distance], 1000
mov word [end_flag], 2
todone3:
popa
ret

move_car:
push bp
mov bp, sp
pusha
mov si, [bp+10]
mov di, [bp+8]
mov bx, [bp+6]

mov ax, [player_speed]
shr ax, 5                  ; Slower, readable approach speed (1..3 px/frame)
cmp ax, 0
ja mc_step
test word [tick_count], 1
jnz mc_calc_x
mov ax, 1
mc_step:
add [si], ax

mc_calc_x:
mov ax, [si]
sub ax, 88
cmp ax, 0
jge mc_si_ok
xor ax, ax
mc_si_ok:
add ax, 8

cmp word [di], 0
je mc_lane0
cmp word [di], 2
je mc_lane2
mov dx, 160
jmp mc_shift
mc_lane0:
mov dx, 160
sub dx, ax
jmp mc_shift
mc_lane2:
mov dx, 160
add dx, ax

mc_shift:
mov ax, [si]
sub ax, 88
cmp ax, 0
jge mc_rs_ok
xor ax, ax
mc_rs_ok:
add ax, 24
call calc_road_offset
add dx, ax

mov [bx], dx
cmp word [si], 144
jg mc_skip_draw
push dx
push word [si]
push word [bp+4]
call draw_car
mc_skip_draw:
popa
pop bp
ret 8

update_traffic:
pusha
call wait_vsync

mov ax, [player_speed]
shr ax, 5
cmp ax, 0
ja ut_scroll
mov ax, 1
ut_scroll:
add [road_scroll], ax
and word [road_scroll], 15

call draw_road

push word car1_row
push word car1_lane
push word car1_col
push word 1
call move_car

push word car2_row
push word car2_lane
push word car2_col
push word 3
call move_car

cmp word [crash_flash], 0
je ut_no_crash
dec word [crash_flash]
push word 4
push word 15
push word crash_str
push word 12
call print_str
jmp ut_done
ut_no_crash:
push word 120
push word 32
push word 88
push word 8
push word 9
call fill_rect
ut_done:
popa
ret

check_collision:
pusha
mov bx, [player_lane]

cmp word [car1_row], 128
jl c1_wrap_chk
cmp [car1_lane], bx
jne c1_wrap_chk
mov word [car1_row], 88
call advance_c1_lane
call apply_crash
jmp chk_c2
c1_wrap_chk:
cmp word [car1_row], 142
jle chk_c2
mov word [car1_row], 88
call advance_c1_lane

chk_c2:
cmp word [car2_row], 128
jl c2_wrap_chk
cmp [car2_lane], bx
jne c2_wrap_chk
mov word [car2_row], 88
call advance_c2_lane
call apply_crash
jmp col_end
c2_wrap_chk:
cmp word [car2_row], 142
jle col_end
mov word [car2_row], 88
call advance_c2_lane

col_end:
popa
ret

apply_crash:
mov word [player_speed], 0
mov word [crash_flash], 12
cmp word [score], 50
jl ac_zero
sub word [score], 50
jmp ac_msg
ac_zero:
mov word [score], 0
ac_msg:
push word 4
push word 15
push word crash_str
push word 12
call print_str
ret

advance_c1_lane:
inc word [car1_lane]
cmp word [car1_lane], 3
jl ac1_chk
mov word [car1_lane], 0
ac1_chk:
mov ax, [car2_lane]
cmp [car1_lane], ax
jne ac1_done
inc word [car1_lane]
cmp word [car1_lane], 3
jl ac1_done
mov word [car1_lane], 0
ac1_done:
ret

advance_c2_lane:
inc word [car2_lane]
cmp word [car2_lane], 3
jl ac2_chk
mov word [car2_lane], 0
ac2_chk:
mov ax, [car1_lane]
cmp [car2_lane], ax
jne ac2_done
inc word [car2_lane]
cmp word [car2_lane], 3
jl ac2_done
mov word [car2_lane], 0
ac2_done:
ret

advance_c3_lane:
add word [car3_lane], 2
cmp word [car3_lane], 3
jl ac3_ok
sub word [car3_lane], 3
ac3_ok:
ret

game_delay:
pusha
mov bx, 6
outer:
mov cx, 0x0FFF
inner:
dec cx
jnz inner
dec bx
jnz outer
popa
ret

; ==============================================================================
; PARKING SCENE & LOGIC (PHASE 3)
; ==============================================================================

draw_parking_banner:
pusha
push word 96
push word 2
push word 128
push word 14
push word 0
call fill_rect
push word 0
push word 11
push word banner_str
push word 15
call print_str
popa
ret

draw_cone:
push bp
mov bp, sp
pusha
mov bx, [bp+6]
mov cx, [bp+4]
mov si, 0
cone_l:
mov ax, si
shr ax, 1
add ax, 3
mov dx, [bp+8]
sub dx, ax
push dx
push bx
mov dx, ax
shl dx, 1
push dx
push word 1
cmp si, 5
jl c_org
cmp si, 10
jg c_org
push word 15
jmp c_drw
c_org:
push word 42
c_drw:
call fill_rect_clip
inc bx
inc si
loop cone_l

mov ax, [bp+8]
sub ax, 10
push ax
push bx
push word 20
push word 2
push word 42
call fill_rect_clip
popa
pop bp
ret 6

draw_parked_cars:
pusha
mov bp, 160
sub bp, [park_x]
mov si, [park_z]
shr si, 2                  ; visual step 0..30 (starts 6.0m away)

; Distant cars
mov ax, 114
add ax, bp
sub ax, si
push ax
push word 85
push word 22
push word 13
push word 4
call fill_rect_clip

mov ax, 186
add ax, bp
add ax, si
push ax
push word 87
push word 18
push word 11
push word 15
call fill_rect_clip

; Foreground Left White Van
mov dx, si
shr dx, 1
mov ax, 68
add ax, bp
sub ax, si
mov bx, 82
add bx, dx
mov cx, 42
add cx, dx
push ax
push bx
push cx
mov ax, 26
add ax, dx
push ax
push word 15
call fill_rect_clip

mov ax, 74
add ax, bp
sub ax, si
push ax
mov ax, bx
add ax, 3
push ax
mov ax, 30
add ax, dx
push ax
push word 10
push word 1
call fill_rect_clip

mov ax, 70
add ax, bp
sub ax, si
push ax
mov ax, bx
add ax, 19
push ax
push word 7
push word 5
push word 4
call fill_rect_clip

; Foreground Right Red Van
mov ax, 212
add ax, bp
add ax, si
push ax
mov ax, 80
add ax, dx
push ax
mov cx, 48
add cx, dx
push cx
mov ax, 30
add ax, dx
push ax
push word 4
call fill_rect_clip

mov ax, 220
add ax, bp
add ax, si
push ax
mov ax, 83
add ax, dx
push ax
mov cx, 32
add cx, dx
push cx
push word 12
push word 1
call fill_rect_clip

popa
ret

draw_parking_bay:
push bp
mov bp, sp
sub sp, 8
pusha
push es
mov ax, 0A000h
mov es, ax
cld
mov ax, 160
sub ax, [park_x]
mov [bp-2], ax             ; shift_x
mov si, [park_z]
shr si, 2                  ; 0..30

mov ax, si
shr ax, 1
add ax, si
add ax, 90
mov [bp-4], ax             ; bay_top

mov ax, si
add ax, 14
mov [bp-6], ax             ; bay_h

mov ax, si
shl ax, 1
add ax, 18
mov [bp-8], ax             ; half_top

xor bx, bx
pbay_l:
cmp bx, [bp-6]
jge pbay_done
mov ax, [bp-4]
add ax, bx
cmp ax, 149
jg pbay_done

mov dx, 320
mul dx
mov di, ax

mov ax, [bp-8]
add ax, bx
mov cx, ax
shl cx, 1

mov dx, 160
add dx, [bp-2]
sub dx, ax
mov ax, dx
add ax, cx

push dx
push ax

cmp dx, 20
jge pb_l_ok
mov dx, 20
pb_l_ok:
mov cx, [bp-4]
add cx, bx
cmp cx, 132
jl pb_chk_r318
cmp ax, 238
jle pb_r_ok
mov ax, 238
jmp pb_r_ok
pb_chk_r318:
cmp ax, 318
jle pb_r_ok
mov ax, 318
pb_r_ok:
sub ax, dx
cmp ax, 0
jle pb_skip_line

push di
add di, dx
mov cx, ax
mov ax, 0202h
shr cx, 1
rep stosw
jnc pb_even
stosb
pb_even:
pop di

pb_skip_line:
pop ax
pop dx

cmp dx, 20
jl pb_chk_rb
cmp dx, 236
jg pb_chk_rb
push di
add di, dx
mov word [es:di], 0F0Fh
pop di

pb_chk_rb:
sub ax, 2
cmp ax, 20
jl pb_next_l
mov cx, [bp-4]
add cx, bx
cmp cx, 132
jl pb_rb316
cmp ax, 236
jg pb_next_l
jmp pb_draw_rb
pb_rb316:
cmp ax, 316
jg pb_next_l
pb_draw_rb:
add di, ax
mov word [es:di], 0F0Fh

pb_next_l:
inc bx
jmp pbay_l

pbay_done:
mov ax, 158
add ax, [bp-2]
mov bx, [park_z]
shr bx, 4
mov dx, [bp-4]
add dx, 4
add dx, bx
cmp dx, 134
jle p_letter_ok
mov dx, 134
p_letter_ok:
push ax
push dx
push word 3
push word 10
push word 15
call fill_rect_clip
push ax
push dx
push word 7
push word 2
push word 15
call fill_rect_clip
add dx, 4
push ax
push dx
push word 7
push word 2
push word 15
call fill_rect_clip
sub dx, 4
add ax, 5
push ax
push dx
push word 2
push word 5
push word 15
call fill_rect_clip

pop es
popa
mov sp, bp
pop bp
ret

draw_parking_sensor:
pusha
mov ax, 120
sub ax, [park_z]
cmp ax, 0
jge pdist_pos
xor ax, ax
pdist_pos:
shr ax, 1
xor dx, dx
mov bx, 10
div bx
add al, '0'
mov [sensor_dist_st], al
add dl, '0'
mov [sensor_dist_st+2], dl

push word 16
push word 14
push word sensor_lbl_st
push word 15
call print_str

push word 16
push word 21
push word sensor_dist_st
push word 15
call print_str

mov cx, 7
mov di, 126
mov si, 0
psegs:
push di
push word 139
push word 8
push word 4

cmp si, 2
jge psegs_y
push word 10
jmp psegs_drw

psegs_y:
cmp si, 4
jge psegs_r
cmp word [park_z], 50
jl psegs_off
push word 14
jmp psegs_drw

psegs_r:
cmp word [park_z], 96
jl psegs_off
push word 12
jmp psegs_drw

psegs_off:
push word 24

psegs_drw:
call fill_rect_clip
add di, 10
inc si
loop psegs
popa
ret

update_parking_lot:
pusha
    call wait_vsync

    push word 20
    push word 80
    push word 300
    push word 8
    push word 2
    call fill_rect

    push word 20
    push word 88
    push word 300
    push word 44
    push word 8
    call fill_rect

    push word 20
    push word 132
    push word 218
    push word 18
    push word 8
    call fill_rect

    call draw_parking_bay
    call draw_parked_cars

    ; Wide cones that pass cleanly outside the car sides as you pull in
    mov bp, 160
    sub bp, [park_x]

    mov ax, [park_z]
    shr ax, 2
    mov dx, ax
    shr dx, 1
    mov bx, 96
    add bx, ax
    add bx, dx

    shl ax, 1                  ; 2x outward spread so cones clear car bonnet

    mov dx, 122
    add dx, bp
    sub dx, ax
    push dx
    push bx
    push word 16
    call draw_cone

    mov dx, 198
    add dx, bp
    add dx, ax
    push dx
    push bx
    push word 16
    call draw_cone

    call draw_parking_sensor
popa
ret

update_parking_controls:
pusha
cmp al, 0x48               ; Up Arrow: forward
je p_up
cmp al, 0x39               ; Space: brake to 0
je p_space
cmp al, 0x50               ; Down Arrow: reverse ONLY at speed 0
je p_down
cmp al, 0x4B               ; Left Arrow: steer left
je p_left
cmp al, 0x4D               ; Right Arrow: steer right
je p_right
jmp p_ctrl_end

p_up:
mov word [in_reverse], 0
mov word [player_speed], 5
push word 22
push word 18
push word park_fwd_lbl
push word 0
call print_str
jmp p_ctrl_end

p_space:
mov word [player_speed], 0
jmp p_ctrl_end

p_down:
cmp word [player_speed], 0
jnz p_ctrl_end             ; Reverse ONLY at speed 0
mov word [in_reverse], 1
mov word [player_speed], 5
push word 22
push word 18
push word park_rev_lbl
push word 12
call print_str
jmp p_ctrl_end

p_left:
cmp word [park_x], 105
jle p_ctrl_end
sub word [park_x], 4
call update_parking_lot
jmp p_ctrl_end

p_right:
cmp word [park_x], 215
jge p_ctrl_end
add word [park_x], 4
call update_parking_lot

p_ctrl_end:
popa
ret

update_parking_move:
pusha
cmp word [player_speed], 0
je p_move_done

inc word [park_tick]
cmp word [park_tick], 2    ; Smooth 6.0m straight approach pace
jl p_move_done
mov word [park_tick], 0

cmp word [in_reverse], 1
je p_rev_move

; Drive forward onto slot
cmp word [park_z], 130
jge p_at_curb
inc word [park_z]
jmp p_anim
p_at_curb:
mov word [player_speed], 0
jmp p_anim

p_rev_move:
cmp word [park_z], 0
jle p_rev_stop
dec word [park_z]
jmp p_anim
p_rev_stop:
mov word [park_z], 0
mov word [player_speed], 0

p_anim:
call update_parking_lot
p_move_done:
popa
ret

check_parking_status:
    pusha

    ; Drive completely past parking area -> YOU LOST!
    cmp word [park_z], 130
    jge p_hit

    ; Collision with cones or parked cars
    cmp word [park_z], 60
    jl p_chk_win

    cmp word [park_x], 126
    jl p_hit

    cmp word [park_x], 194
    jg p_hit

p_chk_win:
    ; Prompts ONLY once car is fully onto the green slot (park_z >= 114)
    cmp word [park_z], 114
    jl p_clear_cue

    ; Car must be stopped
    cmp word [player_speed], 0
    jne p_show_cue

    ; Alignment within bay
    cmp word [park_x], 146
    jl p_align_cue

    cmp word [park_x], 174
    jg p_align_cue

    ; Successfully parked fully onto the slot!
    mov word [end_flag], 2
    jmp p_chk_done

p_align_cue:
    push word 3
    push word 9
    push word park_align_st
    push word 14
    call print_str
    jmp p_chk_done

p_show_cue:
    push word 3
    push word 9
    push word park_bay_st
    push word 10
    call print_str
    jmp p_chk_done

p_clear_cue:
    push word 50
    push word 24
    push word 220
    push word 10
    push word 9
    call fill_rect
    jmp p_chk_done

p_hit:
    mov word [player_speed], 0
    mov word [end_flag], 1

p_chk_done:
    popa
    ret

; ==============================================================================
; MAIN MENU
; ==============================================================================

draw_menu:
pusha
push word 0
push word 0
push word 320
push word 200
push word 1
call fill_rect

push word 40
push word 30
push word 240
push word 140
push word 0
call fill_rect

push word 6
push word 10
push word menu_title_st
push word 14
call print_str

push word 10
push word 14
push word menu_opt1_st
push word 15
call print_str

push word 13
push word 14
push word menu_opt2_st
push word 10
call print_str

push word 17
push word 14
push word menu_esc_st
push word 12
call print_str
popa
ret

menu_loop:
call draw_menu
wait_menu:
xor ah, ah
int 16h
cmp al, '1'
je run_highway
cmp al, '2'
je run_parking
cmp al, 27
je game_exit
jmp wait_menu

; ==============================================================================
; ENTRY POINT & GAME LOOPS
; ==============================================================================

; ==============================================================================
; ORIGINAL DR. DRIVING LAYOUT ROUTINES (bonus, new)
; ==============================================================================

bz_arrow_up:
    push bp
    mov bp, sp
    pusha
    push word [bp+8]
    push word [bp+6]
    push word 1
    push word 1
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    dec ax
    mov bx, [bp+6]
    inc bx
    push ax
    push bx
    push word 3
    push word 1
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    sub ax, 2
    mov bx, [bp+6]
    add bx, 2
    push ax
    push bx
    push word 5
    push word 1
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    dec ax
    mov bx, [bp+6]
    add bx, 3
    push ax
    push bx
    push word 3
    push word 8
    push word [bp+4]
    call fill_rect
    popa
    pop bp
    ret 6

bz_panel:
    push bp
    mov bp, sp
    pusha
    push word [bp+6]
    push word 2
    push word 30
    push word 24
    push word 8
    call fill_rect
    mov ax, [bp+6]
    inc ax
    push ax
    push word 3
    push word 28
    push word 22
    push word 0
    call fill_rect
    xor si, si
bzp_l:
    mov ax, si
    mov bx, 9
    mul bx
    add ax, [bp+6]
    add ax, 7
    push ax
    push word 6
    cmp si, [bp+4]
    jne bzp_dim
    push word 42
    jmp bzp_go
bzp_dim:
    push word 7
bzp_go:
    call bz_arrow_up
    inc si
    cmp si, 3
    jne bzp_l
    popa
    pop bp
    ret 4

bz_tri:
    push bp
    mov bp, sp
    pusha
    xor si, si
bzt_l:
    mov ax, [bp+10]
    sub ax, si
    mov bx, [bp+8]
    add bx, si
    mov cx, si
    shl cx, 1
    inc cx
    push ax
    push bx
    push cx
    push word 1
    push word [bp+4]
    call fill_rect
    inc si
    cmp si, [bp+6]
    jne bzt_l
    popa
    pop bp
    ret 8

bz_arrow_r:
    push bp
    mov bp, sp
    pusha
    mov ax, [bp+8]
    mov bx, [bp+6]
    add bx, 2
    push ax
    push bx
    push word 6
    push word 3
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    add ax, 6
    push ax
    push word [bp+6]
    push word 1
    push word 7
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    add ax, 7
    mov bx, [bp+6]
    inc bx
    push ax
    push bx
    push word 1
    push word 5
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    add ax, 8
    mov bx, [bp+6]
    add bx, 2
    push ax
    push bx
    push word 1
    push word 3
    push word [bp+4]
    call fill_rect
    popa
    pop bp
    ret 6

bz_arrow_l:
    push bp
    mov bp, sp
    pusha
    mov ax, [bp+8]
    add ax, 3
    mov bx, [bp+6]
    add bx, 2
    push ax
    push bx
    push word 6
    push word 3
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    add ax, 2
    push ax
    push word [bp+6]
    push word 1
    push word 7
    push word [bp+4]
    call fill_rect
    mov ax, [bp+8]
    inc ax
    mov bx, [bp+6]
    inc bx
    push ax
    push bx
    push word 1
    push word 5
    push word [bp+4]
    call fill_rect
    push word [bp+8]
    mov bx, [bp+6]
    add bx, 2
    push bx
    push word 1
    push word 3
    push word [bp+4]
    call fill_rect
    popa
    pop bp
    ret 6

bz_dial:
    push bp
    mov bp, sp
    pusha
    mov ax, [bp+4]
    push word [bp+8]
    push word [bp+6]
    push ax
    sub ax, 3
    push ax
    push word 7
    call draw_circle
    mov ax, [bp+4]
    sub ax, 3
    push word [bp+8]
    push word [bp+6]
    push ax
    push word 0
    push word 0
    call draw_circle
    popa
    pop bp
    ret 6

bz_bonnet:
    pusha
    call draw_full_bonnet
    push word 16
    push word 151
    push word 304
    push word 6
    push word 42
    call fill_rect
    popa
    ret

bz_timebar:
    pusha
    push word 10
    push word 24
    push word 5
    push word 120
    push word 0
    call fill_rect
    push word 1
    push word 0
    push word time_str
    push word 15
    call print_str
    call update_time_display
    popa
    ret

bz_needle:
    push bp
    mov bp, sp
    pusha
    mov si, 1
bzn_l:
    mov bx, [bp+6]
    mov ax, si
    imul word [bz_ntab+bx]
    sar ax, 4
    add ax, [bp+12]
    mov cx, ax
    mov ax, si
    imul word [bz_ntab+bx+2]
    sar ax, 4
    add ax, [bp+10]
    push cx
    push ax
    push word [bp+4]
    call put_pixel
    inc cx
    push cx
    push ax
    push word [bp+4]
    call put_pixel
    inc si
    cmp si, [bp+8]
    jle bzn_l
    popa
    pop bp
    ret 10

bz_dash:
    pusha
    push word 0
    push word 166
    push word 320
    push word 34
    push word 0
    call fill_rect
    push word 5
    push word 176
    push word 26
    push word 22
    push word 8
    call fill_rect
    push word 7
    push word 178
    push word 22
    push word 18
    push word 0
    call fill_rect
    push word 116
    push word 180
    push word 28
    call bz_dial
    xor si, si
bzk_l:
    mov bx, si
    shl bx, 1
    shl bx, 1
    mov ax, [bz_ticks+bx]
    add ax, 116
    mov cx, ax
    mov ax, [bz_ticks+bx+2]
    add ax, 180
    push cx
    push ax
    push word 2
    push word 2
    push word 15
    call fill_rect
    inc si
    cmp si, 9
    jne bzk_l
    push word 214
    push word 180
    push word 22
    call bz_dial
    push word 24
    push word 24
    push word e_str
    push word 12
    call print_str
    push word 24
    push word 28
    push word f_str
    push word 15
    call print_str
    push word 168
    push word 172
    push word 7
    push word 4
    call bz_tri
    push word 168
    push word 174
    push word 4
    push word 0
    call bz_tri
    push word 276
    push word 166
    push word 34
    push word 28
    push word 0
    call draw_circle
    push word 248
    push word 164
    push word 56
    push word 5
    push word 0
    call fill_rect
    push word 274
    push word 166
    push word 5
    push word 34
    push word 0
    call fill_rect
    push word 276
    push word 166
    push word 8
    push word 0
    push word 8
    call draw_circle
    push word 20
    push word 34
    push word bz_S
    push word 15
    call print_str
    popa
    ret

bz_upd_speed:
    pusha
    push word 116
    push word 180
    push word 14
    push word [bz_oldspd]
    push word 0
    call bz_needle
    mov ax, [player_speed]
    xor dx, dx
    mov bx, 5
    div bx
    cmp ax, 40
    jbe bzus_ok
    mov ax, 40
bzus_ok:
    shl ax, 1
    shl ax, 1
    mov [bz_oldspd], ax
    push word 116
    push word 180
    push word 14
    push ax
    push word 12
    call bz_needle
    push word 114
    push word 178
    push word 4
    push word 4
    push word 4
    call fill_rect
    push word 23
    push word 13
    push word kmh_str
    push word 7
    call print_str
    push word 104
    push word 192
    push word 24
    push word 8
    push word 0
    call fill_rect
    push word [player_speed]
    push word 24
    push word 13
    push word 14
    call print_num3
    popa
    ret

bz_upd_fuel:
    pusha
    push word 214
    push word 180
    push word 12
    push word [bz_oldfuel]
    push word 0
    call bz_needle
    mov ax, [fuel]
    shl ax, 1
    xor dx, dx
    mov bx, 5
    div bx
    cmp ax, 40
    jbe bzuf_ok
    mov ax, 40
bzuf_ok:
    shl ax, 1
    shl ax, 1
    mov [bz_oldfuel], ax
    push word 214
    push word 180
    push word 12
    push ax
    push word 12
    call bz_needle
    mov si, 15
    cmp word [fuel], 20
    jge bzuf_c
    mov si, 4
bzuf_c:
    push word 211
    push word 188
    push word 5
    push word 8
    push si
    call fill_rect
    push word 216
    push word 190
    push word 2
    push word 4
    push si
    call fill_rect
    popa
    ret

bz_upd_misc:
    pusha
    mov ax, [player_lane]
    cmp ax, [bz_plane]
    je bzm_ind
    mov [bz_plane], ax
    push word [bz_panelx]
    push ax
    call bz_panel
bzm_ind:
    mov ax, [bz_ind]
    cmp ax, [bz_indshown]
    je bzm_gear
    mov [bz_indshown], ax
    mov bx, 2
    cmp ax, 1
    jne bzm_l
    mov bx, 10
bzm_l:
    push word 148
    push word 176
    push bx
    call bz_arrow_l
    mov bx, 2
    cmp word [bz_ind], 2
    jne bzm_r
    mov bx, 10
bzm_r:
    push word 178
    push word 176
    push bx
    call bz_arrow_r
bzm_gear:
    mov ax, [in_reverse]
    cmp ax, [bz_gear]
    je bzm_done
    mov [bz_gear], ax
    mov si, 10
    mov di, bz_D
    cmp ax, 0
    je bzm_g
    mov si, 12
    mov di, bz_R
bzm_g:
    push word 18
    push word 187
    push word 9
    push word 0
    push word 0
    call draw_circle
    push word 18
    push word 187
    push word 9
    push word 7
    push si
    call draw_circle
    push word 23
    push word 2
    push di
    push si
    call print_str
bzm_done:
    popa
    ret

bz_hud:
    pusha
    call bz_upd_speed
    call bz_upd_fuel
    call update_time_display
    call update_dist_display
    call bz_upd_misc
    popa
    ret

bz_reset:
    mov word [bz_plane], 0xFFFF
    mov word [bz_indshown], 0xFFFF
    mov word [bz_gear], 0xFFFF
    mov word [bz_ind], 0
    mov word [bz_oldspd], 0
    mov word [bz_oldfuel], 0
    ret

; ==============================================================================
; ENTRY POINT & GAME LOOPS (original flow, drawing calls use the new layout)
; ==============================================================================
start:
    mov ax, 0x0013
    int 0x10
    call hooking_routine
    jmp menu_loop

run_highway:
    mov word [distance], 0
    mov word [score], 0
    mov word [fuel], 100
    mov word [time_left], 100
    mov word [player_speed], 0
    mov word [player_lane], 1
    mov word [road_shift], 0
    mov word [player_col], 156
    mov word [in_reverse], 0
    mov word [end_flag], 0
    mov word [tick_count], 0
    mov word [road_scroll], 0
    mov word [crash_flash], 0
    mov word [car1_row], 88
    mov word [car1_lane], 0
    mov word [car2_row], 115
    mov word [car2_lane], 2
    mov word [car3_row], 126
    mov word [car3_lane], 0
    mov byte [key_state], 0

    mov word [bz_panelx], 206
    call bz_reset
    call draw_background
    call bz_bonnet
    call bz_timebar
    call bz_dash
    call update_traffic
    call bz_hud

game_loop:
    call read_keys
    cmp al, 0x01
    je return_menu
    cmp al, 0x4B
    jne gl_ni1
    mov word [bz_ind], 1
gl_ni1:
    cmp al, 0x4D
    jne gl_ni2
    mov word [bz_ind], 2
gl_ni2:

    call update_speed
    call update_lane
    call update_fuel_time
    call update_distance_score

    cmp word [end_flag], 0
    jne game_over_screen

    cmp word [player_speed], 0
    je skip_traffic
    call update_traffic
    call check_collision
skip_traffic:
    call bz_hud
    call game_delay
    jmp game_loop

game_over_screen:
    cmp word [end_flag], 2
    je show_win
    cmp word [fuel], 0
    je show_fuel_over

    push word 12
    push word 11
    push word lose_time_st
    push word 12
    call print_str
    jmp wait_exit

show_fuel_over:
    push word 12
    push word 9
    push word lose_fuel_st
    push word 12
    call print_str
    jmp wait_exit

show_win:
    push word 12
    push word 8
    push word win_str
    push word 10
    call print_str

wait_exit:
    call wait_any_key
return_menu:
    mov byte [key_state], 0
    jmp menu_loop

run_parking:
    mov word [park_z], 0
    mov word [park_x], 160
    mov word [park_tick], 0
    mov word [player_speed], 0
    mov word [in_reverse], 0
    mov word [end_flag], 0
    mov word [score], 1200
    mov word [fuel], 80
    mov word [time_left], 80
    mov byte [key_state], 0

    mov word [bz_panelx], 232
    mov word [bz_ind], 0
    call bz_reset
    mov word [bz_panelx], 232
    call draw_background
    push word 40
    push word 66
    push word 16
    push word 0
    push word 2
    call draw_circle
    push word 110
    push word 68
    push word 18
    push word 0
    push word 10
    call draw_circle
    push word 190
    push word 66
    push word 16
    push word 0
    push word 2
    call draw_circle
    push word 270
    push word 68
    push word 18
    push word 0
    push word 10
    call draw_circle
    push word 0
    push word 72
    push word 320
    push word 2
    push word 7
    call fill_rect
    call update_parking_lot
    push word 238
    push word 132
    push word 82
    push word 18
    push word 8
    call fill_rect
    call draw_parking_banner
    push word 1
    push word 5
    push word score_str
    push word 14
    call print_str
    push word [score]
    push word 1
    push word 11
    push word 14
    call print_num
    call bz_bonnet
    call bz_timebar
    call bz_dash
    call bz_upd_speed
    call bz_upd_fuel
    call update_time_display
    call bz_upd_misc


parking_loop:
    call read_keys
    cmp al, 0x01
    je return_menu
    cmp al, 0x4B
    jne pl_ni1
    mov word [bz_ind], 1
pl_ni1:
    cmp al, 0x4D
    jne pl_ni2
    mov word [bz_ind], 2
pl_ni2:

    call update_parking_controls
    call update_parking_move
    call bz_upd_speed
    call bz_upd_misc
    call check_parking_status

    cmp word [end_flag], 1
    je park_over_crash
    cmp word [end_flag], 2
    je park_over_win

    call game_delay
    jmp parking_loop

park_over_crash:
    push word 10
    push word 15
    push word park_hit_st
    push word 12
    call print_str
    call wait_any_key
    jmp return_menu

park_over_win:
    push word 10
    push word 10
    push word park_win_st
    push word 10
    call print_str
    call wait_any_key
    jmp return_menu

game_exit:
    call restore_hook
    mov ax, 0x0003
    int 0x10
    mov ax, 0x4C00
    int 0x21