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

    call draw_background
    call draw_dashboard
    call draw_bonnet
    call update_traffic
    call update_speed_display
    call update_fuel_display
    call update_time_display
    call update_dist_display

game_loop:
    call read_keys
    cmp al, 0x01
    je return_menu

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
    call update_speed_display
    call update_fuel_display
    call update_time_display
    call update_dist_display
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

    call draw_background
    call draw_dashboard
    call draw_bonnet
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

    call update_time_display
    call update_fuel_display
    call update_parking_lot
    call update_speed_display

parking_loop:
    call read_keys
    cmp al, 0x01
    je return_menu

    call update_parking_controls
    call update_parking_move
    call update_speed_display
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