section bank BOSSB, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: the bosses (spa.asm BossObjPrgm and the BossN code),
; written from what the original does. The boss's tile map (the NGPC's scroll plane 1) is drawn into
; the background by the compositor (bow.s, WRAM 7); its sprites (Eggman, the hammer, ...) are objects
; as on the NGPC. While the map shows, the step's sprites and scroll are shown with the background
; copy that carries the boss (main.s bo_vblk), so the parts never part.

; ---- the boss starts: the compositor and the level's boss directory into WRAM 7, the slots' place,
; the level's palettes K-7 kept (for the end), the boss's palettes asked for
bo_init:    ld a, 7
            ldh [rSVBK], a
            ld hl, bow_rom
            ld de, BOW
            ld bc, BOW_LEN
            call memcpy
            ld a, [lvl_bank]                ; (the level's header: main.s bo_bcopy maps it)
            ld hl, $4F00
            ld de, BW_DIR
            ld bc, $F0
            call bo_bcopy
            ld a, [D_NMAX]                  ; the first slot's tile: 128 - the slots (two sets of NMAX);
            ld c, a                         ;   VRAM $9000 + 16 t, the second set 16 NMAX on
            add a, a
            cpl
            add a, 129
            ld [D_SLOT], a
            ld l, a                         ; (signed: more than 128 slots start at $8800 + ..)
            ld h, 0
            bit 6, c
            jr z, .sp
            dec h
.sp:        add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9000
            add hl, de
            ld a, l
            ld [D_VRAM], a
            ld a, h
            ld [D_VRAM + 1], a
            ld e, c
            ld d, 0
            ld b, 4
.v1:        sla e
            rl d
            dec b
            jr nz, .v1
            add hl, de
            ld a, l
            ld [D_VR1], a
            ld a, h
            ld [D_VR1 + 1], a
            ld a, [D_K]                     ; the level's palettes K-7 (header $4010 + 8 K)
            add a, a
            add a, a
            add a, a
            add a, $10
            ld l, a
            ld h, $40
            ld de, BW_LP
            ld a, [D_GCF]
            and a
            jr nz, .lpd
            ld de, BW_LP1
.lpd:       ld bc, 48
            ld a, [lvl_bank]
            call bo_bcopy
            xor a
            ld [bw_req], a
            ld [bw_np], a
            ld [bw_nt], a
            ld [bw_set], a
            ld [bw_last], a
            ld a, $FF
            ld [bw_last + 5], a
            ld hl, bw_c0v                   ; (no colour 0 voted yet, no votes)
            ld b, 16
            ld a, $FF
.c0:        ld [hl+], a
            dec b
            jr nz, .c0
            ld [bw_rs], a                   ; (no row colours: bo_rwb)
            ld hl, BW_RS
            ld b, 180
            xor a
.vt:        ld [hl+], a
            dec b
            jr nz, .vt
            dec a
            ld [BW_RS + 19], a
            ld [BW_RS + 90 + 19], a
            ld a, [D_GCF]                   ; (one arena colour: bow.s with D_AE and BW_L1)
            and a
            jr nz, .dyn
            ld hl, bow_pt
            ld b, 4
.pt:        ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .pt
            jr .apd
.dyn:       ld hl, BW_RC                    ; (no classes counted yet, BW_AP for none: bow.s bw_cnt, bw_ap)
            ld b, 48
            ld a, $FF
.rc:        ld [hl+], a
            dec b
            jr nz, .rc
            call rc_clr
            ld hl, D_AE                     ; (the arena cells' places: one table for each palette; an arena of
            ld de, BW_AP                    ;   several colours: bow.s bw_ap, row by row)
            ld b, 18
.ap:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .ap
.apd:       ld a, 1                         ; the boss's palettes
            ld [bw_pal], a
            call bo_pcpy
            ld a, 4                         ; (object code: WRAM 4)
            ldh [rSVBK], a
            xor a
            ldh [bo_flp], a
            ld a, 3                         ; overlay on, palettes due
            ldh [bo_v], a
            ret

; ---- the compositor's step (bow.s bw_build, WRAM 7 mapped): the map's cell origin and offset, the cells
; inside the drawn region, each boss palette's strip, the place in the arena's grid, the loop's start
bo_pre:     call bo_rngs
            ld a, [D_GCF]                   ; (an arena of several colours: the rows' places in BW_RC)
            and a
            call nz, bo_rt
            ; the step's tiles in ROM (boss.py 'tq'): sequence J = (frame or flip x 8 + sx) x 8 + sy, D_TQQ
            ; of them a bank from D_TQB, NMAX tiles each; none merged yet (BW_MB, bw_nm)
            ld hl, BW_MB
            xor a
            ld b, 10
.mb:        ld [hl+], a
            dec b
            jr nz, .mb
            ld a, [D_SHR]                   ; (the mirror image made of the same tiles)
            and a
            jp nz, bo_pshr
            ld a, [D_FR]
            dec a
            ld a, [bw_flip]
            jr z, .f1
            srl a
            jr .f2
.f1:        and 1
.f2:        add a, a
            add a, a
            add a, a
            ld b, a
            ld a, [bw_sx]
            add a, b
bo_pj:      add a, a
            add a, a
            add a, a
            ld b, a
            ld a, [bw_sy]
            add a, b
            ld c, 0
            ld hl, D_TQQ
.dv:        cp [hl]
            jr c, .dd
            sub [hl]
            inc c
            jr .dv
.dd:        ld e, a
            ld a, [D_TQB]
            add a, c
            ld [bw_tq], a
            ld a, [D_NSQ]
            ld c, a
            ld b, 0
            ld hl, $4000 / 16
            inc e
.ml:        dec e
            jr z, .md
            add hl, bc
            jr .ml
.md:        add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            ld [bw_tq + 1], a
            ld a, h
            ld [bw_tq + 2], a
            ; the block for the flip and X offset (D_ST[8 flip + sx]: bank, address; bw_flip bit 0 the flip,
            ; bits 1-2 a map's frame: the plane's propeller)
            ld a, [bw_flip]
            and 1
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
            ld [bw_rp], a
            ld a, [hl]
            ld [bw_rp + 1], a
bo_pf:      ld a, [bw_tq + 1]               ; (bow.s: a tile's address in ROM from its place in the buffer)
            sub low(BW_BUF)
            ld [bw_fo], a
            ld a, [bw_tq + 2]
            sbc high(BW_BUF)
            ld [bw_fo + 1], a
            ; the map's place in the arena's grid (bw_gok: all of it inside): row * GW + column (GW, the
            ; column: 16 bits)
            xor a
            ld [bw_gok], a
            ld a, [D_GX0]
            ld e, a
            ld a, [D_GX0 + 1]
            ld d, a
            ld a, [bw_cx0]
            sub e
            ld c, a
            ld a, [bw_cx0 + 1]
            sbc d
            ld b, a                         ; BC = the column
            bit 7, a
            ret nz
            ld a, [D_CW]
            add a, c
            ld e, a
            ld a, b
            adc 0
            ld d, a
            ld a, [D_GW]
            sub e
            ld a, [D_GWH]
            sbc d
            ret c
            ld a, [D_GY0]
            ld e, a
            ld a, [D_GY0 + 1]
            ld d, a
            ld a, [bw_cy0]
            sub e
            ld l, a                         ; L = the row
            ld a, [bw_cy0 + 1]
            sbc d
            ret nz
            ld a, [D_CH]
            add a, l
            ret c
            ld e, a
            ld a, [D_GH]
            cp e
            ret c
            ld a, [D_GW]
            ld e, a
            ld a, [D_GWH]
            ld d, a
            ld a, l
            ld hl, 0
            push bc
            ld b, 8
.gm:        add hl, hl
            add a, a
            jr nc, .g1
            add hl, de
.g1:        dec b
            jr nz, .gm
            pop bc
            add hl, bc
            ld a, [D_GR + 1]
            ld e, a
            ld a, [D_GR + 2]
            ld d, a
            add hl, de
            ld a, l
            ld [bw_gr], a
            ld a, h
            ld [bw_gr + 1], a
            ld a, 1
            ld [bw_gok], a
            ret
; (bo_pre) the mirror image made of the same tiles, turned (boss.py 'share'): the arena's cells mirrored too (D_AE
; D_MIR on or back when the flip changes); its X offset sx: the tiles for (8 - sx) & 7. A picture of its own
; (bw_flip bits 1-3: Last Utopia's boss turning) from its part: n = (picture - 1) x 8 + the offset
bo_pshr:    ld a, [D_SHR]
            rrca
            ld b, a
            ld a, [bw_flip]
            xor b
            and 1
            jr z, .m
            ld a, [D_SHR]
            xor 2
            ld [D_SHR], a
            bit 1, a
            ld a, [D_MIR]
            ld e, a
            ld a, [D_MIR + 1]
            ld d, a
            jr nz, .a
            xor a                           ; (back: - D_MIR)
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
.a:         ld hl, D_AE + 1
            ld a, [D_NP]
            ld b, a
.al:        ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl+], a
            inc hl
            dec b
            jr nz, .al
.m:         ld a, [bw_flip]
            rrca
            ld a, [bw_sx]
            jr nc, .s
            cpl
            inc a
            and 7
.s:         ld b, a
            ld a, [bw_flip]
            srl a
            ld a, b
            jp z, bo_pj
            ld a, [bw_flip]
            srl a
            dec a
            add a, a
            add a, a
            add a, a
            add a, b
            ld b, a
            ld a, [D_PQQ]
            ld e, a
            ld a, [D_PQB]
            ld c, a
            ld a, b
.q:         cp e
            jr c, .r
            sub e
            inc c
            jr .q
.r:         ld b, a
            ld a, c
            ld [bw_stb], a
            ld [bw_tq], a
            ld hl, $4000 / 16
            ld a, [D_PSZ]
            ld e, a
            ld d, 0
            inc b
.pl:        dec b
            jr z, .pd
            add hl, de
            jr .pl
.pd:        add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [bw_flip]                 ; (the list's address: bw_build takes it from bw_rp + 2 sy)
            and 1
            ld b, a
            ld a, [bw_sy]
            ld c, a
            ld a, b
            sub c
            add a, a
            ld e, a
            sbc a
            ld d, a
            push hl
            add hl, de
            ld a, l
            ld [bw_rp], a
            ld a, h
            ld [bw_rp + 1], a
            pop hl
            ld de, 16
            add hl, de
            ld a, l
            ld [bw_tq + 1], a
            ld a, h
            ld [bw_tq + 2], a
            jp bo_pf
; (an arena of several colours) BW_RT: map row r's classes at BW_RC + 6 ((cy0 + r) mod 7): a row's classes stay with
; the level's cell row they were counted over as the boss moves. One row's classes counted a step (bw_rr, bow.s
; bw_nr): the next, or a row new under the map (moved a row or more)
bo_rt:      ld a, [bw_rr]
            inc a
            cp 7
            jr c, .r0
            xor a
.r0:        ld [bw_rr], a
            ld a, [bw_cy0]
            ld c, a
.m7:        sub 7
            jr nc, .m7
            add a, 7                        ; A = cy0 mod 7 (the low byte's)
            ld hl, BW_RT
            ld b, 7
.t:         ld e, a
            add a, a
            add a, e
            add a, a
            add a, low(BW_RC)
            ld [hl+], a
            ld a, e
            inc a
            cp 7
            jr c, .t1
            xor a
.t1:        dec b
            jr nz, .t
            ld a, [bw_ly]
            cp c
            ret z
            ld b, a
            ld a, c
            ld [bw_ly], a
            ld a, b
            inc a
            ret z                           ; (the first step: none kept)
            ld a, c                         ; down (cy0 - last, signed > 0): the bottom row new; up: the top one
            sub b
            ld d, a
            bit 7, a
            ld a, 0
            jr nz, .up
            ld a, [bw_sy]                   ; (the bottom row: D_CH - 1, D_CH - 2 with no sub-cell offset;
            and a                           ;   it took D_CH / D_CH - 1, a row past the map: never counted)
            ld a, [D_CH]
            jr nz, .b0
            dec a
.b0:        dec a
.bt:        cp 7
            jr c, .up
            ld a, 6
.up:        ld [bw_rr], a
            ; every row new under the map counted when first drawn ($FF: bow.s .gc calls bw_cnt): moved several
            ; rows in a step, the others kept the classes of the level rows 7 above (the NSI boss falling through
            ; the mountains' dark blue kept it on the ground, where the map stands still and nothing is counted)
            ld e, a                         ; E = the row at the moving end, D = the move (signed)
            ld a, d
            bit 7, a
            ld c, 1                         ; (up: the rows from the top down)
            jr nz, .ng
            ld c, -1                        ; (down: from the bottom up)
            jr .ab
.ng:        cpl
            inc a
.ab:        cp 2                            ; (a row: it is bw_rr's, counted this step)
            ret c
            cp 7
            jr c, .n7
            ld a, 7
.n7:        ld b, a
.iv:        ld a, e
            cp 7
            ret nc
            add a, low(BW_RT)
            ld l, a
            ld h, high(BW_RT)
            ld l, [hl]
            ld h, high(BW_RC)
            ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, e
            add a, c
            ld e, a
            dec b
            jr nz, .iv
            ret
; the map's cell origin and offset, the cells inside the drawn region
bo_rngs:
            ; cell origin and offset: cx0 = mx >> 3, sx = mx & 7 (16 bits, signed), the same in Y
            ld a, [bw_mx]
            ld l, a
            and 7
            ld [bw_sx], a
            ld a, [bw_mx + 1]
            ld h, a
            call bo_sra3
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
            call bo_sra3
            ld a, l
            ld [bw_cy0], a
            ld a, h
            ld [bw_cy0 + 1], a
            ; the cells in the drawn region's inner part (columns dc0 + 3 .. dc0 + RW - 4, rows dr0 + 3 ..
            ; dr0 + RH - 4: never a line the scrolling draws): cc from dc0 + 3 - cx0, RW - 6 of them
            ld a, [dc0]
            ld l, a
            ld a, [dc0 + 1]
            ld h, a
            ld a, [bw_cx0]
            ld e, a
            ld a, [bw_cx0 + 1]
            ld d, a
            ld a, [D_CW]
            ld c, a
            ld b, RW - 6
            call bo_rng
            ld a, d
            ld [bw_ca], a
            ld a, e
            ld [bw_cb], a
            ld a, [dr0]
            ld l, a
            ld a, [dr0 + 1]
            ld h, a
            ld a, [bw_cy0]
            ld e, a
            ld a, [bw_cy0 + 1]
            ld d, a
            ld a, [D_CH]
            ld c, a
            ld b, RH - 6
            call bo_rng
            ld a, d
            ld [bw_ra], a
            ld a, e
            ld [bw_rb], a
            ld b, 1                         ; bw_clip: not all of the map's cells inside
            ld a, [bw_ca]
            or d
            jr nz, .cl
            ld a, [D_CH]
            cp e
            jr nz, .cl
            ld a, [D_CW]
            ld e, a
            ld a, [bw_cb]
            cp e
            jr nz, .cl
            dec b
.cl:        ld a, b
            ld [bw_clip], a
            ret

; HL >>= 3 (signed)
bo_sra3:    ld b, 3
.s:         sra h
            rr l
            dec b
            jr nz, .s
            ret
; the cells of 0 .. C - 1 in a window of B cells from HL + 3 - DE (16 bits, signed): D = the first,
; E = the last + 1 (none: D = E = 0)
bo_rng:     inc hl
            inc hl
            inc hl
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            jr nz, .neg
            ld a, l                         ; from 0 on: the first is it (past the last cell: none)
            cp c
            jr nc, .none
            ld d, a
            add a, b
            jr c, .lim
            cp c
            jr c, .e
.lim:       ld a, c
.e:         ld e, a
            ret
.neg:       inc a                           ; before 0 (below -256: none): from cell 0, if it reaches it
            jr nz, .none
            ld d, a
            ld a, l
            add a, b
            jr nc, .none
            jr z, .none
            cp c
            jr c, .e
            jr .lim
.none:      xor a
            ld d, a
            ld e, a
            ret


; ---- the boss's palettes: A = 1 normal, 2 hit, 3 the level's again (in the next V-Blank)
bo_pal:     ld c, a
            ld a, 7
            ldh [rSVBK], a
            ld a, c
            ld [bw_pal], a
            call bo_pcpy
            ld a, 4
            ldh [rSVBK], a
            ldh a, [bo_v]
            set 1, a
            ldh [bo_v], a
            ret

; the boss's palettes (A: 1 normal, 2 hit) into the ones uploaded (BW_PC: lines a script changes change
; there: bo_lpal); WRAM 7 mapped
bo_pcpy:    ld hl, D_PAL
            dec a
            jr z, .c
            ld hl, D_DEAD
.c:         ld de, BW_PC
            ld a, [D_NP]
            add a, a
            add a, a
            add a, a
            ld b, a
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .l
            ld a, [D_GCF]                   ; (colour 0 as under the boss's top row: bo_rwb)
            and a
            ret z
            ld hl, BW_PC
            ld de, bw_c0v
            ld a, [D_NP]
            ld b, a
.w:         ld a, [de]
            inc de
            ld c, a
            ld a, [de]
            inc de
            bit 7, a
            jr nz, .n
            ld [hl], c
            inc hl
            ld [hl-], a
.n:         ld a, l
            add a, 8
            ld l, a
            dec b
            jr nz, .w
            ret

; ---- colour 0 row by row (an arena of several colours; bow.s bw_build, WRAM 7 mapped): BW_RC (7 cell rows x 6:
; the class of the arena colour each boss palette's colour 0 needs in the row, the first cell's; $FF none) -> the
; set bw_set (BW_RS + 90 set): cy0's low byte; each palette's colour from the top (BCPS, low, high; BCPS 0: none;
; a palette's first need, also into bw_c0v and BW_PC); then for rows 1-7 the changes at their first line (n up to
; 3, n x BCPS, low, high; n $FF: no more rows). bow.s bw_arm writes the top ones in the V-Blank, view.s rw_ev the
; others in the H-Blank before each row
bo_rwb:     ld hl, BW_AC                    ; BW_AC: the classes of the palettes with cells in each row this step
            ld a, $FF                       ;   (BW_RC's bit 4, cleared for the next step), $FF the others; the
            ld b, 7                         ;   rows' places in BW_RC: BW_RT (bo_rt); rw_cur: each palette's first
.cl:
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec b
            jr nz, .cl
            ld hl, rw_cur
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld b, 0                         ; B: the last row with a need
            ld c, b
            ld de, BW_AC
.er:        ld a, c
            add a, low(BW_RT)
            ld l, a
            ld h, high(BW_RT)
            ld l, [hl]
            ld h, high(BW_RC)
            ld a, [hl+]
            inc a
            call nz, .n0
            inc e
            ld a, [hl+]
            inc a
            call nz, .n1
            inc e
            ld a, [hl+]
            inc a
            call nz, .n2
            inc e
            ld a, [hl+]
            inc a
            call nz, .n3
            inc e
            ld a, [hl+]
            inc a
            call nz, .n4
            inc e
            ld a, [hl+]
            inc a
            call nz, .n5
            inc e
            inc c
            ld a, c
            cp 7
            jr c, .er
            push bc
            ld de, BW_RS
            ld a, [bw_set]
            and a
            jr z, .s0
            ld e, low(BW_RS + 90)
.s0:        ld a, [bw_cy0]
            ld [de], a
            inc de
            ld c, 0                         ; C = P
.ip:        ld a, low(rw_cur)               ; its first row's need
            add a, c
            ld l, a
            ld h, high(rw_cur)
            ld b, [hl]
            ld a, c                         ; HL = bw_c0v + 2 P
            add a, a
            add a, low(bw_c0v)
            ld l, a
            ld h, high(bw_c0v)
            ld a, b
            inc a
            jr nz, .iw
            ld [de], a                      ; (none)
            inc de
            inc de
            inc de
            dec a
            ld [hl+], a
            ld [hl], a
            jr .in
.iw:        push hl
            ld a, b
            call rw_tri
            dec de
            ld a, [de]
            ld b, a
            dec de
            ld a, [de]
            inc de
            inc de
            pop hl
            ld [hl+], a
            ld [hl], b
            push af
            ld a, c                         ; BW_PC + 8 P
            add a, a
            add a, a
            add a, a
            add a, low(BW_PC)
            ld l, a
            ld h, high(BW_PC)
            pop af
            ld [hl+], a
            ld [hl], b
.in:        inc c
            ld a, c
            cp 6
            jr c, .ip
            pop bc
            ld hl, BW_AC + 6                ; rows 1 to B: their changes
            ld a, b
            and a
            jr z, .end
.row:       push bc
            push de
            inc de
            ld bc, 0                        ; B = the changes, C = P
.pc:        ld a, b
            cp 3
            jr nc, .pn
            ld a, [hl]
            cp $FF
            jr z, .pn
            push hl
            push af
            ld a, low(rw_cur)
            add a, c
            ld l, a
            ld h, high(rw_cur)
            pop af
            cp [hl]
            jr z, .pq
            ld [hl], a
            call rw_tri
            inc b
.pq:        pop hl
.pn:        inc hl
            inc c
            ld a, c
            cp 6
            jr c, .pc
            pop de
            ld a, b
            ld [de], a
            ld a, e
            add a, 10
            ld e, a
            pop bc
            dec b
            jr nz, .row
.end:       ld a, $FF
            ld [de], a
            jr rc_clr
.n0:        ld a, low(rw_cur) + 0
            jr .nd
.n1:        ld a, low(rw_cur) + 1
            jr .nd
.n2:        ld a, low(rw_cur) + 2
            jr .nd
.n3:        ld a, low(rw_cur) + 3
            jr .nd
.n4:        ld a, low(rw_cur) + 4
            jr .nd
.n5:        ld a, low(rw_cur) + 5
.nd:        dec hl                          ; the cell's class wanted in this step?
            bit 4, [hl]
            jr z, .nx
            res 4, [hl]
            push hl
            push af
            ld a, [hl]
            and 7
            ld [de], a
            ld b, c
            pop af
            ld l, a
            ld h, high(rw_cur)
            ld a, [hl]
            inc a
            jr nz, .nk
            ld a, [de]
            ld [hl], a
.nk:        pop hl
.nx:        inc hl
            ret
rc_clr:     ld a, $FF                       ; (no row yet for the next step: bow.s bw_nr)
            ld [bw_cr], a
            ret
; (obj.s obj_level_init's start: no object, no sprite requests, no object palettes)
oli_clr:    ld hl, slm_init                 ; (Cosmic Casino's slot machines: slot.s)
            ld a, MOVB
            call far_call
            ld a, 1                         ; (the first step reads the lists)
            ld [ld_all], a
            ld a, 4
            ldh [rSVBK], a
            ld hl, $D000
            ld bc, $1000
            call memclr
            ld a, NOBJ                      ; (obj_new: the level's own list; the menus use this byte for their own)
            ldh [oi], a
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [sprq_n], a
            ld [pal_dirty], a
            ld hl, pal_ids                  ; (4 x: id $FFFF, no users)
            ld b, 4
.pz:        ld a, $FF
            ld [hl+], a
            ld [hl+], a
            xor a
            ld [hl+], a
            dec b
            jr nz, .pz
            ld a, [cur_level]               ; LVLOBJS: the 13 lists' addresses -> lol
            add a, a
            add a, a
            ld l, a
            ld h, 0
            ld de, lvlobjs
            add hl, de
            ld de, lol
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ret
lvlobjs:    incbin_bytes LVLOBJS
; ---- the boss's rows' colour 0 for the picture's scroll (an arena of several colours; rw_arm, in a V-Blank, WRAM 7,
; lines 144-151): the set shown (bw_rs, boss.s bo_rwb): the top rows' colours now (rows above line 3 folded in),
; then the first row on screen's interrupt (view.s rw_ev, rw_ln: its line - 1)
bw_arm0:    push hl                         ; (rw_arm: registers and the WRAM bank kept)
            push de
            push bc
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            call bw_arm
            pop af
            ldh [rSVBK], a
            pop bc
            pop de
            pop hl
            ret
bw_arm:     ldh a, [rLY]
            sub 144
            cp 8
            jp nc, bw_arml
            xor a
            ldh [rw_ln], a
            ld a, [D_GCF]
            and a
            jr z, .o
            cp 2
            jp z, cs_arm
            ld a, [bw_pal]
            cp 3
            jr z, .o
            ld hl, BW_RS
            ld a, [bw_rs]
            and a
            jr z, .s0
            ld l, low(BW_RS + 90)
.s0:        ld a, [hl+]                     ; D = row 0's line: cy0 x 8 - SCY
            add a, a
            add a, a
            add a, a
            ld d, a
            ldh a, [rSCY]
            ld e, a
            ld a, d
            sub e
            ld d, a
            ld c, low(rBCPS)
            ld b, 6
.i:         ld a, [hl+]
            and a
            jr z, .in
            ldh [c], a
            inc c
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec c
            jr .ix
.in:        inc hl
            inc hl
.ix:        dec b
            jr nz, .i
.r:         ld a, [hl]                      ; the next row ($FF: none)
            inc a
            jr z, .o
            ld a, d
            add a, 8
            ld d, a
            cp 3
            jr c, .fd
            cp $C8
            jr nc, .fd
            cp 144
            jr nc, .o
            dec a
            ldh [rw_ln], a
            ld a, l
            ldh [rw_p], a
            ld a, h
            ldh [rw_p + 1], a
            jr .o
.fd:        push hl                         ; (above line 3: its changes now)
            ld a, [hl+]
            and a
            jr z, .fn
            ld b, a
.fl:        ld a, [hl+]
            ldh [c], a
            inc c
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec c
            dec b
            jr nz, .fl
.fn:        pop hl
            ld a, l
            add a, 10
            ld l, a
            jr .r
.o:         ldh a, [fx_lyc]
            jp set_lyc
; the level's start (game.s level_load, far_call): the boss's VRAM slots (the last CW x CH tiles of VRAM bank 1
; $9000-$97FF: slots 383 down, then 511 down) kept out of the tile cache, nothing shown
bo_lvl:     xor a
            ldh [bo_v], a
            ldh [bo_flp], a
            ldh [bo_shk], a
            ld [bo_shp + 2], a
; (and at the title card's end, card.s: its pool was slots 384 up) a big boss's further slots: 511 down
bo_rsv:     ld a, [lvl_bank]
            ld hl, $4F00
            ld de, pt_buf
            ld bc, 1
            call bo_bcopy
            ld a, [pt_buf]
            dec a
            ret nz
            ld a, [lvl_bank]
            ld hl, $4F0C
            ld de, pt_buf
            ld bc, 1
            call bo_bcopy
            ld a, [pt_buf]                  ; (the slots: two sets of the most cells of the boss at once)
            add a, a
            ld b, a
            ldh a, [rSVBK]
            push af
            ld a, 2
            ldh [rSVBK], a
            ld hl, SLOT_REF + 383
.r:         ld [hl], $FF
            dec hl
            ld a, h
            cp high(SLOT_REF)               ; (slot 255: VRAM bank 0; bank 1's tiles go on at $8FF0)
            jr nz, .rn
            ld hl, SLOT_REF + 511
.rn:        dec b
            jr nz, .r
            pop af
            ldh [rSVBK], a
            ret
; (main.s vbl_isr's, while bo_v is set: bw_vbl, card.s cdv) the hidden BG map whole (view.s map_copy), and the
; boss's tiles it uses up: shown (bo_flp)
bo_flip:    ldh a, [map_fl]
            and a
            ret z
            ldh a, [rHDMA5]
            bit 7, a
            ret z
            ldh a, [bo_v]
            bit 3, a
            ret nz
            xor a
            ldh [map_fl], a
            ldh a, [map_bk]
            xor $98 ^ $9C
            ldh [map_bk], a
            ldh a, [rLCDC]
            xor 8
            ldh [rLCDC], a
            ld a, 1
            ldh [bo_flp], a
            ret
; (bow.s, here for room) carry: the last picture not in the hidden map yet (bo_v bit 6: its copy still to start, as after
; a late step whose V-Blank had tiles of the level left; another would go into the tile set on screen), or the map copy in flight (view.s map_copy: tiles, then from line 72 attributes, 16 bytes a line) is
; shown only at the step's V-Blank, not at the one in its middle (bw_wait would take most of the step)
bw_skip:    ld a, [hd_attr]
            ld b, a
            ld a, [hd_rem]
            ld c, a
            or b
            ld d, a
            ldh a, [map_fl]
            or d
            jr z, bw_pnd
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
bw_pnd:     ldh a, [bo_v]                   ; carry: bit 6
            add a, a
            add a, a
            ret
; ---- (bow.s, here for room: main.s bo_vblk maps this bank) the V-Blank: after the flip that shows a copy made with the boss's entries (bo_flp), the
; boss's tiles up (one general DMA: the buffer -> the slots); then palettes asked for (bo_v bit 1:
; bw_pal 1 normal, 2 hit, 3 the level's back)
bw_vbl:     ldh a, [in_step]                ; the step's tiles: in the V-Blank in its middle, or with a copy
            ld b, a                         ;   waiting for them (main.s bo_tup: at the step's, after the
            ldh a, [map_fl]                 ;   rest of its work)
            or b
            call nz, bw_tup
            call bo_flip
            ldh a, [bo_flp]
            ld c, a                         ; (C: this V-Blank flipped)
            xor a
            ldh [bo_flp], a
            ld a, c
            and a
            jr z, .p
            ld a, [bw_set]                  ; (the rows' colours of the copy shown: bw_arm)
            ld [bw_rs], a
            ldh a, [bo_v]
            res 6, a                        ; (the last picture made is on screen: bw_skip)
            ldh [bo_v], a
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
.dma:
.p:         ldh a, [bo_v]
            bit 1, a
            ret z
            ld a, [bw_pal]                  ; (the level's palettes back only with the flip that
            cp 3                            ;   takes the boss away; 4: the boss's with its first picture's flip)
            jr c, .pg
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
            ld a, [D_GCF]
            and a
            jr nz, .pw
            ld hl, BW_LP1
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
; the tiles made by the step up (in a V-Blank, VRAM bank 1; bo_v bit 3: due), resumable: first all of the
; list's from ROM (bow.s bw_tq: as boss.py made them; bw_tqd of them done) but the first ones merged with the
; arena, as many as the lines left take (13 tiles a line); then those merged with the arena (BW_BUF, marked in BW_MB) over theirs, a byte of
; marks at a time until line 149 (the flip, the step's sprites and the rows' colours after it in the same
; V-Blank: main.s vbl_isr); a byte done is cleared; the rest in the next V-Blank (main.s
; vbl_isr shows the copy that uses them only when all are up)
bw_tup:     ldh a, [bo_v]
            bit 3, a
            ret z
            ldh a, [rHDMA5]                 ; (the map's H-Blank copy still running: starting a general DMA would
            bit 7, a                        ;   only stop it, and neither would be whole: the next V-Blank)
            ret z
            ld a, [bw_nt]
            and a
            jr z, .done
            ld b, a
            ld a, 1
            ldh [rVBK], a
            inc b                           ; ($FF: Chaotic Space's end, csend.s)
            jp z, CE_TUP
            ld hl, D_VRAM
            ld a, [bw_set]
            and a
            jr z, .s0
            ld hl, D_VR1
.s0:        ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bw_tqd]
            and a
            call z, bw_ldm
            ld c, a                         ; C: the next tile
            ld a, [bw_nt]
            sub c
            jr z, .rd
            ld b, a                         ; B: those left
            ldh a, [rLY]                    ; (LY reads 0 during most of line 153)
            cp 144
            jr c, .x
            cpl
            add a, 149                      ; 148 - LY (lines kept for the flip, the step's sprites and rows' colours)
            jr nc, .x
            ld d, a
            add a, a
            add a, d
            add a, a
            add a, a
            add a, d                        ; 13 tiles a line
            jr z, .x
            cp b
            jr nc, .all
            ld b, a
.all:       ld a, c
            add a, b
            ld [bw_tqd], a
            dec b
            push hl
            call bw_rdma
            pop hl
            ld a, [bw_tqd]
            ld c, a
            ld a, [bw_nt]
            cp c
            jr nz, .x
.rd:        ld d, h                         ; DE: the set's place
            ld e, l
            ld hl, BW_MB
            ld c, 0                         ; C: the bit (tile + (BW_BUF / 16) & 63) of the byte's first
.mb:        ld a, [hl]
            and a
            jr z, .mn
            ldh a, [rLY]
            cp 144
            jr c, .x
            cp 149
            jr nc, .x
            ld a, [hl]
            push hl
            push bc
            ld b, a
.bt:        srl b
            jr c, .rs
            inc c
            ld a, b
            and a
            jr nz, .bt
            jr .bd
.rs:        ld h, c                         ; a run of marked tiles [H, C): one general DMA, BW_BUF + 16 of
.rl:        inc c                           ;   them to the set's + 16 of them
            srl b
            jr c, .rl
            push bc
            ld a, c
            sub h
            dec a
            ld b, a
            ld a, h
            sub (BW_BUF >> 4) & 63
            swap a
            ld c, a
            and $0F
            ld h, a
            ld a, c
            and $F0
            ld l, a
            add a, low(BW_BUF)
            ldh [rHDMA2], a
            ld a, h
            adc a, high(BW_BUF)
            ldh [rHDMA1], a
            add hl, de
            ld a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            ld a, b
            ldh [rHDMA5], a
            pop bc
            inc c
            ld a, b
            and a
            jr nz, .bt
.bd:        pop bc
            pop hl
            ld [hl], 0
.mn:        inc hl
            ld a, c
            and $F8
            add a, 8
            ld c, a
            cp 64
            jr c, .mb
.done:      ld hl, bo_v
            res 3, [hl]
            xor a
            ld [bw_tqd], a
.x:         xor a
            ldh [rVBK], a
            ret
; (bw_tup) A, bw_tqd: the marked tiles at the list's start (BW_MB from bit (BW_BUF / 16) & 63 on). HL kept
bw_ldm:     push hl
            ld hl, BW_MB
            ld a, [hl+]
            rlca
            rlca
            and 3
            ld e, a
            ld bc, $0200                    ; B: the bits left in E, C: the count
.l:         srl e
            jr nc, .e
            inc c
            dec b
            jr nz, .l
            ld e, [hl]
            inc hl
            ld b, 8
            jr .l
.e:         ld a, c
            ld [bw_tqd], a
            pop hl
            ret
; A the class, C the boss palette -> [DE]: BCPS, the class' colour (BW_CC); DE after it
rw_tri:     push hl
            add a, a
            add a, low(BW_CC)
            ld l, a
            ld h, high(BW_CC)
            ld a, [D_K]
            add a, c
            add a, a
            add a, a
            add a, a
            or $80
            ld [de], a
            inc de
            ldh a, [fd_f]                   ; (a fade on: the colour at its level, fd_lv, as the palettes)
            rla
            jr c, .fd
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            pop hl
            ret
.fd:        push bc
            push de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ldh a, [fd_lv]                  ; each component 2 n less (at least 0); $10 + n: red 2 n more, $20 + n: all
            cp $10                          ;   2 n more (bend.s)
            jp nc, rw_add
            add a, a
            ld b, a
            ld a, e                         ; red
            and $1F
            sub b
            jr nc, .r
            xor a
.r:         ld c, a
            ld a, d                         ; green (lo bits 5-7, hi bits 0-1)
            and 3
            ld h, a
            ld a, e
            and $E0
            or h
            rlca
            rlca
            rlca
            and $1F
            sub b
            jr nc, .g
            xor a
.g:         ld h, a
            ld a, d                         ; blue (hi bits 2-6)
            rrca
            rrca
            and $1F
            sub b
            jr nc, .b
            xor a
.b:         add a, a
            add a, a
            ld l, a
            ld a, h
            rrca
            rrca
            rrca
            ld b, a
            and 3
            or l
            ld d, a
            ld a, b
            and $E0
            or c
            pop hl
            ld [hl+], a
            ld [hl], d
            inc hl
            ld d, h
            ld e, l
            pop bc
            pop hl
            ret

; (rw_tri, its registers) DE the colour at fd_lv $10 + n or $20 + n -> the event, back to rw_tri's caller
rw_add:     ld c, a
            and $0F
            add a, a
            ld b, a                         ; B = 2 n
            bit 5, c
            push af
            ld a, e
            and $1F
            add a, b
            cp 32
            jr c, .r
            ld a, 31
.r:         ld c, a
            pop af
            jr z, .w                        ; (red alone)
            ld a, d                         ; green
            and 3
            ld h, a
            ld a, e
            and $E0
            or h
            rlca
            rlca
            rlca
            and $1F
            add a, b
            cp 32
            jr c, .g
            ld a, 31
.g:         ld h, a
            ld a, d                         ; blue
            rrca
            rrca
            and $1F
            add a, b
            cp 32
            jr c, .b
            ld a, 31
.b:         add a, a
            add a, a
            ld l, a
            ld a, h
            rrca
            rrca
            rrca
            ld b, a
            and 3
            or l
            ld d, a
            ld a, b
            and $E0
            ld e, a
.w:         ld a, e
            and $E0
            or c
            pop hl
            ld [hl+], a
            ld [hl], d
            inc hl
            ld d, h
            ld e, l
            pop bc
            pop hl
            ret

; ---- the map's place from the boss object (sub_3A07AD + LoadBossCamera): shown while +3A is set
; (bit 7: mirrored); origin X - A (mirrored: X - (8 W - A)), Y (from the top) height - 1 - (Y + C)
bo_map:     call bo_shtick                  ; (DoShakeCamera)
            ld a, $12                       ; on screen: shown (sub_3A07DB / sub_3A07FA)
            call og16
            ld b, h
            ld c, l
            ld a, $16
            call og16
            ld d, h
            ld e, l
            call is_on_screen
            jr c, .off
            ld a, $3A
            call og8
            and a
            jr z, .show
            and $C0
            ld b, a
            ld a, $14
            call og8
            and $C0
            cp b
            jr z, bo_cam
.show:      ld a, $14
            call og8
            and $C0
            set 5, a
            ld e, a
            ld a, $3A
            call os8
            jr bo_cam
.off:       ld e, 0
            ld a, $3A
            call os8
bo_cam:     ld a, 7                         ; (LoadBossCamera alone: the map as +3A says)
            ldh [rSVBK], a
            ldh a, [oz]
            or $3A                          ; (the object's RAM is WRAM 4: read before the switch)
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, 4
            ldh [rSVBK], a
            ld b, [hl]                      ; +3A
            ld a, l
            and $80
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a                         ; DE = X
            inc l
            inc l
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            push af                         ; Y high
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            and a
            ld [bw_req], a
            ld a, b
            and 7                           ; (bits 0-2: Last Utopia's boss's picture as it turns)
            rlc b
            rla
            ld [bw_flip], a
            rra
            jr nc, .nf
            ld a, [D_W]                     ; mirrored: 8 W - A
            add a, a
            add a, a
            add a, a
            ld hl, D_A
            sub [hl]
            jr .ax
.nf:        ld a, [D_A]
.ax:        ld l, a
            ld a, e
            sub l
            ld [bw_mx], a
            ld a, d
            sbc 0
            ld [bw_mx + 1], a
            pop af                          ; Y + C
            ld b, a
            ld a, [D_C]
            add a, c
            ld c, a
            ld a, b
            adc 0
            ld b, a
            ld a, [lv_h]                    ; height - 1 - (Y + C)
            sub 1
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub c
            ld [bw_my], a
            ld a, h
            sbc b
            ld [bw_my + 1], a
            ld a, 4
            ldh [rSVBK], a
            ret

; ---- the overlay and palettes off (the map gone for good), the level's palettes back
bo_off:     ld a, 7
            ldh [rSVBK], a
            xor a
            ld [bw_req], a
            ld a, 3
            ld [bw_pal], a
            ld a, 4
            ldh [rSVBK], a
            ldh a, [bo_v]                   ; (the overlay removed by the next build; bits 0 and 2 off at
            or 6                            ;   the flip that shows that: bow.s bw_vbl)
            ldh [bo_v], a
            ret

; ---- SetCameraShake: the original's table (B:HL, bytes until 99) read a step at a time
bo_shake:   ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, b
            ld [bo_shp + 2], a
            ret
bo_shtick:  ld a, [bo_shp + 2]
            and a
            jr z, .z
            ld b, a
            ld a, [bo_shp]
            ld l, a
            ld a, [bo_shp + 1]
            ld h, a
            push hl
            call ngp_get4
            call rbank
            pop hl
            inc hl
            ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, [pt_buf]
            cp 99
            jr nz, .s
            xor a
            ld [bo_shp + 2], a
.z:         xor a
.s:         ldh [bo_shk], a
            ret

; ---- DoBossCam_X: GetCameraLimits, X limits from IX = HL, width IY = DE: [HL, HL + DE - 160]
bo_camx:    ld a, l
            ld [lim_x0], a
            ld a, h
            ld [lim_x0 + 1], a
            push hl
            ld hl, -160
            add hl, de
            pop de
            add hl, de
            ld a, l
            ld [lim_x1], a
            ld a, h
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
            ret

; ---- DoBossCam_Y: Y limits from HL (the screen's bottom, as ncam_y), height DE: [HL, HL + DE - 152]
bo_camy:    ld a, l
            ld [lim_y0], a
            ld a, h
            ld [lim_y0 + 1], a
            push hl
            ld hl, -152
            add hl, de
            pop de
            add hl, de
            ld a, l
            ld [lim_y1], a
            ld a, h
            ld [lim_y1 + 1], a
            ld hl, lim_en
            set 1, [hl]
            ret

; ---- small helpers (the object's fields: oapi.s og8 / os8 / og16 / os16)
; the creator's (+08) byte at offset A -> A
pg8:        ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl]
            ret
; the creator's byte at offset A <- E
ps8:        ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld [hl], e
            ret
; the creator's word at offset A -> HL
pg16:       ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; a child's (DE: base) word at offset A <- HL
cs16:       push de
            or e
            ld e, a
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            pop de
            ret
; the object's byte at offset A decremented -> Z when 0
odec:       call ozf
            dec [hl]
            ret
; the object's byte at offset A: bit B set / reset
oset:       call ozf
            ld a, [hl]
            or b
            ld [hl], a
            ret
ores:       call ozf
            ld a, b
            cpl
            and [hl]
            ld [hl], a
            ret
; the object's 4 bytes at offset A <- B:HL (an original address), 0
oset3:      push hl
            call ozf
            pop de
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld [hl], b
            inc l
            ld [hl], 0
            ret
; SetAniScriptObj with the original address in B:HL
oscr:       jp o_script
; PlaySound HL
osnd:       jp snd_play

; ---- obj12: the boss (BossObjPrgm): its ID from the entry; waits for the player's touch on its body
; box (BossBdyBoxes), then its BossN_Load
BOSSBDY    = $3A0683                ; BossBdyBoxes
ngp_3A0614: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $10
            call os8
            ld a, [t_ent + 6]
            ld hl, BOSSBDY & $FFFF
            ld b, BOSSBDY >> 16
            call o_ptr4
            ld a, $2E
            call oset3
            ld hl, .run
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.run:       call obj_offkill
            call o_touch
            ret nc
            call obj_deact_gone
            ld a, $10
            call og8
            and a
            jp z, boss0_load
            dec a
            jp z, boss1_load
            dec a
            jp z, boss2_load
            dec a
            ld b, OBJ2B                     ; (Boss3_Load: knux.s, in the objects' second bank; Boss4_Load: silver.s)
            ld hl, k3_load
            jr z, .far
            dec a
            ld b, OBJ4B
            ld hl, k4_load
            jr z, .far
            dec a                           ; (Boss5_Load: angel.s; Boss6_Load: utopia.s)
            ld hl, k5_load
            jr z, .far
            ld hl, k6_load
.far:       ld a, b
            push hl
            push bc
            call obj_setprg
            pop af
            pop hl
            jp far_call

; ---- shared: SetBossHits (Opts_BossHitCnt: 6 on easy, else 8), +3A / +38 / +3C 0, +3B 1
bo_hits:    ld a, [opt_diff]
            and a
            ld e, 6
            jr z, .e
            ld e, 8
.e:
#if T_BOSS1
            ld e, 1                         ; (test builds, --boss1: one hit)
#endif
            ld a, $39
            call os8
            ld e, 0
            ld a, $3A
            call os8
            ld a, $38
            call os8
            ld a, $3C
            call os8
            ld e, 1
            ld a, $3B
            jp os8
; the hit flash (Boss0_Update's start): while +38 bit 2, +3C counts down (then bits 0 and 2 off); the
; boss's palettes hit (odd) / normal (even)
bo_flash:   ld a, $38
            call og8
            bit 2, a
            ret z
            ld a, $3C
            call odec
            jr nz, .p
            ld b, $05
            ld a, $38
            call ores
.p:         ld a, $3C
            call og8
            and 1
            inc a
            jp bo_pal
; KillChildObjs: the objects this one made, gone (their palettes back)
bo_kids:    ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            ld hl, OBJS
            ld b, NOBJ
.l:         ld a, l
            or $08
            ld c, a
            push hl
            ld l, c
            ld a, [hl+]
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr nz, .n
            pop hl
            push hl
            ld a, [hl+]
            or [hl]
            jr z, .n
            push de
            push bc
            ldh a, [oz]                     ; (pal_rem works on oz: the child's for a moment)
            push af
            ldh a, [oz + 1]
            push af
            ld a, l
            and $80
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            pop af
            ldh [oz + 1], a
            pop af
            ldh [oz], a
            pop bc
            pop de
            pop hl
            push hl
            xor a
            ld [hl+], a
            ld [hl], a
.n:         pop hl
            ld a, l
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            ret
; HL = the object's word at offset A + DE
oadd16:     push de
            call og16
            pop de
            add hl, de
            ret
; the object's word at offset C <- its word at offset A + DE
omov16:     push bc
            call oadd16
            pop bc
            ld d, h
            ld e, l
            ld a, c
            jp os16

; ---- Boss0 (Neo South Island): Eggman's hammer car. Boss0_Load: hits, the player's screen height
; ($6E), the camera's X range [X - 64] (DoBossCam_X), the boss theme's group
B0_IDLE    = $3A1499                ; AniScr_3A1499 (Spr_02BB)
B0_RUN     = $3A1481
B0_FACE    = $3A0B22                ; Eggface's scripts and palettes (off_3A0B22)
B0_SHAKE   = $3A1456                ; BossShakeBig
B0_ESC     = $3A0BAE                ; the escape's record
HAM_UP     = $3A149D
HAM_SM1    = $3A14AD
HAM_SM2    = $3A1569
HAM_PW     = $3A1671
HAM_FLY    = $3A18AC
EXPL_ANI   = $3A0BCE
boss0_load: call bo_hits
            ld a, 1                         ; (SetCamOneWayY)
            ld [ow_y], a
            ld a, 1                         ; (sub_39D0AA: the boss's music kept; the player in front)
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, $6E
            ld [scr_y1], a
            ld a, $12
            ld de, -64
            call oadd16
            ld de, 160
            call bo_camx
            ld a, $1C
            call snd_group
            ld hl, boss0_init
            ld a, BOSSB
            jp obj_setprg
; Boss0_Init: the animation, palettes and tiles; 152 px above its landing Y, moving left; the theme
boss0_init: ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld a, $32
            call os16
            ld a, $34
            call os16
            call bo_init
            ld a, $12                       ; X + 64
            ld de, 64
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16                       ; +3E = Y - 1, Y = +3E + 152
            ld de, -1
            call oadd16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $3E
            ld c, $16
            ld de, 152
            call omov16
            ld e, 0
            ld a, $40
            call os8
            ld a, $3D
            call os8
            ld a, $41
            call os8
            ld a, $42
            call os8
            ld de, -384
            ld a, $1A
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld hl, $3E
            call snd_play
            ld hl, boss0_setdelay
            ld a, BOSSB
            jp obj_setprg
; Boss0_SetDelay: two seconds before it appears
boss0_setdelay:
            ld e, 1
            ld a, $3B
            call os8
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss0_waitdrop
            ld a, BOSSB
            jp obj_setprg
; Boss0_WaitDrop: Eggman's face and the hammer, the bomb sound, then the fall
boss0_waitdrop:
            ld a, $3D
            call odec
            ret nz
            ld hl, eggface
            call o_new
            ret c
            ld hl, B0_FACE & $FFFF
            ld a, $2A
            call cs16
            ld a, $2C
            push de
            or e
            ld e, a
            ld a, B0_FACE >> 16
            ld [de], a
            inc de
            xor a
            ld [de], a
            pop de
            ld hl, b0_hammer
            call o_new
            ld hl, $BC
            call snd_play
            ld hl, boss0_fall
            ld a, BOSSB
            call obj_setprg
; Boss0_Fall: four pixels a frame down to the landing Y; the camera shakes, the explosion sound
boss0_fall: ld a, $16
            ld de, -4
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $3E                       ; Y > +3E: on
            call og16
            ld a, l
            sub e
            ld a, h
            sbc d
            bit 7, a
            jp nz, boss0_update
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, B0_SHAKE & $FFFF
            ld b, B0_SHAKE >> 16
            call bo_shake
            ld hl, $BA
            call snd_play
            ld e, 35
            ld a, $3D
            call os8
            ld hl, boss0_waitshake
            ld a, BOSSB
            call obj_setprg
; Boss0_WaitShake, then Eggman laughs
boss0_waitshake:
            ld a, $3D
            call odec
            jp nz, boss0_update
            ld b, $10
            ld a, $38
            call oset
            ld e, 46
            ld a, $3D
            call os8
            ld hl, boss0_waitlaugh
            ld a, BOSSB
            call obj_setprg
; Boss0_WaitLaugh, then the camera's range widened (40 px left: [x0 - 40, x0]), the drive
boss0_waitlaugh:
            ld a, $3D
            call odec
            jp nz, boss0_update
            ld a, [lim_x0]
            ld l, a
            ld a, [lim_x0 + 1]
            ld h, a
            ld de, -40
            add hl, de
            ld de, 200
            call bo_camx
            ld a, [cam_x]                   ; CalcPlayerScrX
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ld e, $0C
            ld a, $3B
            call os8
            ld b, $02
            ld a, $38
            call oset
            ld hl, B0_RUN & $FFFF
            ld b, B0_RUN >> 16
            call oscr
            ld hl, boss0_main
            ld a, BOSSB
            call obj_setprg
; boss0_main: the player's hits, hurting the player, the drive between the camera's edges, the stops
boss0_main: ld a, $38
            call og8
            bit 0, a
            jr nz, .hurt
            call o_atkby
            jr nc, .hurt
            ld b, $05                       ; hit: invulnerable (bits 0, 2), 30 frames, the rebound
            ld a, $38
            call oset
            ld e, 30
            ld a, $3C
            call os8
            ld hl, P_FL
            set 3, [hl]
            ld a, $39
            call odec
            jp z, boss0_dead
            ld hl, $8B
            call snd_play
            jr .mv
.hurt:      call bo_patk                    ; (the attacking player is not hurt)
            jr c, .mv
            call o_hurt
            jr nc, .mv
            ld b, $10
            ld a, $38
            call oset
.mv:        ld a, $3B
            call og8
            cp $0D
            jr z, .pw
            cp $0E
            jr z, .pw
            ld a, $41
            call og8
            and a
            jr z, .turn
            ld e, 0
            ld a, $41
            call os8
            ld a, $42
            call ozf
            inc [hl]
            ld a, $39                       ; hits left > 4: no stops
            call og8
            cp 5
            jr nc, .turn
            ld a, $38
            call og8
            bit 7, a
            jr z, .turn
            ld a, $3B
            call og8
            cp $0B
            ld c, 2
            jr nz, .c2
            inc c
.c2:        ld a, $42
            call og8
            cp c
            jr nz, .turn
            ld a, $3B
            call og8
            ld e, $0D
            cp $0C
            jr nz, .st
            ld e, $0E
.st:        ld a, $3B
            call os8
            ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
.pw:        ld a, $41
            call og8
            and a
            jp z, boss0_update
            ld a, $3B
            call og8
            ld e, $0B
            cp $0E
            jr nz, .sr
            ld e, $0C
.sr:        ld a, $3B
            call os8
            ld hl, B0_RUN & $FFFF
            ld b, B0_RUN >> 16
            call oscr
            jp boss0_update
.turn:      ld a, [lim_x0]                  ; X <= x0 - 72 or X >= x1 + 232: turn
            ld l, a
            ld a, [lim_x0 + 1]
            ld h, a
            ld de, -72
            add hl, de
            push hl
            ld a, $12
            call og16
            pop de
            call cps                        ; X < x0 - 72
            jr c, .tn
            ld a, l
            cp e
            jr nz, .t2
            ld a, h
            cp d
            jr z, .tn                       ; (X = x0 - 72)
.t2:        push hl
            ld a, [lim_x1]
            ld l, a
            ld a, [lim_x1 + 1]
            ld h, a
            ld de, 232
            add hl, de
            ld d, h
            ld e, l
            pop hl
            call cps
            jr c, .go
.tn:        ld a, $1A
            call og16
            xor a
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            ld a, $1A
            call os16
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld e, 0
            ld a, $42
            call os8
            ld a, $3B
            call og8
            ld e, $0B
            cp $0C
            jr z, .t3
            ld e, $0C
.t3:        ld a, $3B
            call os8
            ld a, $39
            call og8
            cp 5
            jr nc, .go
            ld b, $80
            ld a, $38
            call oset
.go:        call obj_addspd
; Boss0_Update: flashing, its height (+3E + the hammer's bounce +40), its tile map, its sprite
boss0_update:
            call bo_flash
            ld a, $3B
            call og8
            cp 1
            jr z, .m
            ld a, $40
            call og8
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .p
            dec d
.p:         ld a, $3E
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
.m:         call bo_map
            call o_anim
            ret
; the last hit: the score, the music stopped, the explosion, the wreck; a hop
boss0_dead: ld b, $02
            ld a, $38
            call ores
            ld b, $08
            ld a, $38
            call oset
            ld hl, 1000
            call add_score
            ld hl, $7F
            call snd_play
            ld hl, $8A
            call snd_play
            ld hl, b0_wreck
            call o_new
            ld de, 0
            ld a, $1A
            call os16
            ld de, $200
            ld a, $1C
            call os16
            ld a, $3E
            ld de, -8
            call oadd16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld e, 75
            ld a, $3D
            call os8
            ld hl, boss0_defeated
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
; Boss0_Defeated: hops and falls with explosions every four frames; then its tile map and children
; gone, the escape
boss0_defeated:
            ld a, $3D
            call odec
            jr nz, .x
            xor a
            ld e, a
            ld a, $3A
            call os8
            call bo_off
            call bo_kids
            ld hl, B0_ESC & $FFFF
            ld b, B0_ESC >> 16
            ld a, $2A
            call oset3
            jp bo_escape
.x:         ld a, $3D
            call og8
            and 3
            jr nz, .mv
            ld hl, bo_expl
            call o_new
            jr c, .mv
            ld a, $12
            call og16
            ld a, $12
            call cs16
            ld a, $16
            push de
            ld de, 16
            call oadd16
            pop de
            ld a, $16
            call cs16
            ld a, e
            or $0D
            ld l, a
            ld h, d
            ld [hl], 4
.mv:        call obj_addspd
            ld a, $1C
            ld de, -$80
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $16                       ; Y <= +3E: Y speed 0
            call og16
            push hl
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            pop hl
            call cps
            jr c, .z
            ld a, l
            cp e
            jr nz, .f
            ld a, h
            cp d
            jr nz, .f
.z:         ld de, 0
            ld a, $1C
            call os16
.f:         call bo_flash
            jp bo_map

; IsPlrAttacking (an attack box other than the invincibility one: carry)
bo_patk:    ld a, [P_ATK]
            ld b, a
            ld a, [P_ATK + 1]
            ld c, a
            ld a, [P_ATK + 2]
            ld d, a
            or b
            or c
            ret z
            ld a, b
            cp $06
            jr nz, .y
            ld a, c
            cp $C2
            jr nz, .y
            ld a, d
            cp $39
            ret z
.y:         scf
            ret

; ---- reading the boss's record (+2A: an original address) at offset A: 4 bytes -> pt_buf
bo_rec:     push af
            ld a, $2A
            call ozf
            ld e, [hl]
            inc l
            ld d, [hl]
            inc l
            ld b, [hl]
            pop af
            ld l, a
            ld h, 0
            add hl, de
            call ngp_get4
            jp rbank
; SetAniScriptObj with the script at the record's offset A
bo_recscr:  call bo_rec
            ld a, [pt_buf]
            ld l, a
            ld a, [pt_buf + 1]
            ld h, a
            ld a, [pt_buf + 2]
            ld b, a
            jp oscr
; AddObjPalette: the record's word at offset A, slot C
bo_recpal:  push bc
            call bo_rec
            pop bc
            ld a, [pt_buf]
            ld l, a
            ld a, [pt_buf + 1]
            ld h, a
            ld a, c
            jp o_pal
; position and facing from the creator (+12, +16, +14)
bo_follow:  ld a, $12
            call pg16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call pg16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $14
            call pg8
            ld e, a
            ld a, $14
            call os8
            ld e, 1                         ; (a part of the boss in the background: oapi.s o_hd)
            ld a, $7F
            jp os8

; ---- Boss_Eggface: Eggman's face, by its boss's flags (+38: bit 3 beaten, 6 hidden, 2 hurt, 4 laugh,
; 5 another); record (+2A): scripts at +0 / +4 laugh / +8 / +C hurt (looking left / right) / +10
; beaten / +14, palettes at +18 / +1A
eggface:    xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            xor a
            call bo_recscr
            ld de, $100A
            ld a, $0E
            call os16
            ld a, $1A
            ld c, 1
            call bo_recpal
            ld a, $18
            ld c, 0
            call bo_recpal
            ld a, $38
            call pg8
            ld e, a
            ld a, $38
            call os8
            ld a, $39
            call os8
            ld hl, eggf_main
            ld a, BOSSB
            call obj_setprg
eggf_main:  ld a, $38                       ; Eggface_Main
            call pg8
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jr z, .n3
            ld a, $39
            call og8
            bit 3, a
            jr nz, .pos
            ld a, $10
            call bo_recscr
            jr .pos
.n3:        bit 6, e
            jr nz, .pos
            bit 2, e
            jr z, .n2
            ld a, $39
            call og8
            bit 2, a
            jr nz, .n2
            ld a, $12                       ; the player right of it: +C, else +8
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call cps
            ld a, $08
            jr c, .hs
            ld a, $0C
.hs:        call bo_recscr
            jr .pos
.n2:        ld a, $38
            call og8
            bit 4, a
            jr z, .n4
            ld b, $10
            ld a, $38
            call ores
            ld a, $04
            call bo_recscr
            ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            res 4, [hl]
.n4:        ld a, $38
            call og8
            bit 5, a
            jr z, .pos
            ld b, $20
            ld a, $38
            call ores
            ld a, $14
            call bo_recscr
            ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            res 5, [hl]
.pos:       ld a, $38
            call og8
            ld e, a
            ld a, $39
            call os8
            call bo_follow
            ld a, $38
            call og8
            bit 6, a
            ret nz
            jp o_anim

; ---- Boss0_Hammer: raised while the boss appears (+3B 1), then smashing by the boss's move: $0B
; right, $0C left, $0D / $0E the power smash; it hurts on its attack box, its landings (+41 2) shake
; the camera and hurt a player on the ground; +40 its bounce and +41 1 the swing's end go to the boss
b0_hammer:  xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            ld a, $40
            call os8
            ld a, $41
            call os8
            ld hl, HAM_UP & $FFFF
            ld b, HAM_UP >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            ld a, 1
            call o_pal
            ld hl, $12D
            xor a
            call o_pal
            ld de, 0
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld hl, .wt
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.wt:        ld a, $3B                       ; Boss0_HammerWt
            call pg8
            ld e, a
            ld a, $3B
            call os8
            cp 1
            jp z, .pos
            ld e, $0C
            ld a, $3B
            call os8
            ld hl, HAM_SM2 & $FFFF
            ld b, HAM_SM2 >> 16
            call oscr
            ld hl, .act
            ld a, BOSSB
            call obj_setprg
.act:       ld a, $38                       ; Boss0_HammerAct
            call pg8
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jp nz, .fly
            ld a, $3B
            call pg8
            ld c, a
            push bc
            ld a, $3B
            call og8
            pop bc
            cp c
            jr z, .hit
            ld e, c
            ld a, $3B
            call os8
            ld a, c
            ld hl, HAM_SM2 & $FFFF
            ld b, HAM_SM2 >> 16
            cp $0C
            jr z, .sc
            ld hl, HAM_PW & $FFFF
            ld b, HAM_PW >> 16
            cp $0D
            jr z, .sc
            cp $0E
            jr z, .sc
            ld hl, HAM_SM1 & $FFFF
            ld b, HAM_SM1 >> 16
.sc:        call oscr
.hit:       ld a, $38
            call og8
            bit 1, a
            jr z, .land
            call o_hurt
            jr nc, .land
            call .laugh
.land:      ld a, $41
            call og8
            cp 2
            jr nz, .pos
            ld e, 0
            ld a, $41
            call os8
            ld hl, B0_SHAKE & $FFFF
            ld b, B0_SHAKE >> 16
            call bo_shake
            ld a, [P_FL]
            bit 1, a
            jr nz, .pos
            call plr_hit
            call .laugh
.pos:       ld a, $14                       ; Boss0_HammerPos: X -+ $18 by facing, Y + $0F
            call pg8
            ld e, a
            ld a, $14
            call os8
            push de
            ld a, $12                       ; (pg16 uses C)
            call pg16
            pop de
            ld bc, -$18
            bit 7, e
            jr z, .f
            ld bc, $18
.f:         add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call pg16
            ld de, $0F
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call o_anim
            ld a, $40
            call og8
            ld e, a
            ld a, $40
            call ps8
            ld a, $41
            call og8
            cp 1
            ret nz
            ld e, 0
            ld a, $41
            call os8
            ld e, 1
            ld a, $41
            jp ps8
.laugh:     ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
            ret
.fly:       ld de, 0                        ; the beaten boss's hammer flies off
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld hl, HAM_FLY & $FFFF
            ld b, HAM_FLY >> 16
            call oscr
            ld a, $14
            call pg8
            ld e, a
            ld a, $14
            call os8
            ld de, -$300
            bit 7, e
            jr z, .fx
            ld de, $300
.fx:        ld a, $1A
            call os16
            ld de, $300
            ld a, $1C
            call os16
            ld hl, .fl
            ld a, BOSSB
            call obj_setprg
.fl:        call is_on_screen0              ; Boss0_HammerFly
            jp c, obj_kill
            call obj_addspd
            jp o_anim
; IsOnScreen for the object's own place: carry when off
is_on_screen0:
            ld a, $12
            call og16
            ld b, h
            ld c, l
            ld a, $16
            call og16
            ld d, h
            ld e, l
            jp is_on_screen

; ---- an explosion (loc_3A0A16): within 16 px of its place at random; the sound by +0D (1 always, 2+
; one time in four); gone when its animation ends
bo_expl:    call rng_next
            ld a, l
            and $1F
            sub $10
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .x
            dec d
.x:         ld a, $12
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            call rng_next
            ld a, h
            and $1F
            sub $10
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .y
            dec d
.y:         ld a, $16
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, $18
            ld a, $14
            call os8
            ld hl, EXPL_ANI & $FFFF
            ld b, EXPL_ANI >> 16
            call oscr
            ld de, $1064
            ld a, $0E
            call os16
            ld hl, $15C
            xor a
            call o_pal
            ld a, $0D
            call og8
            and a
            jr z, .s
            cp 1
            jr z, .snd
            call rng_next
            ld a, l
            and $22
            jr nz, .s
.snd:       ld hl, $8A
            call snd_play
.s:         ld hl, .run
            ld a, BOSSB
            call obj_setprg
.run:       call o_anim
            ret nc
            jp obj_kill

; ---- Boss0_WreckLoad: the boss's wreck at its place, falling until off the screen
b0_wreck:   xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            call bo_follow
            ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            xor a
            call o_pal
            ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld hl, .run
            ld a, BOSSB
            call obj_setprg
.run:       call is_on_screen0
            jp c, obj_kill
            call obj_addspd
            ld a, $1C
            ld de, -$80
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            jp o_anim

; ---- the escape (loc_3A093A): the Eggmobile as a sprite (record +2A: script +0, palette +4, the face's
; record +6, +0A 1: straight up), up at 2 px, then off right at 5 px; off the screen: the level's music
; and camera back (Boss0_EndCamX: one-way to the right), all gone
bo_escape:  xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            xor a
            call bo_recscr
            ld de, $1008
            ld a, $0E
            call os16
            ld a, $14
            call ozf
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld a, 1
            call pal_rem
            xor a
            call pal_rem
            ld a, $04
            ld c, 0
            call bo_recpal
            ld hl, eggface
            call o_new
            jr c, .nf
            push de
            ld a, $06
            call bo_rec
            pop de
            ld a, e
            or $2A
            ld l, a
            ld h, d
            ld a, [pt_buf]
            ld [hl+], a
            ld a, [pt_buf + 1]
            ld [hl+], a
            ld a, [pt_buf + 2]
            ld [hl+], a
            ld [hl], 0
.nf:        ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld e, $14
            ld a, $3D
            call os8
            ld hl, .e2
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.e2:        ld a, $3D
            call odec
            jr nz, .em
            ld de, $200
            ld a, $1C
            call os16
            ld hl, $B9
            call snd_play
            ld a, $0A
            call bo_rec
            ld a, [pt_buf]
            cp 1
            jr z, .e4
            ld e, $1E
            ld a, $3D
            call os8
            ld hl, .e3
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.e3:        ld a, $3D
            call odec
            jr nz, .em
            ld de, $500
            ld a, $1A
            call os16
            ld de, $80
            ld a, $1C
            call os16
            ld b, $80
            ld a, $14
            call oset
.e4:        ld hl, .e5
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.e5:        call is_on_screen0
            jr nc, .em
            ld e, $14
            ld a, $3D
            call os8
            ld hl, .e6
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
.e6:        ld a, $3D
            call odec
            jr nz, .em
            xor a                           ; sub_39D1F6, RestoreBGM, sub_39D0B9, Boss0_EndCamX
            ld [bgm_lock], a
            call restore_bgm
            ld hl, P_SF
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld hl, lim_en                   ; (InitCamera: the level's limits, X and Y)
            res 0, [hl]
            res 1, [hl]
            ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ld a, $32                       ; (Boss2_EndScrPos: CalcPlayerScrY, no one-way X)
            call og16
            ld a, l
            cp $82                          ; (B2_END: $3A2582)
            jr nz, .ox
            ld a, h
            cp $25
            jr nz, .ox
            ld a, [cam_y]
            ld c, a
            ld a, [P_Y]
            sub c
            ld [scr_y1], a
            ld a, [cam_y + 1]
            ld c, a
            ld a, [P_Y + 1]
            sbc c
            ld [scr_y1 + 1], a
            jr .oz
.ox:        ld a, 1                         ; (Boss0_EndCamX: SetCamOneWayX; sub_39D0B9: up to
            ld [ow_x], a                    ;   Cosmic Casino 2, SetCamOneWayY)
.oz:
            ld a, [cur_level]
            add a, LVL_BASE
            cp 6
            jr nc, .oy
            ld a, 1
            ld [ow_y], a
.oy:        call bo_kids
            jp obj_kill
.em:        call obj_addspd
            jp o_anim

; ---- Boss1 (Secret Plant): the Eggmobile between two swinging platforms (Boss1_Load .. Boss1_PltfmOpp).
; +3E / +40 its stop X and resting Y, +42 its bob (Boss1_Sway, +43 the step, +44 frames a step), +45 frames
; to the next shot, +48 shots left in the burst, +46 frames in the fight; +3B: 1 coming in, 3 firing, $0B
; weak, $0C firing fast (2 hits left, or after a minute)
B1_FACE    = $3A0B3E                ; off_3A0B3E: Eggman's face's record
B1_SWAY    = $3A202D                ; Boss1_Sway
B1_BDY     = $3A1FC9                ; HbBdy_3A1FC9
B1_ATK     = $3A1FCF                ; HbAtk_3A1FCF
B1_PLT     = $3A1FFB                ; AniScr_3A1FFB: a platform
; (B1_PLTBOX, B1_PLTATK, B1_PLTS0, B1_PLTS1: its 07 2E / 07 32 writes and 0E 00 / 0E 01 sprites, read from the
; script at build time: build.py)
boss1_load: call bo_hits
            ld a, 1                         ; (sub_39D0AA 1: the boss's music kept; the player in front)
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, $6E
            ld [scr_y1], a
            ld a, $12                       ; DoBossCam_X: [X - 120, X - 40]
            ld de, -120
            call oadd16
            ld de, 240
            call bo_camx
            ld a, $16                       ; DoBossCam_Y: [Y - 64, Y + 24]
            ld de, -64
            call oadd16
            ld de, 240
            call bo_camy
            ld a, $1C
            call snd_group
            ld hl, boss1_init
            ld a, BOSSB
            jp obj_setprg
; loc_3A195A: boxes, palettes, tiles; 160 px right of its stop X, Y + $47; the theme
boss1_init: ld de, $1000
            ld a, $0E
            call os16
            ld e, $10
            ld a, $14
            call os8
            ld hl, B1_BDY & $FFFF
            ld b, B1_BDY >> 16
            ld a, $2E
            call oset3
            ld hl, B1_ATK & $FFFF
            ld b, B1_ATK >> 16
            ld a, $32
            call oset3
            call bo_init
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $3E
            ld c, $12
            ld de, $A0
            call omov16
            ld a, $16
            ld de, $47
            call oadd16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, $16
            call os16
            ld e, 0
            ld a, $42
            call os8
            ld a, $3D
            call os8
            ld a, $48
            call os8
            ld a, $43
            call os8
            ld e, 5
            ld a, $44
            call os8
            ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld a, $46
            call os16
            call bo_cam
            ld hl, $3E
            call snd_play
            ld hl, boss1_setdelay
            ld a, BOSSB
            jp obj_setprg
boss1_setdelay:
            ld e, 1
            ld a, $3B
            call os8
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss1_waitin
            ld a, BOSSB
            jp obj_setprg
; loc_3A19DD: after its wait, Eggman's face, the Eggmobile's sound, in
boss1_waitin:
            call bo_cam
            ld a, $3D
            call odec
            ret nz
            ld hl, eggface
            call o_new
            jr c, .nf
            ld hl, B1_FACE & $FFFF
            ld a, $2A
            call cs16
            ld a, e
            or $2C
            ld l, a
            ld h, d
            ld [hl], B1_FACE >> 16
            inc l
            ld [hl], 0
.nf:        ld hl, $AD
            call snd_play
            ld hl, boss1_flyin
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
; loc_3A1A05: 3 px a frame left to its stop X, then the platforms; 20 frames
boss1_flyin:
            ld a, $12
            ld de, -3
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $3E
            call og16
            call cps                        ; +3E < X: on
            jp c, boss1_update
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld hl, b1_plat
            call o_new
            ld e, 20
            ld a, $3D
            call os8
            ld hl, boss1_waitl
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss1_waitl:
            ld a, $3D
            call odec
            jp nz, boss1_update
            ld b, $10                       ; (laughs)
            ld a, $38
            call oset
            ld e, 46
            ld a, $3D
            call os8
            ld hl, boss1_start
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss1_start:
            ld a, $3D
            call odec
            jp nz, boss1_update
            ld e, 3
            ld a, $3B
            call os8
            ld a, $48
            call os8
            ld b, $02
            ld a, $38
            call oset
            ld e, 0
            ld a, $0C
            call os8
            ld de, 0
            ld a, $46
            call os16
            ld e, 30
            ld a, $45
            call os8
            ld hl, boss1_main
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; loc_3A1A68: the player's hits (the flash, the rebound; fewer hits: weak, then fast); touched while not
; attacking: hurt (and Eggman laughs); its attack box on the player: pushed away at 6 px; bursts of three
; shots toward the player, every 150 frames (90 weak)
boss1_main: ld a, $38
            call og8
            bit 0, a
            jr nz, .nh
            call o_atkby
            jr nc, .nh
            ld b, $05
            ld a, $38
            call oset
            ld e, 30
            ld a, $3C
            call os8
            ld hl, bo_pflash
            call o_new
            ld hl, $8B
            call snd_play
            ld hl, P_FL
            set 3, [hl]
            ld a, $39
            call odec
            jp z, boss1_dead
            ld a, $3B
            call og8
            cp $0C
            jr nc, .sig
            ld a, $39
            call og8
            cp 6
            jr nc, .sig
            ld e, $0B
            cp 3
            jr nc, .s3
            ld a, $48
            call og8
            cp 3
            jr nz, .s3
            ld e, $0C
.s3:        ld a, $3B
            call os8
            jr .sig
.nh:        call bo_patk
            jr c, .push
            call o_touch
            jr nc, .push
            call plr_hit
            ld b, $10
            ld a, $38
            call oset
            jr .sig
.push:      call o_atkplr
            jr nc, .sig
            call b1_aim
            ld de, $600
            call o_sine
            ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
.sig:       ld a, $0C                       ; a shot hit the player ($80): Eggman laughs
            call og8
            cp $80
            jr nz, .dl
            ld e, 0
            ld a, $0C
            call os8
            ld b, $10
            ld a, $38
            call oset
.dl:        ld a, $45
            call odec
            jp nz, boss1_update
            ld a, $48
            call odec
            ld e, $0A
            jr nz, .ds
            ld e, 3
            ld a, $48
            call os8
            ld a, $39
            call og8
            cp 3
            jr nc, .d1
            ld e, $0C
            ld a, $3B
            call os8
.d1:        ld a, $3B
            call og8
            ld e, $96
            cp $0B
            jr c, .ds
            ld e, $5A
.ds:        ld a, $45
            call os8
            call b1_aim
            ld b, a
            ld a, $3B
            call og8
            ld de, $100
            cp $0C
            jr nz, .sp
            ld de, $200
.sp:        ld hl, b1_fire
            ld a, OBJB
            call far_call
            ld hl, $BD
            call snd_play
; loc_3A1B98: the bob, the invulnerable time, Y, the tile map; after a minute, fast
boss1_update:
            ld a, $44
            call odec
            jr nz, .iv
            ld e, 5
            ld a, $44
            call os8
            ld a, $43
            call og8
            inc a
            and 7
            ld e, a
            ld a, $43
            call os8
            ld a, e
            add a, B1_SWAY & $FF
            ld l, a
            ld h, (B1_SWAY >> 8) & $FF
            ld b, B1_SWAY >> 16
            call ngp_get4
            call rbank
            ld a, [pt_buf]
            ld e, a
            ld a, $42
            call os8
.iv:        ld a, $38
            call og8
            bit 2, a
            jr z, .y
            ld a, $3C
            call odec
            jr nz, .y
            ld b, $05
            ld a, $38
            call ores
.y:         ld a, $42
            call og8
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .p
            dec d
.p:         ld a, $40
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call bo_map
            ld a, $46
            call ozf
            inc [hl]
            jr nz, .t
            inc l
            inc [hl]
            dec l
.t:         ld a, [hl+]                     ; 1800 frames or more (signed): fast
            sub low($708)
            ld a, [hl]
            sbc high($708)
            ret c
            bit 7, [hl]
            ret nz
            ld e, $0C
            ld a, $3B
            jp os8
; the angle (CalcAngle) from the boss to the player -> A
b1_aim:     ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld c, a
            ld a, [P_X + 1]
            sbc h
            ld b, a
            push bc
            ld a, $16
            call og16
            ld a, [P_Y]
            sub l
            ld e, a
            ld a, [P_Y + 1]
            sbc h
            ld d, a
            pop hl
            jp o_atan
; loc_3A1BF5: the last hit: the player invulnerable for 2 s at least, the score, the music stopped, the
; explosion; a hop, then down to 54 px below its resting Y
boss1_dead: ld b, $02
            ld a, $38
            call ores
            ld b, $08
            ld a, $38
            call oset
            ld a, [P_INV + 1]               ; (SetInvulTimeMin 120)
            and a
            jr nz, .iv
            ld a, [P_INV]
            cp 120
            jr nc, .iv
            ld a, 120
            ld [P_INV], a
.iv:        ld hl, 1000
            call add_score
            ld hl, $7F
            call snd_play
            ld hl, $8A
            call snd_play
            ld de, 0
            ld a, $1A
            call os16
            ld de, $200
            ld a, $1C
            call os16
            ld a, $40
            ld de, -$36
            call oadd16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss1_dfall
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss1_dfall:
            ld a, $3D
            call ozf
            dec [hl]
            call obj_addspd
            ld a, $1C
            ld de, -$80
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $16                       ; +40 < Y: falling
            call og16
            push hl
            ld a, $40
            call og16
            pop de
            call cps
            jr c, boss1_dupd
            ld de, 0
            ld a, $1C
            call os16
            ld e, 75
            ld a, $3D
            call os8
            ld hl, boss1_dwait
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss1_dwait:
            ld a, $3D
            call odec
            jr nz, boss1_dupd
            ld e, 25
            ld a, $3D
            call os8
            ld hl, boss1_esc
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; loc_3A1C61: its tile map and children gone, the escape facing left, 16 px lower
boss1_esc:  ld a, $3D
            call odec
            jp nz, bo_map
            xor a
            ld e, a
            ld a, $3A
            call os8
            call bo_off
            call bo_kids
            ld b, $80
            ld a, $14
            call oset
            ld a, $16
            ld de, -16
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, B0_ESC & $FFFF
            ld b, B0_ESC >> 16
            ld a, $2A
            call oset3
            jp bo_escape
; loc_3A1C8A: an explosion on it every four frames
boss1_dupd: ld a, $3D
            call og8
            and 3
            jp nz, bo_map
            ld hl, bo_expl
            call o_new
            jp c, bo_map
            ld a, $12
            call og16
            ld a, $12
            call cs16
            ld a, $16
            call og16
            ld a, $16
            call cs16
            ld a, e
            or $0D
            ld l, a
            ld h, d
            ld [hl], 4
            jp bo_map
; ---- the boss's palette flash (BossPalFlashLd): 31 frames, hit / normal by the count's parity
bo_pflash:  ld e, 30
            ld a, $3C
            call os8
            ld hl, .run
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.run:       ld a, $3C
            call og8
            and 1
            inc a
            call bo_pal
            ld a, $3C
            call ozf
            dec [hl]
            bit 7, [hl]
            ret z
            jp obj_kill
; ---- the swinging platforms (loc_3A1CB9 / loc_3A1DF5): at the boss's centre (+3E, +40), out 64 px either
; way, then round it on a circle of 64 px. The one the player stands on (+0D 1) swings like a pendulum
; (+46 its angle, +18 its speed), the other stays opposite (+2A: the other platform). Solid on the top
; and sides; they hurt while the boss fires (+38 bit 1), and fall when it is beaten
b1_plat:    ld bc, $18B
            call b1_pinit
            ld hl, b1_plat2
            call o_new
            jr nc, .nn                      ; (DE: the second)
            ld de, 0
.nn:        ld a, $2A
            call os16
            ld e, 1
            ld a, $0D
            call os8
            ld hl, $B0
            call snd_play
            ld hl, .out
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.out:       ld a, $12                       ; out to +3E + 64
            call ozf
            inc [hl]
            jr nz, .o1
            inc l
            inc [hl]
.o1:        ld a, $3E
            ld de, $40
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call og16
            call cps
            jp c, b1_pupd
            ld e, 1                         ; (the boss's +0C)
            ld a, $0C
            call ps8
            ld e, 3
            ld a, $3B
            call os8
            ld hl, .main
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.main:      call b1_pmain
            jp c, b1_pupd
            ld a, $08                       ; hurt: the boss laughs
            call og16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
            jp b1_pupd
b1_plat2:   ld a, $08                       ; +2A: the first platform
            call og16
            ld d, h
            ld e, l
            ld a, $2A
            call os16
            ld bc, $18A
            call b1_pinit
            ld a, $46                       ; opposite the first
            call pg16
            ld a, h
            add a, $80
            ld d, a
            ld e, l
            ld a, $46
            call os16
            ld e, 0
            ld a, $0D
            call os8
            ld hl, .out
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.out:       ld a, $12                       ; out to +3E - 64
            call ozf
            ld a, [hl]
            sub 1
            ld [hl+], a
            jr nc, .o1
            dec [hl]
.o1:        ld a, $3E
            ld de, -$40
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call og16
            ld b, h
            ld c, l
            ld h, d
            ld l, e
            ld d, b
            ld e, c
            call cps                        ; +3E - 64 < X: on
            jp c, b1_pupd
            ld e, 1
            ld a, $0C
            call ps8
            ld e, 3
            ld a, $3B
            call os8
            ld hl, .main
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.main:      call b1_pmain
            jp c, b1_pupd
            ld a, $08                       ; hurt: the boss (the first's creator) laughs
            call pg16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
            jp b1_pupd
; the platforms' start: its creator's centre, the animation, palettes $12F (slot 1) and B (slot 0)
b1_pinit:   push bc
            ld a, $3E
            call pg16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $12
            call os16
            ld a, $40
            call pg16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, $16
            call os16
            ld e, 0
            ld a, $11
            call os8
            ld a, $15
            call os8
            ld de, 0
            ld a, $46
            call os16
            ld a, $18
            call os16
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld de, B1_PLTBOX & $FFFF        ; (AniScr_3A1FFB's writes: its push and attack boxes; its two
            ld a, $2E                       ;   sprites drawn by b1_pdraw)
            call os16
            ld de, B1_PLTBOX >> 16
            ld a, $30
            call os16
            ld de, B1_PLTATK & $FFFF
            ld a, $32
            call os16
            ld de, B1_PLTATK >> 16
            ld a, $34
            call os16
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            ld a, 1
            call o_pal
            pop hl
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld e, 1
            ld a, $3B
            jp os8
; loc_3A1D55 / loc_3A1E86: the creator's flags; beaten: the fall; stood on: this one swings, the other
; follows; while the boss fires, its attack box hurts (no carry: hurt)
b1_pmain:   ld a, $38
            call pg8
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jr nz, .drop
            call cap_on
            jr nc, .h
            ld e, 1
            ld a, $0D
            call os8
            ld a, $2A
            call og16
            ld a, h
            or l
            jr z, .h
            ld a, l
            or $0D
            ld l, a
            ld [hl], 0
.h:         ld a, $38
            call og8
            bit 1, a
            scf
            ret z
            call o_hurt
            ccf
            ret
.drop:      pop hl                          ; (loc_3A1DBC: no attack box, the creator's facing, falling)
            ld de, 0
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld a, $14
            call pg8
            ld e, a
            ld a, $14
            call os8
            ld hl, b1_pfall
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
b1_pfall:   call is_on_screen0
            jp c, obj_kill
            call obj_addspd
            ld a, $1C
            ld de, -$40
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            jp b1_pdraw
; AniScr_3A1FFB's sprites (0E 00 / 0E 01: the object's flags, palette slots 0 and 1) each step
b1_pdraw:   call o_scr
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            ld de, B1_PLTS0
            call o_putspr
            ld a, $28
            call og8
            ld c, a
            ld a, $14
            call og8
            ld de, B1_PLTS1
            jp o_putspr
; loc_3A1D89: animated; once out, swinging or opposite, then solid (top and sides)
b1_pupd:    call b1_pdraw
            ld a, $3B
            call og8
            cp 1
            ret z
            ld a, $0D
            call og8
            and a
            jr z, .o
            call b1_swing
            jr .pb
.o:         call b1_opp
.pb:        ld a, $0D
            jp pb_add
; sub_3A1EC1: the pendulum. Its speed (+18) pushed toward the bottom by the angle's distance from it (by
; half), within 6 px; at the bottom's crossing (and, not stood on, the top's) three quarters of it kept
b1_swing:   ld a, $47
            call og8
            ld c, a
            call cap_on
            ld a, c
            jr c, .st
            add a, $40                      ; not stood on: -(A + $40 - $40 - (A + $40 < 0 ? $80 : 0))
            ld d, a
            sub $40
            bit 7, d
            jr z, .n1
            sub $80
.n1:        cpl
            inc a
            call .half
            call .spd
            ld a, c                         ; the angle's sign changed
            xor b
            jr .cr
.st:        add a, $40                      ; stood on: -(A + $40)
            cpl
            inc a
            call .half
            call .spd
            ld a, c
            add a, $40
            ld c, a
            ld a, b
            add a, $40
            xor c
.cr:        bit 7, a
            jr z, .pos
            ld a, $18                       ; 3/4 of the speed
            call og16
            sra h
            rr l
            ld d, h
            ld e, l
            sra h
            rr l
            add hl, de
            ld d, h
            ld e, l
            ld a, $18
            call os16
.pos:       ld a, $47
            call og8
            jp b1_circ
; A (signed) / 2 -> DE
.half:      ld e, a
            ld d, 0
            bit 7, a
            jr z, .h1
            dec d
.h1:        sra d
            rr e
            ret
; +18 += DE, within [-$600, $600]; the angle (+46) += it: B = its old high byte, C the new one
.spd:       ld a, $18
            call og16
            add hl, de
            ld a, h
            bit 7, a
            jr nz, .neg
            ld de, $600
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .ok
            jr .lim
.neg:       ld de, -$600
            ld a, l
            sub e
            ld a, h
            sbc d
            jr nc, .ok
.lim:       ld h, d
            ld l, e
.ok:        ld d, h
            ld e, l
            ld a, $18
            call os16
            ld a, $46
            call og16
            ld b, h
            add hl, de
            ld c, h
            ld d, h
            ld e, l
            ld a, $46
            jp os16                         ; (BC kept)
; sub_3A1F8A: opposite the other platform (+2A): its angle + $8000, its speed
b1_opp:     ld a, $2A
            call og16
            ld a, h
            or l
            ret z
            ld a, l
            or $46
            ld l, a
            ld e, [hl]
            inc l
            ld a, [hl]
            add a, $80
            ld d, a
            ld a, l
            and $80
            or $18
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push de
            ld d, h
            ld e, l
            ld a, $18
            call os16
            pop de
            ld a, $46
            call os16
            ld a, d
; on the circle: angle A, radius 64 round +3E, +40
b1_circ:    ld de, $40
            call o_sine
            push de
            ld a, $3E
            ld d, h
            ld e, l
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            pop de
            ld a, $40
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            jp os16

; ---- Obj10: the end-of-act capsule (Obj10_Load .. Obj10_ChkOffScr). Its body is the level's own
; plane-2 cells, coloured and given its 13 tiles at build time (build.py capsule_cells: the NGPC does
; it at run time, Obj10_Cells1 / 2, Obj10_PalLst); the object loads its sprite palettes, is solid on
; top, and opens when the player stands on it: act clear, pieces, animals, the Act Clear pose
CAP_OPEN   = $3DD407                ; AniScr_3DD407: opened
CAP_BURST  = $3DD433                ; burst
CAP_ANML   = $3DD3B7                ; Obj10_Animals: 4 x (script offset, palette 0, palette 1)
CAP_BOX    = $3DD485                ; its push box
CAP_SW0    = $47E4                  ; its closed look (the structure's script): the switch (2 sprites)
CAP_SW1    = $4794                  ;   and the base (2) as sprites; its dome panels are drawn in the
CAP_BS0    = $47A2                  ;   background (build.py capsules: the GBC's 10 sprites a line)
CAP_BS1    = $4754
ngp_3DCF0A: ld a, [cur_level]       ; +44: 1 in level 1 (the other look)
            add a, LVL_BASE
            cp 1
            ld e, 1
            jr z, .l1
            dec e
.l1:        ld a, $44
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $12
            ld de, 3
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld de, $1F9C
            ld a, $0E
            call os16
            ld e, $10
            ld a, $14
            call os8
            ld e, 0
            ld a, $0C
            call os8
            ld a, $43
            call os8
            ld hl, CAP_BOX & $FFFF          ; (the push box's pointer at +3A for pb_add2)
            ld b, CAP_BOX >> 16
            ld a, $3A
            call oset3
            ld hl, cap_main
            ld a, BOSSB
            call obj_setprg
; Obj10_Main: its palettes once; animated; stood on: opened
cap_main:   call o_scr
            ld a, $43
            call og8
            and a
            jr nz, .p
            ld a, [o_sx]                    ; (the GBC has 4 object palettes for the NGPC's 16: taken only
            add a, 64                       ;   once it is near the screen, not while the act's boss needs them)
            ld a, [o_sx + 1]
            adc a, 0
            jp nz, cap_solid
            ld a, [o_sy]
            add a, 64
            ld a, [o_sy + 1]
            adc a, 0
            jp nz, cap_solid
            ld hl, $163
            xor a
            call o_pal
            ld hl, $15F
            ld a, 1
            call o_pal
            ld e, 1
            ld a, $43
            call os8
.p:                                         ; (the script's order: the first request lies on top)
            ld de, CAP_SW0
            ld b, 0
            call cap_spr
            ld de, CAP_SW1
            ld b, 1
            call cap_spr
            ld de, CAP_BS0
            ld b, 0
            call cap_spr
            ld de, CAP_BS1
            ld b, 1
            call cap_spr
            call cap_on
            jp nc, cap_solid
; Obj10_Open: Y - 7, the opened look, the act cleared, a piece off with the destruction sound
            ld a, $16
            ld de, -7
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, CAP_BURST & $FFFF        ; (the opened look but its panels: they stay in the
            ld b, CAP_BURST >> 16           ;   background until the burst)
            call oscr
            call cap_clr
            ld hl, $99
            call snd_play
            ld hl, $3DD441 & $FFFF
            ld b, $3DD441 >> 16
            ld de, $1FCE
            call cap_part
            jr c, .n
            ld hl, $140
            ld a, $1A
            call cs16
            ld hl, $400
            ld a, $1C
            call cs16
            ld hl, $FFC0
            ld a, $18
            call cs16
            ld hl, $163
            ld a, $3E
            call cs16
.n:         ld e, $12
            ld a, $42
            call os8
            ld hl, cap_burst
            ld a, BOSSB
            call obj_setprg
            jp cap_solid
; Obj10_Burst: after 18 steps the burst look with the explosion sound, three pieces, three animals
cap_burst:  call o_anim
            ld a, $42
            call odec
            jp nz, cap_solid
            call cap_rm                     ; (the panels out of the background: pieces now)
            ld hl, $8F
            call snd_play
            ld hl, $3DD44B & $FFFF
            ld b, $3DD44B >> 16
            ld de, $1FC4
            call cap_part
            jr c, .p2
            ld hl, $80
            call cap_ps
.p2:        ld hl, $3DD451 & $FFFF
            ld b, $3DD451 >> 16
            ld de, $1FC4
            call cap_part
            jr c, .p3
            ld hl, $163
            ld a, $3E
            call cs16
            ld hl, $FE40
            call cap_ps
.p3:        ld hl, $3DD45B & $FFFF
            ld b, $3DD45B >> 16
            ld de, $1FC4
            call cap_part
            jr c, .an
            ld hl, $163
            ld a, $3E
            call cs16
            ld hl, $1C0
            call cap_ps
.an:        ld e, 0
            call cap_anml
            ld e, 1
            call cap_anml
            ld e, 2
            call cap_anml
            call cap_rnd
            ld e, $5A
            ld a, $40
            call os8
            ld hl, $8F
            call snd_play
            ld hl, cap_free
            ld a, BOSSB
            call obj_setprg
            jp cap_solid
; Obj10_Free: an animal every 3-10 steps from a random place; after 90 steps the Act Clear pose and
; the act's end (StartActClear: the Act Clear theme, no camera limits, the results)
cap_free:   call o_anim
            ld a, $41
            call odec
            jr nz, .w
            call rng_next                   ; (AdvanceRNG mod 3: H + L, 256 = 1 mod 3)
            ld a, h
            add a, l
            adc a, 0
.m3:        cp 3
            jr c, .m
            sub 3
            jr .m3
.m:         ld e, a
            call cap_anml
            call cap_rnd
.w:         ld a, $40
            call odec
            jr z, .end
            ld a, [hl]                      ; (the results' copies made ahead: res.s rs_prep)
            cp 20
            jp nz, cap_solid
            ld hl, rs_prep
            ld a, CARDB
            call far_call
            jp cap_solid
.end:       ld a, 3                         ; SetClearPose
            ld [lvl_state], a
            ld hl, $24                      ; (Act Clear)
            call snd_play
            ld hl, results                  ; (StartActClear clears the front plane's limits: the level camera keeps its own)
            ld a, OBJB
            call obj_new
            ld hl, cap_done
            ld a, BOSSB
            call obj_setprg
            jr cap_solid
cap_done:   call o_anim
; Obj10_Solid: solid on top; off the screens: gone with its pieces and animals
cap_solid:  ld a, 1
            ld b, $3A
            call pb_add2
            call obj_blk
            ret nc
            call bo_kids
            call obj_deact
            jp obj_kill
; sprite DE at o_sx / o_sy with palette slot B (flags $10)
cap_spr:    ld a, $27
            add a, b
            call og8
            ld c, a
            ld a, $10
            jp o_putspr
; its dome panels' cells removed from the background (sub_3986F5's service: the 16 x 16 squares
; round a point): points 16 px apart over the panels (X - 20 .. X + 20, Y + 17 .. Y + 47)
cap_rm:     ld bc, cap_rmt
.l:         ld a, [bc]
            cp $80
            ret z
            push bc
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $12
            call oadd16
            pop bc
            inc bc
            push hl
            ld a, [bc]
            inc bc
            push bc
            ld e, a
            ld d, 0
            ld a, $16
            call oadd16
            ld d, h
            ld e, l
            pop bc
            pop hl
            push bc
            call wall_rm
            pop bc
            jr .l
cap_rmt:    db -20, 17, -4, 17, 12, 17, 28, 17, -20, 33, -4, 33, 12, 33, 28, 33
            db -20, 49, -4, 49, 12, 49, 28, 49, $80
; the player stands on it (word_6748 = this object) -> carry
cap_on:     ld a, [P_40]
            ld b, a
            ldh a, [oz]
            cp b
            jr nz, .n
            ld a, [P_40 + 1]
            ld b, a
            ldh a, [oz + 1]
            cp b
            jr nz, .n
            scf
            ret
.n:         and a
            ret
; DoActClear: the camera's left limit set to its right one (none set: the level's, InitCamera's
; size * 32 - 224), the time stopped
cap_clr:    ld a, [lim_en]
            bit 0, a
            jr nz, .l
            ld a, [lv_sx]
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, -224
            add hl, de
            ld a, l
            ld [lim_x1], a
            ld a, h
            ld [lim_x1 + 1], a
.l:         ld a, [lim_x1]
            ld [lim_x0], a
            ld a, [lim_x1 + 1]
            ld [lim_x0 + 1], a
            ld hl, lim_en
            set 0, [hl]
            ld a, 2
            ld [lvl_state], a
            ret
; Obj10_RndDelay: +41 = 3 + (AdvanceRNG & 7)
cap_rnd:    call rng_next
            ld a, l
            and 7
            add a, 3
            ld e, a
            ld a, $41
            jp os8
; a piece (B:HL its script, DE its +0E) at the capsule's X, Y + 7 -> DE the new one (carry: none);
; palette 0 $15F, palette 1 none, delay 0 (+43), a piece (+42 = 0)
cap_part:   push de
            push bc
            push hl
            ld hl, cap_init
            call o_new
            pop hl
            pop bc
            jr c, .x
            push de                         ; +38: the script
            ld a, e
            or $38
            ld e, a
            ld a, l
            ld [de], a
            inc e
            ld a, h
            ld [de], a
            inc e
            ld a, b
            ld [de], a
            pop de
            ld hl, $15F
            ld a, $3C
            call cs16
            ld hl, $FFFF
            ld a, $3E
            call cs16
            call cap_xy
            pop hl                          ; +0E
            ld a, $0E
            call cs16
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], $10
            and a
            ret
.x:         pop de
            ret
; the piece's (DE) X speed HL; Y speed $600, gravity -$80
cap_ps:     ld a, $1A
            call cs16
            ld hl, $600
            ld a, $1C
            call cs16
            ld hl, $FF80
            ld a, $18
            jp cs16
; the child DE at the capsule's X, Y + 7
cap_xy:     push de
            ld a, $12
            call og16
            pop de
            ld a, $12
            call cs16
            push de
            ld a, $16
            ld de, 7
            call oadd16
            pop de
            ld a, $16
            jp cs16
; Obj10_AddAnimal: E = 0 left (X - 10, to the left), 1 middle (either way at random), 2 right; a
; random kind (Obj10_Animals), 14 steps' delay, Y + $16, Y speed $500, gravity -$80
cap_anml:   push de
            ld hl, $99
            call snd_play
            ld hl, cap_init
            call o_new
            pop bc                          ; (C: the place)
            ret c
            push bc
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], $10
            ld hl, $1FB5
            ld a, $0E
            call cs16
            ld a, e
            or $42
            ld l, a
            ld h, d
            ld [hl], 1                      ; an animal
            inc l
            ld [hl], $0E
            push de
            ld a, $16
            ld de, $16
            call oadd16
            pop de
            ld a, $16
            call cs16
            ld hl, $500
            ld a, $1C
            call cs16
            ld hl, $FF80
            ld a, $18
            call cs16
            push de                         ; the kind: Obj10_Animals[AdvanceRNG & 3] (read through
            call rng_next                   ;   the fixed bank's o_word2: words 3 k .. 3 k + 2)
            ld a, l
            and 3
            ld c, a
            add a, a
            add a, c
            ld [cap_k], a
            ld b, CAP_ANML >> 16            ; +38: the table + the script's offset
            ld hl, CAP_ANML & $FFFF
            call o_word2
            ld de, CAP_ANML & $FFFF
            add hl, de
            ld a, CAP_ANML >> 16
            adc a, 0
            ld [cap_k + 1], a
            pop de
            ld a, $38
            call cs16
            ld a, e
            or $3A
            ld l, a
            ld h, d
            ld a, [cap_k + 1]
            ld [hl], a
            ld c, $3C                       ; +3C, +3E: the palettes
.pl:        push de
            push bc
            ld a, [cap_k]
            inc a
            ld [cap_k], a
            ld b, CAP_ANML >> 16
            ld hl, CAP_ANML & $FFFF
            call o_word2
            pop bc
            pop de
            ld a, c
            call cs16
            inc c
            inc c
            ld a, c
            cp $40
            jr nz, .pl
            pop bc                          ; the place (C)
            push de
            ld a, $12
            call og16
            pop de
            ld a, c
            cp 1
            jr z, .mid
            ld bc, 10
            cp 2
            jr z, .r
            ld bc, -10
.r:         add hl, bc
            ld bc, $FF00
            cp 2
            jr nz, .s0
            ld bc, $100
.s0:        ld a, $12
            call cs16
            jr .sp
.mid:       ld a, $12
            call cs16
            push de
            call rng_next
            pop de
            ld bc, $100
            bit 0, l
            jr z, .sp
            ld bc, $FF00
.sp:        ld h, b
            ld l, c
            ld a, $1A
            jp cs16

; Obj10_InitPart: a piece or an animal: its script (+38) and palettes (+3C slot 0, +3E slot 1, FFFF
; none), +43 + 1 steps' wait, +40 = its first Y speed
cap_init:   xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            ld a, $38
            call ozf
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld h, d
            ld l, e
            call oscr
            ld a, $3C
            call og16
            ld a, h
            and l
            inc a
            jr z, .p1
            xor a
            call o_pal
.p1:        ld a, $3E
            call og16
            ld a, h
            and l
            inc a
            jr z, .p2
            ld a, 1
            call o_pal
.p2:        ld a, $43
            call ozf
            inc [hl]
            ld a, $1C
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld hl, .wait
            ld a, BOSSB
            call obj_setprg
; Obj10_PartWait
.wait:      ld a, $43
            call odec
            jp nz, o_anim
            ld hl, .rise
            ld a, BOSSB
            call obj_setprg
; Obj10_PartRise: up; once falling an animal lands, a piece flickers out
.rise:      call cap_mv
            ld a, $1C
            call og16
            bit 7, h
            jp z, o_anim
            ld a, $42
            call og8
            and a
            jr nz, .fall
            ld e, 10
            ld a, $43
            call os8
            ld hl, .fade
            ld a, BOSSB
            call obj_setprg
            jr .fade
.fall:      ld hl, .fl
            ld a, BOSSB
            call obj_setprg
; Obj10_AnmlFall: down to the capsule's height (its +3E), then a hop
.fl:        call cap_mv
            ld a, $3E
            call pg16
            push hl
            ld a, $16
            call og16
            pop de
            ld a, e                         ; Y <= the capsule's: hop
            sub l
            ld a, d
            sbc h
            jp c, o_anim
            ld a, $40
            call og16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld e, 4
            ld a, $43
            call os8
            ld hl, .hop
            ld a, BOSSB
            call obj_setprg
            jp o_anim
; Obj10_AnmlHop: 4 steps on, then flickering out
.hop:       call cap_mv
            ld a, $43
            call odec
            jp nz, o_anim
            ld e, 10
            ld a, $43
            call os8
            ld hl, .fade
            ld a, BOSSB
            call obj_setprg
            jp o_anim
; Obj10_PartFade: shown every other step for 10 steps, then gone
.fade:      call cap_mv
            ld a, $43
            call odec
            jp z, obj_kill
            ld a, [hl]
            rrca
            ret nc
            jp o_anim
; Obj10_PartMove: moved by its speeds, Y speed + gravity (+18)
cap_mv:     call obj_addspd
            ld a, $18
            call og16
            push hl
            ld a, $1C
            call og16
            pop de
            add hl, de
            ld d, h
            ld e, l
            ld a, $1C
            jp os16

; ---- Boss2 (Cosmic Casino): the Eggmobile in its round cage, bouncing about the arena (Boss2_Load ..
; Boss2_PalScrEnd, SetDebrisShape aside). The entry's object stays as the floor under the arena (pushes the
; player out of its box while the boss lives); the boss is a new object. +3E / +40 its X and stop Y, +18 its
; speed, +42 the speed it slows back to after a hit (+44 the slowing), +46 steps in the fight (bit 0: palette
; line 10's colours), +48 steps to its next stop, +4A steps of a stop; +38 bit 0 invulnerable, 1 attacking,
; 2 slowing after a hit, 3 beaten, 4 laughs, 5 stopped (the face), 7 stopped; +3B 3 bouncing, $0B weak / fast
B2_FLOOR   = $3A2094                ; HbBdy_3A2094: the floor piece
B2_BDY     = $3A2629                ; HbBdy_3A2629
B2_GEN     = $3A262F                ; HbGen_3A262F: the box the player's attacks hit and that hurts him
B2_ATK     = $3A2635                ; HbAtk_3A2635
B2_SCR     = $3A263B                ; AniScr_3A263B: the cage's turning middle (a sprite)
B2_FACE    = $3A0B5A                ; off_3A0B5A: Eggman's face's record
B2_PSCR    = $3A25FF                ; Boss2_PalScr: the cage's lights (palette line 13)
B2_ESC     = $3A0BBE                ; off_3A0BBE: the escape's record
B2_END     = $3A2582                ; (BossEscapeEnd's routine by +32: Boss2_EndScrPos)
BO_T       = $DFF2                  ; (WRAM 4, after SPRQ: 14 bytes of scratch: bo_hbc, bo_lpal)
boss2_load: ld hl, boss2_setup
            call o_newa
            jr c, .nf
            ld a, $12
            call og16
            ld a, $12
            call cs16
            ld a, $16
            call og16
            ld a, $16
            call cs16
            call bo_now
.nf:        ld a, $16
            ld de, -$118
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, B2_FLOOR & $FFFF
            ld b, B2_FLOOR >> 16
            ld a, $2E
            call oset3
            ld hl, boss2_floor
            ld a, BOSSB
            call obj_setprg             ; (and on into it, as the original)
; Boss2_Floor: while the boss lives (an object it made), solid on its top; then gone (Boss2_FloorEnd)
boss2_floor:
            call bo_child
            jr nc, .end
            ld a, 1
            jp pb_add
.end:       call bo_kids
            jp obj_kill
; AddObjToGblList puts a new object after its maker: it runs in this step. A child (DE) in a slot before this
; one's runs its first step now (the slots after run later in this step anyway); this object's fields kept
bo_now:     ldh a, [oz + 1]
            cp d
            ret c
            jr nz, .run
            ldh a, [oz]
            cp e
            ret c
.run:       ldh a, [oz]
            push af
            ldh a, [oz + 1]
            push af
            ld a, [obj_sp]
            ld l, a
            ld a, [obj_sp + 1]
            ld h, a
            push hl
            ld a, e
            ldh [oz], a
            ld a, d
            ldh [oz + 1], a
            call obj_go
            ld a, 4
            ldh [rSVBK], a
            pop hl
            ld a, l
            ld [obj_sp], a
            ld a, h
            ld [obj_sp + 1], a
            pop af
            ldh [oz + 1], a
            pop af
            ldh [oz], a
            ld a, BOSSB
            ldh [hbank], a
            jp rbank
; an object this one made alive: carry
bo_child:   ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            ld hl, OBJS
            ld b, NOBJ
.l:         push hl
            ld a, [hl+]
            or [hl]
            jr z, .n
            ld a, l
            and $80
            or $08
            ld l, a
            ld a, [hl+]
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr nz, .n
            pop hl
            scf
            ret
.n:         pop hl
            ld a, l
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            and a
            ret
; Boss2_Setup: hits, the boss's music kept, the player's screen height ($58), the camera's X range
; [X - 152, X - 8] and Y range [Y - 288, Y - 128], the boss theme's group
boss2_setup:
            call bo_hits
            ld a, 1
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, $58
            ld [scr_y1], a
            ld a, $12
            ld de, -$98
            call oadd16
            ld de, $130
            call bo_camx
            ld a, $16
            ld de, -$120
            call oadd16
            ld de, $138
            call bo_camy
            ld a, $1C
            call snd_group
            ld hl, boss2_init
            ld a, BOSSB
            jp obj_setprg
; Boss2_Init: its script, palette $1CF, boxes, the map's palettes and tiles; 224 px above its stop height
; (160 px below where it began); the theme
boss2_init: ld hl, B2_SCR & $FFFF
            ld b, B2_SCR >> 16
            call oscr
            ld de, $1064
            ld a, $0E
            call os16
            ld hl, $1CF
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld hl, B2_BDY & $FFFF
            ld b, B2_BDY >> 16
            ld a, $2E
            call oset3
            ld hl, B2_ATK & $FFFF
            ld b, B2_ATK >> 16
            ld a, $32
            call oset3
            call bo_init
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $16
            ld de, -$A0
            call oadd16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, $40
            ld de, $E0
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld a, $46
            call os16
            ld e, 0
            ld a, $3D
            call os8
            call bo_cam
            ld hl, $3E
            call snd_play
            ld hl, boss2_setdelay
            ld a, BOSSB
            jp obj_setprg
boss2_setdelay:
            ld e, 1
            ld a, $3B
            call os8
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss2_waitin
            ld a, BOSSB
            jp obj_setprg
; Boss2_WaitIn: after its wait, the lights' script and Eggman's face, the Eggmobile's sound, down
boss2_waitin:
            call bo_cam
            ld a, $3D
            call odec
            ret nz
            ld hl, b2_pscr
            call o_newa
            jr c, .np
            ld hl, B2_PSCR & $FFFF
            ld a, $2A
            call cs16
            ld a, e
            or $2C
            ld l, a
            ld h, d
            ld [hl], B2_PSCR >> 16
            call bo_now
.np:        ld hl, eggface
            call o_newa
            jr c, .nf
            ld hl, B2_FACE & $FFFF
            ld a, $2A
            call cs16
            ld a, e
            or $2C
            ld l, a
            ld h, d
            ld [hl], B2_FACE >> 16
            inc l
            ld [hl], 0
            call bo_now
.nf:        ld hl, $AD
            call snd_play
            ld hl, boss2_flyin
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; Boss2_FlyIn: 3 px a frame down to its stop height, then 20 frames
boss2_flyin:
            ld a, $16
            ld de, -3
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $40
            call og16
            call cps                        ; +40 < Y: on
            jp c, boss2_update
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, 20
            ld a, $3D
            call os8
            ld hl, boss2_waitl
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss2_waitl:
            ld a, $3D
            call odec
            jp nz, boss2_update
            ld b, $10                       ; (laughs)
            ld a, $38
            call oset
            ld e, $2E
            ld a, $3D
            call os8
            ld hl, boss2_start
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; Boss2_StartAtk: off at random on a diagonal at 4 px a frame, the charge's sound
boss2_start:
            ld a, $3D
            call odec
            jp nz, boss2_update
            ld e, 3
            ld a, $3B
            call os8
            ld b, $02
            ld a, $38
            call oset
            call rng_next
            ld a, l
            and $C0
            add a, $20
            ld e, a
            ld a, $10
            call os8
            ld de, $400
            ld a, $18
            call os16
            ld a, $42
            call os16
            ld de, 0
            ld a, $44
            call os16
            ld a, $46
            call os16
            ld e, 0
            ld a, $0C
            call os8
            ld a, $4A
            call os8
            ld de, $F0
            ld a, $48
            call os16
            ld hl, $BE
            call snd_play
            ld hl, boss2_main
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; Boss2_Main: hit (HbGen): the flash, the rebound, away from the player at 1.75 times its speed, slowing
; back; its attack box or HbGen on a player not attacking: hurt, Eggman laughs; every 240 steps a stop of
; 60 (weak: 40 after each hit's slowing), then a charge at the player; it bounces off the camera's edges
; and the level's walls, floors and ceilings (a little at random)
boss2_main: ld a, $38
            call og8
            bit 0, a
            jr nz, .inv
            call b2_gen
            call o_atkby
            push af
            call b2_bdy
            pop af
            jr nc, .inv
            ld a, $38
            call ozf
            ld a, [hl]
            or $05
            and $7F
            ld [hl], a
            ld e, $1E
            ld a, $3C
            call os8
            ld hl, bo_pflash
            call o_newa
            ld hl, $8B
            call snd_play
            ld hl, P_FL                     ; (PlrSetRebound)
            set 3, [hl]
            ld a, $39
            call odec
            jp z, boss2_dead
            ld de, $F0
            ld a, $48
            call os16
            call b2_away
            ld e, a
            ld a, $10
            call os8
            ld a, $42                       ; +18 = v + v / 2 + v / 4 (v = +42)
            call og16
            ld d, h
            ld e, l
            srl h
            rr l
            push hl
            add hl, de
            ld d, h
            ld e, l
            pop hl
            srl h
            rr l
            add hl, de
            ld d, h
            ld e, l
            ld a, $18
            call os16
            ld de, 0
            ld a, $44
            call os16
            jr .loop
.inv:       call o_hurt                     ; (Coll_AtkPlrHurt: carry when hurt)
            jr c, .lgh
            call bo_patk
            jr c, .loop
            call b2_gen                     ; (PlrHitboxCheck with HbGen)
            call o_touch
            push af
            call b2_bdy
            pop af
            jr nc, .loop
            call plr_hit
            jr nc, .loop
.lgh:       ld de, $F0
            ld a, $48
            call os16
            ld b, $10
            ld a, $38
            call oset
.loop:      ld a, $38
            call og8
            bit 7, a
            jr nz, .stop
            ld a, $48
            call ozf
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl-], a
            or [hl]
            jr nz, .acc
            ld b, $A0
            ld a, $38
            call oset
            ld e, $3C
            ld a, $4A
            call os8
.stop:      ld a, $4A
            call odec
            jp nz, boss2_update
            ld b, $80
            ld a, $38
            call ores
            ld de, $F0
            ld a, $48
            call os16
            call b1_aim
            ld e, a
            ld a, $10
            call os8
            ld hl, $BE
            call snd_play
.acc:       ld a, $38
            call og8
            bit 2, a
            jr z, .mv
            ld a, $44                       ; +18 -= +44, +44 += 16
            call og16
            push hl
            ld d, h
            ld e, l
            ld a, $18
            call og16
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            ld a, $18
            call os16
            pop hl
            ld de, $10
            add hl, de
            ld d, h
            ld e, l
            ld a, $44
            call os16
            ld a, $42                       ; +18 <= +42 (signed): back to its speed
            call og16
            ld d, h
            ld e, l
            ld a, $18
            call og16
            call cps
            jr c, .slw
            ld a, l
            cp e
            jr nz, .mv
            ld a, h
            cp d
            jr nz, .mv
.slw:       ld b, $04
            ld a, $38
            call ores
            ld a, $42
            call og16
            ld d, h
            ld e, l
            ld a, $18
            call os16
            ld a, $39                       ; 4 hits or fewer left: faster, and a stop
            call og8
            cp 5
            jr nc, .mv
            ld c, a
            ld e, $0B
            ld a, $3B
            call os8
            ld a, c
            ld hl, $4CC
            ld bc, $180
            cp 4
            jr nc, .t
            ld hl, $599
            ld bc, $200
            cp 3
            jr nc, .t
            ld hl, $600
            ld bc, $280
            cp 2
            jr nc, .t
            ld hl, $700
            ld bc, $300
.t:         push bc
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld a, $18
            call os16
            pop de
            ld a, $24
            call os16
            ld b, $A0
            ld a, $38
            call oset
            ld e, $28
            ld a, $4A
            call os8
            jp .stop
.mv:        ld a, $18                       ; DoSineLookup, Obj_AddSpeedXY
            call og16
            ld d, h
            ld e, l
            ld a, $10
            call og8
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            call os16
            call obj_addspd
            ld a, $12                       ; past the camera's X range (+ the screen): X mirrored
            call og16
            ld bc, lim_x0
            call b2_edge
            jr c, .xw
            ld a, $10
            call og8
            cpl
            add a, $81
            ld e, a
            ld a, $10
            call os8
.xw:        call bo_hbwall                  ; (Obj_HbWallChk)
            ld a, h
            or l
            jr z, .y
            ld b, h
            ld a, $10
            call og8
            add a, $40
            bit 7, b
            jr z, .wp
            bit 7, a
            jr nz, .y
            jr .wr
.wp:        bit 7, a
            jr z, .y
.wr:        cpl
            inc a
            sub $40
            call b2_rnd
            ld e, a
            ld a, $10
            call os8
.y:         ld a, $16                       ; past the camera's Y range: Y mirrored
            call og16
            ld bc, lim_y0
            call b2_edge
            jr c, .yw
            ld a, $10
            call og8
            cpl
            inc a
            ld e, a
            ld a, $10
            call os8
.yw:        call bo_hbfloor                 ; (Obj_HbFloorChk)
            ld a, h
            or l
            jr z, boss2_update
            ld b, h
            ld a, $10
            call og8
            bit 7, b
            jr z, .fp
            bit 7, a
            jr nz, boss2_update
            jr .fr
.fp:        bit 7, a
            jr z, boss2_update
.fr:        cpl
            inc a
            call b2_rnd
            ld e, a
            ld a, $10
            call os8
; Boss2_Update: the invulnerable time, line 10's colours by the step ($17C / $16E), the map and camera, its
; animation; after a minute, fast
boss2_update:
            ld a, $38
            call og8
            bit 0, a
            jr z, .p
            ld a, $3C
            call odec
            jr nz, .p
            ld b, $01
            ld a, $38
            call ores
.p:         ld a, $46
            call og8
            rra
            ld hl, $16E
            jr nc, .q
            ld hl, $17C
.q:         ld e, 16 + 10
            call bo_lpal
            call b2_mapani
            ld a, $46
            call ozf
            inc [hl]
            jr nz, .t
            inc l
            inc [hl]
            dec l
.t:         ld a, $3B
            call og8
            cp $0B
            ret nc
            ld a, $46
            call ozf
            ld a, [hl+]                     ; 1800 steps or more (signed): fast
            sub low($708)
            ld a, [hl]
            sbc high($708)
            ret c
            bit 7, [hl]
            ret nz
            ld e, $0B
            ld a, $3B
            call os8
            ld de, $700
            ld a, $42
            call os16
            ld a, $18
            call os16
            ld de, $300
            ld a, $24
            jp os16
; HL (a position) - [BC] >= [BC + 4] + 160 - [BC] (unsigned): no carry (past the range and the screen)
b2_edge:    ld a, [bc]
            ld e, a
            inc bc
            ld a, [bc]
            ld d, a
            inc bc
            inc bc
            inc bc
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            push hl
            ld a, [bc]
            add a, $A0
            ld l, a
            inc bc
            ld a, [bc]
            adc 0
            ld h, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            pop de                          ; DE - HL: carry when DE < HL
            ld a, e
            sub l
            ld a, d
            sbc h
            ret
; A + (AdvanceRNG's high byte & 3) - 1
b2_rnd:     push af
            call rng_next
            ld a, h
            and 3
            dec a
            ld b, a
            pop af
            add a, b
            ret
; the angle from the player to the boss -> A
b2_away:    ld a, $12
            call og16
            ld a, [P_X]
            ld c, a
            ld a, [P_X + 1]
            ld b, a
            ld a, l
            sub c
            ld c, a
            ld a, h
            sbc b
            ld b, a
            push bc
            ld a, $16
            call og16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            pop hl
            jp o_atan
b2_gen:     ld hl, B2_GEN & $FFFF
            ld b, B2_GEN >> 16
            ld a, $2E
            jp oset3
b2_bdy:     ld hl, B2_BDY & $FFFF
            ld b, B2_BDY >> 16
            ld a, $2E
            jp oset3
; Boss2_Defeated: the player invulnerable for 2 s at least, the score, the music stopped, the explosion;
; a hop, down to 88 px below its stop height
boss2_dead: ld b, $02
            ld a, $38
            call ores
            ld b, $08
            ld a, $38
            call oset
            ld a, [P_INV + 1]               ; (SetInvulTimeMin 120)
            and a
            jr nz, .iv
            ld a, [P_INV]
            cp 120
            jr nc, .iv
            ld a, 120
            ld [P_INV], a
.iv:        ld hl, 1000
            call add_score
            ld hl, $7F
            call snd_play
            ld hl, $8A
            call snd_play
            ld de, $10
            ld a, $24
            call os16
            ld a, $40
            ld de, -$58
            call oadd16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld de, $200
            ld a, $1C
            call os16
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss2_dfall
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
boss2_dfall:
            ld a, $3D
            call ozf
            dec [hl]
            ld a, $1C
            ld de, -$40
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            call obj_addspd
            call bo_hbfloor
            bit 7, h
            jr nz, .nf
            ld a, h
            or l
            jr nz, .land
.nf:        ld a, $16                       ; +40 < Y: falling
            call og16
            push hl
            ld a, $40
            call og16
            pop de
            call cps
            jr c, b2_mapani
.land:      ld de, 0
            ld a, $1C
            call os16
            ld e, 75
            ld a, $3D
            call os8
            ld hl, boss2_dwait
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; Boss2_DefWait: an explosion on it every four steps
boss2_dwait:
            ld a, $3D
            call odec
            jr nz, .e
            ld e, 25
            ld a, $3D
            call os8
            ld hl, boss2_dw2
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
            jr boss2_dw2
.e:         ld a, $3D
            call og8
            and 3
            jr nz, b2_mapani
            ld hl, bo_expl
            call o_newa
            jr c, b2_mapani
            ld a, $12
            call og16
            ld a, $12
            call cs16
            ld a, $16
            call og16
            ld a, $16
            call cs16
            ld a, e
            or $0D
            ld l, a
            ld h, d
            ld [hl], 4
b2_mapani:  call bo_map
            call o_anim
; the spike's point (white and pink in turn) and the springs (the lights' colour), as sprites with the map (boss.py
; b2_sprites)
b2_parts:   ld a, $3A
            call og8
            and a
            ret z
            call o_scr
            ld a, $46
            call og8
            ld de, SPR_B2P
            rra
            jr nc, .w                       ; (+46 counts on after this: even steps show line 10's $16E, pink)
            jr .t
.w:         inc de
            inc de
.t:         ld a, $10
            ld c, 2
            call o_putspr
            ld a, $4C
            call og8
            ld de, SPR_B2P + 8
            cp (B2_PSCR - 12) & 255         ; (cyan, blue, black)
            jr z, .s
            dec de
            dec de
            cp (B2_PSCR - 8) & 255
            jr z, .s
            dec de
            dec de
.s:         ld a, $10
            ld c, 0
            jp o_putspr
boss2_dw2:  ld a, $3D
            call odec
            jr nz, b2_mapani
            ld e, 2
            ld a, $3D
            call os8
            ld hl, boss2_esc
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
; Boss2_Escape: its tile map and children gone, the escape
boss2_esc:  ld a, $3D
            call odec
            jr nz, b2_mapani
            xor a
            ld e, a
            ld a, $3A
            call os8
            call bo_off
            call bo_kids
            ld hl, B2_ESC & $FFFF
            ld b, B2_ESC >> 16
            ld a, $2A
            call oset3
            ld hl, B2_END & $FFFF
            ld b, B2_END >> 16
            ld a, $32
            call oset3
            jp bo_escape
; ---- Boss2_PalScrLd .. Boss2_PalScrEnd: the cage's lights: a palette list for some steps, or a jump, or the
; end (the creator told: +0C 1); +2A the script's place (an original address), +1A the steps left
b2_pscr:    ld e, 1
            ld a, $1A
            call os8
            ld hl, .run
            ld a, BOSSB
            call obj_setprg             ; (and on into it)
.run:       ld a, $1A
            call odec
            ret nz
.rd:        ld a, $2A
            call ozf
            ld e, [hl]
            inc l
            ld d, [hl]
            inc l
            ld b, [hl]
            ld h, d
            ld l, e
            call ngp_get4
            ld a, [pt_buf]
            bit 7, a
            jr nz, .cmd
            ld e, a
            ld a, $1A
            call os8
            ld a, $2A
            call ozf
            ld a, [hl]
            add a, 4
            ld [hl+], a
            ld a, [hl]
            adc 0
            ld [hl+], a
            ld a, [hl]
            adc 0
            ld [hl], a
            ld a, [pt_buf + 1]              ; (which of the three lists, 4 apart: the boss's +4C, b2_parts)
            ld e, a
            ld a, $4C
            call ps8
            ld a, [pt_buf + 1]
            ld l, a
            ld a, [pt_buf + 2]
            ld h, a
            ld a, [pt_buf + 3]
            ld b, a
            jp bo_plist
.cmd:       cpl                             ; (off_3A25C8: 1, 2 the jump; 0, 3 the end)
            dec a
            cp 2
            jr nc, .end
            ld a, $2A
            call ozf
            ld a, [pt_buf + 1]
            ld [hl+], a
            ld a, [pt_buf + 2]
            ld [hl+], a
            ld a, [pt_buf + 3]
            ld [hl], a
            jr .rd
.end:       ld e, 1
            ld a, $0C
            call ps8
            jp obj_kill
; SetPaletteList B:HL for the boss's lines: words (palette slot << 10 | id) to $FFFF; the slots of scroll
; plane 1 (16-31) through bo_lpal (the others: none in the bosses' lists)
bo_plist:   push hl
            push bc
            call ngp_get4
            pop bc
            pop hl
            inc hl
            inc hl
            ld a, [pt_buf + 1]
            ld d, a
            ld a, [pt_buf]
            ld e, a
            and d
            inc a
            ret z
            push hl
            push bc
            ld a, d
            srl a
            srl a
            ld c, a
            ld a, d
            and 3
            ld h, a
            ld l, e
            ld a, c
            sub 16
            cp 16
            jr nc, .sk
            ld e, c
            call bo_lpal
.sk:        pop bc
            pop hl
            jr bo_plist
; SetPaletteObj for a boss line: palette id HL into the GBC boss palettes whose line it is (D_OWN: slot E),
; shown in the next V-Blank (none once the level's palettes are back)
bo_lpal:    push de
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            add hl, hl
            ld de, PALCOLL & $FFFF
            add hl, de
            ld b, PALCOLL >> 16
            push hl
            call ngp_get4
            pop hl
            ld a, [pt_buf]
            ld e, a
            ld a, [pt_buf + 1]
            ld d, a
            push de                         ; (colour 1)
            ld a, [pt_buf + 2]
            ld e, a
            ld a, [pt_buf + 3]
            ld d, a
            push de                         ; (colour 2)
            ld de, 4
            add hl, de
            ld b, PALCOLL >> 16
            call ngp_get4                   ; (colour 3)
            ld a, 7
            ldh [rSVBK], a
            ld de, BW_LC + 4
            ld a, [pt_buf]
            ld c, a
            ld a, [pt_buf + 1]
            call c12_15
            pop bc
            ld de, BW_LC + 2
            ld a, b
            call c12_15
            pop bc
            ld de, BW_LC
            ld a, b
            call c12_15
            pop de
            ld a, [bw_pal]
            cp 3
            jr z, .x
            ld a, [D_NP]
            ld b, a
            ld c, 0
            ld hl, D_OWN
.p:         ld a, [hl+]
            cp e
            jr nz, .n
            push hl
            push de
            push bc
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, low(BW_PC + 2)
            ld e, a
            ld a, high(BW_PC + 2)
            adc 0
            ld d, a
            ld hl, BW_LC
            ld b, 6
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            pop bc
            pop de
            pop hl
.n:         inc c
            ld a, c
            cp b
            jr nz, .p
            ld hl, bo_v
            set 1, [hl]
.x:         ld a, 4
            ldh [rSVBK], a
            ret
; ---- Obj_GetHbCoords: the body box (+2E) at the object's place, mirrored by its flags -> BO_T + 5: x0, x1,
; y0 (bottom), y1 (top)
bo_hbc:     ld a, $12
            call ozf
            ld de, BO_T
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [BO_T + 4], a
            inc l
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ld a, $2E
            call ozf
            ld de, BO_T
            ld bc, BO_T + 5
            jp bo_hbx
; Obj_HbWallChk: the level's walls 4 px from the box's sides (plane 1) -> HL the push (0: none)
bo_hbwall:  call bo_hbc
            ld a, 2                         ; (BGCollChk2 at x0, the top and the bottom: the larger)
            ld hl, BO_T + 5
            ld de, BO_T + 11
            call bo_scan
            push hl
            ld a, 2
            ld hl, BO_T + 5
            ld de, BO_T + 9
            call bo_scan
            pop de
            call cps
            jr nc, .m
            ld h, d
            ld l, e
.m:         ld a, h
            or l
            ret nz
            ld a, 1                         ; (none: BGCollChk1 at x1: the smaller)
            ld hl, BO_T + 7
            ld de, BO_T + 11
            call bo_scan
            push hl
            ld a, 1
            ld hl, BO_T + 7
            ld de, BO_T + 9
            call bo_scan
            pop de
            call cps
            ret c
            ld h, d
            ld l, e
            ret
; Obj_HbFloorChk: the floor 4 px under the box (BGCollChk4 at both bottom corners: the larger), else the
; ceiling (BGCollChk3: the original scans x0 at the top twice)
bo_hbfloor: call bo_hbc
            ld a, 4
            ld hl, BO_T + 5
            ld de, BO_T + 9
            call bo_scan
            push hl
            ld a, 4
            ld hl, BO_T + 7
            ld de, BO_T + 9
            call bo_scan
            pop de
            call cps
            jr nc, .m
            ld h, d
            ld l, e
.m:         ld a, h
            or l
            ret nz
            ld a, 3
            ld hl, BO_T + 5
            ld de, BO_T + 11
; one scan (coll.s chk1-chk4 by A) from X [HL], Y [DE], 4 px, plane 1 -> HL (0: none)
bo_scan:    ld b, a
            ld a, [hl+]
            ldh [c_x], a
            ld a, [hl]
            ldh [c_x + 1], a
            ld a, [de]
            ldh [c_y], a
            inc de
            ld a, [de]
            ldh [c_y + 1], a
            ld a, 4
            ldh [c_n], a
            ld a, [P_PLANE]
            push af
            ld a, 1
            ld [P_PLANE], a
            ld hl, .r
            push hl
            ld a, b
            dec a
            jp z, chk1
            dec a
            jp z, chk2
            dec a
            jp z, chk3
            jp chk4
.r:         pop af
            ld [P_PLANE], a
            ret

bow_rom:    ds BOW_LEN                      ; (bow.s, put here by build.py)
; its places patched by bo_init: the address (build.py), the byte
bow_pt:     db 0, 0, low(D_AE), 0, 0, high(D_AE), 0, 0, low(BW_L1), 0, 0, low(BW_L1)
boss_end:

section wram, $C0B9                 ; (after game.s cur_level .. plr_start)
bo_shp:     ds 3
cap_k:      ds 2                            ; (the capsule: an animal's table index, a bank byte)
ow_x:       ds 1                            ; byte_67B5 / 67B4 inverted: 1 = the camera one way (no
ow_y:       ds 1                            ;   scrolling back left / down); 0 from the player's start

section bank 0, scr_end0                ; (the fixed bank's last bytes)
; HL -> DE, BC bytes from ROM bank A; the caller's bank (hbank) back
rw_arm:     ldh a, [bo_v]
            rra
            ret nc
            ldh a, [cur_rb]
            push af
            xor a
            ld [MBC5_BANKH], a
            ld a, BOSSB
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call bw_arm0
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            xor a                           ; (the high bit left at 0: in vbl_isr the uploads after it read banks
            ld [MBC5_BANKH], a              ;   0-255 while a step's bw_build has it at 1, cur_rbh; vbl_tail sets it
            ret                             ;   back; the step's V-Blank, game.s, has cur_rbh 0)
; (main.s, here for room) the boss's tiles up in the step's V-Blank when there is room (bow.s / boss.s bw_tup)
bo_tup:     ldh a, [bo_v]                   ; (bw_tup: only when due, bo_v bit 3; its own room checks)
            bit 3, a
            ret z
            ld a, 7
            ldh [rSVBK], a
            di
            ld a, BOSSB
            ld [MBC5_BANKL], a
            call bw_tup
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            ei
            ld a, 1
            ldh [rSVBK], a
            ret
; (bow.s, here for room; WRAM 7 mapped) until the map copy in flight is shown (an H-Blank copy does not run halted)
bw_wait:    di                              ; (as main.s wait_chg)
            ld a, [hd_attr]
            ld b, a
            ld a, [hd_rem]
            or b
            ld b, a
            ldh a, [map_fl]
            or b
            jr z, .x
            ldh a, [rHDMA5]                 ; (an H-Blank copy does not run while halted)
            bit 7, a
            jr z, .c
            halt
            nop
.c:         ei
            jr bw_wait
.x:         reti
; (bow.s, here for room) the last step's entries back into the mirror
bw_rest:    ld a, [bw_np]
            and a
            ret z
            ld b, a
            ld hl, BW_L0
            ld a, [D_GCF]
            and a
            jr nz, .r
            ld hl, BW_L1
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

; (boss.s bw_tup, here: it maps the tiles' bank) B + 1 tiles from ROM at bw_tq + 16 C (banks 256 and up) to HL + 16 C
bw_rdma:    ld a, 1
            ld [MBC5_BANKH], a
            ld a, [bw_tq]
            ld [MBC5_BANKL], a
            ld a, c
            swap a
            ld c, a
            and $0F
            ld d, a
            ld a, c
            and $F0
            ld e, a
            add hl, de
            ld a, [bw_tq + 1]
            add a, e
            ldh [rHDMA2], a
            ld a, [bw_tq + 2]
            adc a, d
            ldh [rHDMA1], a
            ld a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            ld a, b
            ldh [rHDMA5], a
            xor a                           ; (back to bw_tup; bo_tup restores cur_rbh, vbl_isr at its end)
            ld [MBC5_BANKH], a
            ld a, BOSSB
            ld [MBC5_BANKL], a
            ret
; a byte of the level's header bank: A = [HL] (its bank back: hbank); tails.s bg_death
rd_lvl:     ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld b, [hl]
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, b
            ret
bo_end0:
