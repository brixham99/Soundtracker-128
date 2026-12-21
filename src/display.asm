; =====================================================================
;  Screen layout (32 x 24 cells, standard 256x192 display = OpticOS SCREEN 1)
;   rows 0-2   header
;   row  3     scope labels / mute indicators [1] [2] [3]
;   rows 4-8   three oscilloscopes + VU bars   (pixels y 32..71)
;   row  9     spacer
;   row  10    tracker column header
;   rows 11-21 tracker feed (11 rows, current row centred on row 16)
;   rows 22-23 footer / controls
; =====================================================================
ATTR    equ $5800

init_screen:
        call is_one
        ld a,$80
        ld (scr_off),a
        call is_one
        xor a
        ld (scr_off),a
        ret
is_one: ld hl,$4000
        call scr_adj
        ld d,h
        ld e,l
        inc de
        ld bc,6143
        ld (hl),0
        ldir
        ld hl,ATTR
        call scr_adj
        ld d,h
        ld e,l
        inc de
        ld bc,767
        ld (hl),$07
        ldir
        ret

; HL = screen/attr address in bank 5 -> same place in the buffer being drawn
scr_adj:
        ld a,(scr_off)
        add a,h
        ld h,a
        ret

; A = pixel line y -> HL = address of column 0 in the buffer being drawn
line_addr:
        ld l,a
        ld h,0
        add hl,hl               ; y*2 (16-bit: y can be >= 128)
        ex de,hl
        ld hl,line_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        jp scr_adj

; ---- text: (txt_row) (txt_col), HL = zero-terminated string, A = attribute
print_str:
        ld (txt_attr),a
ps_1:   ld a,(hl)
        or a
        ret z
        push hl
        call print_char
        pop hl
        inc hl
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        jr ps_1

; A = char
print_char:
        cp 97
        jr c,pc_1
        sub 32                  ; lower case -> upper
pc_1:   cp 32
        jr nc,pc_2
        ld a,32
pc_2:   cp 91
        jr c,pc_3
        ld a,32
pc_3:   sub 32
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,font
        add hl,de
        push hl
        call cell_addr          ; HL = screen address of cell
        ex de,hl
        pop hl
        ld b,8
pc_4:   ld a,(hl)
        ld (de),a
        inc hl
        inc d                   ; next pixel line within cell
        djnz pc_4
        ; attribute (skipped for the tracker feed: its colours are static)
        ld a,(txt_noattr)
        or a
        ret nz
        call attr_addr
        ld a,(txt_attr)
        ld (hl),a
        ret

; HL = bitmap address of cell (txt_row, txt_col)
cell_addr:
        ld a,(txt_row)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; row * 8 pixel lines * 2 bytes
        ex de,hl
        ld hl,line_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(txt_col)
        add a,l
        ld l,a
        jr nc,ca_1
        inc h
ca_1:   jp scr_adj
attr_addr:
        ld a,(txt_row)
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        ld de,ATTR
        add hl,de
        ld a,(txt_col)
        add a,l
        ld l,a
        jr nc,aa_1
        inc h
aa_1:   jp scr_adj

; set attribute A for B cells starting at (txt_row, txt_col)
fill_attr:
        push af
        call attr_addr
        pop af
fa_1:   ld (hl),a
        inc hl
        djnz fa_1
        ret

; A = byte -> prints two hex digits
print_hex:
        push af
        rrca
        rrca
        rrca
        rrca
        call ph_1
        pop af
ph_1:   and $0F
        cp 10
        jr c,ph_2
        add a,'A'-'0'-10
ph_2:   add a,'0'
        push af
        call print_char
        pop af
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        ret

; ---------------------------------------------------------------- static UI
draw_static:
        ; header attributes
        xor a
        ld (txt_row),a
        ld (txt_col),a
        ld b,32
        ld a,$45                ; bright cyan on black
        call fill_attr
        ld a,1
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$47
        call fill_attr
        ld a,2
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$46
        call fill_attr
        ; titles
        xor a
        ld (txt_row),a
        ld a,1
        ld (txt_col),a
        ld hl,s_title
        ld a,$45
        call print_str
        xor a
        ld (txt_row),a
        ld a,19
        ld (txt_col),a
        ld hl,S_TITLE           ; song title from the song header (12 chars)
        ld b,12
dt_t:   ld a,(hl)
        push hl
        push bc
        call print_char
        pop bc
        pop hl
        inc hl
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        djnz dt_t
        ld a,1
        ld (txt_row),a
        ld a,4
        ld (txt_col),a
        ld hl,s_brand
        ld a,$47
        call print_str
        ; scope label row
        ld a,3
        ld (txt_row),a
        ; panels: columns 0-9, 11-20, 22-31
        xor a
        ld (txt_col),a
        ld b,10
        ld a,$05
        call fill_attr
        ld a,11
        ld (txt_col),a
        ld b,10
        ld a,$06
        call fill_attr
        ld a,22
        ld (txt_col),a
        ld b,10
        ld a,$04
        call fill_attr
        ; scope bitmap area attrs rows 4-8
        ld a,4
ds_1:   ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,10
        ld a,$45
        call fill_attr
        ld a,11
        ld (txt_col),a
        ld b,10
        ld a,$46
        call fill_attr
        ld a,22
        ld (txt_col),a
        ld b,10
        ld a,$44
        call fill_attr
        ld a,(txt_row)
        inc a
        cp 9
        jr c,ds_1
        ; tracker header row 10
        ld a,10
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$0F
        call fill_attr
        ld hl,s_trkhead
        ld a,$0F
        call print_str
        ; footer
        ld a,22
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$05
        call fill_attr
        ld hl,s_foot1
        ld a,$05
        call print_str
        ld a,23
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$07
        call fill_attr
        ld hl,s_foot2
        ld a,$07
        call print_str
        ; tracker feed attributes (static: never rewritten while playing)
        ld a,11
dsa_1:  ld (txt_row),a
        cp 16
        jr z,dsa_hi
        xor a
        ld (txt_col),a
        ld a,$03
        ld b,3
        call fill_attr
        ld a,3
        ld (txt_col),a
        ld b,9
        ld a,$05
        call fill_attr
        ld a,12
        ld (txt_col),a
        ld a,$0D
        ld b,1
        call fill_attr
        ld a,13
        ld (txt_col),a
        ld b,9
        ld a,$06
        call fill_attr
        ld a,22
        ld (txt_col),a
        ld a,$0D
        ld b,1
        call fill_attr
        ld a,23
        ld (txt_col),a
        ld b,9
        ld a,$04
        call fill_attr
        jr dsa_nx
dsa_hi: xor a
        ld (txt_col),a
        ld b,32
        ld a,$70                ; centre row: black on yellow
        call fill_attr
dsa_nx: ld a,(txt_row)
        inc a
        cp 22
        jr c,dsa_1
        ; horizontal rules: pixel line 23 (bottom of header) and line 175
        ld a,23
        call hline
        ld a,79
        call hline
        ld a,175
        call hline
        ret

; A = pixel line, draw full-width line
hline:
        call line_addr
        ld b,32
        ld a,$FF
hl_1:   ld (hl),a
        inc hl
        djnz hl_1
        ret

s_title:   db "SOUNDTRACKER 128",0
s_track:   db "PENNY LANE",0
s_brand:   db "OPTICA TECHNOLOGY DESIGN",0
s_trkhead: db "   |  CH A    |  CH B    |  CH C   ",0
s_foot1:   db "SPACE PAUSE  1-3 MUTE  R RESTART",0
s_foot2:   db "O PREV POS   P NEXT POS",0

; ---------------------------------------------------------------- header dynamic
draw_header_all:
        ld a,1
        ld (hdr_dirty),a
        ret

draw_header_dyn:
        ; scope labels always (mute colours)
        call draw_labels
        ld a,(hdr_dirty)
        or a
        ret z
        xor a
        ld (hdr_dirty),a
        ld a,2
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld hl,s_pos
        ld a,$46
        call print_str
        ld a,(order_pos)
        call print_hex
        ld hl,s_pat
        ld a,$46
        call print_str
        ld a,(cur_pat)
        call print_hex
        ld hl,s_row
        ld a,$46
        call print_str
        ld a,(row)
        call print_hex
        ld hl,s_spd
        ld a,$46
        call print_str
        ld a,(speed)
        call print_hex
        ld a,27
        ld (txt_col),a
        ld a,(edit_mode)
        or a
        jr z,dh_ne
        ld hl,s_edit
        ld a,$43
        call print_str
        ret
dh_ne:  ld a,(paused)
        or a
        jr z,dh_play
        ld hl,s_pause
        ld a,$42
        call print_str
        ret
dh_play:
        ld hl,s_play
        ld a,$44
        call print_str
        ret
s_pos:   db "POS ",0
s_pat:   db " PAT ",0
s_row:   db " ROW ",0
s_spd:   db " SPD ",0
s_play:  db " PLAY",0
s_pause: db "PAUSE",0
s_edit:  db " EDIT",0

; labels row 3: "[1] CH A" etc, red when muted
draw_labels:
        ld a,3
        ld (txt_row),a
        ld ix,chan0
        xor a
        ld (txt_col),a
        ld hl,s_la
        ld a,$05
        call dl_one
        ld ix,chan1
        ld a,12
        ld (txt_col),a
        ld hl,s_lb
        ld a,$06
        call dl_one
        ld ix,chan2
        ld a,23
        ld (txt_col),a
        ld hl,s_lc
        ld a,$04
        ; fall through
dl_one: ld b,a
        ld a,(ix+C_MUTE)
        or a
        jr z,dl_2
        ld a,$42
        ld b,a
        ld a,(txt_col)
        push af
        ld a,b
        call print_str
        pop af
        ld (txt_col),a
        ld hl,s_mute
        ld a,$42
        jp print_str
dl_2:   ld a,b
        jp print_str
s_la: db "[1] CH A",0
s_lb: db "[2] CH B",0
s_lc: db "[3] CH C",0
s_mute: db " MUTED",0

; ---------------------------------------------------------------- scopes
; panel geometry: scope x start, width 64 px (8 bytes), VU at x+68..75
SC_TOP    equ 33
SC_BOT    equ 70
SC_MID_A  equ 51

draw_scopes:
        ; clear pixel lines 32..71 of the hidden buffer (40 x 32 bytes), unrolled LDI
        ld a,32
        call line_addr
        ld a,40
        ld (sc_cnt),a
dsc_1:  push hl
        ld (hl),0
        ld d,h
        ld e,l
        inc de
        ld bc,31
        ldir
        pop hl
        call line_down
        ld a,(sc_cnt)
        dec a
        ld (sc_cnt),a
        jr nz,dsc_1
        ld ix,chan0
        xor a
        call scope_one
        ld ix,chan1
        ld a,88
        call scope_one
        ld ix,chan2
        ld a,176
        call scope_one
        ret

line_down:
        inc h
        ld a,h
        and 7
        ret nz
        ld a,l
        add a,32
        ld l,a
        ret c
        ld a,h
        sub 8
        ld h,a
        ret

; ------------------------------------------------------------------
; Scope channel renderer, register-resident inner loop.
;   B  = phase (8 bit)          C  = column 0..63
;   D  = pixel bit mask        E  = byte column
;   IX = channel
; Per column the previous and new y are joined by a vertical stroke so the
; trace stays continuous.
; ------------------------------------------------------------------
scope_one:
        rrca
        rrca
        rrca
        and 31
        ld (sc_byte),a
        ; amplitude
        ld a,(paused)
        or a
        ld a,0
        jr nz,so_amp
        ld a,(ix+O_VOL)
so_amp: ld (sc_amp),a
        ld l,(ix+O_PER)
        ld h,(ix+O_PER+1)
        ld a,h
        or l
        jr nz,so_p
        ld hl,1
so_p:   ex de,hl
        ld hl,8192
        call div16
        ld a,h
        or a
        jr z,so_s1
        ld hl,255
so_s1:  ld a,l
        or a
        jr nz,so_s2
        inc a
so_s2:  ld (sc_step),a
        ld a,(sc_byte)
        ld e,a
        ld d,$80
        ld b,0                  ; phase
        ld c,0                  ; column
        ld a,SC_MID_A
        ld (sc_prevy),a
        push de
        ld l,a
        ld h,0
        add hl,hl
        ld de,line_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(scr_off)
        add a,h
        ld h,a
        ld (sc_laddr),hl
        pop de
        ; remember if this channel needs the slower textured path
        xor a
        ld (sc_tex),a
        ld a,(paused)
        or a
        jr nz,so_loop
        ld a,(ix+O_NOISE)
        or a
        jr nz,so_tx
        ld a,(ix+O_HW)
        or a
        jr z,so_loop
so_tx:  ld a,1
        ld (sc_tex),a
so_loop:
        ld a,(sc_tex)
        or a
        jp nz,so_textured
        ld a,(sc_step)
        add a,b
        ld b,a
        ld a,(sc_amp)
        ld l,a
        ld a,SC_MID_A
        bit 7,b
        jr z,so_up
        add a,l
        jr so_y
so_up:  sub l
so_y:   cp SC_TOP
        jr nc,so_c1
        ld a,SC_TOP
so_c1:  cp SC_BOT+1
        jr c,so_c2
        ld a,SC_BOT
so_c2:  ; A = new y
        ld l,a
        ld a,(sc_prevy)
        cp l
        jr nz,so_newy
        ; same y as previous column: reuse cached line address
        ld hl,(sc_laddr)
        ld a,e
        add a,l
        ld l,a
        jr nc,so_s1p
        inc h
so_s1p: ld a,(hl)
        or d
        ld (hl),a
        jp so_vd
so_newy:
        ld h,a                  ; H = prev y
        ld a,l
        ld (sc_prevy),a
        ; order into H=top, L=bottom
        ld a,h
        cp l
        jr c,so_ord
        ld h,l
        ld l,a
so_ord: ; stroke from H to L (y changed)
        ld a,h
        ld (sc_y2),a            ; top y
        ld a,l
        sub h
        inc a
        ld (sc_cnt),a
        push de
        ld a,h
        ld l,a
        ld h,0
        add hl,hl
        ld de,line_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(scr_off)
        add a,h
        ld h,a
        pop de
        ld a,e
        add a,l
        ld l,a
        jr nc,so_b1
        inc h
so_b1:  ld a,(sc_cnt)
        cp 1
        jr nz,so_multi
        ld a,(hl)
        or d
        ld (hl),a
        jp so_vd
so_multi:
        push bc
        ld b,a
        ld c,d                  ; mask
so_vl:  ld a,(hl)
        or c
        ld (hl),a
        dec b
        jr z,so_me
        inc h
        ld a,h
        and 7
        jr nz,so_vl
        ld a,l
        add a,32
        ld l,a
        jr c,so_vl
        ld a,h
        sub 8
        ld h,a
        jr so_vl
so_me:  pop bc
        ; cache column-0 address of the current y (sc_prevy)
        push de
        ld a,(sc_prevy)
        ld l,a
        ld h,0
        add hl,hl
        ld de,line_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ld a,(scr_off)
        add a,h
        ld h,a
        ld (sc_laddr),hl
        pop de
so_vd:  ; next column
        rrc d
        jr nc,so_nb
        inc e
so_nb:  inc c
        ld a,c
        cp 64
        jp c,so_loop
        ret

; textured path (noise or hardware envelope): compute y then join the common draw
so_textured:
        ld a,(sc_step)
        add a,b
        ld b,a
        ld a,c
        ld (sc_col),a
        ld a,b
        ld (sc_phase),a
        push de
        push bc
        call so_tex_y           ; -> A = y
        pop bc
        pop de
        jp so_c2


; A <- y for noise / hardware-envelope channels (uses sc_col, sc_phase)
so_tex_y:
        ld a,(sc_phase)
        and $80
        ld c,a
        ld a,(sc_amp)
        ld b,a
        call so_sq0
        ld c,a
        ld a,(paused)
        or a
        jr nz,tx_nn
        ld a,(ix+O_NOISE)
        or a
        jr z,tx_nn
        ld a,(ix+O_VOL)
        or a
        jr z,tx_nn
        call lfsr
        and 7
        sub 3
        add a,c
        ld c,a
        ld a,(ix+O_TONEOFF)
        or a
        jr z,tx_nn
        call lfsr
        and 15
        ld b,a
        ld a,(sc_amp)
        cp b
        jr nc,tx_n2
        ld b,a
tx_n2:  call lfsr
        and 1
        ld a,b
        jr z,tx_n3
        neg
tx_n3:  add a,SC_MID_A
        ld c,a
tx_nn:  ld a,(ix+O_HW)
        or a
        jr z,tx_done
        ld a,(paused)
        or a
        jr nz,tx_done
        ld a,(sc_col)
        add a,a
        and 63
        ld b,a
        ld a,(sc_amp)
        ld e,a
        ld d,0
        ld hl,0
        ld a,b
        or a
        jr z,tx_hw0
tx_hwm: add hl,de
        dec a
        jr nz,tx_hwm
tx_hw0: ld b,6
tx_sh:  srl h
        rr l
        djnz tx_sh
        ld b,l
        ld a,(sc_phase)
        and $80
        ld a,SC_MID_A
        jr z,tx_u
        add a,b
        jr tx_d
tx_u:   sub b
tx_d:   ld c,a
tx_done:
        ld a,c
        cp SC_TOP
        jr nc,tx_c1
        ld a,SC_TOP
tx_c1:  cp SC_BOT+1
        ret c
        ld a,SC_BOT
        ret
so_sq0: bit 7,c
        ld a,SC_MID_A
        jr nz,sq_d
        sub b
        ret
sq_d:   add a,b
        ret

lfsr:   ld hl,(lfsr_state)
        add hl,hl
        jr nc,lf_1
        ld a,l
        xor $2D
        ld l,a
lf_1:   ld (lfsr_state),hl
        ld a,l
        ret

; HL / DE -> HL quotient (unsigned 16-bit)
div16:
        ld b,16
        ld c,l
        ld a,h
        ld hl,0
dv_1:   sla c
        rla
        adc hl,hl
        sbc hl,de
        jr nc,dv_2
        add hl,de
        jr dv_3
dv_2:   inc c
dv_3:   djnz dv_1
        ld h,a
        ld l,c
        ret

; ---------------------------------------------------------------- VU meters
; vertical bars at panel x + 68, width 6, from y 70 upwards, height = vol*2
draw_vus:
        ld ix,chan0
        xor a
        call vu_one
        ld ix,chan1
        ld a,88
        call vu_one
        ld ix,chan2
        ld a,176
        call vu_one
        ret
vu_one:
        add a,68
        ld (sc_x),a
        ld a,(paused)
        or a
        ld a,0
        jr nz,vu_v
        ld a,(ix+O_VOL)
vu_v:   add a,a
        ld (vu_h),a
        ; frame: draw outline? just bar
        ld a,(vu_h)
        or a
        ret z
        ld b,a                  ; height
        ld c,SC_BOT             ; current y
vu_l:   push bc
        ld a,c
        call vu_row
        pop bc
        dec c
        djnz vu_l
        ret
; draw 6 pixels at y=A from sc_x
vu_row:
        ld c,a
        call line_addr
        ld a,(sc_x)
        ld e,a
        srl a
        srl a
        srl a
        add a,l
        ld l,a
        jr nc,vr_1
        inc h
vr_1:   ld a,e
        and 7
        jr z,vr_al
        ; unaligned: x+68 -> 68 mod 8 = 4. panels 0,88,176: 68,156,244 -> all mod 8 = 4
        ld a,(hl)
        or $0F
        ld (hl),a
        inc hl
        ld a,(hl)
        or $C0
        ld (hl),a
        ret
vr_al:  ld a,(hl)
        or $FC
        ld (hl),a
        ret
