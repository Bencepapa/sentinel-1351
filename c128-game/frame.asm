; The frame around the chosen group during an approach (issue #3): a dashed rectangle, sprite 1
; (the phasors' shot, idle then), where the group is as seen from the ship: sideways and up its offset
; divided by its depth, 512 pixels for 1, about what the stars turn by. Out of the view it waits at
; the edge on the group's side; behind the ship there is none. Part of the enhanced look (key E).
; It is worked out after the approach's passes in the 3D view (APVIEW, build.py), and only if there is
; time; sky.asm shows it with the sun (SKENA). Its picture is in the planet's shape slot, which is idle too.
;
; It runs where only init code was: the cockpit's old EXIT and START, ENDINIT and TITLESTORE. Those hold a part of the
; packed title or the code itself until then, so bank 1 keeps these three pieces (FRAMEB1, build.py) and
; the level menu puts them there (menu.asm, MENUOPEN).
NL      = $FB           ; the offset, 16 bits (CSRC, CDST: free here)
NH      = $FC
FDL     = $FD           ; the depth
FDH     = $FE
        * = CKEXITFREE
FRAME:  LDA SHLT        ; (sky.asm is not there, or the original look)
        BPL fr_no
        JSR sk_a4       ; (the sun's place in the next frame: the approach's passes go first)
        LDA V2OFF
        BNE fr_no
        LDA $D012       ; (it takes ~15 lines: late, it stays where it is)
        CMP #170
        BCS fr_late
        LDA SYSHP+1     ; the long range scanner is broken: no mark on the radar either
        BEQ fr_off
        LDA GSEL
        ASL A
        TAX
        LDA ENZ,X
        STA FDL
        LDA ENZ+1,X
        SBC #$85        ; (the carry is clear: $86)
        BCC fr_off      ; behind the ship
        STA FDH
        LDA #$A0        ; across: from $88A0
        JSR FRAXIS
        ADC #30         ; (level and straight ahead: around the resting crosshair)
        STA SHOTX       ; (SPRCROSS puts these into sprite 1 in the next frame)
        LDA #0
        ROL A
        STA SHOTXH
        TXA             ; up and down: from $8890
        ADC #6
        TAX
        LDA #$90
        JSR FRAXIS
        JMP fr_end
fr_off: LDA #0
        STA SHOTSHP
fr_late:LDA SHOTSHP     ; shown: its shape is in SHOTSHP
        AND #2
        ORA SKENA
        STA SKENA
fr_no:  RTS
FRAMEE:
        * = TITLESTORE
; The offset of slot X's coordinate from $88xx (A: xx) by the depth: 1-255, 128 is straight ahead; carry clear.
FRAXIS: STA DT0
        SEC
        LDA ENX,X
        SBC DT0
        STA NL
        LDA ENX+1,X
        SBC #$88
        PHP
        BCS fa_1
        STA NH
        SEC
        LDA #0
        SBC NL
        STA NL
        LDA #0
        SBC NH
fa_1:   CMP #$20
        BCS fa_max
        ASL NL          ; 4 times the offset and 7 bits of the quotient: 512 times
        ROL A
        ASL NL
        ROL A
        CMP FDH
        BCS fa_max
        STA NH
        LDA #2          ; (its first 1 comes out after 7 bits)
        STA DT0
fa_2:   ASL NL
        ROL NH
        SEC
        LDA NL
        SBC FDL
        TAY
        LDA NH
        SBC FDH
        BCC fa_3
        STA NH
        STY NL
fa_3:   ROL DT0
        BCC fa_2
        LDA DT0
        JMP fa_end
fa_max: LDA #127
        JMP fa_end
FRAXISE:
        * = CKSTARTFREE
fa_end: PLP
        BCS fa_5
        EOR #$FF
        ADC #1
fa_5:   CLC
        ADC #128
        CLC             ; (from the left the sum wraps)
        RTS
fr_end: CMP #100        ; inside the view: lines 90-191
        BCS fr_1
        LDA #100
fr_1:   CMP #160
        BCC fr_2
        LDA #160
        CLC
fr_2:   ADC #246        ; - 10
        STA SHOTY
        LDA #SKYPLA-140 ; ($8C)
        STA SHOTSHP
        JSR fr_late
        LDA #$6E        ; twice as wide and high,
        STA SKYOR+2
        STA SKYOR+3
        LDA $D01C       ; in one colour, the blip's
        AND #$FD
        STA $D01C
        LDA #3
        STA $D028
        LDA #FRAMEPIC   ; (its picture, 8 bytes a frame)
        JMP sk_pc
FRAMEND:
        * = ENDINIT+1   ; (its first byte is the loader's chunk)
; Is there time for the approach's next pass (APPASSES)? Carry set: yes. Every 16th (the scanner's readings) takes
; 60-90 lines, the others 8-40. (The cockpit begins any pass until line 112: with the sun's sprites, set
; up before it, that was half the original's pace.) Near the end the fighters' shapes need the time (V2BUSY).
APLIM:  LDX #110
        LDA V2NEAR
        BNE al_1
        LDY APCNT
        DEY
        TYA
        AND #15
        BEQ al_1
        LDX #150
al_1:   CPX $D012
        RTS
APLIME:
