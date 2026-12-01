; ---- Sonic Pocket Adventure for Game Boy Color: the boss compositor, run from WRAM 7 at $D340.
; The NGPC draws a boss as a tile map on scroll plane 1 over the arena on plane 2; the GBC has one
; background, so the cells the boss's map covers get tiles of their own (VRAM bank 1, slots kept for
; the boss from the level's start: boss.s bo_lvl), made here each step from the boss's pixels at its
; sub-cell offset (tools/spa/boss.py: strips of the NGPC's 2-bit colour numbers, the boss palette
; each cell takes, the line of each boss tile and the colour remaps between them) over the arena's
; cell in that boss palette (boss.py: each arena cell in each boss palette). The map mirror's
; entries under the boss are swapped for the boss's tiles (the old ones saved and put back next
; step), so the H-Blank map copy (view.s) carries them; the tiles go up by one general DMA in the
; V-Blank that shows that copy (main.s vbl_isr: bo_flp, bo_vblk -> bw_vbl).
; It runs from WRAM so that it can map any ROM bank (the boss's data lies in the level's banks).
; Assembled on its own at $5300 and moved to $D340 by build.py (relocated); boss.s copies it.

section bank 1, $5340
bw_top:     jp bw_build                     ; $D340: the step's overlay (SVBK 7)
            jp bw_vbl                       ; $D343: the V-Blank's part (SVBK 7)

; ---- the step: the overlay for the map at (bw_mx, bw_my) (bw_req: shown), flip bw_flip
bw_build:
.w:         ld a, [hd_attr]                 ; (a map copy in flight: its mirror may not change
            ld b, a                         ;   until its V-Blank has shown it)
            ld a, [hd_rem]
            or b
            ld b, a
            ldh a, [map_fl]
            or b
            jr z, .go
            halt
            nop
            jr .w
.go:        ld a, [bw_req]                  ; unchanged since the last step: nothing to do
            and a
            jr z, .chg
            ld hl, bw_mx
            ld de, bw_last
            ld b, 5
.ck:        ld a, [de]
            cp [hl]
            jr nz, .chg
            inc hl
            inc de
            dec b
            jr nz, .ck
            ld a, [dc0]
            ld b, a
            ld a, [de]
            cp b
            jr nz, .chg
            inc de
            ld a, [dr0]
            ld b, a
            ld a, [de]
            cp b
            ret z
.chg:       ld a, [bw_np]                   ; the saved entries back into the mirror
            and a
            jr z, .nr
            ld b, a
            ld hl, BW_SAVE
.r:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            add a, high(MAPT)
            ld d, a
            ld a, [hl+]
            ld [de], a
            set 2, d
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .r
            xor a
            ld [bw_np], a
            inc a
            ld [map_dirty], a
.nr:        ld a, [bw_req]
            and a
            jr nz, .on
            ld [bw_last], a                 ; (off: a later turn on builds anew)
            ld a, $FF
            ld [bw_last + 5], a
            ret
.on:        ld hl, bw_mx                    ; (kept for the next step's check)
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
            ; cell origin and offset: cx0 = mx >> 3, sx = mx & 7 (16 bits, signed), the same in Y
            ld a, [bw_mx]
            ld l, a
            and 7
            ld [bw_sx], a
            ld a, [bw_mx + 1]
            ld h, a
            call bw_sra3
            ld a, l
            ld [bw_cx0], a
            ld a, h
            ld [bw_cx0 + 1], a
            ld a, [bw_my]
            ld l, a
            and 7
            ld [bw_sy], a
            ld a, [bw_my + 1]
            ld h, a
            call bw_sra3
            ld a, l
            ld [bw_cy0], a
            ld a, h
            ld [bw_cy0 + 1], a
            ; the cells' table for this offset (D_PT[flip] + (8 sy + sx) * CW * CH) -> bw_pt
            ld a, [bw_flip]
            ld c, a
            add a, a
            add a, c
            add a, low(D_PT)
            ld l, a
            ld h, high(D_PT)
            ld a, [hl+]
            call bw_map
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bw_sy]
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [bw_sx]
            add a, c
            ld c, a                         ; HL += (8 sy + sx) * CWH
            ld a, [D_CWH]
            ld e, a
            ld d, 0
.pm:        ld a, c
            and a
            jr z, .pd
            add hl, de
            dec c
            jr .pm
.pd:        ld de, bw_pt
            ld a, [D_CWH]
            ld b, a
.pc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .pc
            ; the tile lines' table for the flip -> bw_tl
            ld a, [bw_flip]
            ld c, a
            add a, a
            add a, c
            add a, low(D_TL)
            ld l, a
            ld h, high(D_TL)
            ld a, [hl+]
            call bw_map
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, bw_tl
            ld a, [D_WH]
            ld b, a
.tc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .tc
            ; the strip (D_ST[8 flip + sx]): bank and address
            ld a, [bw_flip]
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [bw_sx]
            add a, c
            ld c, a
            add a, a
            add a, c
            add a, low(D_ST)
            ld l, a
            ld h, high(D_ST)
            ld a, [hl+]
            ld [bw_stb], a
            ld a, [hl+]
            ld [bw_sta], a
            ld a, [hl]
            ld [bw_sta + 1], a
            ; the buffer to fill: the one not shown next
            xor a                           ; (one buffer: the wait above keeps the flip away from it)
            ld [bw_w], a
            ld hl, BW_BUF
            and a
            jr z, .b0
            ld a, [D_CWH]                   ; + CWH * 16
            ld e, a
            ld d, 0
            ld b, 4
.bs:        sla e
            rl d
            dec b
            jr nz, .bs
            add hl, de
.b0:        ld a, l
            ld [bw_out], a
            ld a, h
            ld [bw_out + 1], a
            ; the cells
            xor a
            ld [bw_i], a
            ld [bw_cr], a
.row:       xor a
            ld [bw_cc], a
.cell:      ld a, [bw_i]
            ld l, a
            ld h, high(bw_pt)
            ld a, low(bw_pt)
            add a, l
            ld l, a
            jr nc, .pi
            inc h
.pi:        ld a, [hl]
            cp $FF
            jp z, .next
            ld [bw_e], a
            call bw_cell
.next:      ld hl, bw_out                   ; (the buffer moves on whatever the cell did)
            ld a, [hl]
            add a, 16
            ld [hl+], a
            jr nc, .n1
            inc [hl]
.n1:        ld hl, bw_i
            inc [hl]
            ld hl, bw_cc
            inc [hl]
            ld a, [D_CW]
            cp [hl]
            jr nz, .cell
            ld hl, bw_cr
            inc [hl]
            ld a, [D_CH]
            cp [hl]
            jr nz, .row
            ld a, [bw_w]                    ; done: this buffer next, the mirror copied
            ld [bo_fb7], a
            ld a, 1
            ld [map_dirty], a
            ret

; HL >>= 3 (signed)
bw_sra3:    ld b, 3
.s:         sra h
            rr l
            dec b
            jr nz, .s
            ret
; ROM bank A mapped (the interrupts map cur_rb back)
bw_map:     ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret

; one cell: (bw_cr, bw_cc) at entry bw_e (bits 0-2 the boss palette, bit 7: no colour remap)
bw_cell:    ld a, [bw_cx0]                  ; cx = cx0 + cc, in the region's inner part (dc0 + 3 ..
            ld l, a                         ;   dc0 + RW - 4: never a line the scrolling draws)
            ld a, [bw_cx0 + 1]
            ld h, a
            ld a, [bw_cc]
            ld e, a
            ld d, 0
            add hl, de
            ld a, l
            ld [bw_cx], a
            ld a, h
            ld [bw_cx + 1], a
            ld a, [dc0]
            ld e, a
            ld a, [dc0 + 1]
            ld d, a
            call bw_inner
            ret c
            ld b, RW - 6
            cp b
            ret nc
            ld a, [bw_cy0]
            ld l, a
            ld a, [bw_cy0 + 1]
            ld h, a
            ld a, [bw_cr]
            ld e, a
            ld d, 0
            add hl, de
            ld a, l
            ld [bw_cy], a
            ld a, h
            ld [bw_cy + 1], a
            ld a, [dr0]
            ld e, a
            ld a, [dr0 + 1]
            ld d, a
            call bw_inner
            ret c
            ld b, RH - 6
            cp b
            ret nc
            ld a, [bw_cy]                   ; the map offset: (cy & 31) * 32 + (cx & 31)
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [bw_cx]
            and 31
            or l
            ld l, a
            ld a, h
            add a, high(MAPT)
            ld h, a
            set 2, h                        ; (a cell not drawn: no boss there)
            bit 4, [hl]
            ret z
            res 2, h
            ld a, l
            ld [bw_ofs], a
            ld a, h
            ld [bw_ofs + 1], a
            ; the boss's 8 rows from the strip: + cc * SR * 2 + (8 cr + 8 - sy) * 2
            ld a, [bw_stb]
            call bw_map
            ld a, [D_SR2]                   ; SR * 2 (one column)
            ld e, a
            ld a, [D_SR2 + 1]
            ld d, a
            ld a, [bw_sta]
            ld l, a
            ld a, [bw_sta + 1]
            ld h, a
            ld a, [bw_cc]
            and a
            jr z, .c0
            ld b, a
.cm:        add hl, de
            dec b
            jr nz, .cm
.c0:        ld a, [bw_cr]
            inc a
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [bw_sy]
            ld b, a
            ld a, c
            sub b
            ld e, a
            ld d, 0
            sla e
            rl d
            add hl, de
            ld de, bw_px
            ld b, 16
.sc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .sc
            ld a, [bw_e]
            bit 7, a
            call z, bw_remap
            ; the mask (boss pixels: colour number not 0) and whether all of the cell is boss
            ld hl, bw_px
            ld de, bw_mk
            ld c, $FF
            ld b, 8
.mk:        ld a, [hl+]
            or [hl]
            inc hl
            ld [de], a
            inc de
            and c
            ld c, a
            dec b
            jr nz, .mk
            ld a, c
            inc a
            jr z, .out                      ; (all boss: no arena)
            ; the arena's cell (the level's cell number at (cx, cy)) in this boss palette
            ld a, [bw_cx]
            ldh [t_wx], a
            ld a, [bw_cx + 1]
            ldh [t_wx + 1], a
            ld a, [bw_cy]
            ldh [t_wy], a
            ld a, [bw_cy + 1]
            ldh [t_wy + 1], a
            call cell_at
            jr c, .out
            ld hl, D_AI                     ; its arena number (D_AI: bank, address; 2048 bytes)
            ld a, [hl+]
            call bw_map
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .out
            ld c, a                         ; entry: blob D_AE[n >> 6], + (n & 63) * 64 + P * 16
            rlca
            rlca
            and 3
            ld b, a
            add a, a
            add a, b
            add a, low(D_AE)
            ld l, a
            ld h, high(D_AE)
            ld a, [hl+]
            call bw_map
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, c
            and 63
            ld e, a
            ld d, 0
            ld b, 6
.ae:        sla e
            rl d
            dec b
            jr nz, .ae
            add hl, de
            ld a, [bw_e]
            and 7
            swap a
            ld e, a
            ld d, 0
            add hl, de
            ld de, bw_px                    ; boss | (arena & ~mask)
            ld bc, bw_mk
.ar:        ld a, [bc]
            cpl
            push bc
            ld b, a
            ld a, [hl+]
            and b
            ld c, a
            ld a, [de]
            or c
            ld [de], a
            inc de
            ld a, [hl+]
            and b
            ld c, a
            ld a, [de]
            or c
            ld [de], a
            inc de
            pop bc
            inc c
            ld a, c
            cp low(bw_mk) + 8
            jr nz, .ar
.out:       ld a, [bw_out]                  ; the tile into the buffer
            ld e, a
            ld a, [bw_out + 1]
            ld d, a
            ld hl, bw_px
            ld b, 16
.o:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .o
            ld a, [bw_np]                   ; the mirror's entry saved, then the boss's
            ld c, a
            inc a
            ld [bw_np], a
            ld b, 0
            ld hl, BW_SAVE
            add hl, bc
            add hl, bc
            add hl, bc
            add hl, bc
            ld a, [bw_ofs]
            ld e, a
            ld [hl+], a
            ld a, [bw_ofs + 1]
            ld d, a
            sub high(MAPT)
            ld [hl+], a
            ld a, [de]
            ld [hl+], a
            ld a, [D_SLOT]                  ; tile: the first slot + the cell's number
            ld c, a
            ld a, [bw_i]
            add a, c
            ld [de], a
            set 2, d
            ld a, [de]
            ld [hl], a
            ld a, [bw_e]                    ; attribute: boss palette K + P, VRAM bank 1, counted
            and 7
            ld c, a
            ld a, [D_K]
            add a, c
            or $18
            ld [de], a
            ret

; HL - DE - 3 (16 bits) -> A when 0-255; carry: below 0 or past 255
bw_inner:   ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, l
            sub 3
            ld l, a
            ld a, h
            sbc 0
            ret c
            and a
            ld a, l
            ret z
            scf
            ret

; the cell's boss pixels from tiles of lines other than its palette's: each pixel's colour number
; through the remap of its tile's line into palette P (D_RM: per line and palette, the colour
; numbers that set the low / the high bit)
bw_remap:   ld a, [bw_e]
            and 7
            ld [bw_p], a
            xor a
            ld [bw_y], a
            ld hl, bw_px
.row:       ld a, [bw_cr]                   ; the tile row: rows above sy from tile row cr - 1
            ld c, a
            ld a, [bw_sy]
            ld b, a
            ld a, [bw_y]
            cp b
            jr nc, .tr
            dec c
.tr:        ld a, c
            ld [bw_tr], a
            ld a, [hl+]                     ; m1 = lo & ~hi, m2 = hi & ~lo, m3 = lo & hi
            ld d, a
            ld a, [hl-]
            ld e, a
            ld a, e
            cpl
            and d
            ld [bw_m1], a
            ld a, d
            cpl
            and e
            ld [bw_m2], a
            ld a, d
            and e
            ld [bw_m3], a
            xor a
            ld [bw_nl], a
            ld [bw_nh], a
            ld a, [bw_sx]                   ; left part (x < sx): tile column cc - 1
            and a
            jr z, .right
            ld b, a
            ld a, $FF
.lm:        srl a
            dec b
            jr nz, .lm
            cpl
            ld [bw_m], a
            ld a, [bw_cc]
            dec a
            call bw_half
.right:     ld a, [bw_sx]                   ; right part: tile column cc
            ld b, a
            ld a, $FF
            inc b
            dec b
            jr z, .rm0
.rm:        srl a
            dec b
            jr nz, .rm
.rm0:       ld [bw_m], a
            ld a, [bw_cc]
            call bw_half
            ld a, [bw_nl]
            ld [hl+], a
            ld a, [bw_nh]
            ld [hl+], a
            ld a, [bw_y]
            inc a
            ld [bw_y], a
            cp 8
            jr nz, .row
            ret
; the pixels of mask bw_m from tile (bw_tr, column A) remapped into bw_nl / bw_nh (none: no tile)
bw_half:    ld c, a
            ld a, [bw_tr]
            ld b, a
            ld a, [D_H]
            dec a
            cp b
            ret c                           ; (row -1 or past the map: 255 / H)
            ld a, [D_W]
            dec a
            cp c
            ret c
            push hl
            ld a, [D_W]                     ; the tile's line: bw_tl[tr * W + c]
            ld e, a
            ld d, 0
            ld hl, bw_tl
            inc b
.tm:        dec b
            jr z, .t0
            add hl, de
            jr .tm
.t0:        ld e, c
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .x
            ld b, a                         ; D_RM + (line * NP + P) * 2
            ld a, [D_NP]
            ld c, a
            xor a
            inc b
.la:        dec b
            jr z, .ln
            add a, c
            jr .la
.ln:        ld c, a
            ld a, [bw_p]
            add a, c
            add a, a
            ld e, a
            ld d, 0
            ld a, [D_RM]
            call bw_map
            ld a, [D_RM + 1]
            ld l, a
            ld a, [D_RM + 2]
            ld h, a
            add hl, de
            ld a, [hl+]                     ; the low plane's set, then the high plane's
            ld e, [hl]
            call .sel
            ld hl, bw_m
            and [hl]
            ld hl, bw_nl
            or [hl]
            ld [hl], a
            ld a, e
            call .sel
            ld hl, bw_m
            and [hl]
            ld hl, bw_nh
            or [hl]
            ld [hl], a
.x:         pop hl
            ret
; the pixels whose colour number is in set A (bit v): m1 / m2 / m3 ORed (E kept)
.sel:       ld b, a
            xor a
            bit 1, b
            jr z, .s2
            ld a, [bw_m1]
.s2:        bit 2, b
            jr z, .s3
            ld c, a
            ld a, [bw_m2]
            or c
.s3:        bit 3, b
            ret z
            ld c, a
            ld a, [bw_m3]
            or c
            ret

; ---- the V-Blank: after the flip that shows a copy made with the boss's entries (bo_flp), the
; boss's tiles up (one general DMA: buffer bo_fb7 -> the slots); then palettes asked for (bo_v bit 1:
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
.dma:       ld a, 1
            ldh [rVBK], a
            ld hl, BW_BUF
            ld a, [bo_fb7]
            and a
            jr z, .b0
            ld a, [D_CWH]
            ld e, a
            ld d, 0
            ld b, 4
.bs:        sla e
            rl d
            dec b
            jr nz, .bs
            add hl, de
.b0:        ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, [D_VRAM + 1]
            ldh [rHDMA3], a
            ld a, [D_VRAM]
            ldh [rHDMA4], a
            ld a, [D_CWH]
            dec a
            ldh [rHDMA5], a
            ldh a, [rHDMA5]                 ; (the CPU waits for a general DMA)
            xor a
            ldh [rVBK], a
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
            ld hl, D_PAL
            dec a
            jr z, .pw
            ld hl, D_DEAD
            dec a
            jr z, .pw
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
bw_end:
