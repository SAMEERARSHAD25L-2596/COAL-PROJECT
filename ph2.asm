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

