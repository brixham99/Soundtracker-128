' SOUNDTRACKER 128 - Optica Technology Design
' Loads the machine code at 32768 and runs it.  When the player asks to
' LOAD or SAVE a song it returns here, and is then called again (warm).
CLEAR 32767
BORDER 0: PAPER 0: INK 7: CLS
LOAD "" CODE
SCREEN 1
POKE 48625,0
REPEAT
  CALL 32768
  LET a=PEEK 48624
  IF a=1
    BORDER 0: PAPER 7: INK 0: CLS
    LET ok=1
    TRY
      LOAD "" CODE 41088
    CATCH
      LET ok=0
    ENDTRY
    IF ok=1
      POKE 48626,1
    ENDIF
    IF ok=0
      POKE 48626,2
    ENDIF
    BORDER 0: PAPER 0: INK 7: CLS
    SCREEN 1
  ELSEIF a=2
    LET n$=""
    FOR i=0 TO 9
      LET c=PEEK (40965+i)
      IF c>32
        LET n$=n$+CHR$ c
      ENDIF
    NEXT
    IF n$=""
      LET n$="SONG"
    ENDIF
    BORDER 0: PAPER 7: INK 0: CLS
    PRINT "SAVING ";n$
    SAVE n$ CODE 41088,7452
    POKE 48626,3
    BORDER 0: PAPER 0: INK 7: CLS
    SCREEN 1
  ENDIF
  POKE 48625,1
UNTIL a=0
DEF PROC start
RUN
ENDPROC
