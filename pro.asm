; ==========================================================================
;  Dr. Driving Lite - Phase 1: Screen Setup
;  COAL Final Project, FAST-NU Lahore
;
;  Assemble :  nasm phase1.asm -o phase1.com -l phase1.lst
;  Run      :  phase1.com  (DOSBox)        -> press any key to exit
;
;  Video    :  VGA mode 13h = 320 x 200, 256 colours, video memory at A000h
;              pixel (x,y) lives at offset  y*320 + x
;  Only 8086 instructions are used (no pusha, no shifts by immediate).
;
;  Screen elements (numbers match Figure 1 of the project document)
;    1 Time bar          2 Distance and score    3 Road and lane lines
;    4 Traffic           5 Bonnet                6 Speed box
;    7 Fuel bar          8 Steering wheel
; ==========================================================================

[org 0x100]

start:
        mov  ax, 0x0013             ; BIOS: set video mode 13h
        int  0x10
        mov  ax, 0xA000             ; ES -> VGA video memory
        mov  es, ax

        call set_palette            ; define our own colours (orange etc.)

        mov  si, rects_bg           ; sky and grass
        call draw_rects
        call draw_road              ; (3) road, white edges, lane lines
        mov  si, rects_cars         ; (4) traffic, simple boxes
        call draw_rects
        call draw_bonnet            ; (5) orange bonnet
        mov  si, rects_dash         ; dashboard, (6) speed box, (7) fuel bar,
        call draw_rects             ; (1) time bar
        call draw_wheel             ; (8) steering wheel
        call draw_text              ; (2) distance/score and all labels

        mov  ah, 0                  ; wait for a key press
        int  0x16

        mov  ax, 0x0003             ; back to 80x25 text mode
        int  0x10
        mov  ax, 0x4C00             ; exit to DOS
        int  0x21


; --------------------------------------------------------------------------
;  set_palette : programs the VGA DAC from pal_table
;  table entry = colour index, red, green, blue (0..63); 0FFh ends the table
; --------------------------------------------------------------------------
set_palette:
        mov  si, pal_table
sp_next:
        mov  al, [si]
        cmp  al, 0xFF
        je   sp_end
        mov  dx, 0x3C8              ; DAC write index port
        out  dx, al
        inc  dx                     ; 3C9h = DAC data port
        mov  al, [si+1]
        out  dx, al                 ; red
        mov  al, [si+2]
        out  dx, al                 ; green
        mov  al, [si+3]
        out  dx, al                 ; blue
        add  si, 4
        jmp  sp_next
sp_end:
        ret


; --------------------------------------------------------------------------
;  hline : horizontal line, inclusive ends
;  in : BX = x1, CX = x2, DX = y, AL = colour
;  all registers are preserved; does nothing when x1 > x2
; --------------------------------------------------------------------------
hline:
        push ax
        push bx
        push cx
        push dx
        push di
        cmp  bx, cx
        jg   hl_done
        sub  cx, bx
        inc  cx                     ; CX = number of pixels
        mov  di, dx                 ; DI = y
        push cx
        mov  cl, 6
        shl  di, cl                 ; DI = y * 64
        mov  dx, di
        shl  di, 1
        shl  di, 1                  ; DI = y * 256
        add  di, dx                 ; DI = y * 320
        add  di, bx                 ; DI = y * 320 + x1
        pop  cx
        cld
        rep  stosb                  ; ES:DI <- AL, CX times
hl_done:
        pop  di
        pop  dx
        pop  cx
        pop  bx
        pop  ax
        ret


; --------------------------------------------------------------------------
;  draw_rects : fills the rectangles of a table
;  in : SI -> table, record = x, y, width, height, colour (5 words)
;       the table ends with the word 0FFFFh
; --------------------------------------------------------------------------
draw_rects:
rc_next:
        mov  bx, [si]               ; x
        cmp  bx, 0xFFFF
        je   rc_end
        mov  dx, [si+2]             ; y
        mov  cx, [si+4]             ; width
        add  cx, bx
        dec  cx                     ; x2 = x + width - 1
        mov  bp, [si+6]             ; height = number of rows
        mov  ax, [si+8]             ; AL = colour
rc_row:
        call hline
        inc  dx
        dec  bp
        jnz  rc_row
        add  si, 10
        jmp  rc_next
rc_end:
        ret


; --------------------------------------------------------------------------
;  draw_road : three lanes, perspective trapezoid
;  Horizon at y = 87, road is 160 +- hw wide, hw = 10 + 2*(y-87) (max 159).
;  Rows 87..165, the bonnet and dashboard cover the bottom.
;  Lane lines are at 160 +- hw/3 and are dashed (4 rows on, 4 rows off).
; --------------------------------------------------------------------------
draw_road:
        mov  dx, 87                 ; DX = current row
rd_row:
        mov  ax, dx
        sub  ax, 87
        shl  ax, 1
        add  ax, 10                 ; AX = hw
        cmp  ax, 159
        jbe  rd_hw_ok
        mov  ax, 159
rd_hw_ok:
        mov  [hw], ax

        mov  bx, 160                ; road surface
        sub  bx, ax
        mov  cx, 160
        add  cx, ax
        mov  al, 18
        call hline

        mov  bx, 160                ; white left edge (2 pixels)
        sub  bx, [hw]
        mov  cx, bx
        inc  cx
        mov  al, 15
        call hline

        mov  cx, 160                ; white right edge (2 pixels)
        add  cx, [hw]
        mov  bx, cx
        dec  bx
        mov  al, 15
        call hline

        test dl, 4                  ; dash gap when bit 2 of y is set
        jnz  rd_nodash
        mov  ax, [hw]
        mov  bl, 3
        div  bl                     ; AL = hw / 3
        xor  ah, ah
        mov  [third], ax

        mov  bx, 160                ; left lane line
        sub  bx, ax
        mov  cx, bx
        inc  cx
        mov  al, 15
        call hline

        mov  bx, 160                ; right lane line
        add  bx, [third]
        mov  cx, bx
        inc  cx
        mov  al, 15
        call hline
rd_nodash:
        inc  dx
        cmp  dx, 166
        jb   rd_row
        ret


; --------------------------------------------------------------------------
;  draw_bonnet : orange dome, rows 143..165
;  each row spans x = 160 - hb  ..  159 + hb, hb read from bonnet_tab
; --------------------------------------------------------------------------
draw_bonnet:
        mov  si, bonnet_tab
        mov  dx, 143
        mov  bp, 23                 ; 23 rows
bn_row:
        mov  bx, 160
        sub  bx, [si]
        mov  cx, 159
        add  cx, [si]
        mov  al, 19
        call hline
        add  si, 2
        inc  dx
        dec  bp
        jnz  bn_row
        ret


; --------------------------------------------------------------------------
;  draw_ring : plots every pixel whose squared distance from the centre
;              lies between wri2 and wro2 (a ring, or a disc if wri2 = 0)
;  in (memory) : wcx, wcy centre | wr bounding radius | wri2, wro2 | wcol
;  The box is clipped on the right (x <= 319) and bottom (y <= 199).
; --------------------------------------------------------------------------
draw_ring:
        mov  ax, [wcx]
        add  ax, [wr]
        cmp  ax, 319
        jbe  rg_xe_ok
        mov  ax, 319
rg_xe_ok:
        mov  [wxe], ax              ; last column to visit

        mov  ax, [wcy]
        add  ax, [wr]
        cmp  ax, 199
        jbe  rg_ye_ok
        mov  ax, 199
rg_ye_ok:
        mov  [wye], ax              ; last row to visit

        mov  si, [wcy]
        sub  si, [wr]               ; SI = first row
rg_row:
        mov  bx, [wcx]
        sub  bx, [wr]               ; BX = first column
rg_col:
        mov  ax, bx
        sub  ax, [wcx]
        imul ax                     ; (x - cx)^2
        mov  cx, ax
        mov  ax, si
        sub  ax, [wcy]
        imul ax                     ; (y - cy)^2
        add  cx, ax                 ; CX = squared distance
        cmp  cx, [wri2]
        jb   rg_skip                ; inside the hole
        cmp  cx, [wro2]
        ja   rg_skip                ; outside the ring
        mov  ax, si                 ; offset = y * 320 + x
        mov  di, 320
        mul  di
        add  ax, bx
        mov  di, ax
        mov  al, [wcol]
        mov  [es:di], al
rg_skip:
        inc  bx
        cmp  bx, [wxe]
        jbe  rg_col
        inc  si
        cmp  si, [wye]
        jbe  rg_row
        ret


; --------------------------------------------------------------------------
;  draw_wheel : black ring, black spoke, grey hub (bottom right corner)
; --------------------------------------------------------------------------
draw_wheel:
        mov  word [wcx], 300
        mov  word [wcy], 180
        mov  word [wr], 43
        mov  word [wri2], 1225      ; 35 * 35
        mov  word [wro2], 1849      ; 43 * 43
        mov  byte [wcol], 0
        call draw_ring

        mov  si, rects_spoke
        call draw_rects

        mov  word [wr], 11
        mov  word [wri2], 0
        mov  word [wro2], 121       ; 11 * 11
        mov  byte [wcol], 28
        call draw_ring
        ret


; --------------------------------------------------------------------------
;  print_at : writes a zero-terminated string with the BIOS teletype
;  in : DH = row, DL = column (8x8 cells), BL = colour, SI -> string
; --------------------------------------------------------------------------
print_at:
        push ax
        push bx
        push si
        mov  [tcolor], bl
        mov  ah, 2                  ; set cursor position
        mov  bh, 0
        int  0x10
pa_loop:
        lodsb
        cmp  al, 0
        je   pa_done
        mov  ah, 0x0E               ; teletype output
        mov  bh, 0
        mov  bl, [tcolor]
        int  0x10
        jmp  pa_loop
pa_done:
        pop  si
        pop  bx
        pop  ax
        ret


; --------------------------------------------------------------------------
;  draw_text : all labels and the fixed values
; --------------------------------------------------------------------------
draw_text:
        mov  dh, 0                  ; (2) distance
        mov  dl, 4
        mov  bl, 15
        mov  si, s_dist
        call print_at

        mov  dh, 1                  ; (2) score
        mov  dl, 4
        mov  bl, 26
        mov  si, s_score
        call print_at

        mov  dh, 1                  ; (1) label of the time bar
        mov  dl, 0
        mov  bl, 15
        mov  si, s_time
        call print_at

        mov  dh, 22                 ; (6) speed value
        mov  dl, 14
        mov  bl, 26
        mov  si, s_speed
        call print_at

        mov  dh, 23                 ; (6) unit
        mov  dl, 14
        mov  bl, 28
        mov  si, s_kmh
        call print_at

        mov  dh, 21                 ; (7) FUEL label
        mov  dl, 21
        mov  bl, 15
        mov  si, s_fuel
        call print_at

        mov  dh, 24                 ; (7) E
        mov  dl, 21
        mov  bl, 15
        mov  si, s_e
        call print_at

        mov  dh, 24                 ; (7) F
        mov  dl, 28
        mov  bl, 15
        mov  si, s_f
        call print_at
        ret


; ==========================================================================
;  DATA
; ==========================================================================

;  colour index, red, green, blue (6-bit DAC values)
;  0 = black and 15 = white are the BIOS defaults and are not redefined
pal_table:
        db 16, 34, 51, 60           ; sky blue
        db 17, 29, 43, 24           ; grass green
        db 18, 26, 26, 29           ; road grey
        db 19, 57, 30,  6           ; bonnet orange
        db 20, 10, 10, 13           ; dashboard dark
        db 21, 56, 18, 10           ; time bar red
        db 22, 11, 19, 50           ; blue car
        db 23,  8, 40, 36           ; teal car
        db 24, 11, 13, 22           ; car window
        db 25, 63,  6,  6           ; tail light red
        db 26, 63, 50, 10           ; yellow text
        db 27, 15, 48, 24           ; fuel green
        db 28, 46, 46, 50           ; light grey
        db 0xFF

;  record = x, y, width, height, colour
rects_bg:
        dw   0,   0, 320, 87, 16    ; sky      rows   0..86
        dw   0,  87, 320, 79, 17    ; grass    rows  87..165
        dw 0xFFFF

rects_cars:
        ; blue car, left lane, nearest
        dw 100, 114, 28, 17, 22     ; body
        dw 104, 117, 20,  7, 24     ; rear window
        dw 101, 126,  6,  3, 25     ; left tail light
        dw 121, 126,  6,  3, 25     ; right tail light
        ; teal car, right lane, far
        dw 175,  96, 12,  8, 23     ; body
        dw 177,  97,  8,  3, 24     ; rear window
        dw 176, 101,  2,  2, 25     ; left tail light
        dw 184, 101,  2,  2, 25     ; right tail light
        ; white car, middle lane, far
        dw 153, 100, 14,  9, 15     ; body
        dw 155, 101, 10,  3, 24     ; rear window
        dw 154, 106,  3,  2, 25     ; left tail light
        dw 163, 106,  3,  2, 25     ; right tail light
        dw 0xFFFF

rects_dash:
        dw   0, 166, 320, 34, 20    ; dashboard
        dw  97, 173,  60, 22, 28    ; speed box border
        dw  99, 175,  56, 18,  0    ; speed box inside
        dw 171, 179,  64, 11, 28    ; fuel bar frame
        dw 172, 180,  62,  9,  0    ; fuel bar empty part
        dw 172, 180,  31,  9, 27    ; fuel bar, half full
        dw   8,  20,   6, 120, 0    ; time bar track
        dw   8,  74,   6,  66, 21   ; time bar, red part
        dw 0xFFFF

rects_spoke:
        dw 262, 178, 30, 5, 0       ; steering wheel spoke
        dw 0xFFFF

;  half width of the bonnet for rows 143 .. 165
bonnet_tab:
        dw   0,  50,  69,  84,  96, 106, 115, 122
        dw 129, 135, 140, 145, 149, 153, 156, 159
        dw 160, 160, 160, 160, 160, 160, 160

s_dist  db 'DIST 420 / 1000 m', 0
s_score db 'SCORE 4793', 0
s_time  db 'Time', 0
s_speed db '078', 0
s_kmh   db 'km/h', 0
s_fuel  db 'FUEL', 0
s_e     db 'E', 0
s_f     db 'F', 0

hw      dw 0
third   dw 0
wcx     dw 0
wcy     dw 0
wr      dw 0
wri2    dw 0
wro2    dw 0
wxe     dw 0
wye     dw 0
wcol    db 0
tcolor  db 0