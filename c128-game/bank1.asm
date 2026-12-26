; Bank 1, the store (briefs/memory-overlay-plan.md, 5.1/5.2).
;
; The copy stub lives in common RAM at the bottom of the stack page (zero page
; and the stack page are common to both banks for every RCR; the game's stack
; never goes below $01EA). STA $FF02 loads the CR from PCRB ($7F: bank 1, all
; RAM), STA $FF01 from PCRA ($3E: the game's bank 0); the value stored is
; ignored, A keeps the byte. The opcodes after STA $FF02 are fetched in bank 1:
; every bank switch is inside the stub. Interrupts are off (the game's state):
; no transfer runs while the tunnel's raster IRQ is enabled. An NMI (RESTORE)
; during a transfer finds bank 1's vectors pointing at NMIB1, an RTI.
;
; The game never returns to BASIC (2026-11-17: RUN/STOP does nothing), so none of
; BASIC's state is kept: no copy of $0200-$1BFF or of the stub's page; the PCRs
; and bank 1's vectors are set, not saved; BASIC 7's string area at the top of
; bank 1 is not reserved.
;
; Bank 1 ($0000-$03FF is common RAM, not separate):
;   ENDB1SNAP $2C00      the reset snapshot, then the ending's payload (build.py)
;   B1STREAM $6400-$66FF the movement streams $8100-$83FF (the reset)
;   B1MINES $7000-$7CFF  the MINES package (overlay.asm)
;   B1ENDING $7E00-$85FF the ENDING package (ending.asm)
;   B1TITLE $8600        the TITLE package (title.asm)
;   SKYB1 $9400-$B1FF    the sun, the planet, the view's grays, menu.asm, frame.asm (sky.py; boot.asm puts them here)
;   $FFFA-$FFFF          the NMI/RESET/IRQ vectors: NMIB1
;   free: $0400-$2BFF, the payload's end-$63FF, $6700-$6FFF, $7D00-$7DFF,
;   after B1TITLE-$93FF, $B200-$FEFF, $FF05-$FFF9 ($FF00-$FF04 are the MMU's in every bank)
OEZP = $2D              ; energy.asm: the code and data in zero page (copied as OEZP-1,X for X = n..1)
OEZPCOPY = 149          ; (bytes copied from the payload's padding at init; build.py checks)
B1STREAM = $6400        ; $8100-$83FF, the type-1 movement streams the mines borrow
B1MINES = $7000         ; the MINES package (S1 at $EA16), as decoded at init
B1ENDING = $7E00        ; the ENDING package (S1 at ENDPKG), ENDPKGPAGES pages from its staging
B1TITLE = $8600         ; the TITLE package (S1 at TITLEPKG)
ENDPKGPAGES = 8         ; (build.py checks the package fits)
B1SH   = $FC           ; CSRC+1 and CDST+1 in zero page
B1DH    = $FE

        * = $0100
; X pages from bank 1 (CSRC) to bank 0 (CDST); B1GETY: Y = the first index
; (a tail: the pointers moved back by Y, X = 1). 24 cycles a byte.
B1GET:  LDY #0
B1GETY:
b1g:    STA $FF02
        LDA (CSRC),Y
        STA $FF01
        STA (CDST),Y
        INY
        BNE b1g
        INC B1SH
        INC B1DH
        DEX
        BNE b1g
        RTS
; X pages from bank 0 (CSRC) to bank 1 (CDST); B1PUTY as B1GETY.
B1PUT:  LDY #0
B1PUTY:
b1p:    LDA (CSRC),Y
        STA $FF02
        STA (CDST),Y
        STA $FF01
        INY
        BNE b1p
        INC B1SH
        INC B1DH
        DEX
        BNE b1p
        RTS
; One byte at the bank-1 address set by ELVADR, which moves on (as the VDC's
; address register did). X, Y and C are kept; N and Z follow the byte read (as
; LDA $D601 did: ENDUNPACK tests them).
ELREAD: STA $FF02
b1r:    LDA $FFFF
        STA $FF01
        INC b1r+1
        BNE b1rd
        INC b1r+2
b1rd:   ORA #0
        RTS
ELWRITE:STA $FF02
b1w:    STA $FFFF
        STA $FF01
        INC b1w+1
        BNE b1wd
        INC b1w+2
b1wd:   RTS
NMIB1:  RTI
B1STUBEND:
; The input, with out of energy (energy.asm): no steering, proton or map, and no new phasor shot (one
; in the air must finish: its end clears FIREFLAG); the crosshair has moved already. (In the stub's page:
; it has room, the PRG has none.)
OEIN:   JSR INPUT
        LDA OEFLAG
        BEQ oe_i1
        LDA #$00        ; the tracking computer is out ($89E6 never runs in the original's $F927)
        STA SYSHP+4
        STA TREQ
        LDA #$FF
        STA JOY
        LDA #$01
        STA CPREV
        LDA SHOTON
        ORA SHOTARM
        BNE oe_i1
        STA FIREFLAG
oe_i1:  RTS
OESTUBEND:

; Init (ENDINIT, before GINIT2 decodes the high image over this staging): the
; stub, the preconfigurations and bank 1's vectors (set, not saved: there is no
; return to BASIC), the overlay manager, the ENDING package and the payload.
        * = B1INITAT
B1INIT:
        LDX #B1STUBLEN-1
bi_stub:LDA ENDSTUBIMG,X
        STA $0100,X
        DEX
        BPL bi_stub
        LDA #<OEZPIMG   ; energy.asm: staged packed in the payload's padding, unpacked into zero page
        STA CSRC
        LDA #>OEZPIMG
        STA CSRC+1
        LDA #$2D
        STA CDST
        LDA #$00
        STA CDST+1
        JSR g_upb
        LDA #$3E       ; PCRA: the game's bank 0 (RAM, I/O); PCRB: bank 1, all RAM
        STA $D501
        LDA #$7F
        STA $D502
        LDA #$FF
        LDX #$FA
        JSR ELVADR
        LDX #3
bi_vwrite:LDA #<NMIB1
        JSR ELWRITE
        LDA #>NMIB1
        JSR ELWRITE
        DEX
        BNE bi_vwrite
                        ; the overlay manager into BASIC's free ML area (X = 0 from the loop above)
bi_ovl: LDA OVLIMG,X
        STA OVBASE,X
        INX
        BNE bi_ovl
        LDX #OVAREALEN-256
bi_ovl2:LDA OVLIMG+255,X
        STA OVBASE+255,X
        DEX
        BNE bi_ovl2
        LDA #<ENDPKGSTAGE ; decode ENDING before TITLE uses the same low-RAM staging
        STA CSRC
        LDA #>ENDPKGSTAGE
        STA CSRC+1
        LDA #0
        STA CDST
        LDA #>TITLEDECODE
        STA CDST+1
        JSR g_upb
        LDA #0
        STA CSRC
        STA CDST
        LDA #>TITLEDECODE
        STA CSRC+1
        LDA #>B1ENDING
        STA CDST+1
        LDX #ENDPKGPAGES
        JSR B1PUT
        LDX #>ENDSTAGE  ; the payload (the victory text, the reports, the display masters): $F100; CSRC/CDST low are 0 after B1PUT
        LDY #>ENDBPAY
        STX CSRC+1
        STY CDST+1
        LDX #ENDPAYPAGES
        JSR B1PUT
        JMP TITLESTORE

; Init only. The fourth TITLE stream borrows uniform hidden text rows.
TITLEEXTRAUNPACK:
        LDA #<TITLEEXTRASTAGE
        STA CSRC
        LDA #>TITLEEXTRASTAGE
        STA CSRC+1
        JSR g_upb
        LDA #<TITLELASTSTAGE
        STA CSRC
        LDA #>TITLELASTSTAGE
        STA CSRC+1
        JSR g_upb
        LDA #<CKEXITFREE
        STA CSRC
        LDA #>CKEXITFREE
        STA CSRC+1
        JSR g_upb
        LDA #<CKSTARTFREE
        STA CSRC
        LDA #>CKSTARTFREE
        STA CSRC+1
        JSR g_upb
        LDX #0
title_extrablank:
        LDA #$60
        STA TITLEEXTRASTAGE+40,X
        LDA #$1E
        STA $49E0,X
        STA $4A70,X
        INX
        BNE title_extrablank
        LDX #63
        LDA #$60
title_extratail:
        STA $49A0,X
        DEX
        BPL title_extratail
        LDX #39
title_extraedge:
        LDA #$11
        STA TITLEEXTRASTAGE,X
        LDA #$BE
        STA $4B70,X
        DEX
        BPL title_extraedge
        RTS
ENDSTUBIMG:
B1INITEND:
OVLIMG = ENDSTUBIMG+122; (build.py stages the stub, then the manager's area)
OVAREALEN = 496         ; OVBASE-$1BFF (build.py checks)
TITLESTAGE = OVLIMG+496
