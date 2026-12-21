; ---------------------------------------------------------------- channel record
C_NOTE    equ 0
C_INST    equ 1
C_VOL     equ 2
C_ENVPOS  equ 3
C_STATE   equ 4
C_AGE     equ 5
C_VIBPH   equ 6
C_ARPPH   equ 7
C_PER     equ 8
C_DRUMT   equ 10
C_DRUMK   equ 11
C_MUTE    equ 12
C_OUTVOL  equ 13
C_FLAGS   equ 14
C_ENVPTR  equ 15
C_ARP0    equ 17
C_ARP1    equ 18
C_ARP2    equ 19
C_VIBDLY  equ 20
C_VIBDEP  equ 21
C_VIBSPD  equ 22
C_SLDSTEP equ 23
C_NOISEP  equ 24
C_HWSH    equ 25
C_HWDIV   equ 26
C_REL     equ 27
C_SLIDE   equ 28
C_CVOL    equ 30
O_PER     equ 31
O_VOL     equ 33
O_NOISE   equ 34
O_HW      equ 35
O_TONEOFF equ 36
CH_SIZE   equ 40

        include "font.inc"
        include "tables.inc"
        include "periods.inc"
        include "songfmt.inc"

chan0:  ds CH_SIZE
chan1:  ds CH_SIZE
chan2:  ds CH_SIZE
saved_sp: dw 0
key_prev: db 0
paused: db 0
order_pos: db 0
row:    db 0
tick:   db 0
speed:  db 6
first_row: db 1
cur_pat: db 0
trk_dirty: db 0
hdr_dirty: db 1
tmp_note: db 0
tmp_inst: db 0
tmp_fx: db 0
hw_shape: db 12
hw_trig: db 0
hw_active: db 0
hw_used: db 0
hw_per: dw 1
noise_per: db 1
lfsr_state: dw $ACE1
txt_row: db 0
txt_col: db 0
txt_attr: db 7
sc_x0: db 0
sc_x: db 0
sc_amp: db 0
sc_step: db 0
sc_phase: db 0
sc_prevy: db 0
sc_col: db 0
sc_rem: dw 0
vu_h: db 0
tr_off: db 0
tr_scr: db 0
tr_pat: db 0
tr_rowno: db 0
tr_ptr: dw 0
tr_valid: db 1
tc_note: db 0
tc_inst: db 0
tc_fx: db 0
tick_count: db 0
scr_off: db 0
disp_pg: db $07
txt_noattr: db 0
sc_byte: db 0
sc_mask: db 0
sc_cnt: db 0
buf_trk: db 0,$FF,$FF, 0,$FF,$FF   ; per buffer: valid, pos, row
pred_pos: db 0
pred_row: db 0
hdr_sig: db $FF,$FF
note_lut:  ; 96 notes x 3 chars, index = note-1
        db 'C','-','1'
        db 'C','#','1'
        db 'D','-','1'
        db 'D','#','1'
        db 'E','-','1'
        db 'F','-','1'
        db 'F','#','1'
        db 'G','-','1'
        db 'G','#','1'
        db 'A','-','1'
        db 'A','#','1'
        db 'B','-','1'
        db 'C','-','2'
        db 'C','#','2'
        db 'D','-','2'
        db 'D','#','2'
        db 'E','-','2'
        db 'F','-','2'
        db 'F','#','2'
        db 'G','-','2'
        db 'G','#','2'
        db 'A','-','2'
        db 'A','#','2'
        db 'B','-','2'
        db 'C','-','3'
        db 'C','#','3'
        db 'D','-','3'
        db 'D','#','3'
        db 'E','-','3'
        db 'F','-','3'
        db 'F','#','3'
        db 'G','-','3'
        db 'G','#','3'
        db 'A','-','3'
        db 'A','#','3'
        db 'B','-','3'
        db 'C','-','4'
        db 'C','#','4'
        db 'D','-','4'
        db 'D','#','4'
        db 'E','-','4'
        db 'F','-','4'
        db 'F','#','4'
        db 'G','-','4'
        db 'G','#','4'
        db 'A','-','4'
        db 'A','#','4'
        db 'B','-','4'
        db 'C','-','5'
        db 'C','#','5'
        db 'D','-','5'
        db 'D','#','5'
        db 'E','-','5'
        db 'F','-','5'
        db 'F','#','5'
        db 'G','-','5'
        db 'G','#','5'
        db 'A','-','5'
        db 'A','#','5'
        db 'B','-','5'
        db 'C','-','6'
        db 'C','#','6'
        db 'D','-','6'
        db 'D','#','6'
        db 'E','-','6'
        db 'F','-','6'
        db 'F','#','6'
        db 'G','-','6'
        db 'G','#','6'
        db 'A','-','6'
        db 'A','#','6'
        db 'B','-','6'
        db 'C','-','7'
        db 'C','#','7'
        db 'D','-','7'
        db 'D','#','7'
        db 'E','-','7'
        db 'F','-','7'
        db 'F','#','7'
        db 'G','-','7'
        db 'G','#','7'
        db 'A','-','7'
        db 'A','#','7'
        db 'B','-','7'
        db 'C','-','8'
        db 'C','#','8'
        db 'D','-','8'
        db 'D','#','8'
        db 'E','-','8'
        db 'F','-','8'
        db 'F','#','8'
        db 'G','-','8'
        db 'G','#','8'
        db 'A','-','8'
        db 'A','#','8'
        db 'B','-','8'
sc_tex: db 0
sc_laddr: dw 0
sc_y2: db 0
end_addr:

sc_ptr: dw 0
sc_cury: db 0
sc_run0: db 0
sc_run1: db 0
sc_ys: ds 64
rmask_l: db $FF,$7F,$3F,$1F,$0F,$07,$03,$01
rmask_r: db $80,$C0,$E0,$F0,$F8,$FC,$FE,$FF

spd_toggle: db 0

; ---------------------------------------------------------------- v3 editor / loader state
edit_mode: db 0
exit_req: db 0          ; 1 = LOAD, 2 = SAVE (return to BASIC)
cur_col: db 0           ; cursor column 0..8 (channel*3 + field)
ed_oct:  db 4
ed_inst: db 1
ed_step: db 1
status:  db 0           ; footer status message
keys_now: ds 8
keys_prev: ds 8
keys_edge: ds 8
k_sym:   db 0
k_caps:  db 0
rep_key: db $FF
rep_cnt: db 0
foot_sig: db $FF,$FF
msg_timer: db 0
aud_cnt: db 0
tmp_a:   db 0
tmp_b:   db 0
reloc_done: db 0        ; 1 = envelope pointers in runtime form ($A080 based)
