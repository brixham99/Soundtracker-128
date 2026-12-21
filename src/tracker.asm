; ---------------------------------------------------------------- tracker feed
; 11 visible rows on screen rows 11..21; centre (screen row 16) = current row.
; Layout: "00|C-4 01 00|--- -- --|B-2 04 D1"
draw_tracker:
        ld a,1
        ld (txt_noattr),a
        ld a,-5
        ld (tr_off),a
        ld a,11
        ld (tr_scr),a
dt_row:
        call draw_tracker_row
        ld a,(tr_off)
        inc a
        ld (tr_off),a
        ld a,(tr_scr)
        inc a
        ld (tr_scr),a
        cp 22
        jp c,dt_row
        xor a
        ld (txt_noattr),a
        ret

; draw the tracker line with offset (tr_off) on screen row (tr_scr).
; Every cell of the row is written, so no separate clear is needed.
draw_tracker_row:
        call find_row           ; -> tr_pat, tr_rowno, tr_ptr, tr_valid
        ld a,(tr_scr)
        ld (txt_row),a
        ld a,(tr_valid)
        or a
        jr z,dt_blank
        xor a
        ld (txt_col),a
        ld a,(tr_rowno)
        call print_hex
        ld a,'|'
        call print_char
        ld a,3
        ld (txt_col),a
        ld hl,(tr_ptr)
        call print_cell
        ld a,'|'
        call print_char_col12
        ld a,13
        ld (txt_col),a
        ld hl,(tr_ptr)
        inc hl
        inc hl
        inc hl
        call print_cell
        ld a,22
        ld (txt_col),a
        ld a,'|'
        call print_char
        ld a,23
        ld (txt_col),a
        ld hl,(tr_ptr)
        ld de,6
        add hl,de
        jp print_cell
dt_blank:
        xor a
        ld (txt_col),a
        ld hl,s_blank
        jp print_str
s_blank: db "                                ",0

print_char_col12:
        push af
        ld a,12
        ld (txt_col),a
        pop af
        jp print_char

cell_addr_row0:
        ret

print_cell:
        ld a,(hl)
        ld (tc_note),a
        inc hl
        ld a,(hl)
        ld (tc_inst),a
        inc hl
        ld a,(hl)
        ld (tc_fx),a
        ld a,(tc_note)
        or a
        jr z,pcl_none
        cp $FF
        jr z,pcl_off
        dec a
        ld l,a                  ; note-name lookup: 3 chars per note
        ld h,0
        ld e,a
        ld d,0
        add hl,hl
        add hl,de
        ld de,note_lut
        add hl,de
        ld b,3
pcl_n:  ld a,(hl)
        push hl
        push bc
        call print_char
        pop bc
        pop hl
        inc hl
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        djnz pcl_n
        jr pcl_inst
pcl_none:
        ld hl,s_none
        call print_str3
        jr pcl_inst
pcl_off:
        ld hl,s_off
        call print_str3
pcl_inst:
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        ld a,(tc_inst)
        or a
        jr z,pcl_noi
        call print_hex
        jr pcl_fx
pcl_noi:
        ld hl,s_dd
        ld a,(txt_attr)
        call print_str
pcl_fx: ld a,(txt_col)
        inc a
        ld (txt_col),a
        ld a,(tc_fx)
        jp print_hex

print_str3:
        ld b,3
p3_1:   ld a,(hl)
        push hl
        push bc
        call print_char
        pop bc
        pop hl
        inc hl
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        djnz p3_1
        ret

s_none: db "---"
s_off:  db "==="
s_dd:   db "--",0

; find pattern row at offset tr_off from current (order_pos,row)
find_row:
        ld a,(order_pos)
        ld c,a                  ; pos
        ld a,(row)
        ld b,a
        ld a,(tr_off)
        add a,b                 ; signed offset added (tr_off -5..5)
        ; handle negative / overflow: A is signed result? row<=31, off>=-5 so A as signed
        bit 7,a
        jr nz,fr_neg
        cp ROWS
        jr c,fr_ok
        sub ROWS
        inc c
        ld b,a
        ld a,c
        ld hl,S_ORDLEN
        cp (hl)
        jr c,fr_ok2
        ld a,(S_LOOP)
        ld c,a
        jr fr_ok2
fr_neg: add a,ROWS
        ld b,a
        ld a,c
        or a
        jr nz,fr_n1
        ld a,(S_ORDLEN)
        ld c,a
fr_n1:  dec c
        jr fr_ok2
fr_ok:  ld b,a
fr_ok2: ld a,b
        ld (tr_rowno),a
        ; pattern index = order_list[c]
        ld e,c
        ld d,0
        ld hl,S_ORDER
        add hl,de
        ld a,(hl)
        ld (tr_pat),a
        call pat_addr
        push hl
        ld a,(tr_rowno)
        ld c,a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld e,c
        ld d,0
        add hl,de               ; row*9
        pop de
        add hl,de
        ld (tr_ptr),hl
        ld a,1
        ld (tr_valid),a
        ret

; =====================================================================
;  Double-buffered tracker feed.
;  Each screen buffer remembers the (pos,row) it last showed.  If the song
;  has advanced by 1 or 2 rows since then, the bitmap rows are scrolled up
;  and only the 1-2 new bottom lines are drawn; otherwise all 11 are drawn.
; =====================================================================
update_tracker:
        call buf_index          ; HL -> buffer record
        ld a,(hl)               ; valid?
        or a
        jp z,ut_full
        inc hl
        ld a,(order_pos)
        cp (hl)
        jr nz,ut_moved
        inc hl
        ld a,(row)
        cp (hl)
        ret z                   ; this buffer already shows the current row
ut_moved:
        ld a,1
        call predict_pos
        call same_as_current
        jr z,ut_s1
        ld a,2
        call predict_pos
        call same_as_current
        jr z,ut_s2
ut_full:
        call draw_tracker
        jp ut_store
ut_s1:  ld a,1
        call scroll_tracker
        ld a,1
        ld (txt_noattr),a
        ld a,5
        ld (tr_off),a
        ld a,21
        ld (tr_scr),a
        call draw_tracker_row
        xor a
        ld (txt_noattr),a
        jp ut_store
ut_s2:  ld a,2
        call scroll_tracker
        ld a,1
        ld (txt_noattr),a
        ld a,4
        ld (tr_off),a
        ld a,20
        ld (tr_scr),a
        call draw_tracker_row
        ld a,5
        ld (tr_off),a
        ld a,21
        ld (tr_scr),a
        call draw_tracker_row
        xor a
        ld (txt_noattr),a
ut_store:
        call buf_index
        ld (hl),1
        inc hl
        ld a,(order_pos)
        ld (hl),a
        inc hl
        ld a,(row)
        ld (hl),a
        ret

; HL -> buf record (valid, pos, row) of the buffer being drawn
buf_index:
        ld a,(scr_off)
        rlca
        and 1
        ld l,a
        ld h,0
        ld e,l
        ld d,h
        add hl,hl
        add hl,de               ; *3
        ld de,buf_trk
        add hl,de
        ret

; A = rows ahead (1 or 2): buffer's last row advanced by A -> pred_pos, pred_row
predict_pos:
        ld b,a
        call buf_index
        inc hl
        ld c,(hl)               ; last pos
        inc hl
        ld a,(hl)               ; last row
pr_l:   inc a
        cp ROWS
        jr c,pr_n
        xor a
        inc c
        ld d,a
        ld a,c
        ld hl,S_ORDLEN
        cp (hl)
        ld a,d
        jr c,pr_n
        ld a,(S_LOOP)
        ld c,a
pr_n:   djnz pr_l
        ld (pred_row),a
        ld a,c
        ld (pred_pos),a
        ret

; Z if predicted == current
same_as_current:
        ld a,(pred_pos)
        ld c,a
        ld a,(order_pos)
        cp c
        ret nz
        ld a,(pred_row)
        ld c,a
        ld a,(row)
        cp c
        ret

; A = 1 or 2: scroll tracker bitmap (pixel lines 88..175) up by 8*A lines
scroll_tracker:
        add a,a
        add a,a
        add a,a
        ld (sc_cnt),a           ; pixel lines to shift
        ld a,88
        ld (sc_col),a           ; dest line
st_l:   ld a,(sc_col)
        call line_addr
        ex de,hl
        ld a,(sc_cnt)
        ld b,a
        ld a,(sc_col)
        add a,b
        push de
        call line_addr
        pop de
        ld bc,32
        ldir
        ld a,(sc_col)
        inc a
        ld (sc_col),a
        ld b,a
        ld a,(sc_cnt)
        ld c,a
        ld a,176
        sub c
        cp b
        jr nz,st_l
        ret
