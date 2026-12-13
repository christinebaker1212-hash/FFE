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
            jp bw_vbl                       ; $D343: the V-Blank's part (SVBK 7; boss.s, bank BOSSB mapped)
            jp bw_tup                       ; $D346: the tiles' upload (SVBK 7, in a V-Blank; boss.s, BOSSB)
            jp bw_rnx                       ; $D349: the next row (view.s rw_ev)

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
            ld a, [bw_clip]                 ; (the loops' tests: patched for the step)
            and a
            ld a, $18                       ; (jr: none; cp n: the test)
            jr z, .p0
            ld a, $FE
.p0:        ld [.sc], a
            ld [.sc2], a
            ld a, [D_GCF]
            and a
            ld a, $18
            jr z, .p1
            ld a, $FE
.p1:        ld [.sg], a
            ld a, [bw_ra]
            ld [bw_clq.ra + 1], a
            ld a, [bw_rb]
            ld [bw_clq.rb + 1], a
            ld a, [bw_ca]
            ld [bw_clq.ca + 1], a
            ld a, [bw_cb]
            ld [bw_clq.cb + 1], a
            ld a, [D_PCL]
            dec a
            ld [.pc + 1], a
            ld a, [bw_cx0]
            ld [.cx + 1], a
            ld a, [bw_cy0]
            ld [.cy + 1], a
            ld a, $FF
            ld [.lr + 1], a
            ld a, [bw_rr]                   ; (an arena of several colours: one row's classes counted a step,
            inc a                           ;   bw_nr)
            cp 7
            jr c, .rr
            xor a
.rr:        ld [bw_rr], a
            ld a, [D_GCF]                   ; (an arena of several colours: colour 0 as under the boss, row by
            and a                           ;   row: the arena's colours, no rows yet)
            call nz, bw_cc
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
.sg:        jr .rq                          ; (an arena of several colours: patched to cp n, a new row's
            ld a, [bw_cr]                   ;   colours 0 first)
            cp b
            call nz, bw_nr
.rq:
.sc:        jr .in                          ; (patched to cp n with bw_clip: outside the region: the next one)
            call bw_clq
            jr nc, .adv
.in:                                        ; (column, attribute, the strip; a column from D_PCL on: the
.pc:        ld a, 0                         ;   frame's own strips, bw_fo on; patched: D_PCL - 1)
            cp [hl]
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC = its 8 rows in its palette's strip
            jr nc, .nf
            ld a, [bw_fo]
            add a, c
            ld c, a
            ld a, [bw_fo + 1]
            adc a, b
            ld b, a
.nf:        ld a, [hl+]                     ; 3 P | P << 4; bit 7: all of it the boss, no arena: its tile as
            bit 7, a                        ;   made at build time (boss.py: the step's tiles in ROM, boss.s
            jr nz, .adv                     ;   bw_tup), as for a cell over its palette's colour 0
            push bc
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
            call bw_map
            ld b, [hl]
.nv:        ld a, b                         ; ($FF none, $F0-$FE all of it the boss palette's colour 0; an arena
            inc a                           ;   of several colours: $F0 + class, the row's class for P, else
            jr z, .plain                    ;   the plain cell D_NUM + class)
            ld a, [D_GCF]
            and a
            jr nz, .gc
            ld a, b
            cp $F0
            jr c, .tl
            jr .plain
.gc:        ld a, c                         ; (several colours: the row's class for P, BW_RC: none yet, the row
            swap a                          ;   counted now; marked used this step, bit 4)
            and 7
            ld l, a
            ld a, [bw_rcb]
            add a, l
            ld l, a
            ld h, high(BW_RC)
            ld a, [hl]
            inc a
            jr nz, .hz
            call bw_cnt
            ld a, [hl]
            inc a
.hz:        set 4, [hl]
            dec a
            and 7
            ld h, a                         ; H = the class; BW_AP + 3 P its cells' places (BW_APK)
            ld a, c
            swap a
            and 7
            add a, low(BW_APK)
            ld l, a
            ld a, h
            ld h, high(BW_APK)
            cp [hl]
            call nz, bw_ap
            ld h, a
            ld a, b
            cp $F0
            jr c, .tl
            and $0F
            cp h
            jr z, .plain
            ld b, a
            ld a, [D_NUM]
            add a, b
.tl:        ld l, a                         ; its tile in this boss palette: BW_AP[P] + 16 n
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            and $0F
            add a, low(BW_AP)
            ld c, a
            ld b, high(BW_AP)
            ld a, [bc]
            ld [.ab + 1], a
            inc c
            ld a, [bc]
            add a, l
            ld l, a
            inc c
            ld a, [bc]
            adc a, h
            ld h, a
            push hl
            ld a, [bw_stb]                  ; (the strip's bank: the grid's is mapped)
            call bw_map
            ld hl, sp + 4                   ; the strip into the tile's place, then over it: low = boss low |
            ld a, [hl+]                     ;   (arena low & ~boss high), high = boss high | (arena high &
            ld h, [hl]                      ;   ~boss low): the arena's pixel where the boss has colour 0
            ld l, a
            ld b, 16
.sc1:       ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .sc1
            ld a, e
            sub 16
            ld e, a
.ab:        ld a, 0
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop hl
            ; (row by row: the tile 16-aligned in BW_BUF, E's low nibble 0 after its last)
.mr:        ld a, [de]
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
            ld a, e
            and $0F
            jr nz, .mr
            dec e
            ld a, e                         ; marked: BW_MB bit (DE / 16) & 63 (58 tiles at most: boss.s bw_tup)
            swap a
            and $0F
            ld c, a
            ld a, d
            swap a
            and $30
            or c
            ld c, a
            and 7
            inc a
            ld b, a
            ld a, c
            rrca
            rrca
            rrca
            and 7
            add a, low(BW_MB)
            ld l, a
            ld h, high(BW_MB)
            xor a
            scf
.bt:        rla
            dec b
            jr nz, .bt
            or [hl]
            ld [hl], a
            ld hl, bw_nm
            inc [hl]
            ld a, e
            and $F0
            ld e, a
.plain:     ld a, [bw_stb]
            call bw_map
            pop hl
.pl2:       inc hl
            inc hl
            pop bc
.adv:       ld a, e                         ; the next tile's place
            add a, 16
            ld e, a
            jp nc, .rec
            inc d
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
            ld [.sv + 1], a
            ld a, high(BW_L0)
            ld [.sv + 2], a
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
.sc2:       jr .ain                         ; (patched as .sc)
            call bw_clq
            jr nc, .af
.ain:       ld a, b                         ; its place in the mirror: ((cy0 + row) & 31) * 32 +
.lr:        cp $FF                          ;   ((cx0 + column) & 31), the attributes' half (the row's
            jr z, .sr                       ;   part once a row; cx0, cy0 patched)
            ld [.lr + 1], a
.cy:        add a, 0
            and 31
            rrca
            rrca
            rrca
            ld b, a
            and $E0
            ld [.rl + 1], a
            ld a, b
            and 3
            add a, high(MAPT) + 4
            ld [.rh + 1], a
.sr:        ld a, [hl+]
.cx:        add a, 0
            and 31
.rl:        or 0
            ld e, a
.rh:        ld d, 0
            ld a, [de]
            bit 4, a
            jr z, .dead
            ld b, a
            ld a, [hl]                      ; the boss's attribute, tile C; the old ones kept
            ld [de], a
            push hl
.sv:        ld hl, 0                        ; (the list's place: patched)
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
            ld [.sv + 1], a
            ld a, h
            ld [.sv + 2], a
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
.fin:       ld a, [.sv + 1]                  ; the records: (the list's end - BW_L0) / 4
            sub low(BW_L0)
            ld l, a
            ld a, [.sv + 2]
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
            ld a, [D_GCF]                   ; (the rows' colours for the new set: boss.s bo_rwb)
            and a
            ret z
            ld a, BOSSB
            call bw_map
            jp bo_rwb

; a cell outside the drawn region's inner part? B = its row, HL: its record at the column. Carry: inside
; (HL kept); no carry: outside, HL at the next record
bw_clq:     ld a, b                         ; (the region patched by bw_build for the step)
.ra:        cp 0
            jr c, .out
.rb:        cp 0
            jr nc, .out
            ld a, [hl]
.ca:        cp 0
            jr c, .out
.cb:        cp 0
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

; the arena's main colours (D_GC - 16: 8 words) -> BW_CC; D_GC's bank mapped after (BW_RC: boss.s bo_rwb)
bw_cc:      ld a, [D_GC]
            call bw_map
            ld a, [D_GC + 1]
            sub 16
            ld l, a
            ld a, [D_GC + 2]
            sbc 0
            ld h, a
            ld de, BW_CC
            ld b, 16
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ret
; ---- a new cell row in the list (an arena of several colours; HL: its first record after the row byte, B the row):
; its place in BW_RC; its classes counted if it is due (bw_rr: one row a step)
bw_nr:      ld a, b
            ld [bw_cr], a
            ld a, l
            ld [bw_rs0], a
            ld a, h
            ld [bw_rs0 + 1], a
            ld a, b
            add a, a
            add a, b
            add a, a
            add a, low(BW_RC)
            ld [bw_rcb], a
            ld a, [bw_rr]
            cp b
            ret nz
; ---- the row's classes counted (bw_cr; its records from bw_rs0): for each boss palette with cells in it (not all
; boss) the sums of their wrong pixels with each class (D_AE P: the error tables, 8 bytes a cell), the class with the
; fewest -> BW_RC + 6 row + P (kept from step to step: the other rows use the classes counted last; bit 4 kept: the
; palette used this step). The list's bank mapped after; B, C, DE, HL kept
bw_cnt:     push bc
            push de
            push hl
            ld a, [bw_stb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld hl, BW_Z
            ld c, 6
            ld a, $FF
.y:         ld [hl+], a
            dec c
            jr nz, .y
            ld hl, BW_AC
            ld c, 48
            xor a
.z:         ld [hl+], a
            dec c
            jr nz, .z
            ld a, [bw_cr]
            ld b, a
            ld a, [bw_rs0]
            ld l, a
            ld a, [bw_rs0 + 1]
            ld h, a
            dec hl
.r:         ld a, [hl+]
            cp b
            jr nz, .dec
            ld a, [bw_clip]
            and a
            jr z, .in
            call bw_clq
            jr nc, .r
.in:        inc hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            bit 7, a
            jr nz, .r
            ld c, a
            ld a, [bw_gok]
            and a
            jr z, .g2
            ld a, c                         ; (the palette has cells in the row)
            swap a
            and 7
            add a, low(BW_Z)
            ld e, a
            ld d, high(BW_Z)
            xor a
            ld [de], a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            push bc
            ld h, a
            ld a, [bw_gr]
            add a, e
            ld l, a
            ld a, [bw_gr + 1]
            adc a, h
            ld h, a
            ld a, [D_GR]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl]
            cp $FF
            jr z, .nx
            cp $F0
            jr c, .n
            and $0F
            ld b, a
            ld a, [D_NUM]
            add a, b
.n:         ld l, a                         ; its errors: D_AE P + 8 n
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            and $0F
            add a, low(D_AE)
            ld e, a
            ld d, high(D_AE)
            ld a, [de]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            inc e
            ld a, [de]
            add a, l
            ld l, a
            inc e
            ld a, [de]
            adc a, h
            ld h, a
            ld a, c
            and $70
            rrca
            add a, low(BW_AC)
            ld e, a
            ld d, high(BW_AC)
            ld b, 8
.ad:        ld a, [de]
            add a, [hl]
            jr nc, .ok
            ld a, $FF
.ok:        ld [de], a
            inc e
            inc hl
            dec b
            jr nz, .ad
.nx:        ld a, [bw_stb]                  ; (the list's bank)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop bc
            pop hl
            jr .r
.g2:        inc hl
            inc hl
            jr .r
.dec:       ld c, 0                         ; C = P
.dp:        ld a, low(BW_Z)
            add a, c
            ld l, a
            ld h, high(BW_Z)
            ld a, [hl]
            inc a
            jr z, .dq
            ld a, c                         ; the class with the fewest (D the fewest, E its class, B the class)
            add a, a
            add a, a
            add a, a
            add a, low(BW_AC)
            ld l, a
            ld h, high(BW_AC)
            ld de, $FF00
            ld b, e
.dz:        ld a, [hl+]
            cp d
            jr nc, .dg
            ld d, a
            ld e, b
.dg:        inc b
            bit 3, b
            jr z, .dz
            ld a, [bw_rcb]                  ; BW_RC + 6 row + P (bit 4 kept)
            add a, c
            ld l, a
            ld h, high(BW_RC)
            ld a, [hl]
            inc a
            jr z, .dw
            dec a
            and $10
.dw:        or e
            ld [hl], a
.dq:        inc c
            ld a, c
            cp 6
            jr c, .dp
            ld a, [bw_stb]                  ; (the list's bank back)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop hl
            pop de
            pop bc
            ret
; ---- BW_AP + 3 P <- D_GC + 3 (8 P + class): the arena cells' places in boss palette P (C's bits 4-6) with colour 0
; the class A; A kept, BW_APK + P (HL) = A. B, C, DE kept
bw_ap:      ld [hl], a
            push bc
            push de
            push af
            ld b, a
            ld a, c
            swap a
            and 7
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, b
            ld b, a
            add a, a
            add a, b
            ld l, a
            ld a, [D_GC]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [D_GC + 1]
            add a, l
            ld l, a
            ld a, [D_GC + 2]
            adc 0
            ld h, a
            ld a, c
            add a, a
            add a, c
            add a, low(BW_AP)
            ld e, a
            ld d, high(BW_AP)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            pop af
            pop de
            pop bc
            ret
; ROM bank A mapped (the interrupts map cur_rb back)
bw_map:     ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; a map copy in flight: its mirror may not change until its V-Blank has shown it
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
; the next row (view.s rw_ev, WRAM 7 mapped): its record, its line (none past line 143 or after the last row)
bw_rnx:     ldh a, [rw_p]
            add a, 10
            ldh [rw_p], a
            ld l, a
            ldh a, [rw_p + 1]
            ld h, a
            ld a, [hl]
            inc a
            jr z, .e
            ldh a, [rw_ln]
            add a, 8
            ldh [rw_ln], a
            cp 143
            ret c
.e:         xor a
            ldh [rw_ln], a
            ret
bw_end:
