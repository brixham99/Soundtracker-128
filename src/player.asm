; =====================================================================
;  SOUNDTRACKER 128 - AY-3-8912 tracker player and display
;  Optica Technology Design, 2026.  Clean-room Z80 code for the 128K ZX Spectrum
;  (standard 128K ROM or OpticOS 128K).  Loaded at $8000.
;
;  One frame = one 50 Hz interrupt (HALT).  Each frame:
;    keys -> tracker tick (row/tick sequencer + per-tick synthesis) -> AY write
;    -> scopes, VU meters, tracker feed, header.
; =====================================================================
        org $8000

start:
        di
        ld (saved_sp),sp
        ld sp,$BF00
        xor a
        out ($FE),a             ; black border
        ld a,$07
        ld bc,$7FFD
        out (c),a               ; ROM0, screen 5, RAM0 at $C000
        call ay_silence
        call init_screen
        call session_init       ; editor state, warm-start status after LOAD/SAVE
        call relocate_song
        call song_restart       ; editor state, warm-start status after LOAD/SAVE
        call draw_static
        call draw_tracker
        call draw_header_dyn
        ; copy the finished static screen (bank 5) into the second buffer (bank 7)
        ld hl,$4000
        ld de,$C000
        ld bc,6912
        ldir
        ld a,$07
        ld (disp_pg),a
        xor a
        ld (scr_off),a
        ld hl,buf_trk
        ld b,6
si_b:   ld (hl),0
        inc hl
        djnz si_b
        ld a,$FF
        ld (hdr_sig),a
        ld (hdr_sig+1),a
        ; IM2: 257-byte vector table at $BE00 filled with $BF, handler at $BFBF
        di
        ld hl,$BE00
        ld de,$BE01
        ld bc,256
        ld (hl),$BF
        ldir
        ld a,$C3                ; JP isr
        ld ($BFBF),a
        ld hl,isr
        ld ($BFC0),hl
        ld a,$BE
        ld i,a
        im 2
        xor a
        ld (tick_count),a
        ei
main_loop:
        halt
        ; vertical blank starts here: show the buffer drawn in the previous frame
        ld a,(disp_pg)
        xor $08
        ld (disp_pg),a
        ld bc,$7FFD
        out (c),a
        and $08
        ld a,0                  ; displaying bank 7 -> draw into bank 5
        jr nz,ml_b
        ld a,$80                ; displaying bank 5 -> draw into bank 7
ml_b:   ld (scr_off),a
ml_wait:
        ld a,(tick_count)
        or a
        jr z,ml_wait
        xor a
        ld (tick_count),a
        call read_keys
        ld a,(exit_req)
        or a
        jp nz,exit_to_basic
        call draw_scopes
        call draw_vus
        call update_tracker
        call edit_display
        call update_header
        jr main_loop

; header + mute labels for the hidden buffer, only if its signature changed
update_header:
        ld a,(scr_off)
        rlca
        and 1
        ld e,a
        ld d,0
        ld hl,hdr_sig
        add hl,de
        ld a,(order_pos)
        add a,a
        add a,a
        add a,a
        ld c,a
        ld a,(row)
        xor c
        ld c,a
        ld a,(paused)
        rrca
        xor c
        ld c,a
        ld a,(chan0+C_MUTE)
        add a,a
        add a,a
        add a,a
        add a,a
        add a,a
        xor c
        ld c,a
        ld a,(chan1+C_MUTE)
        rrca
        rrca
        xor c
        ld c,a
        ld a,(chan2+C_MUTE)
        rrca
        xor c
        ld c,a
        ld a,(speed)
        rlca
        rlca
        rlca
        xor c
        ld c,a
        ld a,(edit_mode)
        rrca
        rrca
        xor c
        ld c,a
        ld a,(cur_pat)
        rrca
        rrca
        rrca
        rrca
        xor c
        cp (hl)
        ret z
        ld (hl),a
        call draw_header_dyn
        ret

; ------------------------------------------------------------ AY utils
ay_silence:
        ld d,0
        ld e,0
ay_s1:  ld a,e
        call ay_set
        inc e
        ld a,e
        cp 14
        jr c,ay_s1
        ld d,$38
        ld a,7
        call ay_set
        ret
; A = register, D = value
ay_set:
        ld bc,$FFFD
        out (c),a
        ld b,$BF
        out (c),d
        ret

; =====================================================================
;  Keyboard: SPACE pause, 1/2/3 mute, R restart, O/P prev/next position
; =====================================================================
; read_keys: see editor.asm

toggle_mute:
        ld a,(ix+C_MUTE)
        xor 1
        ld (ix+C_MUTE),a
        ld a,1
        ld (hdr_dirty),a
        ret

pos_prev:
        ld a,(order_pos)
        or a
        jr nz,pp_1
        ld a,(S_ORDLEN)
pp_1:   dec a
        jr pos_set
pos_next:
        ld a,(order_pos)
        inc a
        ld hl,S_ORDLEN
        cp (hl)
        jr c,pos_set
        ld a,(S_LOOP)
pos_set:
        ld (order_pos),a
        xor a
        ld (row),a
        ld a,(speed)
        ld (tick),a             ; next frame starts the new row
        call stop_drums
        ld a,1
        ld (trk_dirty),a
        ld (hdr_dirty),a
        ret

stop_drums:
        xor a
        ld (chan0+C_DRUMT),a
        ld (chan1+C_DRUMT),a
        ld (chan2+C_DRUMT),a
        ret

song_restart:
        xor a
        ld (order_pos),a
        ld (row),a
        ld (paused),a
        ld (tick),a
        ld (hw_active),a
        ld a,(S_SPDA)
        ld (speed),a
        ld hl,chan0
        ld de,chan0+1
        ld bc,3*CH_SIZE-1
        ld (hl),0
        ldir
        ld a,15
        ld (chan0+C_CVOL),a
        ld (chan1+C_CVOL),a
        ld (chan2+C_CVOL),a
        ld a,1
        ld (first_row),a
        ret

; =====================================================================
;  Player frame (50 Hz)
; =====================================================================
player_frame:
        ld a,(tick)
        ld hl,speed
        cp (hl)
        jr c,pf_1
        xor a
        ld (tick),a
        call new_row
pf_1:   ld ix,chan0
        call chan_tick
        ld ix,chan1
        call chan_tick
        ld ix,chan2
        call chan_tick
        ld hl,tick
        inc (hl)
        ret

new_row:
        ld a,(first_row)
        or a
        jr nz,nr_1
        ; advance row
        ld a,(row)
        inc a
        cp ROWS
        jr c,nr_0
        xor a
        ld (row),a
        ld a,(order_pos)
        inc a
        ld hl,S_ORDLEN
        cp (hl)
        jr c,nr_p
        ld a,(S_LOOP)
nr_p:   ld (order_pos),a
        jr nr_2
nr_0:   ld (row),a
        jr nr_2
nr_1:   xor a
        ld (first_row),a
nr_2:
        ; tempo: alternate 6 and 7 frames per row (~115 BPM, original ~113)
        ld a,(spd_toggle)
        xor 1
        ld (spd_toggle),a
        ld hl,S_SPDA
        jr z,nr_sp
        inc hl                  ; S_SPDB
nr_sp:  ld a,(hl)
        ld (speed),a
        ; HL = pattern base + row*9
        ld a,(order_pos)
        ld e,a
        ld d,0
        ld hl,S_ORDER
        add hl,de
        ld a,(hl)
        ld (cur_pat),a
        call pat_addr           ; A = pattern -> HL = pattern address
        ld a,(row)
        ld c,a
        ; row*9 = row*8 + row
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        ld e,c
        ld d,0
        add hl,de
        ex de,hl
        ld a,(cur_pat)
        call pat_addr
        add hl,de
        ld ix,chan0
        call row_cell
        ld ix,chan1
        call row_cell
        ld ix,chan2
        call row_cell
        ld a,1
        ld (trk_dirty),a
        ld (hdr_dirty),a
        ret

; HL -> cell (3 bytes), IX = channel.  Advances HL by 3.
row_cell:
        ld a,(hl)               ; note
        ld (tmp_note),a
        inc hl
        ld a,(hl)               ; instrument
        ld (tmp_inst),a
        inc hl
        ld a,(hl)               ; effect
        ld (tmp_fx),a
        inc hl
        push hl
        ld a,(tmp_inst)
        or a
        jr z,rc_1
        ld (ix+C_INST),a
rc_1:   ld a,(tmp_note)
        or a
        jr z,rc_fx
        cp $FF
        jr z,rc_off
        ; trigger note
        ld (ix+C_NOTE),a
        ld a,(ix+C_INST)
        or a
        jr nz,rc_2
        ld a,1
        ld (ix+C_INST),a
rc_2:   call load_inst
        xor a
        ld (ix+C_ENVPOS),a
        ld (ix+C_AGE),a
        ld (ix+C_VIBPH),a
        ld (ix+C_ARPPH),a
        ld (ix+C_SLIDE),a
        ld (ix+C_SLIDE+1),a
        ld (ix+C_STATE),1
        ld a,15
        ld (ix+C_CVOL),a
        ; hardware envelope retrigger
        ld a,(ix+C_FLAGS)
        and 4
        jr z,rc_fx
        ld a,(ix+C_HWSH)
        ld (hw_shape),a
        ld a,1
        ld (hw_trig),a
        jr rc_fx
rc_off: ld a,(ix+C_STATE)
        or a
        jr z,rc_fx
        ld (ix+C_STATE),2
rc_fx:  ld a,(tmp_fx)
        or a
        jr z,rc_end
        cp $D1
        jr c,rc_vol
        ; drum overlay
        sub $D0                 ; 1 kick, 2 snare, 3 hat
        ld (ix+C_DRUMT),a
        xor a
        ld (ix+C_DRUMK),a
        jr rc_end
rc_vol: cp $10
        jr c,rc_end
        and $0F
        ld (ix+C_CVOL),a
rc_end: pop hl
        ret

; copy instrument record (IX+C_INST) into channel
load_inst:
        ld a,(ix+C_INST)
        dec a
        ld l,a
        ld h,0
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl               ; *16
        ld de,S_INST
        add hl,de
        ld a,(hl)
        ld (ix+C_FLAGS),a
        inc hl
        ld a,(hl)
        ld (ix+C_ENVPTR),a
        inc hl
        ld a,(hl)
        ld (ix+C_ENVPTR+1),a
        inc hl
        ld a,(hl)
        ld (ix+C_ARP0),a
        inc hl
        ld a,(hl)
        ld (ix+C_ARP1),a
        inc hl
        ld a,(hl)
        ld (ix+C_ARP2),a
        inc hl
        ld a,(hl)
        ld (ix+C_VIBDLY),a
        inc hl
        ld a,(hl)
        ld (ix+C_VIBDEP),a
        inc hl
        ld a,(hl)
        ld (ix+C_VIBSPD),a
        inc hl
        ld a,(hl)
        ld (ix+C_SLDSTEP),a
        inc hl
        ld a,(hl)
        ld (ix+C_NOISEP),a
        inc hl
        ld a,(hl)
        ld (ix+C_HWSH),a
        inc hl
        ld a,(hl)
        ld (ix+C_HWDIV),a
        inc hl
        ld a,(hl)
        ld (ix+C_REL),a
        ret

; period of note A (1-based) -> HL
note_period:
        dec a
        ld l,a
        ld h,0
        add hl,hl
        ld de,period_tab
        add hl,de
        ld a,(hl)
        inc hl
        ld h,(hl)
        ld l,a
        ret

; =====================================================================
;  Per-tick channel synthesis.  Output: O_* fields
; =====================================================================
chan_tick:
        ; ---- main voice
        ld a,(ix+C_STATE)
        or a
        jp z,ct_silent
        ; envelope
        cp 2
        jr z,ct_release
        ld l,(ix+C_ENVPTR)
        ld h,(ix+C_ENVPTR+1)
        ld e,(ix+C_ENVPOS)
        ld d,0
        add hl,de
ct_env: ld a,(hl)
        cp $FF
        jr z,ct_hold
        cp $FE
        jr z,ct_loop
        ld (ix+C_VOL),a
        inc (ix+C_ENVPOS)
        jr ct_envdone
ct_hold:
        jr ct_envdone
ct_loop:
        inc hl
        ld a,(hl)
        ld (ix+C_ENVPOS),a
        ld l,(ix+C_ENVPTR)
        ld h,(ix+C_ENVPTR+1)
        ld e,a
        ld d,0
        add hl,de
        jr ct_env
ct_release:
        ld a,(ix+C_VOL)
        sub (ix+C_REL)
        jr z,ct_rel0
        jr c,ct_rel0
        ld (ix+C_VOL),a
        jr ct_envdone
ct_rel0:
        xor a
        ld (ix+C_VOL),a
        ld (ix+C_STATE),a
        jp ct_silent
ct_envdone:
        ; ---- pitch
        ld a,(ix+C_NOTE)
        ld c,a
        ld a,(ix+C_FLAGS)
        and 8                   ; arp
        jr z,ct_noarp
        ld a,(ix+C_ARPPH)
        ld e,a
        ld d,0
        push ix
        pop hl
        add hl,de
        ld de,C_ARP0
        add hl,de
        ld a,(hl)
        add a,c
        ld c,a
        ld a,(ix+C_ARPPH)
        inc a
        cp 3
        jr c,ct_arp1
        xor a
ct_arp1: ld (ix+C_ARPPH),a
ct_noarp:
        ld a,c
        cp 96
        jr c,ct_n1
        ld a,96
ct_n1:  call note_period
        ; pitch slide (period increases -> pitch drops)
        ld a,(ix+C_FLAGS)
        and 32
        jr z,ct_noslide
        ld e,(ix+C_SLIDE)
        ld d,(ix+C_SLIDE+1)
        add hl,de
        push hl
        ld a,(ix+C_SLDSTEP)
        ld l,a
        ld h,0
        add hl,de
        ld (ix+C_SLIDE),l
        ld (ix+C_SLIDE+1),h
        pop hl
ct_noslide:
        ; vibrato
        ld a,(ix+C_FLAGS)
        and 16
        jr z,ct_novib
        ld a,(ix+C_AGE)
        cp (ix+C_VIBDLY)
        jr c,ct_novib
        ld a,(ix+C_VIBPH)
        push hl
        ld e,a
        ld d,0
        ld hl,sine_tab
        add hl,de
        ld a,(hl)               ; signed -32..32
        pop hl
        ld b,a
        ; delta = sine * depth / 16 (approx), scaled by period/256 roughly? use sine*depth/8
        ld a,b
        or a
        jp p,ct_vibpos
        neg
        call vib_scale
        neg
        jr ct_vibadd
ct_vibpos:
        call vib_scale
ct_vibadd:
        ; A = signed delta (small)
        ld e,a
        ld d,0
        bit 7,a
        jr z,ct_va1
        dec d
ct_va1: add hl,de
        ; advance phase
        ld a,(ix+C_VIBPH)
        add a,(ix+C_VIBSPD)
        and 31
        ld (ix+C_VIBPH),a
ct_novib:
        ; clamp period to 1..4095
        ld a,h
        and $F0
        jr z,ct_p1
        ld hl,4095
ct_p1:  ld a,h
        or l
        jr nz,ct_p2
        inc hl
ct_p2:  ld (ix+C_PER),l
        ld (ix+C_PER+1),h
        ; volume with channel volume
        ld a,(ix+C_VOL)
        ld b,(ix+C_CVOL)
        call vol_scale
        ld (ix+C_OUTVOL),a
        ; age
        ld a,(ix+C_AGE)
        cp 255
        jr z,ct_a1
        inc a
        ld (ix+C_AGE),a
ct_a1:  jr ct_output
ct_silent:
        xor a
        ld (ix+C_OUTVOL),a
ct_output:
        ; ---- drum overlay
        ld a,(ix+C_DRUMT)
        or a
        jp nz,drum_tick
        ; normal output
        ld a,(ix+C_STATE)
        or a
        jr z,ct_o_silent
        ld a,(ix+C_OUTVOL)
        or a
        jr z,ct_o_silent
        ld (ix+O_VOL),a
        ld a,(ix+C_PER)
        ld (ix+O_PER),a
        ld a,(ix+C_PER+1)
        ld (ix+O_PER+1),a
        ld a,(ix+C_FLAGS)
        ld b,a
        and 2
        ld a,0
        jr z,ct_o1
        ld a,1
ct_o1:  ld (ix+O_TONEOFF),a
        ld a,b
        and 1
        ld a,0
        jr z,ct_o2
        ; noise only during attack for trumpet: age < 3
        ld a,(ix+C_AGE)
        cp 4
        ld a,0
        jr nc,ct_o2
        ld a,1
ct_o2:  ld (ix+O_NOISE),a
        ld a,(ix+C_NOISEP)
        ld (noise_per),a
        ld a,b
        and 4
        ld a,0
        jr z,ct_o3
        ld a,1
        ld (hw_active),a
ct_o3:  ld (ix+O_HW),a
        jr ct_mute
ct_o_silent:
        xor a
        ld (ix+O_VOL),a
        ld (ix+O_NOISE),a
        ld (ix+O_HW),a
        ld (ix+O_TONEOFF),a
ct_mute:
        ld a,(ix+C_MUTE)
        or a
        ret z
        xor a
        ld (ix+O_VOL),a
        ret

; A = |sine|, scale by vibdepth: result = A*depth/16
vib_scale:
        ld c,a
        ld a,(ix+C_VIBDEP)
        ld b,a
        xor a
vs_1:   dec b
        jp m,vs_2
        add a,c
        jr vs_1
vs_2:   srl a
        srl a
        srl a
        srl a
        ret

; A = vol (0..15), B = cvol (0..15) -> A = vol*cvol/15
vol_scale:
        ld c,a
        ld a,b
        cp 15
        ld a,c
        ret z
        ; multiply
        xor a
        ld d,c
vsc_1:  dec b
        jp m,vsc_2
        add a,d
        jr vsc_1
vsc_2:  ; divide by 16 approx
        srl a
        srl a
        srl a
        srl a
        ret

; ---- drums: type 1 kick, 2 snare, 3 hat; k = tick index
drum_tick:
        ld a,(ix+C_DRUMK)
        ld c,a                  ; k
        ld a,(ix+C_DRUMT)
        cp 1
        jr z,dr_kick
        cp 2
        jr z,dr_snare
        ; hat
        ld a,c
        cp 4
        jp nc,dr_end
        ld hl,hat_vol
        ld e,c
        ld d,0
        add hl,de
        ld a,(hl)
        ld (ix+O_VOL),a
        ld (ix+O_TONEOFF),1
        ld (ix+O_NOISE),1
        xor a
        ld (ix+O_HW),a
dr_hatper:
        ld a,120
        ld (ix+O_PER),a
        xor a
        ld (ix+O_PER+1),a
        ld a,1
        ld (noise_per),a
        jr dr_next
dr_kick:
        ld a,c
        cp 7
        jp nc,dr_end
        ld hl,kick_vol
        ld e,c
        ld d,0
        add hl,de
        ld a,(hl)
        ld (ix+O_VOL),a
        ; period = 180 + 90*k (fast downward sweep)
        ld a,c
        ld l,a
        ld h,0
        ld d,h
        ld e,l
        add hl,hl
        add hl,de               ; *3
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,hl
        add hl,de
        add hl,de               ; 32*3k + 2k = 98k? recompute simply below
        ; use table instead
        ld hl,kick_per
        add hl,de
        add hl,de
        ld a,(hl)
        ld (ix+O_PER),a
        inc hl
        ld a,(hl)
        ld (ix+O_PER+1),a
        xor a
        ld (ix+O_TONEOFF),a
        ld (ix+O_HW),a
        ld a,c
        cp 1
        ld a,0
        jr nc,dr_k1
        ld a,1                  ; click noise on first tick
dr_k1:  ld (ix+O_NOISE),a
        ld a,5
        ld (noise_per),a
        jr dr_next
dr_snare:
        ld a,c
        cp 8
        jp nc,dr_end
        ld hl,snare_vol
        ld e,c
        ld d,0
        add hl,de
        ld a,(hl)
        ld (ix+O_VOL),a
        ld hl,snare_per
        add hl,de
        add hl,de
        ld a,(hl)
        ld (ix+O_PER),a
        inc hl
        ld a,(hl)
        ld (ix+O_PER+1),a
        xor a
        ld (ix+O_TONEOFF),a
        ld (ix+O_HW),a
        ld (ix+O_NOISE),1
        ld a,6
        ld (noise_per),a
        jr dr_next
dr_next:
        inc (ix+C_DRUMK)
        jp ct_mute
dr_end:
        xor a
        ld (ix+C_DRUMT),a
        ; back to the channel's own voice this tick
        jp chan_tick_resume
chan_tick_resume:
        ld a,(ix+C_STATE)
        or a
        jp z,ct_o_silent
        ld a,(ix+C_OUTVOL)
        or a
        jp z,ct_o_silent
        jp ct_output_resume
ct_output_resume:
        ; same as normal output but without re-checking drums
        ld (ix+O_VOL),a
        ld a,(ix+C_PER)
        ld (ix+O_PER),a
        ld a,(ix+C_PER+1)
        ld (ix+O_PER+1),a
        xor a
        ld (ix+O_TONEOFF),a
        ld (ix+O_NOISE),a
        ld (ix+O_HW),a
        ld a,(ix+C_FLAGS)
        and 4
        jr z,cr_1
        ld (ix+O_HW),1
cr_1:   jp ct_mute

kick_vol:  db 15,15,14,12,9,6,3
kick_per:  dw 150,300,480,680,880,1080,1280
snare_vol: db 15,14,12,10,8,6,4,2
snare_per: dw 220,260,300,340,380,420,460,500
hat_vol:   db 10,7,4,2

; =====================================================================
;  Write AY registers
; =====================================================================
ay_write:
        ld a,(edit_mode)
        or a
        jr nz,aw_1
        ld a,(paused)
        or a
        jr z,aw_1
        call ay_silence
        ret
aw_1:   ld hl,0
        ld (hw_used),hl
        xor a
        ld (hw_used),a
        ; periods
        ld ix,chan0
        ld d,(ix+O_PER)
        xor a
        call ay_set
        ld d,(ix+O_PER+1)
        ld a,1
        call ay_set
        ld ix,chan1
        ld d,(ix+O_PER)
        ld a,2
        call ay_set
        ld d,(ix+O_PER+1)
        ld a,3
        call ay_set
        ld ix,chan2
        ld d,(ix+O_PER)
        ld a,4
        call ay_set
        ld d,(ix+O_PER+1)
        ld a,5
        call ay_set
        ld a,(noise_per)
        ld d,a
        ld a,6
        call ay_set
        ; mixer: bit n = 1 disables. tone A bit0, noise A bit3
        ld e,$3F
        ld ix,chan0
        ld b,0
        call mix_chan
        ld ix,chan1
        ld b,1
        call mix_chan
        ld ix,chan2
        ld b,2
        call mix_chan
        ld d,e
        ld a,7
        call ay_set
        ; volumes
        ld ix,chan0
        ld c,8
        call vol_chan
        ld ix,chan1
        ld c,9
        call vol_chan
        ld ix,chan2
        ld c,10
        call vol_chan
        ; hardware envelope
        ld a,(hw_used)
        or a
        ret z
        ld hl,(hw_per)
        ld d,l
        ld a,11
        call ay_set
        ld d,h
        ld a,12
        call ay_set
        ld a,(hw_trig)
        or a
        ret z
        xor a
        ld (hw_trig),a
        ld a,(hw_shape)
        ld d,a
        ld a,13
        call ay_set
        ret

; E = mixer, B = channel index, IX = channel
mix_chan:
        ld a,(ix+O_VOL)
        or a
        ret z                   ; silent: leave both disabled
        ld a,(ix+O_TONEOFF)
        or a
        jr nz,mx_1
        ; enable tone: clear bit B
        ld a,b
        call bit_mask
        cpl
        and e
        ld e,a
mx_1:   ld a,(ix+O_NOISE)
        or a
        ret z
        ld a,b
        add a,3
        call bit_mask
        cpl
        and e
        ld e,a
        ret
bit_mask:                       ; A = bit -> A = mask
        ld c,a
        ld a,1
        inc c
bm_1:   dec c
        ret z
        add a,a
        jr bm_1

vol_chan:
        ld a,(ix+O_HW)
        or a
        jr z,vc_1
        ld a,(ix+O_VOL)
        or a
        jr z,vc_1
        ld a,(ix+C_MUTE)
        or a
        jr nz,vc_1
        ld a,1
        ld (hw_used),a
        ; envelope period = tone period / hwdiv
        ld l,(ix+C_PER)
        ld h,(ix+C_PER+1)
        ld a,(ix+C_HWDIV)
        or a
        jr z,vc_h1
        cp 32
        jr nz,vc_h2
        ld b,5
        jr vc_h3
vc_h2:  cp 16
        jr nz,vc_h1
        ld b,4
vc_h3:  srl h
        rr l
        djnz vc_h3
        jr vc_h4
vc_h1:  srl h
        rr l
        srl h
        rr l
        srl h
        rr l
        srl h
        rr l
vc_h4:  ld a,h
        or l
        jr nz,vc_h5
        inc l
vc_h5:  ld (hw_per),hl
        ld d,$10
        ld a,c
        call ay_set
        ret
vc_1:   ld d,(ix+O_VOL)
        ld a,c
        call ay_set
        ret

; ---------------------------------------------------------------- 50 Hz interrupt
; Plays one tracker tick per frame, so tempo is exact even when drawing takes
; more than one frame.
isr:
        push af
        push bc
        push de
        push hl
        push ix
        ld a,(edit_mode)
        or a
        jr z,isr_p
        ; edit mode: the song does not advance, but auditioned notes keep sounding
        ld ix,chan0
        call chan_tick
        ld ix,chan1
        call chan_tick
        ld ix,chan2
        call chan_tick
        jr isr_ay
isr_p:  ld a,(paused)
        or a
        call z,player_frame
isr_ay: call ay_write
        ld hl,tick_count
        inc (hl)
        pop ix
        pop hl
        pop de
        pop bc
        pop af
        ei
        ret
