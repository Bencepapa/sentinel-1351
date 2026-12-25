; Version 2.0's resident code: thrust (W), two fixes and the second display (VDC).
;
; It lives in the space of the map program's own second-display code ($AD93-$B3D2, 1,600
; bytes that were switched off in the joined game): build.py cuts that code out of the map's
; source and leaves zeros, so nothing after it moves. The new display code is another design:
;
; - Nothing is mirrored where the game draws. V2STEP refreshes the display from the game's
;   state, one small item at a time (a sector, a system, a number, 8 characters of the
;   message row), round and round. No item depends on an earlier one.
; - It only gets what the 3D view leaves: V2WAIT replaces the wait for the guns' raster line
;   (194) and begins an item only before line V2LAST. In a full frame it does nothing.
; - The still parts (grid, labels, characters, the title's key list) are made by vdcscreen.py
;   and put into the VDC's RAM by the boot code (boot.asm) before the game starts.
;
; variables in the text screen's unused end: counting this round: ships (V2NEH: high byte),
; squadrons, enemy and friendly bases; V2SE, V2SEH: the last round's; the items' own
V2NE    = $4BE8
V2NS    = $4BE9
V2NM    = $4BEA
V2NB    = $4BEB
V2NEH   = $4BEC
V2SE    = $4BED
V2SEH   = $4BF1
V2A     = $4BF2
V2L     = $4BF3
V2T     = $4BF4
V2C     = $4BF5
V2G     = $4BF6
V2TACC  = $47ED
V2TN    = $4BF7
V2NEAR  = $47EF         ; an approach is near its end (V2BUSY)
        * = V2BASE

V2LAST  = 166           ; no item begins after this line (an item takes at most ~14)
V2LATE  = 186           ; nor thrust after this one
V2GUNS  = 194           ; the guns' sprites (the wait this replaces)
; The items (their numbers: vdcscreen.py): 0-59 the sectors, 60 a new round, V2SYS the eight
; systems, V2NUM the numbers, V2MSG the message row by 8 characters, V2PLA the planet's three
; rows, V2WRD the planet's word, the level's name, the screen shown.

; ---- the hook ------------------------------------------------------------------
V2WAIT: LDA $D012       ; (late: a shot's launch took the view's time; nothing more in this frame)
        CMP #V2LATE
        BCS v2w_go
        JSR V2THRUST
        JSR V2SKY
v2w_lp: BIT $D011
        BMI v2w_go
        LDA $D012
        CMP #V2LAST
        BCS v2w_go
        JSR V2STEP
        JMP v2w_lp
v2w_go: LDA SHLT        ; the sun and the planet are shown: SKYEND waits
        BPL v2w_g
        JMP SKYEND
v2w_g:  LDA #V2GUNS
        JMP WAITLN

; ---- the sun and the planet (sky.asm, issue #5) --------------------------------
; The end of SPRCROSS: the frame's sprites. The sky's code is in the fighters' shape slots.
V2VICE: STA VICENA
        LDA SHLT
        BPL v2k_r
        JSR V2BUSY
        BNE v2k_d
        JMP SKYAT
v2k_d:  ASL SHLT        ; 0: the slots hold no type's shapes,
        LDA #$20        ; and they are loaded again (GSHLOAD, SQTYPE's)
        STA shpj
v2k_r:  RTS
; No fighters about, no map, no jump: 64 bytes a frame from bank 1 into the slots.
V2SKY:  LDA SHLT
        BMI v2k_r
        BEQ v2i_c
        JSR v2i_0       ; (some type's shapes are there: from the start, whatever stopped the last time)
v2i_c:  LDA $D012
        CMP #150
        BCS v2k_r
        JSR V2BUSY
        BNE v2i_0
        STA SHLT
v2i_l:  LDA #$40        ; (B1GETY from 192: the pointers are 192 lower)
        STA CSRC
        STA CDST
v2i_h:  LDA #$5F
        STA CDST+1
        CLC
        ADC #SKYUP       ; (bank 1: SKYB1)
        STA CSRC+1
        LDX #1
        LDY #192
        JSR B1GETY
        LDA CDST        ; (its high byte has moved on a page)
        CLC
        ADC #64
        STA v2i_l+1
        BCC v2k_r
        LDX CDST+1
        STX v2i_h+1
        CPX #$63
        BNE v2k_r
        LDA #$80        ; all 15
        STA SHLT
v2i_0:  LDA #$40
        STA v2i_l+1
        LDA #$5F
        STA v2i_h+1
        RTS
; Z set: nothing is going on. An approach to a squadron does not count until it is near: from
; then on (distance 16 of the 4 where the fight begins) the fighters' shapes are needed.
V2BUSY: LDX APPR
        BEQ v2b_c
        LDA DSTH
        CMP #16
        BCS v2b_k
v2b_c:  STX V2NEAR
v2b_k:  LDA shpj        ; (a squadron's shapes are being loaded: JSR, else BIT)
        EOR #$2C
        ORA V2NEAR
        ORA ALIVE
        ORA ALIVE+1
        ORA ALIVE+2
        ORA ARRFX
        ORA EFON
        ORA MAPSHOWN
        ORA WIPE
V2BLOCK:ORA HYPON
        ORA HPEND
        ORA MSSTATE
        ORA OEFLAG
        ORA ENDMODE
        RTS

; ---- thrust ($FEA7, issue #25) ------------------------------------------------
; W held: a call costs 10 energy, takes RSPD ($F209) a step down from $41 to 5, raises the
; engine's pitch and brings every slot 9 x 6 closer; released, RSPD climbs back a step a
; call, 2 x 6 closer each. The original calls it every 4th pass of the fight's loop; a frame's
; calls measured on a real machine's timing (JS machine, m.dma): 2.6 while it gets
; faster, 1.75 at full speed (more star steps, fewer passes), 2 while it slows down. Not in
; hyperspace or a base's sequence ($BA), nor while approaching ($C6A9 never calls it).
V2THRUST:
        LDA PAUSED
        ORA APPR
        JSR V2BLOCK
        BEQ v2t_ok
        LDA V2THR       ; blocked: at rest again ($8928, $C7D9), unless the rush uses RSPD
        BEQ v2t_out
        LDA APPR
        BNE v2t_off
        LDA #$41
        STA RSPD
v2t_off:LDA #0
        STA V2THR
v2t_out:LDA APPR        ; the stars' faster steps (STARTK): the approach's rush, or thrust
        BNE v2t_r
        LDA V2THR
        BEQ v2t_r
        LDA ALIVE       ; in a fight only in the frames whose vertical blank has the time:
        ORA ALIVE+1     ; the fighters were done in the view, and no radar pass is due
        ORA ALIVE+2
        BEQ v2t_y
        LDA FGDONE
        EOR #1
        ORA RADPEND
        BNE v2t_n
        LDA EFRM
        AND #1
        BPL v2t_r       ; (always)
v2t_y:  LDA #1
v2t_r:  STA V2RUSH
        RTS
v2t_n:  LDA #0
        BEQ v2t_r
v2t_ok: LDA #$FD        ; W: column 1, row 1 ($FDE6)
        STA CIA1PA
        LDA CIA1PB
        LDX #$BF        ; (port 2's pots again)
        STX CIA1PA
        STA V2KEY
        AND #$02
        BEQ v2t_on
        LDA V2THR       ; not held: slowing down, or nothing to do
        BEQ v2t_out
        LDA #0          ; 2 calls a frame
        LDX #2
        BNE v2t_add
v2t_on: LDA #1
        STA V2THR
        LDA TRUN        ; ($63) the tracking computer lets go
        BEQ v2t_nt
        JSR TRKEND
v2t_nt: LDA #$9A        ; 2.6 calls, 1.75 at full speed
        LDX #2
        LDY RSPD
        CPY #6
        BCS v2t_add
        LDA #$C0
        LDX #1
v2t_add:CLC
        ADC V2TACC
        STA V2TACC
        TXA
        ADC #0
        STA V2TN
v2t_lp: JSR V2CALL
        DEC V2TN
        BNE v2t_lp
        JMP v2t_out
; A call.
V2CALL: LDA V2KEY
        AND #$02
        BNE v2c_up
        LDA #1          ; ($FEBB) the engine's noise waits
        STA ENGON
        LDA #6
        STA ENGC
        JSR ENERGY10
        LDA RSPD
        CMP #6
        BCC v2c_9
        DEC RSPD
        LDA #$4B        ; ($FED4)
        SBC RSPD
        LSR A
        LSR A
        LSR A
        STA $D40F
v2c_9:  LDA #54
        BNE V2CLOSER
v2c_up: LDA RSPD
        CMP #$41
        BCC v2c_1
        LDA #0          ; at rest
        STA V2THR
        RTS
v2c_1:  INC RSPD
        LDA #$4B        ; ($FF06; the carry is clear there)
        SBC RSPD
        LSR A
        STA $D40F
        LDA #12
; Every slot A closer (9 or 2 of $C81E's steps of 6 at once).
V2CLOSER:
        STA v2z_n+1
        LDX #4
v2z_lp: SEC
        LDA ENZ,X
v2z_n:  SBC #54
        STA ENZ,X
        BCS v2z_nc
        DEC ENZ+1,X
v2z_nc: DEX
        DEX
        BPL v2z_lp
        RTS

; ---- fixes -----------------------------------------------------------------------
; A jump while a squadron warps in: its points went on in hyperspace, ended there as three
; fighters (red: the meteors' colours) and vanished on arrival. Now the points are only
; erased (ARRFX 3), and nothing comes out of them.
V2JUMP: LDX ARRFX
        BEQ v2j_9
        LDA #0
        CPX #2
        BNE v2j_1       ; (1: nothing drawn yet; 4: all erased)
        LDA #23
        STA ARI
        LDA #3
v2j_1:  CPX #3
        BEQ v2j_9
        STA ARRFX
v2j_9:  JMP ARRIVE
; ARREND's first call: in hyperspace there is no arrival.
V2ARREND:
        LDA HYPON
        BNE v2a_no
        JMP SECIDX
v2a_no: LDA #0
        STA ARRFX
        PLA             ; out of ARRSTEP
        PLA
        RTS
; An explosion stopped half way (the map opens, a base explodes) left its points on the
; cockpit's art for good: the map's wipe only clears the view's rows. Now it goes to its
; end, where the points are erased; the map does not hold that up (V2EXMAP). A = 0 after it.
V2EXSTOP:
        LDX #120        ; the second explosion's variables are 120 bytes after the first's
v2e_lp: LDA EXPL,X
        BEQ v2e_n
        LDA EXPB,X
        BNE v2e_1
        STA EXPL,X      ; (not begun)
        BEQ v2e_n
v2e_1:  LDA EXPEND,X    ; (erasing already)
        BNE v2e_n
        STA EXPI,X
        STA EXPRUN,X
        INC EXPEND,X
v2e_n:  TXA
        BEQ v2e_9
        LDX #0
        BEQ v2e_lp
v2e_9:  RTS
; Z set: the explosion may work (no map, or only its points' erasing is left).
V2EXMAP:LDA MAPSHOWN
        BEQ v2x_9
        LDA EXPEND
        EOR #1
v2x_9:  RTS
V2EXMAP2:
        LDA MAPSHOWN
        BEQ v2x_9
        LDA EXPEND2
        EOR #1
        RTS

; ---- the second display ------------------------------------------------------------
; The title (cold start and every new game): the key list's screen.
V2TITLE:LDA #$10
        JSR V2SHOW
        JMP ENDHIDE
; The screen shown: A = $00 the game's ($0000, attributes $0800), $10 the title's.
V2SHOW: LDX #12
        JSR ELREG
        CLC
        ADC #8
        LDX #20
        JMP ELREG

; Address V2A (high) / X (low) of the VDC's RAM, then its data register.
V2ADDR: STX V2T
        LDA V2A
        LDX #18
        JSR ELREG
        LDA V2T
        INX
        JSR ELREG
        LDX #31
        STX $D600
        RTS
; A byte there (the address moves on).
V2OUT:  BIT $D600
        BPL V2OUT
        STA $D601
        RTS

V2STEP: LDX V2I
        INX
        CPX #V2ITEMS
        BCC v2s_1
        LDX #0
v2s_1:  STX V2I
        CPX #60
        BCC V2SECT
        BNE v2s_2
        JMP V2ROUND
v2s_2:  CPX #V2NUM
        BCS v2s_3
        JMP V2SYSTEM
v2s_3:  CPX #V2MSG
        BCS v2s_4
        JMP V2NUMBER
v2s_4:  CPX #V2PLA
        BCS v2s_5
        JMP V2TEXT
v2s_5:  CPX #V2WRD
        BCS v2s_6
        JMP V2PLANET
v2s_6:  JMP V2WORD

; Sector X: its icon, and the ship's or the target's mark in the cell's other row. (The
; icons keep one character away from the middle of the map, so the planet has its own.)
V2SECT: LDY #0          ; Y = row, A = column
        TXA
v2q_1:  CMP #10
        BCC v2q_2
        SBC #10
        INY
        BNE v2q_1
v2q_2:  STY V2Y
        TAY
        LDA V2COL,Y
        STA V2C
        LDA #V2BLANK    ; nothing there
        STA V2G
        LDA #0
        STA V2K
        LDY M_STATE,X
        BEQ v2q_9
        BPL v2q_3
        LDA #V2ENBASE   ; a mothership: the enemy's $80, a friendly one $FF
        STA V2G
        LDA #9
        INY
        BNE v2q_e
        INC V2NB
        LDA #V2FRBASE
        STA V2G
        LDY #3          ; its ring closed: it blinks
v2q_b:  TXA
        CMP M_INNER,Y
        BNE v2q_n
        LDA M_ENGC,Y
        BEQ v2q_n
        LDA #$13
        BNE v2q_8
v2q_n:  DEY
        BPL v2q_b
        LDA #3
        BNE v2q_8
v2q_e:  INC V2NM
        BNE v2q_8
v2q_3:  LDA M_COUNT,X   ; a squadron: 1-3, 4-6 or more ships
        CLC
        ADC V2NE
        STA V2NE
        BCC v2q_c
        INC V2NEH
v2q_c:  INC V2NS
        LDA M_COUNT,X
        CMP #4
        LDA #V2SQ1
        BCC v2q_4
        LDA M_COUNT,X
        CMP #7
        LDA #V2SQ2
        BCC v2q_4
        LDA #V2SQ3
v2q_4:  STA V2G
        LDA V2TCOL-1,Y
v2q_8:  STA V2K
v2q_9:  LDY V2Y
        LDA V2ILO,Y
        LDX V2IHI,Y
        JSR V2PAIR
        LDX V2I         ; the marks
        LDA #V2SHIP
        LDY #15
        CPX V2AT
        BEQ v2q_m
        LDA #V2TARGET
        LDY #13
        CPX V2TO
        BEQ v2q_m
        LDA #V2BLANK
v2q_m:  STA V2G
        STY V2K
        LDY V2Y
        LDA V2MLO,Y
        LDX V2MHI,Y
; Characters V2G, V2G + 1 in colour V2K at X (high) / A (low) + V2C.
V2PAIR: CLC
        ADC V2C
        STA V2L
        TXA
        ADC #0
        STA V2A
        LDX V2L
        JSR V2ADDR
        LDA V2G
        JSR V2OUT
        CLC
        ADC #1
        JSR V2OUT
        LDX V2L
        JSR V2ATTR
        LDA V2K
        JSR V2OUT
        JMP V2OUT
V2ATTR: LDA V2A         ; the same place's attributes
        CLC
        ADC #8
        STA V2A
        JMP V2ADDR

; A new round: where the ship is and where it is going; what the last round counted.
V2ROUND:JSR SECIDX
        STX V2AT
        LDX #$FF
        LDA HYPON       ; a jump: its target
        BEQ v2r_1
        LDA HTGTY
        LDX HTGTX
        JMP v2r_2
v2r_1:  LDA MAPSHOWN    ; the map: its cursor
        BEQ v2r_3
        LDA M_CURY
        LDX M_CURX
v2r_2:  STX V2TO
        ASL A
        STA V2T
        ASL A
        ASL A
        ADC V2T
        ADC V2TO
        TAX
v2r_3:  STX V2TO
        LDX #4
v2r_4:  LDA V2NE,X
        STA V2SE,X
        LDA #0
        STA V2NE,X
        DEX
        BPL v2r_4
        RTS

; System X - V2SYS: OK, LOW (one more hit) or DOWN.
V2SYSTEM:
        TXA
        SEC
        SBC #V2SYS
        TAX
        LDA V2SLO,X
        STA V2L
        LDA V2SHI,X
        STA V2A
        LDY #0
        LDA SYSHP,X
        BEQ v2y_d
        CMP #2
        BCS v2y_w
        INY
        BNE v2y_w
v2y_d:  LDY #2
; Word Y (6 characters in the VDC's own RAM) at V2A / V2L, in its colour.
v2y_w:  LDA V2WCOL,Y
        STA V2K
        LDA V2WLO,Y
        LDY #6
; Y characters from V2WORDS + A: the VDC copies them itself.
V2COPY: STA V2G
        STY V2N
        LDX V2L
        JSR V2ADDR
        LDA #$A0        ; (copy; bit 5 as the KERNAL leaves it)
        LDX #24
        JSR ELREG
        LDA #V2WORDSH
        LDX #32
        JSR ELREG
        LDA V2G
        INX
        JSR ELREG
        LDA V2N
        LDX #30
        JSR ELREG
        LDX V2L
        JSR V2ATTR
        LDA V2K         ; and fills their colour
        JSR V2OUT
        LDA #$20
        LDX #24
        JSR ELREG
        LDX V2N
        DEX
        TXA
        LDX #30
        JMP ELREG

; Number X - V2NUM: digits from the HUD (V2NTAB), or a count in decimal.
V2NUMBER:
        TXA
        SEC
        SBC #V2NUM
        TAX
        LDA V2NVH,X
        STA V2A
        LDA V2NN,X
        BMI v2n_c
        STA V2N
        LDY V2NSL,X
        LDA V2NVL,X
        TAX
        JSR V2ADDR
v2n_1:  LDA $4800,Y     ; (the HUD's text rows)
        AND #$3F        ; its digits are $70-$79
        JSR V2OUT
        INY
        DEC V2N
        BNE v2n_1
        RTS
v2n_c:  LDY V2NSL,X     ; a count, three digits
        LDA V2NVL,X
        TAX
        JSR V2ADDR
        LDX V2SEH       ; (only the ships can pass 255)
        CPY #0
        BEQ v2n_2
        LDX #0
v2n_2:  LDA V2SE,Y
        LDY #$30        ; hundreds
v2n_3:  CPX #0
        BNE v2n_4
        CMP #100
        BCC v2n_5
v2n_4:  SEC
        SBC #100
        BCS v2n_6
        DEX
v2n_6:  INY
        BNE v2n_3
v2n_5:  PHA
        TYA
        JSR V2OUT
        PLA
        LDY #$30
v2n_7:  CMP #10
        BCC v2n_8
        SBC #10
        INY
        BNE v2n_7
v2n_8:  PHA
        TYA
        JSR V2OUT
        PLA
        ORA #$30
        JMP V2OUT

; Part X - V2MSG of the message row: the game's own characters as the VDC's.
V2TEXT: TXA
        SEC
        SBC #V2MSG
        ASL A
        ASL A
        ASL A
        TAY
        CLC
        ADC #<V2MSGAT
        TAX
        LDA #>V2MSGAT
        ADC #0
        STA V2A
        JSR V2ADDR
        LDX #8
v2m_1:  LDA LRROW,Y
        CMP #$7A
        BCS v2m_d
        CMP #$70
        BCS v2m_n
        CMP #$60
        BCS v2m_s
        CMP #$40
        BCC v2m_s
        AND #$1F
        BNE v2m_o
v2m_s:  LDA #$20
        BNE v2m_o
v2m_d:  LDA #$2D        ; (the scanner's arrows)
v2m_n:  AND #$3F
v2m_o:  JSR V2OUT
        INY
        DEX
        BNE v2m_1
        RTS

; Row X - V2PLA of the planet: five frames of 9 characters; it blinks while it is
; surrounded and is gone once it is lost.
V2PLANET:
        TXA
        SEC
        SBC #V2PLA
        STA V2T
        BNE v2p_1
        LDY V2F         ; (a frame a round)
        DEY
        BPL v2p_0
        LDY #4
v2p_0:  STY V2F
v2p_1:  LDY V2T
        LDA V2PVL,Y
        STA V2L
        LDA V2PVH,Y
        STA V2A
        TYA             ; 3 x row
        ASL A
        ADC V2T
        LDY V2F
        ADC V2PF,Y
        STA V2G
        LDX V2L
        JSR V2ADDR
        LDY #3
v2p_2:  LDA V2G
        JSR V2OUT
        INC V2G
        DEY
        BNE v2p_2
        LDX V2L
        JSR V2ATTR
        LDA M_DEAD+4
        BNE v2p_l
        LDA #7
        LDY M_ENGC+4
        BEQ v2p_3
        LDA #$17
        BNE v2p_3
v2p_l:  LDA #0
v2p_3:  JSR V2OUT
        JSR V2OUT
        JMP V2OUT

; The planet's word; the level's name; the game's screen.
V2WORD: CPX #V2WRD+1
        BEQ v2l_l
        BCS v2l_s
        LDA #<V2PLAT
        STA V2L
        LDA #>V2PLAT
        STA V2A
        LDY #3          ; SAFE
        LDA M_DEAD+4
        BNE v2l_d
        LDA M_ENGC+4
        BEQ v2l_w
        INY             ; SIEGE
        BNE v2l_w
v2l_d:  LDY #5          ; LOST
v2l_w:  JMP v2y_w
v2l_l:  LDA #<V2LEVAT
        STA V2L
        LDA #>V2LEVAT
        STA V2A
        LDA #15
        STA V2K
        LDA DIFF        ; 10 characters each
        ASL A
        STA V2T
        ASL A
        ASL A
        ADC V2T
        ADC #V2LEVELS
        LDY #10
        JMP V2COPY
v2l_s:  LDA #0
        JMP V2SHOW

V2TCOL: .BYTE 14,5,11           ; squadron types 1-3 (light gray, green, purple)
V2WCOL: .BYTE 5,13,9,5,$19,9    ; OK LOW DOWN SAFE SIEGE LOST
V2WLO:  .BYTE 0,6,12,18,24,30
V2PF:   .BYTE V2PLCH,V2PLCH+9,V2PLCH+18,V2PLCH+27,V2PLCH+36
; V2TABLES (vdcscreen.py)
V2I:    .BYTE V2ITEMS-1 ; the item done last
V2AT:   .BYTE $FF       ; the ship's sector, the target
V2TO:   .BYTE $FF
V2K:    .BYTE 0
V2N:    .BYTE 0
V2Y:    .BYTE 0
V2F:    .BYTE 0
V2THR:  .BYTE 0         ; thrust: held or slowing down
V2OFF:  .BYTE 0         ; 1: the original look (key E)
V2ROW:  .BYTE 0         ; rows of colours still to change
V2RUSH: .BYTE 0         ; STARTK's: APPR or thrust
V2KEY:  .BYTE 0
V2END:
