; ---- Sonic Pocket Adventure for Game Boy Color: Cosmic Casino's slot machines (Obj4E with its entry's +6 set: Obj4E_ReelsInit,
; SpinReels, TurnReel, PrizeInit, PayPrize). The machine itself (the grab, the wait, the leave): objcc.s ngp_3D07F3.
; The three windows (3 x 3 cells each) are background cells; the original copies the turning symbols' tiles over the
; windows' own and gives them the symbols' palettes. Here each tile of each symbol is a cell (build.py slot_keys), and
; ring.s ring_sub puts the cell that shows in a window's place now (SLM_TAB) instead of the level's: so all machines show
; the same symbols, as the original's, and a window scrolled in is right by itself. A turn: the row codes (SLM_R, 3 x symbol
; + row) moved down one, the new one on top; the table made; the windows drawn again at the step's end (slm_go, no
; copy of the map on its way), all shown at the next V-Blank.
; Its variables: WRAM 1, the cells' table's end (defs.s SLM_*; the level has below 1980 cells).

section bank MOVB, menu_end

sl_ids:     incbin_bytes SL_IDS
sl_strip:   incbin_bytes SL_STRIP
sl_prize:   incbin_bytes SL_PRIZE

; the level's start (InitSlotReels: symbols 0, 1, 2) (WRAM 1)
slm_init:   ld a, [cur_level]
            sub 4 - LVL_BASE
            cp 2
            ret nc
            ld hl, sl_ids
            and a
            jr z, .a
            ld hl, sl_ids + 12
.a:         ld de, SLM_I
            ld b, 12
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld hl, SLM_R
            xor a
            ld [SLM_F], a
.r:         ld [hl+], a
            inc a
            cp 9
            jr nz, .r
; the windows' cells from the row codes (WRAM 1)
slm_tab:    ld de, SLM_TAB
            ld hl, SLM_R
            ld c, 9
.t:         ld a, [hl+]
            push hl
            ld b, low(SLM_I) - 2            ; code / 3 the symbol, the rest the row
.d:         inc b
            inc b
            sub 3
            jr nc, .d
            add a, 3
            ld l, a
            add a, a
            add a, l                        ; (3 x the row)
            ld l, b
            ld h, high(SLM_I)
            add a, [hl]
            inc l
            ld b, [hl]
            jr nc, .n
            inc b
.n:         ld l, 3
.w:         ld [de], a
            inc de
            push af
            ld a, b
            ld [de], a
            pop af
            inc de
            inc a
            jr nz, .w1
            inc b
.w1:        dec l
            jr nz, .w
            pop hl
            dec c
            jr nz, .t
            ret

; the windows drawn again (WRAM 1; from objs.s sp_ovf, at the step's end)
slm_go:     xor a
            ld [SLM_F], a
            ld a, [SLM_X]
            ldh [t_wx], a
            ld a, [SLM_X + 1]
            ldh [t_wx + 1], a
            ld a, [SLM_Y]
            ldh [t_wy], a
            ld a, [SLM_Y + 1]
            ldh [t_wy + 1], a
            ld c, 3
.r:         push bc
            call .row
            ldh a, [t_wy]
            add a, 1
            ldh [t_wy], a
            ldh a, [t_wy + 1]
            adc a, 0
            ldh [t_wy + 1], a
            pop bc
            dec c
            jr nz, .r
            ret
; a row of 11 cells: at once when all are in the drawn region, else each on its own
.row:       ldh a, [t_wx]
            ld hl, dc0
            sub [hl]
            ld c, a
            ldh a, [t_wx + 1]
            inc hl
            sbc [hl]
            jr nz, .one
            ld a, c
            cp RW - 10
            jr nc, .one
            ld b, 11
            ld hl, cell_redo.row
.f:         ld a, 1
            jp far_call
.one:       ldh a, [t_wx]
            push af
            ldh a, [t_wx + 1]
            push af
            ld b, 11
.o:         push bc
            ld hl, cell_redo
            call .f
            ldh a, [t_wx]
            add a, 1
            ldh [t_wx], a
            ldh a, [t_wx + 1]
            adc a, 0
            ldh [t_wx + 1], a
            pop bc
            dec b
            jr nz, .o
            pop af
            ldh [t_wx + 1], a
            pop af
            ldh [t_wx], a
            ret

; ---- the reels (made by the machine, its +08): +30 the turns left, the phase (0-2), the stop; +33, +36 the 2nd and 3rd reel's.
; A stop: GetRandom($20); the 2nd and 3rd reel, on another symbol's place (& 3), half the time take the one before's
slm_reels:  call .crt                       ; the windows' first cell: (X - $2C) / 8, (height - 1 - (Y - $20)) / 8
            ld de, -$2C
            add hl, de
            call .d8
            push hl
            ld a, $16
            call .crt2
            ld a, [lv_h]
            add a, $1F
            ld e, a
            ld a, [lv_h + 1]
            adc a, 0
            ld d, a
            ld a, e
            sub l
            ld l, a
            ld a, d
            sbc h
            ld h, a
            call .d8
            ld d, h
            ld e, l
            pop bc
            ld a, 1
            ldh [rSVBK], a
            ld hl, SLM_X
            ld [hl], c
            inc l
            ld [hl], b
            ld hl, SLM_Y
            ld [hl], e
            inc l
            ld [hl], d
            ld a, 4
            ldh [rSVBK], a
            call .rnd
            ld c, a                         ; C = the stop before
            ld b, $14
            ld a, $30
            call .set
            ld b, $1E
            ld a, $33
            call .nxt
            ld b, $28
            ld a, $36
            call .nxt
            ld hl, .spin
            ld a, MOVB
            call obj_setprg
.spin:      ld a, $30
            call ozf
            ld de, SLM_R
            ld b, 3
.t:         push bc
            push de
            push hl
            call .turn
            pop hl
            inc l
            inc l
            inc l
            pop de
            inc e
            inc e
            inc e
            pop bc
            dec b
            jr nz, .t
            ld a, 1
            ldh [rSVBK], a
            ld [SLM_F], a
            call slm_tab
            ld a, 4
            ldh [rSVBK], a
            ld a, $36                       ; the 3rd reel still: the prize
            call og16
            ld a, l
            or h
            ret nz
            ld a, $32
            call .sym
            ld b, a
            ld a, $35
            call .sym
            ld c, a
            ld a, $38
            call .sym
            ld d, a
            ld hl, sl_prize                 ; (SlotTriples: all three the same)
            ld a, b
            cp c
            jr nz, .n3
            cp d
            jr z, .win
.n3:        ld hl, sl_prize + 12            ; (SlotPairs: the pair's)
            ld a, b
            cp c
            jr z, .win
            cp d
            jr z, .win
            ld a, c
            cp d
            ld de, 2                        ; (none: one)
            jr nz, .pay
.win:       add a, a
            add a, l
            ld l, a
            jr nc, .w1
            inc h
.w1:        ld a, [hl+]
            ld e, a
            ld d, [hl]
.pay:       ld a, $08
            call og16
            ld a, l
            or $42
            ld l, a
            ld [hl], e
            inc l
            ld [hl], d
            jp obj_kill
; the maker's word at +12 (or A) -> HL
.crt:       ld a, $12
.crt2:      ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
.d8:        srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ret
.rnd:       call rng_next
            ld a, h
            rrca
            rrca
            rrca
            and $1F
            ret
; (the reel at A: B turns, the stop C)
.set:       call ozf
            ld [hl], b
            inc l
            ld [hl], 0
            inc l
            ld [hl], c
            ret
.nxt:       push af
            push bc
            call .rnd
            pop bc
            ld e, a
            xor c
            and 3
            jr z, .st
            push bc
            push de
            call rng_next
            pop de
            pop bc
            bit 7, l
            jr z, .sb                       ; (C as before)
.st:        ld c, e
.sb:        pop af
            jr .set
; the stop at A: its symbol
.sym:       call og8
; the strip's symbol A -> A (HL changed)
.strip:     and $1F
            add a, low(sl_strip)
            ld l, a
            ld a, high(sl_strip)
            adc a, 0
            ld h, a
            ld a, [hl]
            ret
; the reel HL, its row codes DE, a step (Obj4E_TurnReel)
.turn:      ld a, [hl+]
            ld c, a
            or [hl]
            ret z
            ld a, [hl]                      ; the phase on; at 1 a turn less
            inc a
            cp 3
            jr nz, .p
            xor a
.p:         ld [hl], a
            ld b, a
            dec a
            jr nz, .q
            ld a, c
            and a
            jr z, .q
            dec c
            dec l
            ld [hl], c
            inc l
.q:         inc l                           ; the symbol that passes: strip[turns left + stop]; its row: phase 1 the
            ld a, [hl]                      ;   last, 2 the middle one, 0 the first
            add a, c
            call .strip
            ld c, a
            add a, a
            add a, c
            ld c, a
            ld a, b
            and a
            jr z, .r
            ld a, 3
            sub b
.r:         add a, c
            ld c, a
            ld a, 1
            ldh [rSVBK], a
            ld h, d
            ld l, e
            inc l
            ld a, [hl]
            inc l
            ld [hl], a
            ld a, [de]
            dec l
            ld [hl], a
            ld a, c
            ld [de], a
            ld a, 4
            ldh [rSVBK], a
            ret

; ---- the prize (made by the machine, its +08; the machine's +42 the rings, two for each ring shown; below 0: rings lost, spiked balls):
; they spiral into the machine from both sides, each side shown every other step; one gone in: 2 rings
; +30 the rings (byte), +31 the last count, +32 the sprite, +34 2 or -2, +36 the steps' flag, +38 the first radius
SM_C       = $DFF2                 ; (the boss scratch, within this object's run)
SM_A       = $DFF3
SM_R       = $DFF4
SM_S       = $DFF6
SM_F       = $DFF7
slm_pay:    ld a, $42
            call slm_reels.crt2
            bit 7, h
            ld bc, 2
            ld de, $26DC
            ld a, $1B
            jr z, .g
            xor a
            sub l
            ld l, a
            ld bc, -2
            ld de, $36CE
            ld a, $9C
.g:         push af
            push bc
            push de
            ld e, l
            ld d, l
            ld a, $30
            call os16
            pop de
            ld a, $32
            call os16
            pop de
            ld a, $34
            call os16
            pop af
            ld l, a
            ld h, 0
            xor a
            call o_pal
            ld de, $40
            ld a, $38
            call os16
            ld e, 0
            ld a, $36
            call os8
            ld hl, .run
            ld a, MOVB
            call obj_setprg
.run:       ld a, $38
            call og16
            ld de, -4
            add hl, de
            ld a, l
            ld [SM_R], a
            ld a, h
            ld [SM_R + 1], a
            ld d, h
            ld e, l
            ld a, $38
            call os16
            ld a, $36
            call ozf
            ld a, [hl]
            ld [SM_A], a                    ; (the first side in the odd steps, the other in the even)
            xor $80
            ld [hl], a
            xor a
            ld [SM_F], a
            ld [SM_S], a
            ld a, $30
            call og8
            ld [SM_C], a
.l:         ld hl, SM_R + 1
            ld a, [hl-]
            ld l, [hl]
            ld h, a
            bit 7, h
            jr nz, .in
            ld de, -$1C
            add hl, de
            jr nc, .in
            ld a, [SM_F]
            and a
            jr nz, .s
            inc a
            ld [SM_F], a
            ld a, [SM_C]
            ld [SM_S], a
.s:         ld a, [SM_R]
            ld e, a
            ld d, 0
            ld a, [SM_A]
            call o_sine                     ; HL = cos, DE = sin
            push de
            ld a, $12
            call .ctr
            pop hl
            ld a, $16
            call .ctr
            call o_scr
            ld a, $27
            call og8
            ld c, a
            ld a, $32
            call og16
            ld d, h
            ld e, l
            ld a, $10
            call o_putspr
.in:        ld hl, SM_A
            ld a, [hl]
            add a, $18
            ld [hl+], a
            ld a, [hl]                      ; (the radius: + $12, up to $78)
            add a, $12
            ld [hl+], a
            ld e, a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            bit 7, a
            jr nz, .m
            ld a, e
            cp $79
            jr nc, .e
.m:         ld hl, SM_C
            ld a, [hl]
            sub 2
            jr c, .e
            jr z, .e
            ld [hl], a
            jr .l
.e:         ld a, $31                       ; the first one shown another than the step before's: it went in
            call ozf
            ld a, [SM_S]
            cp [hl]
            jr z, .same
            ld [hl], a
            ld a, $34
            call og16
            ld b, $9A                       ; (Ring)
            bit 7, h
            jr z, .add
            ld b, $87                       ; (the death's)
            ld a, [rings + 1]               ; (not below 0)
            and a
            jr nz, .add
            ld a, [rings]
            cp 2
            jr nc, .add
            cpl
            inc a
            ld l, a
            jr nz, .add
            ld h, a
.add:       push bc
            call add_rings
            pop bc
            ld l, b
            ld h, 0
            call snd_play
.same:      ld a, [SM_F]
            and a
            ret nz
            ld a, $08                       ; all in: the machine's signal
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
            jp obj_kill
; this object's word at A = the maker's + HL
.ctr:       push af
            push hl
            call slm_reels.crt2
            pop de
            add hl, de
            ld d, h
            ld e, l
            pop af
            jp os16
slm_end:
