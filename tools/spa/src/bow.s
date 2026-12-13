; ---- Sonic Pocket Adventure for Game Boy Color: the boss compositor, run from WRAM 7 at $D340.
; The NGPC draws a boss as a tile map on scroll plane 1 over the arena on plane 2; the GBC has one
; background, so the cells the boss's map covers get tiles of their own (VRAM bank 1, slots kept for
; the boss from the level's start: boss.s bo_lvl), made here each step from the boss's pixels at its
; sub-cell offset (tools/spa/boss.py: strips of its pixels in each boss palette's colour numbers,
; and for each offset the list of the cells holding boss pixels: place, palette, strip rows) over the
; arena's cell in that boss palette (boss.py: each arena cell in each boss palette, the area's grid
; of them). The map mirror's
; entries under the boss are swapped for the boss's tiles (the old ones saved and put back next
; step), so the H-Blank map copy (view.s) carries them; the tiles go up by one general DMA into the
; slot set the screen does not show (two sets, a step's tiles in turn), before the V-Blank that shows
; that copy (main.s bo_tup at the next step's start, else vbl_isr: bo_flp, bo_vblk -> bw_vbl).
; It runs from WRAM so that it can map any ROM bank (the boss's data lies in banks 256 and up: the
; directory's bank bytes are their low bytes, bit 8 is set for the step: cur_rbh, main.s).
; Assembled on its own at $5300 and moved to $D340 by build.py (relocated); boss.s copies it.

section bank 1, $5340
bw_top:     jp bw_build                     ; $D340: the step's overlay (SVBK 7)
            jp bw_vbl                       ; $D343: the V-Blank's part (SVBK 7)
            jp bw_tup                       ; $D346: the tiles' upload (SVBK 7, in a V-Blank)

; ---- the step: the overlay for the map at (bw_mx, bw_my) (bw_req: shown), flip bw_flip.
; The tiles are made first, for the slot set not on screen (they go up in the next step's V-Blank,
; main.s bo_tup, or with the flip: bw_vbl); the mirror changes only once the copy in flight is shown.
bw_build:
#if T_PROF
            call prof_mk
#endif
            ldh a, [bo_v]                   ; (the last step's tiles not up yet, or the map copy in flight
            bit 3, a                        ;   shown only at the step's V-Blank, its V-Blank taken by other
            ret nz                          ;   work, as a fade's: this step's made the next, not waited for)
            call bw_skip
            ret c
            ld a, [bw_req]
            and a
            jr nz, .cmp
            ld a, [bw_np]                   ; not shown: its entries out of the mirror (once)
            and a
            jr z, .offx
            call bw_wait
            call bw_rest
.offx:      xor a
            ld [bw_last], a                 ; (a later turn on builds anew)
            ld a, $FF
            ld [bw_last + 5], a
            ret
.cmp:       ld hl, bw_mx                    ; unchanged since the last step: nothing to do
            ld de, bw_last
            ld b, 5
.ck:        ld a, [de]
            cp [hl]
            jr nz, .on
            inc hl
            inc de
            dec b
            jr nz, .ck
            ld a, [dc0]
            ld b, a
            ld a, [de]
            cp b
            jr nz, .cam
            inc de
            ld a, [dr0]
            ld b, a
            ld a, [de]
            cp b
            ret z
.cam:       ld hl, bw_ca                    ; the camera's region moved, the map did not: nothing to do
            ld a, [hl+]                     ;   while the same cells of it are inside
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld d, a
            ld e, [hl]
            push bc
            push de
            ld a, BOSSB
            call bw_map
            call bo_rngs
            pop de
            pop bc
            ld hl, bw_ca
            ld a, [hl+]
            cp b
            jr nz, .on
            ld a, [hl+]
            cp c
            jr nz, .on
            ld a, [hl+]
            cp d
            jr nz, .on
            ld a, [hl]
            cp e
            jr nz, .on
            ld a, [dc0]
            ld [bw_last + 5], a
            ld a, [dr0]
            ld [bw_last + 6], a
            ret
.on:        ld hl, bo_v                     ; (the last tiles still in the buffer: they go up with
.ub:        bit 3, [hl]                     ;   the flip)
            jr nz, .ub
            ld hl, bw_mx                    ; (kept for the next step's check)
            ld de, bw_last
            ld b, 5
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ld a, [dc0]
            ld [de], a
            inc de
            ld a, [dr0]
            ld [de], a
            ld a, BOSSB                     ; the step's places and ranges (boss.s: no ROM data)
            call bw_map
            call bo_pre
            ld a, 1                         ; (the boss's data: banks 256 and up, until the step's end)
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, [D_GCF]                   ; (an arena of several colours: colour 0 as under the boss)
            and a
            call nz, bw_col0
            ; the list of the cells holding boss pixels at this offset (the block's pointer by sy), and
            ; their tiles into the buffer one after the other
            ld a, [bw_stb]
            call bw_map
            ld hl, bw_rp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bw_sy]
            add a, a
            add a, l
            ld l, a
            jr nc, .lp
            inc h
.lp:        ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, l
            ld [bw_rp], a
            ld a, h
            ld [bw_rp + 1], a
            ld de, BW_BUF
.rec:       ld a, [hl+]                     ; the cell's row ($FF: the end)
            cp $FF
            jp z, .made
            ld b, a
            ld a, [bw_clip]
            and a
            jr z, .in
            call bw_clq                     ; (outside the region: the next one)
            jr nc, .rec
.in:        inc hl                          ; (column, attribute)
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC = its 8 rows in its palette's strip
            push hl
            ld h, b
            ld l, c
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            pop hl
            ld a, [hl+]                     ; 3 P; bit 7: all of it the boss, no arena
            bit 7, a
            jr nz, .full
            ld c, a
            ld a, [bw_gok]                  ; (the map not all inside the grid: none either)
            and a
            jr z, .pl2
            push hl
            ld a, [hl+]                     ; the arena's cell under it: the grid at the map's place +
            ld h, [hl]                      ;   the cell's
            ld l, a
            ld a, [bw_gr]
            add a, l
            ld l, a
            ld a, [bw_gr + 1]
            adc a, h
            ld h, a
            ld a, [D_GR]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl]
            cp $FE                          ; ($FF none, $FE all of it the boss palettes' colour 0)
            jr nc, .plain
            ld l, a                         ; its tile in this boss palette: D_AE[P] + 16 n
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            add a, low(D_AE)
            ld c, a
            ld b, high(D_AE)
            ld a, [bc]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            inc c
            ld a, [bc]
            add a, l
            ld l, a
            inc c
            ld a, [bc]
            adc a, h
            ld h, a
            ld a, e                         ; over the tile: low = boss low | (arena low & ~boss high),
            and $F0                         ;   high = boss high | (arena high & ~boss low): the
            ld e, a                         ;   arena's pixel where the boss has colour 0
            ld a, [de]                      ; (row 0)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 1)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 2)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 3)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 4)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 5)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 6)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
            inc e
            ld a, [de]                      ; (row 7)
            ld b, a
            inc e
            ld a, [de]
            ld c, a
            cpl
            and [hl]
            inc l
            or b
            dec e
            ld [de], a
            inc e
            ld a, b
            cpl
            and [hl]
            inc l
            or c
            ld [de], a
.plain:     ld a, [bw_stb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop hl
.pl2:       inc hl
            inc hl
.full:      inc de                          ; the next tile
            jp .rec
.made:      ld a, e                         ; the tiles made: (DE - BW_BUF) / 16
            sub low(BW_BUF)
            ld l, a
            ld a, d
            sbc high(BW_BUF)
            swap a
            ld h, a
            ld a, l
            swap a
            and $0F
            or h
            ld [bw_nt], a
            ; once the copy in flight is shown, the last step's entries back into the mirror and these
            ; in (a cell not drawn, bit 4 of its attribute clear: no boss there); the list keeps what
            ; they replace
            call bw_wait
            call bw_rest
            ld a, [bw_set]
            xor 1
            ld [bw_set], a
            ld a, [D_SLOT]
            ld c, a
            jr z, .s0
            ld a, [D_NMAX]
            add a, c
            ld c, a                         ; C = the tile
.s0:        ld a, low(BW_L0)
            ld [bw_svp], a
            ld a, high(BW_L0)
            ld [bw_svp + 1], a
            ld a, [bw_stb]
            call bw_map
            ld hl, bw_rp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.ap:        ld a, [hl+]
            cp $FF
            jr z, .fin
            ld b, a
            ld a, [bw_clip]
            and a
            jr z, .ain
            push bc
            call bw_clq
            pop bc
            jr nc, .ap
.ain:       ld a, [bw_cy0]                  ; its place in the mirror: ((cy0 + row) & 31) * 32 +
            add a, b                        ;   ((cx0 + column) & 31), the attributes' half
            and 31
            rrca
            rrca
            rrca
            ld b, a
            ld a, [bw_cx0]
            add a, [hl]
            inc hl
            and 31
            ld e, a
            ld a, b
            and $E0
            or e
            ld e, a
            ld a, b
            and 3
            add a, high(MAPT) + 4
            ld d, a
            ld a, [de]
            bit 4, a
            jr z, .dead
            ld b, a
            ld a, [hl]                      ; the boss's attribute, tile C; the old ones kept
            ld [de], a
            push hl
            ld hl, bw_svp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, b
            ld [hl+], a
            res 2, d
            ld a, [de]
            ld [hl+], a
            ld a, c
            ld [de], a
            ld a, l
            ld [bw_svp], a
            ld a, h
            ld [bw_svp + 1], a
            pop hl
.dead:      inc hl                          ; (attribute, strip address)
            inc hl
            inc hl
            ld a, [hl+]
            add a, a
            jr c, .af
            inc hl
            inc hl
.af:        inc c
            jr .ap
.fin:       ld a, [bw_svp]                  ; the records: (the list's end - BW_L0) / 4
            sub low(BW_L0)
            ld l, a
            ld a, [bw_svp + 1]
            sbc high(BW_L0)
            ld h, a
            srl h
            rr l
            srl h
            rr l
            ld a, l
            ld [bw_np], a
            ld a, [bw_nt]                   ; (the tiles to send)
            and a
            jr z, .nt
            ld hl, bo_v
            set 3, [hl]
.nt:        xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            inc a                           ; the mirror copied
            ld [map_dirty], a
            ret

; a cell outside the drawn region's inner part? B = its row, HL: its record at the column. Carry: inside
; (HL kept); no carry: outside, HL at the next record
bw_clq:     ld a, [bw_ra]
            ld c, a
            ld a, b
            cp c
            jr c, .out
            ld a, [bw_rb]
            ld c, a
            ld a, b
            cp c
            jr nc, .out
            ld a, [bw_ca]
            ld c, a
            ld a, [hl]
            cp c
            jr c, .out
            ld a, [bw_cb]
            ld c, a
            ld a, [hl]
            cp c
            ret c
.out:       inc hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            add a, a
            jr c, .o1
            inc hl
            inc hl
.o1:        and a
            ret

; ROM bank A mapped (the interrupts map cur_rb back)
; the boss palettes' colour 0: the main colour of the arena cell under the map's middle (D_GC: 32 colours,
; then a byte per grid cell), when it changes (uploaded with the palettes: bo_v bit 1)
bw_col0:    ld a, [D_W]
            add a, a
            add a, a
            ld e, a
            ld hl, bw_mx
            ld bc, D_GX0
            call .cl
            ret c
            ld hl, D_GW
            cp [hl]
            ret nc
            push af
            ld a, [D_H]
            add a, a
            add a, a
            ld e, a
            ld hl, bw_my
            ld bc, D_GY0
            call .cl
            pop bc                          ; (B: the column)
            ret c
            ld hl, D_GH
            cp [hl]
            ret nc
            ld c, a                         ; 64 + row * GW + column
            ld a, [D_GW]
            ld e, a
            ld d, 0
            ld hl, 64
            inc c
.ml:        dec c
            jr z, .md
            add hl, de
            jr .ml
.md:        ld e, b
            add hl, de
            ld a, [D_GC + 1]
            ld e, a
            ld a, [D_GC + 2]
            ld d, a
            add hl, de
            ld a, [D_GC]
            call bw_map
            ld a, [hl]
            ld hl, bw_c0i
            cp [hl]
            ret z
            ld [hl], a
            add a, a
            add a, e
            ld l, a
            ld a, d
            adc 0
            ld h, a
            ld a, [hl+]
            ld [bw_c0], a
            ld a, [hl]
            ld [bw_c0 + 1], a
            ld hl, BW_PC                    ; (boss.s bo_pcpy does the same after a copy)
            ld a, [D_NP]
            ld b, a
            ld de, 7
.w:         ld a, [bw_c0]
            ld [hl+], a
            ld a, [bw_c0 + 1]
            ld [hl], a
            add hl, de
            dec b
            jr nz, .w
            ld hl, bo_v
            set 1, [hl]
            ret
; [HL] + E, in cells, - [BC] -> A (carry: outside 0-255)
.cl:        ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld d, 0
            add hl, de
            srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, [bc]
            ld e, a
            inc bc
            ld a, [bc]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ret c
            and a
            jr nz, .o
            ld a, l
            ret
.o:         scf
            ret
bw_map:     ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; a map copy in flight: its mirror may not change until its V-Blank has shown it
bw_wait:    ld a, [hd_attr]
            ld b, a
            ld a, [hd_rem]
            or b
            ld b, a
            ldh a, [map_fl]
            or b
            ret z
            ldh a, [rHDMA5]                 ; (an H-Blank copy does not run while halted)
            bit 7, a
            jr z, bw_wait
            halt
            nop
            jr bw_wait
; carry: the map copy in flight (view.s map_copy: tiles, then from line 72 attributes, 16 bytes a line) is
; shown only at the step's V-Blank, not at the one in its middle (bw_wait would take most of the step)
bw_skip:    ld a, [hd_attr]
            ld b, a
            ld a, [hd_rem]
            ld c, a
            or b
            ld d, a
            ldh a, [map_fl]
            or d
            ret z
            ldh a, [vbl_last]
            ld d, a
            ldh a, [vbl_cnt]
            sub d
            jr nz, .y                       ; (the step's second frame)
            ld a, c
            and a
            jr nz, .y
            ldh a, [rHDMA5]                 ; the blocks left, and the attributes' 64 still to come
            bit 7, a
            ld c, 0
            jr nz, .d
            and $7F
            inc a
            ld c, a
.d:         ld a, b
            and a
            ld a, c
            jr z, .t
            add a, 64
.t:         ld c, a
            ldh a, [rLY]
            add a, c
            ret c
            cp 144
            ccf
            ret
.y:         scf
            ret
; the mirror's entries the boss replaced back in (the list: place, attribute, tile)
bw_rest:    ld a, [bw_np]
            and a
            ret z
            ld b, a
            ld hl, BW_L0
.r:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld [de], a
            res 2, d
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .r
            xor a
            ld [bw_np], a
            inc a
            ld [map_dirty], a
            ret

; ---- the V-Blank: after the flip that shows a copy made with the boss's entries (bo_flp), the
; boss's tiles up (one general DMA: the buffer -> the slots); then palettes asked for (bo_v bit 1:
; bw_pal 1 normal, 2 hit, 3 the level's back)
bw_vbl:     ldh a, [bo_flp]
            ld c, a                         ; (C: this V-Blank flipped)
            xor a
            ldh [bo_flp], a
            ld a, c
            and a
            jr z, .p
            ldh a, [bo_v]
            bit 0, a
            jr z, .p
            bit 2, a                        ; ending (boss.s bo_off) and the flip without the boss:
            jr z, .dma                      ;   the overlay's end
            ld a, [bw_np]
            and a
            jr nz, .dma
            ldh a, [bo_v]
            and $FA
            ldh [bo_v], a
            jr .p
.dma:       call bw_tup
.p:         ldh a, [bo_v]
            bit 1, a
            ret z
            ld a, [bw_pal]                  ; (the level's palettes back only with the flip that
            cp 3                            ;   takes the boss away)
            jr nz, .pg
            ld a, c
            and a
            ret z
.pg:        ldh a, [bo_v]
            res 1, a
            ldh [bo_v], a
            ld a, [bw_pal]
            ld hl, BW_PC
            cp 3
            jr nz, .pw
            ld hl, BW_LP
.pw:        ld a, [D_K]
            add a, a
            add a, a
            add a, a
            or $80
            ldh [rBCPS], a
            ld a, [D_NP]
            add a, a
            add a, a
            add a, a
            ld b, a
.pl:        ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .pl
            ret
; the tiles made by the last step up into their slot set (one general DMA; bo_v bit 3: due)
bw_tup:     ld hl, bo_v
            bit 3, [hl]
            ret z
            res 3, [hl]
            ld a, [bw_nt]
            and a
            ret z
            ld a, 1
            ldh [rVBK], a
            ld a, high(BW_BUF)
            ldh [rHDMA1], a
            ld a, low(BW_BUF)
            ldh [rHDMA2], a
            ld hl, D_VRAM
            ld a, [bw_set]
            and a
            jr z, .s0
            ld hl, D_VR1
.s0:        ld a, [hl+]
            ldh [rHDMA4], a
            ld a, [hl]
            ldh [rHDMA3], a
            ld a, [bw_nt]
            dec a
            ldh [rHDMA5], a
            ldh a, [rHDMA5]                 ; (the CPU waits for a general DMA)
            xor a
            ldh [rVBK], a
            ret
bw_end:
