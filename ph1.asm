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
park_rev_lbl:   db 'REV',0
park_fwd_lbl:   db '   ',0

park_z:         dw 0          ; 0 (6.0m) .. 120 (0.0m); fully onto slot = 114..128
park_x:         dw 160        ; Center alignment (126..194 clears cones & vans)
park_tick:      dw 0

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

