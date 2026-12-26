; The sun and the planet in the 3D view (issue #5), and the switch for the enhanced view
; (gray stars, issue #6; the sun; the planet; the radar's heights): key E.
;
; While no fighters are about the fighters' 15 shape slots ($6000-$63BF, the bitmap behind
; the text rows) are idle. V2SKY (v2.asm) fills them from bank 1 with this code (ten slots
; that are never shown), the sun (four) and the planet (one); SHLT = $80 says so. V2VICE
; calls SKY at the end of SPRCROSS, once a frame, only while nothing else is going on
; (V2BUSY), and V2WAIT SKYEND below the view. Then the squadron's shapes are loaded again.
;
; The sun: sprites 3, 5, 6 and 2, twice as wide and high, behind the bitmap: the stars pass in
; front of it (3 is the right gun, but only from line 194 down). The planet: sprite 4, from the
; 12 sectors around it: small, next to it twice as large; not in an approach, where sprite 4 is
; the blip on the radar. Both are far away: sideways they move exactly as the steering moves the
; stars (SHX), out of the view and all the way round (1024 pixels, about 8.5 s). Up and down they
; only give way to the crosshair, by 43 lines: a sprite cannot begin above line 93, where this
; code has set it up, and the stars' turning up or down has no end. Below, the view's end cuts the
; sun off (SKYEND). The torpedo borrows sprites 1 and 2: no sun then.
SKYAT   = $6000
SKYSUN  = $8A           ; the shapes' pointers
SKYPLA  = $8E
SKYPC   = 3             ; the planet: cyan (and blue, $D025)
SKYY    = 93            ; the sun's highest place
; what must last while the code is not there: in the screen matrix's unused end
SKH     = $47E8         ; how far the view has turned, 0-1023 pixels
SKHH    = $47E9
SKV     = $47EA         ; up and down, half lines
SKSEC   = $47EB         ; the sector they are for, + 1
SKPX    = $47EC         ; the last frame's SHX (it comes every other frame: half a step in each)
SKFR    = $47EE         ; the planet's turn
SKREC   = $47F0         ; the sector's record (sky.py): the sun's x, the planet's x, y, its bit
                        ; ($10, or 0: not in sight), the same if large, the sun's side of it
        * = SKYAT
SKY:    CLC             ; ($18: a new game's first frame erases stars that have no place yet, at 0, 0:
                        ; the two highest bits of this byte)
        LDX #9          ; ---- the sprites, as worked out in the last frame
sk_a1:  LDA SKR,X
        STA $D004,X
        DEX
        BPL sk_a1
        LDA $D010
        AND #$83
        ORA SKMSB
        STA $D010
        LDX #3
sk_a2:  LDY SKYREG,X    ; (SPRENEMY and SKYEND have cleared the bits)
        LDA $D000,Y
        ORA SKYOR,X
        STA $D000,Y
        DEX
        BPL sk_a2
        LDA #6          ; blue; red
        STA $D025
        LDA #2
        STA $D026
        LDX #3
sk_a3:  LDY SKYSPR,X
        TXA
        CLC
        ADC #SKYSUN
        STA SPRPTR,Y
        LDA #7          ; yellow
        STA $D027,Y
        DEX
        BPL sk_a3
        LDA VICENA
        ORA SKENA
        STA VICENA
        LDA APPR        ; (in an approach the rest comes after its passes: FRAME, frame.asm)
        BNE sk_r
        LDA #SKYPLA
        STA SPRPTR+4
        LDA #SKYPC
        STA $D02B
sk_a4:  LDA PAUSED
        BNE sk_r

        LDA V2KEY       ; ---- E pressed: the other look, a row of colours a frame
        AND #$40        ; (0 while held)
        CMP SKYEP
        BEQ sk_nk
        STA SKYEP
        BCS sk_nk       ; ($40: released)
        LDA V2OFF
        EOR #1
        STA V2OFF
        LDA #15
        STA V2ROW
sk_nk:  LDA V2ROW
        BEQ sk_nr
        JSR SKYROW
sk_nr:  LDA #0
        STA SKENA
        STA SKMSB
        LDA V2OFF
        BEQ sk_on
sk_r:   RTS

sk_on:  LDA M_SELY      ; ---- another sector: its record, the view straight ahead again
        ASL A
        ASL A
        ADC M_SELY
        ASL A
        ADC M_SELX
        ADC #1
        CMP SKSEC
        BEQ sk_tr
        STA SKSEC
        LDX #0
        STX SKH
        STX SKHH
        STX SKPX
        ASL A           ; 8 bytes each, from SKYSB
        ASL A
        ASL A
        STA CSRC
        LDA #SKYSH
        ADC #0
        STA CSRC+1
        LDA #<SKREC-248 ; (B1GETY from 248: record sector + 1 is 8 further, SKYSB 256 lower)
        STA CDST
        LDA #>SKREC-248
        STA CDST+1
        JSR SKYGET
sk_tr:  LDA SHX         ; ---- turning
        TAX
        CLC
        ADC SKPX
        STX SKPX
        LDX #0
        CMP #$80
        BCC sk_t1
        DEX             ; (to the left)
        CLC
sk_t1:  ADC SKH
        STA SKH
        TXA
        ADC SKHH
        AND #3
        STA SKHH
        LDA #175        ; up and down: against the crosshair (84-171), half a line a frame
        SEC
        SBC CURY
        CMP SKV
        BEQ sk_t3
        BCS sk_t2
        DEC SKV
        BNE sk_t3       ; (always)
sk_t2:  INC SKV
sk_t3:  LDA SKV
        LSR A
        CLC
        ADC #SKYY
        STA SKR+3       ; ---- the sun
        STA SKR+7
        ADC #42
        STA SKR+9
        STA SKR+1
        LDA sprcj+1     ; (not while the torpedo flies)
        CMP #<SPRCROSS
        BNE sk_np
        LDA SKREC
        LDY #$48
        JSR SKYX
        STX SKR+2
        STX SKR+8
        LDA SKREC
        ADC #48         ; (the carry is clear)
        LDY #$24
        JSR SKYX
        STX SKR+6
        STX SKR
sk_np:  LDA #$6C        ; ---- the planet
        STA SKYOR+1
        STA SKYOR+2
        STA SKYOR+3
        LDX APPR        ; (sprite 4 is the blip: where the cockpit has it)
        BEQ sk_p1
        LDA ESH
        STA SKR+4
        LDA ESH+1
        STA SKR+5
sk_p0:  RTS             ; (and sprite 1 frames the chosen group: frame.asm)
sk_p1:  LDX M_DEAD+4    ; not once it is lost
        BNE sk_p0
        LDY SKREC+3     ; ($10)
        BEQ sk_p0
        LDA #$7C
        STA SKYOR+1
        LDA SKREC+4
        ORA #$6C
        STA SKYOR+2
        STA SKYOR+3
        LDA SKREC+2
        CLC
        ADC SKR+3
        STA SKR+5
        LDA SKREC+1
        JSR SKYX
        STX SKR+4

        LDA SKREC+5     ; it turns: 16 pictures of 64 bytes for each side, 8 bytes a frame,
sk_pc:  STA CSRC+1      ; over the ones that are shown
        INC SKFR
        LDA SKFR
        ASL A
        ASL A
        ROL CSRC+1
        ASL A
        ROL CSRC+1
        TAX
        CLC             ; (248 lower, as above)
        ADC #8
        STA CSRC
        LDA CSRC+1
        ADC #SKYPH
        STA CSRC+1
        TXA
        AND #$38
        CLC
        ADC #$88
        STA CDST
        LDA #$62
        STA CDST+1
SKYGET: LDX #1
        LDY #248
        JMP B1GETY

; A place (A, 0-255) and the turn: X = the sprite's x; its bits (Y) go into SKENA if it is in
; the picture, into SKMSB if x is 256 or more. Carry clear.
SKYX:   STY SKBITS
        CLC
        ADC SKH
        TAX
        LDA SKHH
        ADC #0
        AND #3
        BEQ sx_on       ; 0-255
        LSR A
        BNE sx_neg
        CPX #$58        ; 256-343
        BCC sx_msb
        CLC
        RTS
sx_neg: BCC sx_no       ; (-512 to -257)
        CPX #$D1        ; -47 to -1: the VIC's 457 to 503
        BCC sx_no
        TXA
        SBC #8
        TAX
sx_msb: LDA SKMSB
        ORA SKBITS
        STA SKMSB
sx_on:  LDA SKENA
        ORA SKBITS
        STA SKENA
        CLC
sx_no:  RTS

; Below the view (V2WAIT, instead of the wait for line 194). Nothing of the sun is shown from
; there on: a sprite once begun cannot be switched off, but moved away.
SKYEND: LDA $D010       ; (ready, so that all of it falls into the line's border)
        AND #$93
        TAX
        LDA #192
        JSR WAITLN
        LDY #0
        STX $D010
        STY $D004
        STY $D00A
        STY $D00C
        LDX #3
se_1:   LDY SKYREG,X
        LDA $D000,Y
        AND #$93
        STA $D000,Y
        DEX
        BPL se_1
        LDA #194
        JMP WAITLN

; Row V2ROW of the view (15 .. 1: rows 17 .. 3): its colours from bank 1 (grays, or all
; white) into COLORDATA, where every scene restores them from, and into the colour RAM.
; (From right to left: the tables are symmetrical.)
SKYROW: LDX V2ROW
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
        BEQ sk_r0
        ADC #3
sk_r0:  ADC #>SKYDC
        LDX CDST
        JSR ELVADR
        LDY #39
sk_r1:  JSR ELREAD
        STA (CDST),Y
        STA (CSRC),Y
        DEY
        BPL sk_r1
        DEC V2ROW
        RTS

SKYREG: .BYTE $1B,$1C,$17,$1D
SKYOR:  .BYTE $6C,$7C,$6C,$6C
SKYSPR: .BYTE 3,5,6,2
SKR:    .BYTE 0,0,0,0,0,0,0,0,0,0       ; $D004-$D00D
SKMSB:  .BYTE 0
SKENA:  .BYTE 0
SKBITS: .BYTE 0
SKYEP:  .BYTE 0         ; (0: E counts as held until it is seen released)
SKYENDE:
