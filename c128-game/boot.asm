; The boot code of the distributed PRG: the game packed as a whole (build.py, pack_prg).
;
;   $1C01  BASIC's line (SYS), this code, the second display's picture (packed), then the
;          game's load image $1C01-$FEFF (packed)
;
; It moves its loader to $1300 (BASIC's free ML area: nothing of the game is there before it
; starts), the packed image up to the end of memory, puts the second display's picture into
; the VDC's RAM, unpacks the image in place from $1C01 up, and jumps to START, which finds the
; memory exactly as a plain LOAD of the image would have left it. No KERNAL call.
;
; Packed data (lz_pack in build.py): a token $00-$7F: that many + 1 bytes follow; $80-$FF: copy
; the low 7 bits + 3 bytes from the distance that follows (low, high).
BOOTRUN = $1300
BSRC    = $FB           ; (the game's CSRC / CDST: START sets them before it uses them)
BDST    = $FD
BLEN    = $FA
BLB1AT  = $0110         ; (common RAM, below the stack)
BOOTSPKTO = $0400       ; (the text screen, which is off, and BASIC's work area above it: 14 pages)
BVDC    = $3000         ; the unpacked picture waits here: free until the image is unpacked
        * = BOOTAT
BOOT:   SEI
        LDA #$3E        ; bank 0 RAM and I/O
        STA $FF00
        LDA $D011
        STA BOOTIMG+1  ; (the loader's LDA #: BOOTD011)
        LDA #$0B        ; the 40-column screen off (2 MHz), a black border
        STA $D011
        LDA #0
        STA $D020
        INC $D030
        LDX #0
        LDY #0
bo_1:   LDA BOOTIMG,X
        STA BOOTRUN,X
        LDA BOOTIMG+256,X
        STA BOOTRUN+256,X
        INX
        BNE bo_1
        LDX #BOOTSPKPAGES
bo_2:   LDA BOOTSPK,Y   ; the sky's packed data out of the way: the picture is unpacked over it
bo_3:   STA BOOTSPKTO,Y
        INY
        BNE bo_2
        INC bo_2+2
        INC bo_3+2
        DEX
        BNE bo_2
        JMP BOOTRUN
BOOTIMG:
; ---- runs at $1300 (labels are relocated by build.py: assembled there) ----------------
;;LOADER
        * = BOOTRUN
        LDA #0          ; ($D011 as BASIC had it, put in by BOOT)
        STA BOOTD011
        LDA #$3F        ; all RAM
        STA $FF00
        LDX #BOOTPAGES  ; the packed image up, whole pages from the top one down
        LDY #0
bl_mv:  DEY
bl_s:   LDA BOOTMSRC,Y
bl_d:   STA BOOTMDST,Y
        TYA
        BNE bl_mv
        DEC bl_s+2
        DEC bl_d+2
        DEX
        BNE bl_mv
        LDA #<BOOTVPK   ; the picture
        LDX #>BOOTVPK
        JSR BLSET
        LDA #>BVDC
        STA BDST+1
        LDA #<BVDCEND
        LDX #>BVDCEND
        JSR BLUNPACK
        LDA #$3E
        STA $FF00
        LDA #0
        STA BSRC
        LDA #>BVDC
        STA BSRC+1
        LDX #0
bl_seg: LDA BLSEGS,X    ; address (high; low), length (low, high) of each part; $FF: show
        CMP #$FF        ; the title's screen; $FE: the end
        BEQ bl_show
        CMP #$FE
        BEQ bl_game
        STX BLX
        LDY #18
        JSR BLREG
        INX
        LDA BLSEGS,X
        INY
        JSR BLREG
        INX
        LDA BLSEGS,X
        STA BLEN
        INX
        LDA BLSEGS,X
        TAX
        LDY #31
        STY $D600
        LDY #0
bl_out: LDA (BSRC),Y
bl_w:   BIT $D600
        BPL bl_w
        STA $D601
        INC BSRC
        BNE bl_o1
        INC BSRC+1
bl_o1:  LDA BLEN
        BNE bl_o2
        DEX
bl_o2:  DEC BLEN
        BNE bl_out
        CPX #0
        BNE bl_out
        LDA BLX
        CLC
        ADC #4
        TAX
        BNE bl_seg
bl_show:INX
        LDA #$20        ; no cursor
        LDY #10
        JSR BLREG
        LDA #0          ; black
        LDY #26
        JSR BLREG
        LDY #13
        JSR BLREG
        LDY #21
        JSR BLREG
        LDA #$10
        LDY #12
        JSR BLREG
        LDA #$18
        LDY #20
        JSR BLREG
        JMP bl_seg
bl_game:LDA #<BOOTSPKTO ; the sky's data (sky.asm), unpacked to the same place
        LDX #>BOOTSPKTO
        JSR BLSET
        LDA #>BVDC
        STA BDST+1
        LDA #<BSKYEND
        LDX #>BSKYEND
        JSR BLUNPACK
        LDA #>BVDC
        STA BSRC+1
        LDX #31         
bl_b0:  LDA BLB1,X      ; goes to bank 1 by a loop in the memory both banks share
        STA BLB1AT,X
        DEX
        BPL bl_b0
        LDA #0
        STA BSRC
        STA BDST        ; (BOOTSKY is a page's start)
        LDA #>BOOTSKY
        STA BDST+1
        LDX #BOOTSKYPAGES
        LDY #0
        JSR BLB1AT
        LDA #$3F
        STA $FF00
        LDA #<BOOTGPK   ; the image, in place
        LDX #>BOOTGPK
        JSR BLSET
        LDA #$01
        STA BDST
        LDA #$1C
        STA BDST+1
        LDA #<BOOTGEND
        LDX #>BOOTGEND
        JSR BLUNPACK
        LDA #$3E
        STA $FF00
        DEC $D030
        LDA BOOTD011
        AND #$7F        ; (bit 7 is the raster's when it is read)
        STA $D011
        JMP BOOTSTART
BLB1:   LDA (BSRC),Y
        STA BLEN
        LDA #$7F        ; bank 1, all RAM
        STA $FF00
        LDA BLEN
        STA (BDST),Y
        LDA #$3E
        STA $FF00
        INY
        BNE BLB1
        INC BSRC+1
        INC BDST+1
        DEX
        BNE BLB1
        RTS
BLB1END:                ; (at most 32 bytes)
BLSET:  STA BSRC
        STX BSRC+1
        LDA #0
        STA BDST
        RTS
BLREG:  STY $D600       ; A into the VDC's register Y
bl_r:   BIT $D600
        BPL bl_r
        STA $D601
        RTS
; From BSRC to BDST until it reaches X (high) / A (low).
BLUNPACK:
        STA bl_e1+1
        STX bl_e2+1
bl_tok: LDY #0
        LDA (BSRC),Y
        BMI bl_ref
        TAX             ; literals: X + 1 bytes
        INX
        STX BLEN
        LDA BSRC
        CLC
        ADC #1
        STA BSRC
        BCC bl_l0
        INC BSRC+1
bl_l0:  LDA (BSRC),Y
        STA (BDST),Y
        INY
        DEX
        BNE bl_l0
        TYA
        CLC
        ADC BSRC
        STA BSRC
        BCC bl_adv
        INC BSRC+1
        BCS bl_adv
bl_ref: AND #$7F
        CLC
        ADC #3
        STA BLEN
        TAX
        INY
        SEC
        LDA BDST
        SBC (BSRC),Y
        STA bl_c+1
        INY
        LDA BDST+1
        SBC (BSRC),Y
        STA bl_c+2
        LDA BSRC
        CLC
        ADC #3
        STA BSRC
        BCC bl_r1
        INC BSRC+1
bl_r1:  LDY #0
bl_c:   LDA $FFFF,Y
        STA (BDST),Y
        INY
        DEX
        BNE bl_c
bl_adv: LDA BLEN
        CLC
        ADC BDST
        STA BDST
        BCC bl_e1
        INC BDST+1
bl_e1:  CMP #0
        BNE bl_tok
        LDA BDST+1
bl_e2:  CMP #0
        BNE bl_tok
        RTS
BLX:    .BYTE 0
BOOTD011:.BYTE 0
; BLSEGS (build.py)
BOOTEND:
