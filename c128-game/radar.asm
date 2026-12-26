; The radar with heights (issue #4, after Elite): in place of the cockpit's RADAR ... MKDY, at
; the same size (build.py). A ship is the original's mark, an H of 3 x 3 points, on a stem. The
; stem's foot is the ship's place on our plane, where the original's mark is (across: x, down:
; depth); the H is as high above it or as low below it as the ship: 8 units a row, inside the box.
; The stem stops a free row before the H, so that the H stays an H; within 2 rows there is none.
; Long range: the groups' heights, by the scale of their depths. Key E's original look
; (V2OFF): the H on the plane.
; MKI, 3 bytes (with MKX0, MKY0): the stems' ends, rows of the bitmap. While a mark is drawn DT0
; counts its rows and DT1 is what a point becomes.
RADAR:  LDY RSLOT
        BCC rd0         ; (a pass is in two halves, a frame each: build.py, RADAR_TIME)
        INY             ; the second: the mark that waits longest for its turn: the one that
        CPY #3          ; went may have lain on it
        BCC rd8
        LDY #0
rd8:    LDA RBON,Y
        BEQ rdx
        JMP MARKER
rd0:    DEY
        BPL rd1
        LDY #$02
rd1:    STY RSLOT
        LDA RBON,Y      ; the old mark goes
        BEQ rd2
        JSR MERASE
        LDA #$00
        STA RBON,Y
rd2:    TYA
        ASL A
        TAX
        LDY #0          ; across
        JSR RRANGE
        BCC rdx
        BNE rd3
        LDY #4          ; x 16 / 256: the offset / 16
        JSR RSHIFT
        BPL rd4         ; (always: 0-64)
rdx:    RTS             ; (off the radar)
rd3:    LSR A
        LSR A
rd4:    CLC
        ADC #$2D
        LDY RSLOT
        STA RBX,Y
        TXA             ; the depth: 12 bytes on (the carry is clear)
        ADC #12
        TAX
        LDY #2
        JSR RRANGE
        BCC rdx
        BNE rd5
        LDY SYSHP+2     ; the short range scanner is broken
        BEQ rdx
        LDY #2
        JSR RSHIFT
        BPL rd6         ; (always: 0-32)
rd5:    LDY SYSHP+1     ; the long range scanner is broken
        BEQ rdx
        LDY RSLOT
        LDA GSIZE,Y     ; (no such group)
        BEQ rdx
        LDA DT1
        LSR A
        LSR A
        LSR A
rd6:    LDY RSLOT
        EOR #$FF        ; $B1 - A
        SEC
        ADC #$B1
        STA RBY,Y
        LDA V2OFF       ; ---- the height, in rows below the mark's middle
        EOR #1
        BEQ rh4         ; (the original look: 0)
        LDA ENY-12,X    ; (the carry is set)
        SBC #$90
        STA DT0
        LDA ENY-11,X
        SBC #$88
        LDY LRMODE
        BEQ rh1
        STA DT0
        LDA #$00
        SBC #$00        ; (its sign)
rh1:    LDY #5          ; x 32 / 256: / 8
        JSR RSHIFT
        BMI rh4         ; above: the box ends it
        CMP #12         ; below: 12 at most, for the time
        BCC rh4
        LDA #12
rh4:    LDY RSLOT
        SEC             ; the stem's end: 1 below the mark's top is its middle
        ADC RBY,Y
        CMP #146        ; inside the box
        BCS rh5
        LDA #146
rh5:    CMP #181
        BCC rh6
        LDA #180
rh6:    STA MKI,Y
        STA RBON,Y      ; (not 0)
        JMP MARKER

; The coordinate at ENX,X and the radar's range for it (Y: 0 across, 2 depth): C clear outside,
; else DT1 (A) and DT0 the offset; Z set: close range.
RRANGE: SEC
        LDA ENX,X
        SBC RRLOW,Y
        STA DT0
        LDA ENX+1,X
        SBC RXLO,Y      ; ($307C / $30B7: $86, $82 close, $01 long range, self-modified by $3194)
        STA DT1
        BCC rr9
        LDA RRLOW,Y
        SBC ENX,X
        LDA RXHI,Y      ; ($3089 / $30C4: $8A / $FE)
        SBC ENX+1,X
rr9:    LDA DT1
        LDY LRMODE
        RTS
RRLOW:  .BYTE $A0,0,$01
RSHIFT: ASL DT0         ; A and DT0 (16 bits) Y places to the left; N: A's sign
        ROL A
        DEY
        BNE RSHIFT
        TAY
        RTS

; Slot Y's mark ($3166 / $3138), colour 3, leaving colour 2 (the box, the circle) alone
; ($EF53 / $EEE6): runs of points downwards: the H's sides, its middle, the stem.
MARKER: LDA #$FF
        .BYTE $2C       ; (BIT: skips the LDA)
MERASE: LDA #$00
        STA MKE
        STY MKY
        LDA RBX,Y
        STA POSX
        LDX MKI,Y       ; the H at the ship's height
        DEX
        STX POSY
        JSR MKRUN3
        INC POSX
        INC POSX
        JSR MKRUN3
        DEC POSX
        INC POSY
        LDA #0
        JSR MKRUN
        LDX MKY         ; the stem, two rows from the H's middle bar: the H stays an H
        LDA RBY,X
        SEC
        SBC POSY
        BCC mk0
        INC POSY        ; above: from the H down to our plane
        INC POSY
        INC POSY
        BCS mk1
mk0:    LDY RBY,X       ; below, or level: from our plane down to the H
        INY
        STY POSY
        EOR #$FF
mk1:    SBC #2          ; the rows less 1 (the carry: 1 less from below)
        BCC mk6         ; (none: the H is that near)
        JSR MKRUN
mk6:    LDY MKY
        RTS
MKRUN3: LDA #2          ; (A: the rows less 1)
MKRUN:  STA DT0
        JSR PIXADDR
        LDA MKE
        AND MASK3,X
        STA DT1
mk2:    LDA (PTR),Y
        EOR #$AA        ; (colour 2)
        AND MASK3,X
        BEQ mk3
        LDA (PTR),Y
        AND CLEARM,X
        ORA DT1
        STA (PTR),Y
mk3:    LDA PTR         ; the next row
        AND #7
        CMP #7
        BCS mk4
        INC PTR
        BCC mk5
mk4:    LDA PTR         ; (+ 313: the carry is set)
        ADC #$38
        STA PTR
        LDA PTR+1
        ADC #1
        STA PTR+1
mk5:    DEC DT0
        BPL mk2
        RTS
MASK2:  .BYTE $80,$20,$08,$02
