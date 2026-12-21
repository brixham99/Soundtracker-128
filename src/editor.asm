; =====================================================================
;  SOUNDTRACKER 128 v3 - editor, song load/save glue, song helpers
; =====================================================================

; A = pattern number -> HL = address of pattern data (288 bytes each)
pat_addr:
        push de
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; *32
        ld e,l
        ld d,h
        add hl,hl
        add hl,hl
        add hl,hl               ; *256
        add hl,de               ; *288
        ld de,S_PATS
        add hl,de
        pop de
        ret

; ---------------------------------------------------------------- session start
session_init:
        xor a
        ld (edit_mode),a
        ld (exit_req),a
        ld (cur_col),a
        ld (status),a
        ld (msg_timer),a
        ld a,4
        ld (ed_oct),a
        ld a,1
        ld (ed_inst),a
        ld a,$FF
        ld (foot_sig),a
        ld (foot_sig+1),a
        ld (rep_key),a
        ld hl,keys_prev
        ld b,8
sei_k:  ld (hl),$FF
        inc hl
        djnz sei_k
        ld a,(CM_WARM)
        or a
        jr z,sei_cold
        xor a
        ld (CM_WARM),a
        ld a,(CM_STAT)
        cp 1
        jr z,sei_loaded
        cp 2
        jr z,sei_bad
        cp 3
        jr nz,sei_cold
        ld a,3                  ; SAVED
        jr sei_msg
sei_loaded:
        call song_check
        jr z,sei_lok
sei_bad:
        call song_restore       ; put back the song saved before LOAD
        ld a,1
        ld (reloc_done),a       ; the backup is in runtime form
        ld a,2                  ; LOAD ERR
        jr sei_msg
sei_lok:
        ld a,1
sei_msg:
        ld (status),a
        ld a,150
        ld (msg_timer),a
        ret
sei_cold:
        xor a
        ld (CM_STAT),a
        ret

; Z if the song buffer holds a sane ST12 song
song_check:
        ld hl,S_MAGIC
        ld de,s_magic
        ld b,4
sck_1:  ld a,(de)
        cp (hl)
        ret nz
        inc hl
        inc de
        djnz sck_1
        ld a,(S_ORDLEN)
        or a
        jr z,sck_bad
        cp 65
        jr nc,sck_bad
        ld b,a
        ld a,(S_LOOP)
        cp b
        jr nc,sck_bad
        ld a,(S_NPAT)
        or a
        jr z,sck_bad
        cp MAXPAT+1
        jr nc,sck_bad
        ld a,(S_SPDA)
        cp 2
        jr c,sck_bad
        cp 16
        jr nc,sck_bad
        ld a,(S_SPDB)
        cp 2
        jr c,sck_bad
        cp 16
        jr nc,sck_bad
        xor a
        ret
sck_bad:
        or 1
        ret
s_magic: db "ST12"

; ---- bank 3 holds a backup copy of the song while BASIC loads another
bank3_in:
        ld a,(disp_pg)
        and $08
        or 3
        ld bc,$7FFD
        out (c),a
        ret
bank_restore:
        ld a,(disp_pg)
        ld bc,$7FFD
        out (c),a
        ret
song_backup:
        di
        call bank3_in
        ld hl,SONG
        ld de,$C000
        ld bc,SONG_LEN
        ldir
        call bank_restore
        ei
        ret
song_restore:
        di
        call bank3_in
        ld hl,$C000
        ld de,SONG
        ld bc,SONG_LEN
        ldir
        call bank_restore
        ei
        ret


; Song files store envelope pointers as absolute addresses for $A000; the song
; lives at SONG ($A080), so shift them by SONG_DELTA.
; reloc_done records which form is in memory: every song that arrives (built-in
; at cold start, a tape LOAD, or the song left by SAVE) is in file form, and a
; song put back by song_restore after a failed LOAD is still in runtime form.
; (The old test on the pointer value was wrong: file-form pointers can be
; >= SONG+O_ENV, so instruments 5-12 were never relocated and were shifted
; down by $80 when saving.)
SONG_DELTA equ SONG-$A000
relocate_song:
        ld a,(reloc_done)
        or a
        ret nz
        ld a,1
        ld (reloc_done),a
        ld ix,S_INST
        ld b,12
rl_l:   ld l,(ix+1)
        ld h,(ix+2)
        ld a,h
        or l
        jr z,rl_n
        ld de,SONG_DELTA
        add hl,de
        ld (ix+1),l
        ld (ix+2),h
rl_n:   ld de,16
        add ix,de
        djnz rl_l
        ret

unrelocate_song:
        ld a,(reloc_done)
        or a
        ret z
        xor a
        ld (reloc_done),a
        ld ix,S_INST
        ld b,12
ur_l:   ld l,(ix+1)
        ld h,(ix+2)
        ld a,h
        or l
        jr z,ur_n
        ld de,SONG_DELTA
        or a
        sbc hl,de
        ld (ix+1),l
        ld (ix+2),h
ur_n:   ld de,16
        add ix,de
        djnz ur_l
        ret

; ---------------------------------------------------------------- return to BASIC
exit_to_basic:
        di
        call ay_silence
        ld a,$07
        ld bc,$7FFD
        out (c),a               ; screen 5, RAM 0
        ld a,(exit_req)
        ld (CM_ACT),a
        push af
        call unrelocate_song    ; save/load see the file format (pointers for $A000)
        pop af
        im 1
        ld sp,(saved_sp)
        ei
        ret

; ---------------------------------------------------------------- keyboard
scan_keys:
        ld hl,key_ports
        ld de,keys_now
        ld b,8
sck_r:  ld c,$FE
        push bc
        ld b,(hl)
        in a,(c)
        ld (de),a
        pop bc
        inc hl
        inc de
        djnz sck_r
        ; shift keys
        ld a,(keys_now+7)
        cpl
        rrca
        and 1
        ld (k_sym),a
        ld a,(keys_now+0)
        cpl
        and 1
        ld (k_caps),a
        ; newly pressed = prev & ~now
        ld hl,keys_now
        ld de,keys_prev
        ld ix,keys_edge
        ld b,8
sck_e:  ld a,(de)
        ld c,a
        ld a,(hl)
        cpl
        and c
        ld (ix+0),a
        ld a,(hl)
        ld (de),a
        inc hl
        inc de
        inc ix
        djnz sck_e
        ret
key_ports: db $FE,$FD,$FB,$F7,$EF,$DF,$BF,$7F

; A = key id (row*8+bit) -> NZ if edge
key_edge:
        ld c,a
        rrca
        rrca
        rrca
        and 7
        ld e,a
        ld d,0
        ld hl,keys_edge
        add hl,de
        ld a,c
        and 7
        ld b,a
        ld a,1
        inc b
ke_1:   dec b
        jr z,ke_2
        add a,a
        jr ke_1
ke_2:   and (hl)
        ret

; A = key id -> NZ if held now
key_held:
        ld c,a
        rrca
        rrca
        rrca
        and 7
        ld e,a
        ld d,0
        ld hl,keys_now
        add hl,de
        ld a,c
        and 7
        ld b,a
        ld a,1
        inc b
kh_1:   dec b
        jr z,kh_2
        add a,a
        jr kh_1
kh_2:   and (hl)
        jr z,kh_down
        xor a                   ; bit set = key up
        ret
kh_down:
        ld a,1                  ; bit clear = key held down
        ret
; key_held returns the mask bit; make it NZ/Z only -- callers use jr z.

; navigation with auto-repeat: A = key id -> NZ if action
key_rep:
        ld (tmp_a),a
        call key_edge
        jr z,kr_held
        ld a,(tmp_a)
        ld (rep_key),a
        ld a,18
        ld (rep_cnt),a
        or 1
        ret
kr_held:
        ld a,(rep_key)
        ld c,a
        ld a,(tmp_a)
        cp c
        jr z,kr_same
        xor a                   ; not the repeating key
        ret
kr_same:
        call key_held
        ret z
        ld a,(rep_cnt)
        dec a
        ld (rep_cnt),a
        ret nz
        ld a,4
        ld (rep_cnt),a
        or 1
        ret

; key ids
K_CAPS equ 0
K_Z equ 1
K_X equ 2
K_C equ 3
K_V equ 4
K_A equ 8
K_S equ 9
K_D equ 10
K_F equ 11
K_G equ 12
K_Q equ 16
K_W equ 17
K_E equ 18
K_R equ 19
K_T equ 20
K_1 equ 24
K_2 equ 25
K_3 equ 26
K_4 equ 27
K_5 equ 28
K_0 equ 32
K_9 equ 33
K_8 equ 34
K_7 equ 35
K_6 equ 36
K_P equ 40
K_O equ 41
K_I equ 42
K_U equ 43
K_Y equ 44
K_ENT equ 48
K_L equ 49
K_K equ 50
K_J equ 51
K_H equ 52
K_SP equ 56
K_SYM equ 57
K_M equ 58
K_N equ 59
K_B equ 60

read_keys:
        call scan_keys
        ; status message timeout
        ld a,(msg_timer)
        or a
        jr z,rk_mt
        dec a
        ld (msg_timer),a
        jr nz,rk_mt
        xor a
        ld (status),a
rk_mt:
        ld a,K_E
        call key_edge
        jr z,rk_mode
        call toggle_edit
rk_mode:
        ld a,(edit_mode)
        or a
        jp nz,edit_keys
        ; ---------------- PLAY mode
        ld a,K_SP
        call key_edge
        jr z,rk_p1
        ld a,(paused)
        xor 1
        ld (paused),a
rk_p1:  ld a,K_1
        call key_edge
        jr z,rk_p2
        ld ix,chan0
        call toggle_mute
rk_p2:  ld a,K_2
        call key_edge
        jr z,rk_p3
        ld ix,chan1
        call toggle_mute
rk_p3:  ld a,K_3
        call key_edge
        jr z,rk_p4
        ld ix,chan2
        call toggle_mute
rk_p4:  ld a,K_R
        call key_edge
        jr z,rk_p5
        call song_restart
rk_p5:  ld a,K_O
        call key_edge
        jr z,rk_p6
        call pos_prev
rk_p6:  ld a,K_P
        call key_edge
        jr z,rk_p7
        call pos_next
rk_p7:  jp ls_keys

; L / S when paused or editing
ls_keys:
        ld a,(edit_mode)
        or a
        jr nz,ls_1
        ld a,(paused)
        or a
        ret z
ls_1:   ld a,K_L
        call key_edge
        jr z,ls_2
        call song_backup
        ld a,1
        ld (exit_req),a
        ret
ls_2:   ld a,K_S
        call key_edge
        ret z
        ld a,2
        ld (exit_req),a
        ret

toggle_edit:
        ld a,(edit_mode)
        xor 1
        ld (edit_mode),a
        jr z,te_play
        ld a,1
        ld (paused),a
        call silence_channels
        jr te_done
te_play:
        call silence_channels
        ld a,(speed)
        ld (tick),a             ; play on from the cursor row
        ld a,1
        ld (first_row),a
        xor a
        ld (paused),a
te_done:
        call inval_tracker
        ret

silence_channels:
        ld ix,chan0
        call sc_one
        ld ix,chan1
        call sc_one
        ld ix,chan2
sc_one: xor a
        ld (ix+C_STATE),a
        ld (ix+C_DRUMT),a
        ld (ix+O_VOL),a
        ret

inval_tracker:
        xor a
        ld (buf_trk),a
        ld (buf_trk+3),a
        ld a,$FF
        ld (hdr_sig),a
        ld (hdr_sig+1),a
        ld a,1
        ld (hdr_dirty),a
        ret

; ---------------------------------------------------------------- EDIT mode keys
edit_keys:
        ; CAPS + 0 : clear cell
        ld a,K_0
        call key_edge
        jr z,ek_nav
        ld a,(k_caps)
        or a
        jr z,ek_clr0
        call cell_clear
        jp ek_ls
ek_clr0:
        call cell_clear
        jp ek_ls
ek_nav:
        ; up: 7, Q, CAPS+7
        ld a,K_7
        call key_rep
        jr nz,ek_up
        ld a,K_Q
        call key_rep
        jr z,ek_dn0
ek_up:  call cur_up
        jp ek_ls
ek_dn0: ld a,K_6
        call key_rep
        jr nz,ek_dn
        ld a,K_A
        call key_rep
        jr z,ek_lf0
ek_dn:  call cur_down
        jp ek_ls
ek_lf0: ld a,K_5
        call key_rep
        jr nz,ek_lf
        ld a,K_O
        call key_rep
        jr z,ek_rt0
ek_lf:  ld a,(cur_col)
        or a
        jp z,ek_ls
        dec a
        ld (cur_col),a
        jp ek_ls
ek_rt0: ld a,K_8
        call key_rep
        jr nz,ek_rt
        ld a,K_P
        call key_rep
        jp z,ek_sym
ek_rt:  ld a,(cur_col)
        cp 8
        jp nc,ek_ls
        inc a
        ld (cur_col),a
ek_sym:
        ld a,(k_sym)
        or a
        jp z,ek_plain
        ; -------- symbol-shift commands
        ld a,K_Y                ; [ : previous pattern at this order position
        call key_edge
        jr z,ek_s1
        ld a,(order_pos)
        call order_entry
        ld a,(hl)
        or a
        jr z,ek_s1
        dec (hl)
        call inval_tracker
ek_s1:  ld a,K_U                ; ] : next pattern
        call key_edge
        jr z,ek_s2
        ld a,(order_pos)
        call order_entry
        ld a,(hl)
        cp MAXPAT-1
        jr nc,ek_s2
        inc (hl)
        call ensure_pat
        call inval_tracker
ek_s2:  ld a,K_J                ; - : octave down
        call key_edge
        jr z,ek_s3
        ld a,(ed_oct)
        cp 1
        jr z,ek_s3
        dec a
        ld (ed_oct),a
ek_s3:  ld a,K_K                ; + : octave up
        call key_edge
        jr z,ek_s4
        ld a,(ed_oct)
        cp 7
        jr nc,ek_s4
        inc a
        ld (ed_oct),a
ek_s4:  ld a,K_O                ; ; : speed down
        call key_rep
        jr z,ek_s5
        ld a,-1
        call speed_change
ek_s5:  ld a,K_P                ; " : speed up
        call key_rep
        jr z,ek_s6
        ld a,1
        call speed_change
ek_s6:  ld a,K_N                ; , : order length -1
        call key_edge
        jr z,ek_s7
        ld a,(S_ORDLEN)
        cp 2
        jr c,ek_s7
        dec a
        ld (S_ORDLEN),a
        ld b,a
        ld a,(S_LOOP)
        cp b
        jr c,ek_s7a
        ld a,b
        dec a
        ld (S_LOOP),a
ek_s7a: ld a,(order_pos)
        cp b
        jr c,ek_s7b
        ld a,b
        dec a
        ld (order_pos),a
ek_s7b: call inval_tracker
ek_s7:  ld a,K_M                ; . : order length +1
        call key_edge
        jr z,ek_s8
        ld a,(S_ORDLEN)
        cp 64
        jr nc,ek_s8
        inc a
        ld (S_ORDLEN),a
        call inval_tracker
ek_s8:  jp ek_ls

ek_plain:
        ; note off: ENTER or CAPS+X
        ld a,K_ENT
        call key_edge
        jr nz,ek_off
        ld a,K_X
        call key_edge
        jp z,ek_field
        ld a,(k_caps)
        or a
        jr z,ek_xnote
        ; fall through
ek_off: ld a,$FF
        call put_note
        jp ek_ls
ek_xnote:
        ; X is also a piano key (D); handled in note table below
ek_field:
        ; 4 / 9 : field-dependent decrement / increment
        ld a,K_4
        call key_rep
        jr z,ek_f9
        ld a,-1
        call field_change
ek_f9:  ld a,K_9
        call key_rep
        jp z,ek_notes
        ld a,1
        call field_change
ek_notes:
        ; piano keys
        ld hl,note_keys
ek_n1:  ld a,(hl)
        cp $FF
        jp z,ek_ls
        push hl
        call key_edge
        pop hl
        jr nz,ek_n2
        inc hl
        inc hl
        jr ek_n1
ek_n2:  inc hl
        ld a,(hl)
        push af
        ld a,(ed_oct)
        dec a
        ld b,a
        add a,a
        add a,b
        add a,a
        add a,a                 ; (oct-1)*12
        ld b,a
        pop af
        add a,b
        inc a                   ; note number
        cp 97
        jp nc,ek_ls
        call put_note
        jp ek_ls
ek_ls:  jp ls_keys

note_keys:                      ; key id, semitone offset
        db K_Z,0, K_D,1, K_X,2, K_G,3, K_C,4, K_V,5, K_H,6, K_B,7, K_J,8, K_N,9, K_K,10, K_M,11
        db K_W,12, K_T,14, K_Y,16, K_U,17, K_I,19
        db $FF

; A = order position -> HL = order list entry
order_entry:
        ld e,a
        ld d,0
        ld hl,S_ORDER
        add hl,de
        ret

; if the pattern at the current order position is beyond NPAT, extend NPAT
ensure_pat:
        ld a,(order_pos)
        call order_entry
        ld a,(hl)
        ld b,a
        ld a,(S_NPAT)
        dec a
        cp b
        ret nc
        ld a,b
        inc a
        ld (S_NPAT),a
        ret

speed_change:
        ld b,a
        ld a,(S_SPDA)
        add a,b
        cp 2
        ret c
        cp 16
        ret nc
        ld c,a
        ld a,(S_SPDB)
        add a,b
        cp 2
        ret c
        cp 16
        ret nc
        ld (S_SPDB),a
        ld a,c
        ld (S_SPDA),a
        ld (speed),a
        ret

; HL = address of cursor cell
cursor_cell:
        ld a,(order_pos)
        call order_entry
        ld a,(hl)
        call pat_addr
        ld a,(row)
        ld c,a
        push hl
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld e,c
        ld d,0
        add hl,de
        pop de
        add hl,de
        ld a,(cur_col)
        ld b,a
cc_d:   ld a,b
        cp 3
        jr c,cc_m
        sub 3
        ld b,a
        inc hl
        inc hl
        inc hl
        jr cc_d
cc_m:   ret

; cursor channel IX
cursor_chan:
        ld a,(cur_col)
        ld ix,chan0
        cp 3
        ret c
        ld ix,chan1
        cp 6
        ret c
        ld ix,chan2
        ret

; A = note -> write at cursor with current instrument, audition
put_note:
        ld (tmp_b),a
        call cursor_cell
        ld a,(tmp_b)
        ld (hl),a
        cp $FF
        jr z,pn_aud
        inc hl
        ld a,(ed_inst)
        ld (hl),a
pn_aud: call inval_tracker
        ld a,(tmp_b)
        cp $FF
        jr z,pn_off
        call cursor_chan
        ld (ix+C_NOTE),a
        ld a,(ed_inst)
        ld (ix+C_INST),a
        call load_inst
        xor a
        ld (ix+C_ENVPOS),a
        ld (ix+C_AGE),a
        ld (ix+C_VIBPH),a
        ld (ix+C_ARPPH),a
        ld (ix+C_SLIDE),a
        ld (ix+C_SLIDE+1),a
        ld (ix+C_DRUMT),a
        ld (ix+C_STATE),1
        ld a,15
        ld (ix+C_CVOL),a
        ret
pn_off: call cursor_chan
        ld (ix+C_STATE),2
        ret

cell_clear:
        call cursor_cell
        xor a
        ld (hl),a
        inc hl
        ld (hl),a
        inc hl
        ld (hl),a
        jp inval_tracker

; A = +1/-1 : on inst field change cell instrument, on fx field cycle fx,
; on note field change current instrument
field_change:
        ld b,a
        ld a,(cur_col)
fc_m:   cp 3
        jr c,fc_f
        sub 3
        jr fc_m
fc_f:   cp 1
        jr z,fc_inst
        cp 2
        jr z,fc_fx
        ; current instrument
        ld a,(ed_inst)
        add a,b
        jr z,fc_end
        cp NINST+1
        jr nc,fc_end
        ld (ed_inst),a
fc_end: ret
fc_inst:
        push bc
        call cursor_cell
        pop bc
        inc hl
        ld a,(hl)
        add a,b
        cp NINST+1
        ret nc
        ld (hl),a
        or a
        jr z,fc_i2
        ld (ed_inst),a
fc_i2:  jp inval_tracker
fc_fx:  push bc
        call cursor_cell
        pop bc
        inc hl
        inc hl
        ld a,(hl)
        ; index in fx list
        push hl
        ld hl,fx_list
        ld c,0
fx_f:   cp (hl)
        jr z,fx_found
        inc hl
        inc c
        ld a,c
        cp FX_N
        ld a,(hl)
        jr c,fx_f
        ld c,0
fx_found:
        pop hl
        ld a,c
        add a,b
        cp $FF
        jr nz,fx_1
        ld a,FX_N-1
fx_1:   cp FX_N
        jr c,fx_2
        xor a
fx_2:   ld e,a
        ld d,0
        push hl
        ld hl,fx_list
        add hl,de
        ld a,(hl)
        pop hl
        ld (hl),a
        jp inval_tracker
FX_N equ 20
fx_list: db $00,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1A,$1B,$1C,$1D,$1E,$1F,$D1,$D2,$D3

cur_up:
        ld a,(row)
        or a
        jr nz,cu_1
        ld a,(order_pos)
        or a
        ret z
        dec a
        ld (order_pos),a
        ld a,ROWS
cu_1:   dec a
        ld (row),a
        jp inval_tracker
cur_down:
        ld a,(row)
        inc a
        cp ROWS
        jr c,cd_1
        ld a,(order_pos)
        inc a
        ld hl,S_ORDLEN
        cp (hl)
        ret nc
        ld (order_pos),a
        xor a
cd_1:   ld (row),a
        jp inval_tracker

; ---------------------------------------------------------------- edit display
; called once per frame after the tracker is drawn into the hidden buffer
edit_display:
        ; centre-row cursor highlight (attributes)
        ld a,16
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$70
        call fill_attr
        ld a,(edit_mode)
        or a
        jr z,ed_foot
        ld a,(cur_col)
        ld c,a
        ld b,0
edc_ch: ld a,c
        cp 3
        jr c,edc_f
        sub 3
        ld c,a
        ld a,b
        add a,10
        ld b,a
        jr edc_ch
edc_f:  ld a,c
        or a
        jr z,edc_n
        cp 1
        jr z,edc_i
        ld a,b
        add a,10
        ld c,2
        jr edc_set
edc_i:  ld a,b
        add a,7
        ld c,2
        jr edc_set
edc_n:  ld a,b
        add a,3
        ld c,3
edc_set:
        ld (txt_col),a
        ld b,c
        ld a,$4F                ; bright white on black
        call fill_attr
ed_foot:
        ; footer, only when its signature changes for this buffer
        ld a,(scr_off)
        rlca
        and 1
        ld e,a
        ld d,0
        ld hl,foot_sig
        add hl,de
        ld a,(edit_mode)
        add a,a
        add a,a
        ld c,a
        ld a,(status)
        or c
        ld c,a
        ld a,(ed_oct)
        rlca
        rlca
        rlca
        xor c
        ld c,a
        ld a,(ed_inst)
        rlca
        xor c
        ld c,a
        ld a,(paused)
        rrca
        xor c
        cp (hl)
        ret z
        ld (hl),a
        jp draw_footer

clear_footer_bitmap:
        ld a,176
cfb_l:  push af
        call line_addr
        ld (hl),0
        ld d,h
        ld e,l
        inc de
        ld bc,31
        ldir
        pop af
        inc a
        cp 192
        jr c,cfb_l
        ret

draw_footer:
        call clear_footer_bitmap
        ld a,22
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$05
        call fill_attr
        ld a,23
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld b,32
        ld a,$07
        call fill_attr
        ld a,(status)
        or a
        jr z,df_norm
        ; status message on row 23
        ld a,23
        ld (txt_row),a
        ld hl,s_st1
        cp 1
        jr z,df_st
        ld hl,s_st2
        cp 2
        jr z,df_st
        ld hl,s_st3
df_st:  xor a
        ld (txt_col),a
        ld a,$46
        call print_str
        jr df_top
df_norm:
        ld a,23
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld a,(edit_mode)
        or a
        jr z,df_p2
        ld hl,s_ef2
        ld a,$07
        call print_str
        ; octave / instrument readout at right of row 23: "OCT 4 INS 01"
        ld a,21
        ld (txt_col),a
        ld hl,s_oct
        ld a,$45
        call print_str
        ld a,(ed_oct)
        add a,'0'
        call print_char
        ld a,(txt_col)
        inc a
        ld (txt_col),a
        ld hl,s_ins
        ld a,$45
        call print_str
        ld a,(ed_inst)
        call print_hex
        jr df_top
df_p2:  ld hl,s_pf2
        ld a,$07
        call print_str
df_top:
        ld a,22
        ld (txt_row),a
        xor a
        ld (txt_col),a
        ld a,(edit_mode)
        or a
        jr z,df_p1
        ld hl,s_ef1
        jr df_t1
df_p1:  ld hl,s_pf1
df_t1:  ld a,$05
        jp print_str

s_pf1: db "SPACE PAUSE 1-3 MUTE R RESTART",0
s_pf2: db "O/P POS  E EDIT  L LOAD  S SAVE",0
s_ef1: db "Q/A 5-8 CURSOR Z-M NOTES ENT=OFF",0
s_ef2: db "E=PLAY YU=PAT JK=OCT",0
s_oct: db "OCT",0
s_ins: db " INS ",0
s_st1: db "LOAD OK",0
s_st2: db "LOAD ERR - SONG RESTORED",0
s_st3: db "SONG SAVED",0

