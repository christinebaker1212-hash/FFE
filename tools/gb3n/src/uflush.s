; ---- uflush.s (bank CODE10): the menus' screens sent to VRAM in one step (owner, 2026-11-29: I want
; INSTANT loads, NO artifacts; videos: letters of the old and new words mixed for frames, pictures and
; outlines before or after their words, blank frames between Config's pages). The causes, all fixed
; here, for every screen of the UI library (ui.s u_flush, both copies):
;   - the pool's new tiles went to VRAM over several V-Blanks (64 at most each) while the map still
;     showed the old words through those same tiles (a redraw reuses its pool tiles);
;   - the canvas went in a later V-Blank (map and attributes possibly in two), and a screen's own
;     copy request (m_dirty) could send it before its tiles;
;   - a picture's tiles and colours went to VRAM the moment they were chosen (u_mjob).
; Now: WRAM 6 keeps what VRAM shows (U_SBUF the pool's tiles, U_SMAP / U_SATR the canvas: uf_shok).
; uf_prep: each shown tile the new view rewrites is moved first to a free pool slot (its old
; picture from U_SBUF; the shown map pointed at the slot: the same pixels, nothing changes on
; screen); then the new tiles go to VRAM, unseen; uf_final: in one V-Blank the canvas rows that
; changed (map and attributes), the pictures chosen meanwhile (from ROM), their colours and the
; sprites (OAM). With the screen black (uf_dark: a fade) or WRAM 6 not valid, the same without the
; moves. Too few free slots for the moves: those tiles go in the final V-Blank too.
UF_FEL     = U_FL + $C0         ; WRAM 7: the tiles left for the final V-Blank (32; U_FL's free end)
UF_RL      = qbuf + $A0         ; the final V-Blank's row runs: offset hi, lo, blocks - 1 (9 at most)

; ---- before u_grbuild: the moves, the new tiles (WRAM 2 after)
uf_prep:    xor a
            ld [m_dirty], a                 ; (the copy is ours: none from menu_vbl meanwhile)
            ld [uf_nfe], a
            ld [uf_fast], a
            ld a, [uf_dark]
            and a
            jr nz, .t
            ld a, [uf_shok]
            and a
            jr z, .t
            call uf_rows                    ; small enough for one V-Blank? (most cursor moves)
            call uf_cost
            jr nc, .slow
            ld a, 1                         ; (yes: uf_final sends it all, no moves)
            ld [uf_fast], a
            ld a, 2
            ldh [rSVBK], a
            ret
.slow:      call uf_flags
            call uf_moves
.t:         call uf_tiles
            ld a, 2
            ldh [rSVBK], a
            ret

; the changed tiles (UF_DBM bits in [dlo, dhi)) as runs -> UF_TRL (start, length; 32 at most), uf_trn;
; carry if they, the rows (uf_rm) and the pictures fit the final V-Blank (blocks + 2 a DMA <= 70)
UF_TRL     = UF_DBM + $20       ; WRAM 2
uf_cost:    ld a, 2
            ldh [rSVBK], a
            xor a
            ld [uf_trn], a
            ld e, 4                         ; E = the cost (the OAM, a margin)
            ld hl, UF_TRL
            ld a, [u_dlo]
            ld b, a
.t:         ld a, [u_dhi]
            cp b
            jr z, .td
            ld a, b
            call uf_dbit
            jr nz, .run
            inc b
            jr .t
.run:       ld a, [uf_trn]
            cp 32
            jr nc, .no
            inc a
            ld [uf_trn], a
            ld [hl], b
            inc hl
            ld c, 0
.rl:        inc c
            inc b
            ld a, [u_dhi]
            cp b
            jr z, .re
            ld a, b
            call uf_dbit
            jr nz, .rl
.re:        ld [hl], c
            inc hl
            ld a, e
            add a, c
            add a, 2
            jr c, .no
            ld e, a
            jr .t
.td:        ld c, 0                         ; the rows: 4 blocks each, 4 a run
.r:         ld a, c
            cp 18
            jr z, .rd
            call uf_rget
            jr z, .rn
            ld a, e
            add a, 4
            ld e, a
.rn:        inc c
            jr .r
.rd:        ld a, [uj_pend]                 ; the pictures: 6 + 2 each
            ld b, 4
.p:         rrca
            jr nc, .pn
            push af
            ld a, e
            add a, 8
            ld e, a
            pop af
.pn:        dec b
            jr nz, .p
            ld a, e
            cp 71
            ret
.no:        and a                           ; (no carry)
            ret
; NZ: tile A's bit in UF_DBM (WRAM 2); B, C, E, HL kept
uf_dbit:    push hl
            push bc
            ld c, a
            rrca
            rrca
            rrca
            and $1F
            add a, low(UF_DBM)
            ld l, a
            ld h, high(UF_DBM)
            ld a, c
            and 7
            inc a
            ld c, a
            ld a, $80
.s:         rlca
            dec c
            jr nz, .s
            and [hl]
            pop bc
            pop hl
            ret

; U_FL (WRAM 7) per pool tile: 1 shown (U_SMAP, WRAM 6), 2 in the new canvas (MC_MAP, WRAM 2); U_RM $FF
uf_flags:   ld a, 7
            ldh [rSVBK], a
            ld hl, U_FL
            ld b, 0
.z:         xor a
            ld [hl+], a
            dec b
            jr nz, .z
.z2:        ld a, $FF
            ld [hl+], a
            dec b
            jr nz, .z2
            ld hl, U_SMAP
            ld de, $0601                    ; (bank 6, flag 1)
            call uf_mark
            ld hl, MC_MAP
            ld de, $0202
            ; (fall through)
; the canvas at HL in WRAM bank D: its pool cells ORed with E into U_FL (a row at a time through U_XB)
uf_mark:    ld c, 18
.r:         push bc
            ld a, d
            ldh [rSVBK], a
            push de
            ld de, U_XB
            ld b, 32
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            pop de
            ld a, 7
            ldh [rSVBK], a
            push hl
            ld hl, U_XB
            ld b, 32
.m:         ld a, [hl+]
            sub U_T0
            jr c, .n
            push hl
            ld l, a
            ld h, high(U_FL)
            ld a, [hl]
            or e
            ld [hl], a
            pop hl
.n:         dec b
            jr nz, .m
            pop hl
            pop bc
            dec c
            jr nz, .r
            ret

; each dirty tile shown now whose picture changes: a free slot (not shown, not in the new canvas,
; not dirty) gets its old picture (U_SBUF -> VRAM, U_SBUF copy), the shown canvas points there and
; its rows go out; none free: U_RM $FE (sent in the final V-Blank)
uf_moves:   ld a, 7
            ldh [rSVBK], a
            ld c, 0                         ; C = the next slot to try
            ld e, 0                         ; E = moved
            ld a, [u_dlo]
            ld b, a
.t:         ld a, [u_dhi]
            cp b
            jr z, .td
            ld l, b
            ld h, high(U_FL)
            bit 0, [hl]
            jr z, .tn
            call uf_same
            jr z, .tn
.fs:        ld a, c
            cp U_NPOOL
            jr nc, .none
            ld l, c
            ld h, high(U_FL)
            ld a, [hl]
            and a
            jr nz, .fn
            ld a, [u_dlo]                   ; (c < dlo or c >= dhi)
            dec a
            cp c
            jr nc, .fok
            ld a, [u_dhi]
            dec a
            cp c
            jr c, .fok
.fn:        inc c
            jr .fs
.fok:       ld [hl], 4
            ld l, b
            ld h, high(U_RM)
            ld [hl], c
            inc c
            inc e
            jr .tn
.none:      ld a, [uf_nfe]                  ; (no slot: the final V-Blank sends it; 32 at most,
            cp 32                           ;   the rest the plain way)
            jr nc, .tn
            ld l, a
            inc a
            ld [uf_nfe], a
            ld a, l
            add a, low(UF_FEL)
            ld l, a
            ld h, high(UF_FEL)
            ld [hl], b
            ld l, b
            ld h, high(U_RM)
            ld [hl], $FE
.tn:        inc b
            jr .t
.td:        ld a, e
            and a
            ret z
            ; the old pictures to their slots: U_SBUF (WRAM 6) -> VRAM bank 1 and U_SBUF's slot copy
            ld b, 0
.u:         ld a, b
            cp U_NPOOL
            jr z, .ud
            ld a, 7
            ldh [rSVBK], a
            ld l, b
            ld h, high(U_RM)
            ld a, [hl]
            cp $FE
            jr nc, .un
            ld [uf_sl], a                   ; the slot
            push bc
            call uf_vb                      ; (interrupts off: the DMA inside this V-Blank)
            pop bc
            ld a, b                         ; source U_SBUF + 16 tile (WRAM 6)
            call uf_sb
            ld a, d
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ld a, [uf_sl]                   ; destination $8000 + 16 (U_T0 + slot), VRAM bank 1
            add a, U_T0
            swap a
            ld c, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, c
            and $F0
            ldh [rHDMA4], a
            ld a, 6
            ldh [rSVBK], a
            ld a, 1
            ldh [rVBK], a
            xor a
            ldh [rHDMA5], a
            ldh [rVBK], a
            ei
            ld a, b                         ; U_SBUF: the slot's copy = the tile's
            call uf_sb
            ld h, d
            ld l, e
            ld a, [uf_sl]
            call uf_sb
            ld c, 16
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .cp
            ld a, 5                         ; (the slot's outline sum dropped: ul.s UL_CK keeps what it
            ldh [rSVBK], a                  ;   sent there, and resends only when it differs)
            ld a, [uf_sl]
            ld l, a
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, UL_CK
            add hl, de
            ld [hl], 0
.un:        inc b
            jr .u
.ud:        ; the shown canvas through the slots (U_SMAP, WRAM 6); the rows changed go out (map only)
            xor a
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld [uf_rm + 2], a
            ld hl, U_SMAP
            ld c, 0                         ; C = the row
.rr:        ld b, 32
.rc:        ld a, 6
            ldh [rSVBK], a
            ld a, [hl]
            sub U_T0
            jr c, .rn
            ld e, a
            ld d, high(U_RM)
            ld a, 7
            ldh [rSVBK], a
            ld a, [de]
            cp $FE
            jr nc, .rn
            add a, U_T0
            ld e, a
            ld a, 6
            ldh [rSVBK], a
            ld [hl], e
            ld a, c
            call uf_rset
.rn:        inc hl
            dec b
            jr nz, .rc
            inc c
            ld a, c
            cp 18
            jr nz, .rr
            ld a, 6
            ldh [rSVBK], a
            ld c, 0                         ; the marked rows: U_SMAP row -> $9C00 row (2 blocks)
.rs:        ld a, c
            call uf_rget
            jr z, .rx
            push bc
            call uf_vb
            pop bc
            ld a, 6
            ldh [rSVBK], a
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, U_SMAP
            add hl, de
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            pop hl
            ld de, $9C00
            add hl, de
            ld a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            xor a
            ldh [rVBK], a
            ld a, 1
            ldh [rHDMA5], a
            ei
.rx:        inc c
            ld a, c
            cp 18
            jr nz, .rs
            ret

; Z: pool tile B in the new pool (U_BUF, WRAM 7) is as shown (U_SBUF, WRAM 6); WRAM 7 after
uf_same:    push hl
            push bc
            ld a, b
            swap a
            ld l, a
            and $0F
            add a, high(U_BUF)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld b, 16
.l:         ld a, 7
            ldh [rSVBK], a
            ld c, [hl]
            ld a, 6
            ldh [rSVBK], a
            ld a, [hl+]
            cp c
            jr nz, .x
            dec b
            jr nz, .l
.x:         ld a, 7
            ldh [rSVBK], a
            pop bc
            pop hl
            ret

; A = pool tile -> DE = U_SBUF + 16 A (= U_BUF + 16 A: the same address in WRAM 6 / 7)
uf_sb:      swap a
            ld e, a
            and $0F
            add a, high(U_SBUF)
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ret

; row A's bit in uf_rm (18 bits) set / tested (NZ: set); A, HL kept / B, C kept
uf_rset:    push hl
            push bc
            call uf_rbit
            or [hl]
            ld [hl], a
            pop bc
            pop hl
            ret
uf_rget:    push hl
            push bc
            call uf_rbit
            and [hl]
            pop bc
            pop hl
            ret
uf_rbit:    ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and 3
            add a, low(uf_rm)
            ld l, a
            ld a, high(uf_rm)
            adc a, 0
            ld h, a
            ld a, 1
            inc c
.s:         dec c
            ret z
            add a, a
            jr .s

; until the V-Blank leaves room for a short DMA (lines 144-150): returns with interrupts OFF (an
; interrupt between the check and the DMA - the sound's timer, a gradient line - can take the rest
; of the V-Blank: the DMA then ran in the picture); the caller's ei after its DMA. SVBK kept.
uf_vb:      di
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 151
            ret c
.w:         ei
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            pop af
            ldh [rSVBK], a
            jr uf_vb

; the dirty tiles [dlo, dhi) -> VRAM bank 1 (runs, at most 64 a V-Blank; $FE tiles left for the final
; V-Blank) and U_SBUF (WRAM 7 -> WRAM 6, through U_XB)
uf_tiles:   ld a, [u_dlo]
            ld b, a
.r:         ld a, [u_dhi]
            cp b
            jp z, .x
            ld a, 7                         ; skip $FE tiles (when moves were made)
            ldh [rSVBK], a
            ld l, b
            ld h, high(U_RM)
            ld a, [uf_shok]
            and a
            jr z, .st                       ; (U_RM not set up: no moves)
            ld a, [uf_dark]
            and a
            jr nz, .st
            ld a, [hl]
            cp $FE
            jr nz, .st
            inc b
            jr .r
.st:        ld c, b                         ; C = the run's first tile, E = its length
            ld e, 0
.rl:        inc e
            inc b
            ld a, [u_dhi]
            cp b
            jr z, .rd
            ld a, e
            cp 64
            jr z, .rd
            ld a, [uf_shok]
            and a
            jr z, .rl
            ld a, [uf_dark]
            and a
            jr nz, .rl
            ld l, b
            ld h, high(U_RM)
            ld a, [hl]
            cp $FE
            jr nz, .rl
.rd:        push bc
            push de
            call .cp                        ; (U_SBUF copy first: outside the V-Blank)
            pop de
            pop bc
            push bc                         ; (B = the next tile, C = the run's first)
            push de                         ; (E = its length)
.v:         di                              ; a V-Blank's start (lines 144-147), interrupts off
            ldh a, [rLY]
            cp 144
            jr c, .w
            cp 148
            jr c, .g
.w:         ei
            ld a, 2
            ldh [rSVBK], a
            call wait_vbl
            jr .v
.g:         ld a, c                         ; source U_BUF + 16 c (WRAM 7)
            call uf_sb
            ld a, d
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ld a, c
            add a, U_T0
            swap a
            ld d, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, d
            and $F0
            ldh [rHDMA4], a
            ld a, 7
            ldh [rSVBK], a
            ld a, 1
            ldh [rVBK], a
            pop de
            ld a, e
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ei
            pop bc
            jp .r
.x:         ld a, [u_dhi]
            ld [u_dlo], a
            ret
; tiles C .. C + E - 1: U_BUF (WRAM 7) -> U_SBUF (WRAM 6), a tile (16 bytes) at a time through U_XB
; (B, C, D, E, H, L changed)
.cp:        ld a, e
            and a
            ret z
            ld b, e                         ; B = tiles
            ld a, c
            call uf_sb
            ld h, d                         ; HL = the first tile (the same address in both banks)
            ld l, e
.c1:        push bc
            ld a, 7
            ldh [rSVBK], a
            push hl
            ld de, U_XB
            ld b, 16
.a:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .a
            pop hl
            ld a, 6
            ldh [rSVBK], a
            ld de, U_XB
            ld b, 16
.b:         ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .b
            pop bc
            dec b
            jr nz, .c1
            ret

; ---- after u_grbuild: the final V-Blank (WRAM 2 after). Everything worked out first: at double
; speed a line is 228 cycles, and the V-Blank's ten go fast
uf_final:   ld a, 2
            ldh [rSVBK], a
            ld a, [uf_fast]                 ; (the fast way: the rows found by uf_prep)
            and a
            call z, uf_rows                 ; uf_rm: the canvas rows that differ from U_SMAP / U_SATR
            call uf_runs                    ; -> UF_RL, uf_rn
            ld a, [uf_nfe]                  ; (those tiles' copies in U_SBUF now)
            and a
            jr z, .nf
            ld b, 0
.fc:        ld a, 7
            ldh [rSVBK], a
            ld a, b
            add a, low(UF_FEL)
            ld l, a
            ld h, high(UF_FEL)
            ld c, [hl]
            ld e, 1
            push bc
            call uf_tiles.cp
            pop bc
            inc b
            ld a, [uf_nfe]
            cp b
            jr nz, .fc
.nf:        ld a, [uf_pal]                  ; (the pictures' colours with them)
            and a
            jr z, .np
            xor a
            ld [uf_pal], a
            ld a, 1
            ldh [pal_dirty], a
.np:        call uf_vbf                     ; the V-Blank's start (lines 144-146), interrupts off
            ld a, [uf_fast]                 ; the fast way: the changed tiles first (UF_TRL runs)
            and a
            jr z, .nt
            ld a, [uf_trn]
            and a
            jr z, .nt
            ld b, a
            ld hl, UF_TRL
.tr:        ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]                     ; C = the first tile, D = the run's length
            ld c, a
            ld a, [hl+]
            ld d, a
            push hl
            push de
            ld a, c
            call uf_sb                      ; source U_BUF + 16 c (WRAM 7)
            ld a, d
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            pop de
            ld a, c
            add a, U_T0
            swap a
            ld e, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, e
            and $F0
            ldh [rHDMA4], a
            ld a, 7
            ldh [rSVBK], a
            ld a, 1
            ldh [rVBK], a
            ld a, d
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            pop hl
            dec b
            jr nz, .tr
.nt:        ld a, 2
            ldh [rSVBK], a
            ld a, [uf_rn]
            and a
            jr z, .rd
            ld b, a
            ld hl, UF_RL
.r:         ld a, [hl+]                     ; map: MC_MAP + off -> $9C00 + off
            ld d, a
            ld e, [hl]
            inc hl
            ld c, [hl]
            inc hl
            ld a, d
            add a, high(MC_MAP)
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ld a, d
            add a, $9C
            ldh [rHDMA3], a
            ld a, c
            ldh [rHDMA5], a
            ld a, d                         ; attributes: MC_ATTR + off -> bank 1 $9C00 + off
            add a, high(MC_ATTR)
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            ldh [rHDMA4], a
            ld a, d
            add a, $9C
            ldh [rHDMA3], a
            ld a, 1
            ldh [rVBK], a
            ld a, c
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            dec b
            jr nz, .r
.rd:        ld a, [uf_nfe]                  ; the tiles no slot could free (shown, rewritten)
            and a
            jr z, .np2
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld hl, UF_FEL
.fe:        ld a, [hl+]
            push hl
            push af
            call uf_sb                      ; source U_BUF + 16 t (WRAM 7)
            ld a, d
            ldh [rHDMA1], a
            ld a, e
            ldh [rHDMA2], a
            pop af
            add a, U_T0
            swap a
            ld c, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, c
            and $F0
            ldh [rHDMA4], a
            ld a, 1
            ldh [rVBK], a
            xor a
            ldh [rHDMA5], a
            ldh [rVBK], a
            pop hl
            dec b
            jr nz, .fe
.np2:       ld a, [uj_pend]                 ; the pictures chosen meanwhile
            and a
            call nz, uf_pics
            ld a, high(oam_buf)             ; the sprites (held as shown until now: u_sout)
            ldh [hram_dma + 1], a
            ldh a, [rLY]
            cp 152
            call c, hram_dma
            ei
            ld a, [uf_fast]                 ; (the fast way: those tiles' copies in U_SBUF)
            and a
            jr z, .ns
            ld a, 2
            ldh [rSVBK], a
            ld a, [uf_trn]
            and a
            jr z, .ns
            ld b, a
            ld hl, UF_TRL
.sc:        ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld e, a
            push hl
            push bc
            call uf_tiles.cp
            pop bc
            pop hl
            dec b
            jr nz, .sc
            ld a, [u_dhi]                   ; (all sent)
            ld [u_dlo], a
.ns:        ld a, 2
            ldh [rSVBK], a
            call uf_snap                    ; WRAM 6: the canvas as shown now (the rows sent)
            ld hl, UF_DBM                   ; the changed tiles: none now
            ld b, 24
            xor a
.cl:        ld [hl+], a
            dec b
            jr nz, .cl
            ld a, 1
            ld [uf_shok], a
            xor a
            ld [m_dirty], a
            ret

; uf_rm's runs of rows -> UF_RL (offset 32 first: hi, lo; 2 blocks a row - 1), uf_rn
uf_runs:    xor a
            ld [uf_rn], a
            ld hl, UF_RL
            ld c, 0
.s:         ld a, c
            cp 18
            ret z
            call uf_rget
            jr nz, .run
            inc c
            jr .s
.run:       ld b, c
.l:         inc c
            ld a, c
            cp 18
            jr z, .e
            call uf_rget
            jr nz, .l
.e:         push hl
            ld l, b                         ; 32 first
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            pop hl
            ld a, d
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, c
            sub b
            add a, a
            dec a
            ld [hl+], a
            ld a, [uf_rn]
            inc a
            ld [uf_rn], a
            jr .s

; a V-Blank's start for the final step: lines 144-146 (its DMA ~78 blocks: ~5.5 lines)
uf_vbf:     call wait_vbl
            di                              ; (interrupts off until the step is done: uf_final's ei)
            ldh a, [rLY]
            cp 144
            jr c, .no
            cp 147
            ret c
.no:        ei
            jr uf_vbf

; uf_rm = the rows where MC_MAP / MC_ATTR (WRAM 2) differ from U_SMAP / U_SATR (WRAM 6); all when
; WRAM 6 is not valid (or the screen is black)
uf_rows:    ld a, [uf_shok]
            and a
            jr z, .all
            ld a, [uf_dark]
            and a
            jr nz, .all
            xor a
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld [uf_rm + 2], a
            ld c, 0
.r:         push bc
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, MC_MAP
            add hl, de
            ld de, U_SMAP - MC_MAP
            call .cmp
            pop hl
            jr nz, .set
            ld de, MC_ATTR
            add hl, de
            ld de, U_SATR - MC_ATTR
            call .cmp
            jr z, .n
.set:       pop bc
            push bc
            ld a, c
            call uf_rset
.n:         pop bc
            inc c
            ld a, c
            cp 18
            jr nz, .r
            ld a, 2
            ldh [rSVBK], a
            ret
.all:       ld a, $FF
            ld [uf_rm], a
            ld [uf_rm + 1], a
            ld a, 3
            ld [uf_rm + 2], a
            ret
; NZ: the 32 bytes at HL (WRAM 2) differ from HL + DE (WRAM 6)
.cmp:       ld a, 2
            ldh [rSVBK], a
            push hl
            push de
            ld de, U_XB
            ld b, 32
.c1:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c1
            pop de
            pop hl
            add hl, de
            ld a, 6
            ldh [rSVBK], a
            ld de, U_XB
            ld b, 32
.c2:        ld a, [de]
            cp [hl]
            ret nz
            inc e
            inc hl
            dec b
            jr nz, .c2
            ret

; the pictures chosen since the last send (u_mjob): ROM CHGFX_BANK uj_src + 2 m (96 bytes) -> VRAM
; bank 1 $8000 + 16 (U_PIC + 6 m)
uf_pics:    ld b, 0
.l:         ld a, [uj_pend]
            and a
            ret z
            srl a
            ld [uj_pend], a
            jr nc, .n
            ldh a, [rLY]                    ; (no room left in this V-Blank: the next one; the
            cp 151                          ;   interrupts off again after it, uf_vb)
            jr c, .go
            push bc
            call uf_vb
            pop bc
.go:        ld a, b
            add a, a
            add a, low(uj_src)
            ld l, a
            ld a, high(uj_src)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl]
            ldh [rHDMA1], a
            ld a, b                         ; 96 m
            add a, a
            add a, b
            add a, a
            add a, U_PIC
            swap a
            ld c, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, c
            and $F0
            ldh [rHDMA4], a
            ld a, 1
            ldh [rVBK], a
            ld c, 6 - 1
            ld a, CHGFX_BANK
            call dma_romb
            xor a
            ldh [rVBK], a
.n:         inc b
            jr .l

; WRAM 6 = the canvas (map, attributes) as sent: the rows of uf_rm, MC_MAP / MC_ATTR (WRAM 2) ->
; U_SMAP / U_SATR
uf_snap:    ld c, 0
.r:         ld a, c
            cp 18
            jr z, .x
            call uf_rget
            jr z, .n
            push bc
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, MC_MAP
            add hl, de
            ld de, U_SMAP - MC_MAP
            call .row
            pop hl
            ld de, MC_ATTR
            add hl, de
            ld de, U_SATR - MC_ATTR
            call .row
            pop bc
.n:         inc c
            jr .r
.x:         ld a, 2
            ldh [rSVBK], a
            ret
; 32 bytes WRAM 2 HL -> WRAM 6 HL + DE
.row:       ld a, 2
            ldh [rSVBK], a
            push hl
            push de
            ld de, U_XB
            ld b, 32
.a:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .a
            pop de
            pop hl
            add hl, de
            ld a, 6
            ldh [rSVBK], a
            ld de, U_XB
            ld b, 32
.b:         ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .b
            ret

; BC bytes (64 at a time) from WRAM bank A >> 4, HL to bank A & 15, DE (through U_XB)
uf_xcp:     ld [uf_xb], a
.c:         push bc
            ld a, [uf_xb]
            swap a
            and 7
            ldh [rSVBK], a
            push de
            ld de, U_XB
            ld b, 64
.a:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .a
            pop de
            ld a, [uf_xb]
            and 7
            ldh [rSVBK], a
            push hl
            ld hl, U_XB
            ld b, 64
.b:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .b
            pop hl
            pop bc
            ld a, c
            sub 64
            ld c, a
            jr nc, .n
            dec b
.n:         or b
            jr nz, .c
            ret

section wram, $C6E0                         ; (free: after mgm.s's, before eqm.s's $C6F8)
uf_shok:    ds 1                            ; 1: WRAM 6 holds what VRAM shows
uf_dark:    ds 1                            ; 1: the screen is black (a fade): a plain send
uj_pend:    ds 1                            ; the pictures chosen, not sent (bit m)
uf_pal:     ds 1                            ; their colours to upload with them
uj_src:     ds 8                            ; their tiles' ROM addresses (CHGFX_BANK)
uf_rm:      ds 3                            ; rows (18 bits)
uf_nfe:     ds 1                            ; tiles sent in the final V-Blank (no free slot)
uf_sl:      ds 1
uf_xb:      ds 1
uf_req:     ds 1                            ; (the screens' old copy requests: unused)
uf_rn:      ds 1
uf_fast:    ds 1
uf_trn:     ds 1
