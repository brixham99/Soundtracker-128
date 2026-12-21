; ---------------------------------------------------------------- song format "ST12" (fixed, $A000)
SONG      equ $A080             ; moved up: variables end at ~$A03E
SONG_LEN  equ 7452
S_MAGIC   equ SONG+0
S_TITLE   equ SONG+5
S_SPDA    equ SONG+21
S_SPDB    equ SONG+22
S_ORDLEN  equ SONG+23
S_LOOP    equ SONG+24
S_NPAT    equ SONG+25
S_ORDER   equ SONG+28
S_INST    equ SONG+92
S_ENV     equ SONG+284
S_PATS    equ SONG+540
MAXPAT    equ 24
ROWS      equ 32
NINST     equ 12
; loader communication block (just above the song, below the IM2 table)
CM_ACT    equ $BDF0      ; action returned to BASIC: 0 quit, 1 load song, 2 save song
CM_WARM   equ $BDF1      ; BASIC sets 1 before re-calling after LOAD/SAVE
CM_STAT   equ $BDF2      ; BASIC result: 1 loaded, 2 load error, 3 saved
