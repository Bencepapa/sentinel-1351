; The level menu's part that is not in the TITLE package (which has no room): the choice of a
; row, and the two rows below the levels, in their own colours:
; - ENHANCED ON / OFF: the enhanced look (gray stars, the sun, the planet, the radar's heights), what
;   key E switches in flight.
; - SPEED SLOW / NORMAL / FAST (#10): 75, 100 or 125 % of the original's pace. Every rate is an amount a frame, an
;   operand in the code that does the work: SPEEDSET writes the chosen column of SPVAL into them. The
;   setting itself is read back from one of them (EFRAME's), so it needs no variable and outlives a reset.
; Bank 1 keeps these three pages (MENUB1); title_openselect copies them to MENUAT, in the fighters'
; shape slots, idle until a game has begun, and sets SHLT to no type, so that they are filled again.
MENUAT   = $6001        ; (byte 0 is a star's old place, 0,0, which the stars clear)
MENULOOK = 5            ; the rows below the five levels
MENUPACE = 6
        * = MENUAT
; The menu opens: the first level is chosen (MENUROW is 0 in bank 1). The speed is written again: a game
; left in a minefield leaves the stars' rate doubled.
MENUOPEN:
        LDX #MENUPACE
menu_o1:LDA MENUINK,X
        JSR title_optionink
        DEX
        CPX #MENULOOK
        BCS menu_o1
        LDX #0
        LDA #$17
        JSR title_optionink
        LDX #3          ; the frame's four pieces (frame.asm) into their places, idle since the init
menu_f1:TXA
        PHA
        LDA FCSRCLO,X
        STA CSRC
        LDA FCSRCHI,X
        STA CSRC+1
        LDA FCDSTLO,X
        STA CDST
        LDA FCDSTHI,X
        STA CDST+1
        LDY FCFROM,X
        LDX #1
        JSR B1GETY
        PLA
        TAX
        DEX
        BPL menu_f1
        LDX #2
menu_o2:LDA SPEFIRE,X
        CMP EFRAME+1
        BEQ menu_o3
        DEX
        BNE menu_o2
menu_o3:STX MENUSPD
        LDA #3
        STA MENUJOB
; The look's ON or OFF.
MENUSHOW:
        LDX #TITLEON
        LDA V2OFF
        BEQ menu_show
        LDX #TITLEOFF
menu_show:
        JMP title_print

; Fire: a level is taken, or a setting changed.
MENUFIRE:
        LDA MENUROW
        CMP #MENULOOK
        BEQ menu_look
        BCS menu_pace
        INC TITLEMENU
        RTS
menu_look:
        LDA V2OFF
        EOR #1
        STA V2OFF
        LDA #15         ; its colours: a row a frame
        STA V2ROW
        BNE MENUSHOW
menu_pace:
        LDX MENUSPD
        INX
        CPX #3
        BCC menu_p1
        LDX #0
menu_p1:STX MENUSPD
        LDA #3
        STA MENUJOB     ; (and its first step now)

; A step of what does not fit in one frame: the speed's word in two halves, then the rates; when
; none is left, a row of the view's colours.
MENUIDLE:
        LDY MENUJOB
        BNE menu_job
        JMP MENUCOLORS
menu_job:
        DEC MENUJOB
        LDX MENUSPD
        DEY
        BEQ SPEEDSET
        DEY
        BEQ menu_second
        LDA MENUWORD1,X
        TAX
        JMP title_print
menu_second:
        LDA MENUWORD2,X
        TAX
        JMP title_print

; The rates of speed MENUSPD (X), and the minefield's two operands in MINES' copy in bank 1.
SPEEDSET:
        LDA SPCOLUMN,X
        STA OLDV
        LDX #SPCOUNT-1
sp_next:LDA SPLO,X
        STA CDST
        LDA SPHI,X
        STA CDST+1
        TXA
        CLC
        ADC OLDV
        TAY
        LDA SPVAL,Y
        LDY #0
        STA (CDST),Y
        DEX
        BPL sp_next
        LDX #<MNSTARON+MINESTOB1
        LDA #>MNSTARON+MINESTOB1
        JSR ELVADR
        LDY MENUSPD
        LDA SPMINES,Y
        JSR ELWRITE
        LDX #<MNSTAROFF+MINESTOB1
        LDA #>MNSTAROFF+MINESTOB1
        JSR ELVADR
        LDA STARTK+7
        JMP ELWRITE

; A frame of the confirm.
MENUCONFIRM:
        INC TITLEAGE
        LDA TITLEAGE
        LDX #MENULOOK-1 ; blank the ink during the phasor flash (the two settings a frame later);
        LDY #0          ; only the level taken gets fresh ink
        CMP #3
        BEQ menu_hide
        LDX #MENUPACE
        LDY #MENULOOK
        CMP #4
        BNE MENUIDLE
menu_hide:
        STY OLDV
menu_h1:LDA #$10
        JSR title_optionink
        DEX
        BMI menu_h2
        CPX OLDV
        BCS menu_h1
menu_h2:LDA #$1F
        STA $D418
        RTS

; Fire down: no move (a new row and a setting's word together would take too long), and nothing at all in
; the frame that takes it.
title_move:
        LDA TITLEPORT
        AND #$10
        BEQ title_free
        LDA TITLEARM
        BNE title_taken
        JMP MENUIDLE
title_taken:
        RTS
title_free:
        LDA MPRES
        BEQ title_joy
        LDX MDX
        LDY MDY
        JMP title_apply
title_joy:
        LDA TITLEPORT
        AND #3
        TAX
        LDY TITLEJOYDY,X
        LDA TITLEPORT
        LSR A
        LSR A
        AND #3
        TAX
        LDA TITLEJOYDX,X
        TAX
title_apply:
        JSR CAPPLY
        LDX #MENUPACE
        LDA CURY
title_findrow:
        CMP TITLELIMIT-1,X
        BCS title_foundrow
        DEX
        BNE title_findrow
title_foundrow:
        CPX MENUROW
        BNE title_other
        JMP MENUIDLE    ; the same row: the frame has time for more
title_other:
        TXA
        PHA
        LDX MENUROW
        LDA MENUINK,X
        JSR title_optionink
        PLA
        TAX
        STX MENUROW
        CPX #MENULOOK
        BCS title_newrow
        STX DIFF
title_newrow:
        LDA MENUINKON,X
title_optionink:
        LDY TITLEOPTIONLO,X
        STY CDST
        LDY TITLEOPTIONHI,X
        STY CDST+1
        LDY #39
title_inkrow:
        STA (CDST),Y
        DEY
        BPL title_inkrow
menu_done:
        RTS

; Row V2ROW of the view's colours, as SKYROW (sky.asm).
MENUCOLORS:
        LDX V2ROW
        BEQ menu_done
        LDA ROWCL-1,X
        STA CSRC
        STA CDST
        LDA ROWCH-1,X
        TAY
        CLC
        ADC #>COLORDATA
        STA CDST+1
        TYA
        ADC #$D8
        STA CSRC+1
        TYA
        LDX V2OFF       ; the second table: all white
        BEQ menu_c0
        ADC #3
menu_c0:
        ADC #>SKYDC
        LDX CDST
        JSR ELVADR
        LDY #39
menu_c1:
        JSR ELREAD
        STA (CDST),Y
        STA (CSRC),Y
        DEY
        BPL menu_c1
        DEC V2ROW
        RTS

TITLEJOYDX: .BYTE 0,$FD,3,0
TITLEJOYDY: .BYTE 0,$FE,2,0
MENUROW: .BYTE 0
MENUJOB: .BYTE 0
MENUSPD: .BYTE 0
MENUINK:  .BYTE $19,$19,$19,$19,$19,$16,$16     ; brown levels, blue settings
MENUINKON:.BYTE $17,$17,$17,$17,$17,$13,$13     ; the chosen one: yellow, cyan
MENUWORD1:.BYTE TITLESLOW1,TITLENORMAL1,TITLEFAST1
MENUWORD2:.BYTE TITLESLOW2,TITLENORMAL2,TITLEFAST2
TITLEOPTIONLO: .BYTE <$44C8,<$4518,<$4568,<$45B8,<$4608,<$4658,<$46A8
TITLEOPTIONHI: .BYTE >$44C8,>$4518,>$4568,>$45B8,>$4608,>$4658,>$46A8
TITLELIMIT: .BYTE $5E,$6E,$7E,$8E,$9C,$A7
; The frame's pieces (build.py, FRAMECOPY): the pointers are 256 less the length lower.
; FRAMECOPY
; The operands and their columns, slow, normal, fast (build.py, SPEEDS):
; SPEEDDATA
MENUEND:
