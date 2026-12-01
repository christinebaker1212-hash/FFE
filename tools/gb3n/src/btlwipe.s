; ---- 2F/BB94 the monsters' deaths shown: FF3's sweep with its sound ($31), the new tilemap over the
; old one, from the left (from the right in a back attack). Owner, 2026-11-28: to the pixel, not by
; whole tiles; owner, 2026-11-29: more granular and staggered, giving the player more time to see the
; destruction without increasing the animation time (it read as an angular wipe). So each pixel of a
; dying monster goes at a moment of its own: pixel (x, y) of the monsters' area (x from the sweep's
; side) goes when x + y + n < S, n its place (0 to W - 1) in a blue-noise order of the 8 x 8 cell
; (four orders, a cell's chosen by its place: build.py wipe_tables), so a band of W + 14 pixels
; crumbles as the edge S moves; the edge runs over the dying monsters only (their first diagonal to
; their last + the band), in FF3's time (79 frames, as before): a small monster crumbles slowly, a
; whole formation as fast as FF3's sweep.
; A crumbling cell shows a tile of its own (one of the free tiles $70-$FF, in neither tilemap) from
; its first lost pixel to its last; its picture (the monster tile's copy AND the cell's masks) is sent
; again in V-Blank as it crumbles (up to MW_CAP a frame; every frame, or every 2nd / 4th when many
; cells crumble at once). W is the widest of 32 / 16 / 8 whose most crumbling cells at once fit the
; free tiles. Other changes of the tilemap come at once as the edge reaches them (FF3), the rest at
; the end; the free tiles get their pictures back after.
MW_TB      = $D000 - 16 * $70   ; WRAM 7: tile t's copy at MW_TB + 16 t (t = $70-$FF: $D000-$D8FF)
MW_OLD     = $D900              ;   the shown map rows 0-13 (32 x BT_ROWS)
MW_NEW     = $DAC0              ;   the new tilemap rows 0-13 (follows MW_OLD)
MW_STG     = $DC80              ;   the frame's crumbling pictures (MW_CAP x 16); prep: the histogram
MW_CAP     = 24
MW_LST     = $DE00              ;   the frame's map writes (address, tile; MW_LMAX); prep: tile flags
MW_LMAX    = 48
MW_SL      = $DE90              ;   per row k and diagonal q & 7: the cell's crumbling tile (0 none)
MW_FR      = $DF00              ;   the free tiles (MW_PMAX)
MW_PMAX    = 56
MW_FB      = $DF38              ;   each free tile: 0 free, 1 shown by a cell, 2 let go this frame
MW_SD      = $DF70              ;   the staged pictures' tiles (MW_CAP)
MW_QD      = $DF88              ;   per row: the first diagonal not yet passed
MW_QT      = $DF96              ;   per row: the first diagonal the edge has not reached
MW_S       = $DFA4              ;   the edge (16 bits)
MW_AC      = $DFA6              ;   its steps: (S1 - S0) / 78 a frame, Bresenham (16 bits)
MW_DS      = $DFA8              ;   S1 - S0 (16 bits)
MW_N       = $DFAA              ;   frames left
MW_W       = $DFAB              ;   the band's noise width W
MW_KP      = $DFAC              ;   the masks: MW_KP + 32 (D - 1) + 8 p + row
MW_M       = $DFAE              ;   1: from the right
MW_NF      = $DFAF              ;   free tiles
MW_K       = $DFB0
MW_Q       = $DFB1
MW_QF      = $DFB2              ;   the last diagonal passed ($FF none)
MW_QP      = $DFB3              ;   the last diagonal the edge touches
MW_J       = $DFB4              ;   pictures staged
MW_NW      = $DFB5              ;   map writes
MW_F       = $DFB6              ;   the frame's count
MW_RM      = $DFB7              ;   refresh: cells with (k + q + F) & RM = 0
MW_QMN     = $DFB8              ;   the dying cells' first / last diagonal
MW_QMX     = $DFB9
MW_MB      = $DFBA              ;   prep: the most crumbling cells at once for W
MW_B       = $DFBB              ;   mw_cell: the cell's column from the sweep's side
MW_DMN     = $DFBC              ;   prep: the dying monsters' inked pixels' least / most x + y (16
MW_DMX     = $DFBE              ;   bits; the edge runs from the first to the last + W)
MW_FRAMES  = 78                 ; (+ the last: 79, FF3's sweep over the whole area)
MW_DF      = $DFC0              ;   the whole area's span (16 bits): the edge's speed is FF3's,
                                ;   DF / 78 a frame, over the dying monsters' part only

mon_wipe:   call mp_blank
            ld a, $B1
            ld [S49], a
            ld a, [W7 + $78C3]              ; (a back attack: from the right)
            cp $88
            ld a, 1
            jr z, .m
            xor a
.m:         ld b, a                         ; (WRAM 7, before mw_prep: its histogram uses it)
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            ld [MW_M], a
            call mw_prep
            call mw_wsel
.f:         ld a, [MW_DF]                   ; S += DF / 78 (the remainder carried) until it has
            ld e, a                         ;   gone S1 - S0 (owner, 2026-11-30: at the NES's speed -
            ld a, [MW_DF + 1]               ;   a small monster had crumbled over the whole 79)
            ld d, a
            ld a, [MW_AC]
            ld l, a
            ld a, [MW_AC + 1]
            ld h, a
            add hl, de
            ld bc, -MW_FRAMES
.st:        ld a, h
            and a
            jr nz, .s1
            ld a, l
            cp MW_FRAMES
            jr c, .s2
.s1:        add hl, bc
            push hl
            ld hl, MW_S
            inc [hl]
            jr nz, .s3
            inc hl
            inc [hl]
.s3:        ld hl, MW_DS                    ; (S1 - S0 left)
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl-], a
            or [hl]
            pop hl
            jr z, .last
            jr .st
.s2:        ld a, l
            ld [MW_AC], a
            ld a, h
            ld [MW_AC + 1], a
            call mw_frame
            ld hl, MW_N
            dec [hl]
            jr nz, .f
.last:      ld a, low(640)                  ; the last frame: everything passed
            ld [MW_S], a
            ld a, high(640)
            ld [MW_S + 1], a
            call mw_frame
            call mw_rest
            ld a, 3
            ldh [rSVBK], a
            ret

; the V-Blank (lines 144-151: each tile's copy checks line 152 itself), WRAM 7 after
mw_vbl:     ld a, 3
            ldh [rSVBK], a
            call wait_vbl
            ldh a, [rLY]
            cp 144
            jr c, mw_vbl
            cp 152
            jr nc, mw_vbl
            ld a, 7
            ldh [rSVBK], a
            ret

; BC bytes of VRAM bank 0 at HL -> DE, in modes 0 / 1
mw_vrd:     ldh a, [rSTAT]
            and 2
            jr nz, mw_vrd
            ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, mw_vrd
            ret

; HL = BC zeros
mw_clr:     xor a
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, mw_clr
            ret

; the new tilemap, the shown map and tiles $70-$FF to WRAM 7; the free tiles (in neither map); the
; dying cells per diagonal
mw_prep:    ld hl, W7 + $7900
            ld de, MW_NEW
            ld bc, 32 * BT_ROWS
.n:         ld a, 3
            ldh [rSVBK], a
            ld a, [hl+]
            push af
            ld a, 7
            ldh [rSVBK], a
            pop af
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .n
            xor a
            ldh [rVBK], a
            ld hl, $9800
            ld de, MW_OLD
            ld bc, 32 * BT_ROWS
            call mw_vrd
            ld hl, $8700
            ld de, MW_TB + 16 * $70
            ld bc, 16 * $90
            call mw_vrd
            ld hl, MW_LST                   ; (the tiles' use flags: page MW_LST)
            ld bc, 256
            call mw_clr
            ld hl, MW_OLD                   ; (both maps: MW_NEW follows MW_OLD)
            ld bc, 2 * 32 * BT_ROWS
.u:         ld a, [hl+]
            push hl
            ld l, a
            ld h, high(MW_LST)
            ld [hl], 1
            pop hl
            dec bc
            ld a, b
            or c
            jr nz, .u
            ld hl, MW_LST + $70
            ld de, MW_FR
            ld c, 0
.s:         ld a, [hl]
            and a
            jr nz, .sn
            ld a, l
            ld [de], a
            inc de
            inc c
            ld a, c
            cp MW_PMAX
            jr z, .sd
.sn:        inc l
            jr nz, .s
.sd:        ld a, c
            ld [MW_NF], a
            ld hl, MW_SL                    ; cleared: the crumbling tiles, the free tiles' use,
            ld bc, 8 * BT_ROWS              ;   the rows' diagonals, the counts
            call mw_clr
            ld hl, MW_FB
            ld bc, MW_QT + BT_ROWS - MW_FB
            call mw_clr
            xor a
            ld [MW_J], a
            ld [MW_NW], a
            ld hl, MW_STG                   ; the histogram: dying cells per diagonal (48)
            ld bc, 48
            call mw_clr
            ld a, 47
            ld [MW_QMN], a
            ld a, $FF
            ld [MW_DMN], a
            ld [MW_DMN + 1], a
            xor a
            ld [MW_DMX], a
            ld [MW_DMX + 1], a
            ld [MW_QMX], a
            ld [MW_K], a
.hk:        xor a
            ld [MW_Q], a
.hq:        ld a, [MW_K]                    ; (q = column + k: mw_cell takes q)
            ld b, a
            ld a, [MW_Q]
            add a, b
            push af
            call mw_cell
            jr c, .hn
            call mw_dying
            jr nz, .hn
            ld c, d                         ; (its ink's reach)
            pop af
            push af
            ld b, a
            call mw_ink
            pop af
            push af
            ld e, a
            ld d, 0
            ld hl, MW_STG
            add hl, de
            inc [hl]
            ld hl, MW_QMN
            cp [hl]
            jr nc, .h1
            ld [hl], a
.h1:        ld hl, MW_QMX
            cp [hl]
            jr c, .hn
            ld [hl], a
.hn:        pop af
            ld hl, MW_Q
            inc [hl]
            ld a, [hl]
            cp 25
            jr nz, .hq
            ld hl, MW_K
            inc [hl]
            ld a, [hl]
            cp BT_ROWS
            jr nz, .hk
            ld a, [MW_QMX]                  ; (none dying: the whole area, as FF3)
            and a
            ret nz
            ld a, [MW_QMN]
            cp 47
            ret nz
            xor a
            ld [MW_QMN], a
            ld a, 24 + BT_ROWS - 1
            ld [MW_QMX], a
            ret

; the band's width: the widest W (32 / 16 / 8) whose most crumbling cells at once (any 7 / 5 / 4
; diagonals in a row) fit the free tiles; the masks, the refresh, the edge's run (S0 = 8 first
; diagonal, S1 = 8 last + 14 + W, in 78 frames)
mw_wsel:    ld hl, MW_WT
.w:         ld a, [hl+]                     ; W, diagonals, masks from the left / right
            ld [MW_W], a
            ld a, [hl+]
            push hl
            call mw_most
            pop hl
            ld a, [MW_W]
            cp 8
            jr z, .ok
            ld a, [MW_NF]
            ld b, a
            ld a, [MW_MB]
            cp b
            jr z, .ok
            jr c, .ok
            inc hl
            inc hl
            inc hl
            inc hl
            jr .w
.ok:        ld a, [MW_M]
            and a
            jr z, .l
            inc hl
            inc hl
.l:         ld a, [hl+]
            ld [MW_KP], a
            ld a, [hl]
            ld [MW_KP + 1], a
            ld a, [MW_MB]                   ; refresh: every frame (up to 16 cells), every 2nd (32),
            ld b, 0                         ;   else every 4th
            cp 17
            jr c, .r
            inc b
            cp 33
            jr c, .r
            ld b, 3
.r:         ld a, b
            ld [MW_RM], a
            ld a, [MW_DMN + 1]              ; S0, S1: the ink's least x + y, its most + W
            inc a
            jr z, .cl                       ; (no ink: the cells')
            ld a, [MW_W]                    ; (a quarter of the band off each end: its sparse
            srl a                           ;   first and last pixels)
            srl a
            ld e, a
            ld d, 0
            ld a, [MW_DMN]
            ld l, a
            ld a, [MW_DMN + 1]
            ld h, a
            add hl, de
            ld a, l
            ld [MW_S], a
            ld a, h
            ld [MW_S + 1], a
            push hl
            ld a, [MW_DMX]
            ld l, a
            ld a, [MW_DMX + 1]
            ld h, a
            ld a, [MW_W]                    ; (+ 3 W / 4)
            ld e, a
            srl a
            srl a
            cpl
            inc a
            add a, e
            jr .s1
.cl:        ld a, [MW_QMN]                  ; S0 = 8 q first
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            ld [MW_S], a
            ld a, h
            ld [MW_S + 1], a
            push hl
            ld a, [MW_QMX]                  ; S1 = 8 q last + 14 + W
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [MW_W]
            add a, 14
.s1:        ld e, a
            ld d, 0
            add hl, de
            pop de                          ; S1 - S0
            ld a, l
            sub e
            ld [MW_DS], a
            ld a, h
            sbc a, d
            ld [MW_DS + 1], a
            ld a, [MW_W]                    ; DF = the whole area's span: 8 (24 + rows - 1) + 14 + W
            ld e, a
            ld d, 0
            ld hl, 8 * (24 + BT_ROWS - 1) + 14
            add hl, de
            ld a, l
            ld [MW_DF], a
            ld a, h
            ld [MW_DF + 1], a
            xor a
            ld [MW_AC], a
            ld [MW_AC + 1], a
            ld [MW_F], a
            ld a, MW_FRAMES
            ld [MW_N], a
            ret
; B = q, C = the dying cell's tile: MW_DMN / MW_DMX take its inked pixels' least / most x + y
; (x from the sweep's side)
mw_ink:     ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, MW_TB
            add hl, de
            ld c, 0                         ; C = the row
.r:         ld a, [hl+]
            or [hl]
            inc hl
            and a
            jr z, .n
            push hl
            push bc
            ld e, a
            ld d, 0                         ; D = blank pixels from the left, H = from the right
.l1:        add a, a
            jr c, .l2
            inc d
            jr .l1
.l2:        ld h, 0
            ld a, e
.t1:        rra
            jr c, .t2
            inc h
            jr .t1
.t2:        ld a, [MW_M]                    ; (from the right: the other way)
            and a
            jr z, .lf
            ld a, d
            ld d, h
            ld h, a
.lf:        ld a, 7                         ; E = row + the last inked x, D = row + the first
            sub h
            add a, c
            ld e, a
            ld a, d
            add a, c
            ld d, a
            ld l, b                         ; HL = 8 q
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld a, l                         ; the least: 8 q + D
            add a, d
            ld l, a
            jr nc, .m0
            inc h
.m0:        ld a, [MW_DMN + 1]
            cp h
            jr c, .m2
            jr nz, .m1
            ld a, [MW_DMN]
            cp l
            jr c, .m2
            jr z, .m2
.m1:        ld a, l
            ld [MW_DMN], a
            ld a, h
            ld [MW_DMN + 1], a
.m2:        pop hl                          ; the most: 8 q + E
            ld a, l
            add a, e
            ld l, a
            jr nc, .x0
            inc h
.x0:        ld a, [MW_DMX + 1]
            cp h
            jr c, .x1
            jr nz, .x2
            ld a, [MW_DMX]
            cp l
            jr nc, .x2
.x1:        ld a, l
            ld [MW_DMX], a
            ld a, h
            ld [MW_DMX + 1], a
.x2:        pop bc
            pop hl
.n:         inc c
            ld a, c
            cp 8
            jr nz, .r
            ret

; A = diagonals: MW_MB = the most dying cells in any A consecutive diagonals (0-47)
mw_most:    ld c, a
            xor a
            ld [MW_MB], a
            ld hl, MW_STG
            ld d, 48
.s:         push hl
            ld b, c
            ld e, 0
.a:         ld a, l
            cp low(MW_STG + 48)
            jr nc, .e
            ld a, [hl+]
            add a, e
            ld e, a
            dec b
            jr nz, .a
.e:         ld a, [MW_MB]
            cp e
            jr nc, .x
            ld a, e
            ld [MW_MB], a
.x:         pop hl
            inc hl
            dec d
            jr nz, .s
            ret
MW_WT:      db 32, 7
            dw MW_T32L, MW_T32R
            db 16, 5
            dw MW_T16L, MW_T16R
            db 8, 4
            dw MW_T8L, MW_T8R

; one frame at edge MW_S: the passed cells take their new tile (their crumbling tile let go), the
; reached ones' other changes at once, the crumbling ones their tile and picture
mw_frame:   ld hl, MW_F
            inc [hl]
            ld hl, MW_FB                    ; (tiles let go last frame: free now)
            ld b, MW_PMAX
.fb:        ld a, [hl]
            cp 2
            jr nz, .fb1
            ld [hl], 0
.fb1:       inc hl
            dec b
            jr nz, .fb
            ld a, [MW_W]                    ; QF = (S - 14 - W) / 8, $FF if negative, 63 at most
            add a, 14
            ld e, a
            ld d, 0
            ld a, [MW_S]
            ld l, a
            ld a, [MW_S + 1]
            ld h, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            ld a, $FF
            jr c, .qn
            call mw_q8
.qn:        ld [MW_QF], a
            ld a, [MW_S]                    ; QP = (S - 1) / 8
            ld l, a
            ld a, [MW_S + 1]
            ld h, a
            dec hl
            call mw_q8
            ld [MW_QP], a
            xor a
            ld [MW_K], a
.row:       ld a, [MW_K]                    ; reached: QT .. QP, the other changes
            ld e, a
            ld d, 0
            ld hl, MW_QT
            add hl, de
            ld a, [hl]
            ld [MW_Q], a
.t:         ld a, [MW_QP]
            ld b, a
            ld a, [MW_Q]
            cp b
            jr z, .t1
            jr nc, .td
.t1:        call mw_cell
            jr c, .tn
            call mw_dying
            jr z, .tn
            ld a, d
            cp e
            call nz, mw_put
.tn:        ld hl, MW_Q
            inc [hl]
            jr .t
.td:        ld a, [MW_K]
            ld e, a
            ld d, 0
            ld hl, MW_QT
            add hl, de
            ld a, [MW_Q]
            ld [hl], a
            ld hl, MW_QD                    ; passed: QD .. QF, the dying cells' new tile
            add hl, de
            ld a, [hl]
            ld [MW_Q], a
            ld a, [MW_QF]
            cp $FF
            jr z, .pp
.f:         ld a, [MW_QF]
            ld b, a
            ld a, [MW_Q]
            cp b
            jr z, .f1
            jr nc, .fd
.f1:        call mw_cell
            jr c, .fn
            call mw_dying
            jr nz, .fn
            call mw_put
            call mw_slh                     ; (its crumbling tile let go)
            ld a, [hl]
            and a
            jr z, .fn
            ld [hl], 0
            call mw_fbt
            ld [hl], 2
.fn:        ld hl, MW_Q
            inc [hl]
            jr .f
.fd:        ld a, [MW_K]
            ld e, a
            ld d, 0
            ld hl, MW_QD
            add hl, de
            ld a, [MW_Q]
            ld [hl], a
.pp:        ld a, [MW_QP]                   ; crumbling: QD .. QP
            ld b, a
            ld a, [MW_Q]
            cp b
            jr z, .p1
            jp nc, .nx
.p1:        call mw_cell
            jr c, .pn
            call mw_dying
            jr nz, .pn
            push hl                         ; (the cell's map place)
            push de
            call mw_slh
            ld a, [hl]
            and a
            jr nz, .old
            ld a, [MW_J]                    ; a new one: a free tile, if one is and the staging has
            cp MW_CAP                       ;   room (else the next frame)
            jr nc, .pk
            push hl
            call mw_take
            pop hl
            jr c, .pk
            ld [hl], a
            pop de
            push de
            ld e, a                         ; (D = the monster tile, E = the crumbling tile)
            call mw_stage
            pop de
            pop hl
            call mw_slv
            ld e, a
            call mw_put
            jr .pn
.old:       ld e, a                         ; refreshed this frame if (k + q + F) & RM = 0
            ld a, [MW_J]
            cp MW_CAP
            jr nc, .pk
            ld a, [MW_K]
            ld b, a
            ld a, [MW_Q]
            add a, b
            ld b, a
            ld a, [MW_F]
            add a, b
            ld b, a
            ld a, [MW_RM]
            and b
            jr nz, .pk
            pop bc
            push bc
            ld d, b
            call mw_stage
.pk:        pop de
            pop hl
.pn:        ld hl, MW_Q
            inc [hl]
            jp .pp
.nx:        ld hl, MW_K
            inc [hl]
            ld a, [hl]
            cp BT_ROWS
            jp nz, .row
            jp mw_send

; HL (16 bits) / 8 -> A, 63 at most
mw_q8:      srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, h
            and a
            ld a, 63
            ret nz
            ld a, l
            cp 63
            ret c
            ld a, 63
            ret

; Z if the cell (D shown, E new) is a dying monster's: a monster tile turning blank
mw_dying:   ld a, e
            and a
            ret nz
            ld a, d
            cp $70
            jr c, .no
            xor a
            ret
.no:        or 1
            ret

; HL = the cell's crumbling-tile place: MW_SL + 8 k + (q & 7)
mw_slh:     ld a, [MW_K]
            add a, a
            add a, a
            add a, a
            ld l, a
            ld a, [MW_Q]
            and 7
            or l
            add a, low(MW_SL)
            ld l, a
            ld a, high(MW_SL)
            adc a, 0
            ld h, a
            ret
; A = the cell's crumbling tile (mw_slh's place)
mw_slv:     push hl
            call mw_slh
            ld a, [hl]
            pop hl
            ret

; A = a free tile: HL = its use (MW_FB); taken (1); carry if none
mw_take:    ld a, [MW_NF]
            and a
            scf
            ret z
            ld b, a
            ld hl, MW_FB
            ld de, MW_FR
.l:         ld a, [hl]
            and a
            jr z, .y
            inc hl
            inc de
            dec b
            jr nz, .l
            scf
            ret
.y:         ld [hl], 1
            ld a, [de]
            and a
            ret
; HL = free tile A's use (MW_FB)
mw_fbt:     ld b, a
            ld hl, MW_FR
            ld de, MW_FB
.l:         ld a, [hl+]
            cp b
            jr z, .y
            inc de
            jr .l
.y:         ld h, d
            ld l, e
            ret

; the picture of monster tile D with this frame's lost pixels -> staged for tile E
mw_stage:   push hl
            ld a, [MW_J]                    ; its tile
            ld c, a
            add a, low(MW_SD)
            ld l, a
            ld a, high(MW_SD)
            adc a, 0
            ld h, a
            ld [hl], e
            ld a, c                         ; BC = MW_STG + 16 j
            inc a
            ld [MW_J], a
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, MW_STG
            add hl, bc
            push hl
            ld l, d                         ; DE = the monster tile's copy
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, MW_TB
            add hl, bc
            push hl
            ld a, [MW_S]                    ; HL = the masks: MW_KP + 32 (S - 8 q - 1) + 8 p
            ld l, a
            ld a, [MW_S + 1]
            ld h, a
            ld a, [MW_Q]
            ld e, a
            ld d, 0
            sla e
            rl d
            sla e
            rl d
            sla e
            rl d
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            dec hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [MW_B]                    ; p: the cell's order (column + 2 row + column / 2)
            ld e, a
            srl a
            add a, e
            ld e, a
            ld a, [MW_K]
            add a, a
            add a, e
            and 3
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [MW_KP]
            ld e, a
            ld a, [MW_KP + 1]
            ld d, a
            add hl, de
            pop de
            pop bc
            ld a, 8
.r:         push af
            ld a, [de]
            and [hl]
            ld [bc], a
            inc de
            inc bc
            ld a, [de]
            and [hl]
            ld [bc], a
            inc de
            inc bc
            inc hl
            pop af
            dec a
            jr nz, .r
            pop hl
            ret

; A = q: row MW_K's cell q - k (carry: outside the 25 columns); HL = 32 k + column, D = shown
; tile, E = new tile, MW_B = the column from the sweep's side
mw_cell:    ld b, a
            ld a, [MW_K]
            ld c, a
            ld a, b
            sub c
            ret c
            cp 25
            ccf
            ret c
            ld [MW_B], a
            ld b, a
            ld a, [MW_M]
            and a
            jr z, .n
            ld a, 31
            sub b
            ld b, a
.n:         ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            add a, b
            ld l, a
            push hl
            ld de, MW_OLD
            add hl, de
            ld d, [hl]
            ld bc, 32 * BT_ROWS
            add hl, bc
            ld e, [hl]
            pop hl
            and a
            ret

; a map write: HL = 32 k + column, E = the tile (the list full: sent now)
mw_put:     ld a, [MW_NW]
            cp MW_LMAX
            jr c, .p
            push hl
            push de
            call mw_send
            pop de
            pop hl
.p:         push hl
            ld a, [MW_NW]
            ld c, a
            add a, a
            add a, c
            add a, low(MW_LST)
            ld l, a
            ld a, high(MW_LST)
            adc a, 0
            ld h, a
            pop bc
            push bc
            ld a, c
            ld [hl+], a
            ld a, b
            add a, $98
            ld [hl+], a
            ld [hl], e
            ld hl, MW_NW
            inc [hl]
            pop hl
            ret

; the V-Blank: the staged pictures to their tiles (one DMA each), then the map writes (modes 0 / 1)
mw_send:    call mw_vbl
            xor a
            ldh [rVBK], a
            ld c, 0
.t:         ld a, [MW_J]
            cp c
            jr z, .w
            ldh a, [rLY]
            cp 152
            jr c, .g
            push bc
            call mw_vbl
            pop bc
.g:         ld a, c                         ; source MW_STG + 16 c
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld de, MW_STG
            add hl, de
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, c                         ; destination $8000 + 16 MW_SD[c]
            add a, low(MW_SD)
            ld l, a
            ld a, high(MW_SD)
            adc a, 0
            ld h, a
            ld a, [hl]
            swap a
            ld l, a
            and $0F
            add a, $80
            ldh [rHDMA3], a
            ld a, l
            and $F0
            ldh [rHDMA4], a
            xor a
            ldh [rHDMA5], a
            inc c
            jr .t
.w:         ld a, [MW_NW]
            and a
            jr z, .x
            ld b, a
            ld hl, MW_LST
.wl:        ld e, [hl]
            inc hl
            ld d, [hl]
            inc hl
            ld c, [hl]
            inc hl
.ws:        ldh a, [rSTAT]
            and 2
            jr nz, .ws
            ld a, c
            ld [de], a
            dec b
            jr nz, .wl
.x:         xor a
            ld [MW_J], a
            ld [MW_NW], a
            ret

; the free tiles' pictures back (from the copies; no cell shows them now)
mw_rest:    ld a, [MW_NF]
            and a
            ret z
            ld b, a
            ld hl, MW_FR
            push bc
            push hl
            call mw_vbl
            pop hl
            pop bc
.l:         ldh a, [rLY]
            cp 152
            jr c, .g
            push bc
            push hl
            call mw_vbl
            pop hl
            pop bc
.g:         ld a, [hl+]
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, MW_TB
            add hl, de
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, h                         ; ($8000 + 16 t = the copy - (MW_TB - $8000))
            sub high(MW_TB - $8000)
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            xor a
            ldh [rHDMA5], a
            pop hl
            dec b
            jr nz, .l
            ret
