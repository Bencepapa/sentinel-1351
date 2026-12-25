; The level menu's part that is not in the TITLE package (which has no room): the choice of a
; row, and the last one, ENHANCED ON / OFF: the enhanced look (gray stars, the sun, the planet, the
; radar's heights), what key E switches in flight. Bank 1 keeps this page (MENUB1); title_openselect
; copies it to MENUAT, in the fighters' shape slots, idle until a game has begun, and
; sets SHLT to no type, so that they are filled again.
MENUAT   = $6100
MENUROWS = 5            ; the row below the five levels
        * = MENUAT
; The menu opens: the first level is chosen (X; MENUROW is 0 in bank 1).
MENUOPEN:
        LDX #0
        LDA #$17
        JSR title_optionink
; The item's ON or OFF.
MENUSHOW:
        LDX #TITLEONINDEX
        LDA V2OFF
        BEQ menu_show
        LDX #TITLEOFFINDEX
menu_show:
        JMP title_print

; Fire: a level is taken, or the look changed.
MENUFIRE:
        LDA MENUROW
        CMP #MENUROWS
        BEQ menu_look
        INC TITLEMENU
        RTS
menu_look:
        LDA V2OFF
        EOR #1
        STA V2OFF
        LDA #15         ; its colours: a row a frame
        STA V2ROW
        BNE MENUSHOW

; A frame of the confirm.
MENUCONFIRM:
        INC TITLEAGE
        LDA TITLEAGE
        CMP #3
        BNE MENUCOLORS
        LDX #MENUROWS   ; blank the ink during the phasor flash; only the level taken gets
menu_hide:
        LDA #$10        ; fresh ink
        JSR title_optionink
        DEX
        BPL menu_hide
        LDA #$1F
        STA $D418
        RTS

; Fire down: no move (a new row and the item's word together would take too long).
title_move:
        LDA TITLEPORT
        AND #$10
        BNE menu_done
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
        LDX #MENUROWS
        LDA CURY
title_findrow:
        CMP TITLELIMIT-1,X
        BCS title_foundrow
        DEX
        BNE title_findrow
title_foundrow:
        CPX MENUROW
        BEQ title_same
        TXA
        PHA
        LDX MENUROW
        LDA #$19
        JSR title_optionink
        PLA
        TAX
        STX MENUROW
        CPX #MENUROWS
        BEQ title_newrow
        STX DIFF
title_newrow:
        LDA #$17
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

; The same row: the frame has time for a row of colours.
title_same:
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

MENUROW: .BYTE 0
TITLEOPTIONLO: .BYTE <$44F0,<$4540,<$4590,<$45E0,<$4630,<$4680
TITLEOPTIONHI: .BYTE >$44F0,>$4540,>$4590,>$45E0,>$4630,>$4680
TITLELIMIT: .BYTE $66,$76,$86,$96,$A6
MENUEND:
