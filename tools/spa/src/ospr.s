section bank 0, obj2_end
; ---- the objects' sprites: the sprite collection pre-cut into 8 x 16 cells (build.py / sonic.py:
; COLL_BANK directory: sorted collection offsets, then per sprite bank, address, cell count; per
; sprite its cells' dy, dx, then their tiles). A frame (sprite) is kept in VRAM while drawn (Sonic:
; bank 1 tiles 0-25). A missing frame gets a run of free cells (round robin; never one drawn this step or the last) and
; goes up by DMA in the V-Blank; it shows from then on. (Only tiles 0-127 of each VRAM bank are
; sprite-only: 128-255 are the background's tiles $8800-$8FFF.) Cells 0-63: bank 0 tiles 2 c;
; cells 64-111: bank 1 tiles 2 (c - 64) + 32.
; WRAM 6 (the ring bitmap ends before $D180): FC $DE00, 48 frames of 8 bytes: sprite (2), cell,
; count | ready (bit 7), stamp, bank, the data's address (2); FC_OWN0: each cell's frame + 1; UPQ: the
; uploads (source bank, address (2), VRAM bank, tile, count, frame; 8 bytes)

FC         = $DE00
FC_N       = 48
FCH        = $DF80                ; (WRAM 6) the hint table: 64 FC numbers ($FF none)
FCK        = $DFC0                ; (WRAM 6) each FC entry's key: its sprite's low byte (fc_get's search)
FC_OWN0    = $D200
HUD_TMP    = $DD00                ; (WRAM 6) objs.s hud_go: the OAM shadow's entries after the HUD's (160 bytes, count)
hud_rb     = $DDA1                ; (WRAM 6) hud_go: the HUD's entries to build again after its requests
UPQ        = $D300
UPQ_N      = 32

; the sprite number of collection offset DE -> HL (carry: none): a table at build time, by offset
; (CIDX_BANK, 4 banks: the number + 1, 0 none)
coll_find:  ld a, d                         ; (past the collection, or odd: none)
            cp high(COLL_END)
            ccf
            ret c
            bit 0, e
            scf
            ret nz
            rlca
            rlca
            and 3
            add a, CIDX_BANK                ; (banks 256 and up: cur_rbh)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, d
            and $3F
            or $40
            ld h, a
            ld l, e
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, l
            or h
            scf
            ret z
            dec hl
            and a
            ret

; ---- the frames of the step's requests made ready (spr_objs calls fc_get per request)
; fc_get: sprite DE (collection offset) -> A = its frame number (carry: not ready / not drawable)
fc_get:     ld a, 6
            ldh [rSVBK], a
            ld a, e                         ; the hint table (FCH: 64 entries by (E >> 1) ^ D): the
            rrca                            ;   entry last found for this sprite, if still it
            xor d
            and $3F
            add a, low(FCH)
            ld l, a
            ld h, high(FCH)
            ld [fc_hp], a
            ld a, [hl]                      ; (not there: the entries searched, then a new frame:
            cp FC_N                         ;   two sprites drawn each step whose hints collide
            jr nc, .scan                    ;   would otherwise load each other out every step)
            ld c, a
            call fc_ent
            ld a, [hl+]
            cp e
            jr nz, .scan
            ld a, [hl]
            cp d
            jr nz, .scan
.fnd:       ld a, FC_N
            sub c
            ld b, a
            jr .hit
.scan:      ld hl, FCK                      ; (the entries' keys: their sprites' low bytes)
            ld b, FC_N
.sl:        ld a, [hl+]
            cp e
            jr z, .sm
.sn:        dec b
            jr nz, .sl
            jp fc_new
.sm:        push hl                         ; (a key like it: the entry itself)
            ld a, l
            sub low(FCK) + 1
            ld c, a
            call fc_ent
            ld a, [hl+]
            cp e
            jr nz, .sx
            ld a, [hl]
            cp d
            jr z, .sf
.sx:        pop hl
            jr .sn
.sf:        pop af                          ; (found: the hint is it again)
            push hl
            ld a, [fc_hp]
            ld l, a
            ld h, high(FCH)
            ld [hl], c
            pop hl
            jr .fnd
.hit:       inc hl                          ; found: stamp, ready?
            inc hl
            ld a, [hl+]
            ld c, a
            ldh a, [fc_tick]
            ld [hl], a
            bit 7, c
            jr z, .nr
            ld a, FC_N
            sub b
            and a
            ret
.nr:        scf
            ret
; a new frame for sprite DE: its number, cells, upload
fc_new:     ld a, [upq_n]                   ; (the upload queue full: not now)
            cp UPQ_N
            ccf
            ret c
            push de
            call coll_find
            pop de
            ret c
            ld a, 6
            ldh [rSVBK], a
            ld a, l
            ld [fc_num], a
            ld a, h
            ld [fc_num + 1], a
            add hl, hl                      ; directory $5000 + 4 n: bank, address, count
            add hl, hl
            ld bc, $5000
            add hl, bc
            ld a, COLL_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            add a, COLL_BANK + 1
            ld [fc_sb], a
            ld a, [hl+]
            ld [fc_sa], a
            ld a, [hl+]
            ld [fc_sa + 1], a
            ld a, [hl]
            and a
            scf
            ret z                           ; (an empty sprite)
            ld [fc_cnt], a
            push de
            call fc_alloc                   ; -> A = first cell (carry: none)
            pop de
            ret c
            ld [fc_cell], a
            ld a, [upq_n]                   ; the upload queue full: not now
            cp UPQ_N
            ccf
            ret c
            call fc_slot                    ; a free FC entry (evicting the oldest) -> HL, A = number
            ret c
            push hl                         ; (the hint)
            ld b, a
            ld a, [fc_hp]
            ld l, a
            ld h, high(FCH)
            ld [hl], b
            pop hl
            ld a, b
            push af
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, [fc_cell]
            ld [hl+], a
            ld a, [fc_cnt]
            ld [hl+], a
            ldh a, [fc_tick]
            ld [hl+], a
            ld a, [fc_sb]
            ld [hl+], a
            ld a, [fc_sa]
            ld [hl+], a
            ld a, [fc_sa + 1]
            ld [hl], a
            pop af
            push af
            add a, low(FCK)                 ; (its key)
            ld l, a
            ld h, high(FCK)
            ld [hl], e
            pop af
            push af
            inc a                           ; the cells' owner
            ld b, a
            ld a, [fc_cell]
            ld l, a
            ld h, high(FC_OWN0)
            ld a, [fc_cnt]
            ld c, a
.o:         ld [hl], b
            inc l
            dec c
            jr nz, .o
            pop af                          ; the upload: tiles after the 2 x count bytes, aligned
            ld [fc_up], a
            ld a, [fc_cnt]
            add a, a
            ld c, a
            ld a, [fc_sa]
            add a, c
            ld l, a
            ld a, [fc_sa + 1]
            adc a, 0
            ld h, a
            ld a, l
            add a, 15
            ld l, a
            jr nc, .al
            inc h
.al:        ld a, l
            and $F0
            ld l, a
            ld a, [upq_n]
            ld c, a
            inc a
            ld [upq_n], a
            ld a, c
            add a, a                        ; 8 bytes an entry
            add a, a
            add a, a
            ld c, a
            ld b, high(UPQ)
            ld a, [fc_sb]
            ld [bc], a
            inc c
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            inc c
            ld a, [fc_cell]                 ; VRAM: cells < 64: bank 0 tile 2 c; else bank 1
            cp 64                           ;   tile 2 (c - 64) + 32
            jr nc, .b1
            add a, a
            ld h, 0
            jr .vt
.b1:        sub 64
            add a, a
            add a, 32
            ld h, 1
.vt:        ld l, a
            ld a, h
            ld [bc], a
            inc c
            ld a, l
            ld [bc], a
            inc c
            ld a, [fc_cnt]
            ld [bc], a
            inc c
            ld a, [fc_up]
            ld [bc], a
            scf                             ; (not ready this step)
            ret
; a run of fc_cnt free cells -> A (round robin over the two pools; carry: none)
fc_alloc:   ld a, 3
            ld [fc_try], a
.t:         ld a, [fc_rr]
            ld c, a
            ld a, [fc_cnt]
            add a, c                        ; crossing a pool's end (64 / 112): from its start
            ld b, a
            ld a, c
            cp 64
            jr nc, .p1
            ld a, b
            cp 65
            jr c, .chk
            ld c, 64
            jr .re
.p1:        ld a, b
            cp 113
            jr c, .chk
            ld c, 0
.re:        ld a, c
            ld [fc_rr], a
            ld a, [fc_cnt]
            add a, c
            ld b, a
.chk:       ld l, c                         ; any cell owned by a frame used this step or the last?
            ld h, high(FC_OWN0)
            ld a, [fc_cnt]
            ld e, a
.c:         ld a, [hl]
            and a
            jr z, .cn
            push hl
            dec a
            call fc_ent                     ; HL = its entry
            ld a, l
            add a, 4
            ld l, a
            ldh a, [fc_tick]
            sub [hl]
            pop hl
            cp 2
            jr c, .busy
.cn:        inc l
            dec e
            jr nz, .c
            ld l, c                         ; free: evict the owners
            ld a, [fc_cnt]
            ld e, a
.ev:        ld a, [hl]
            and a
            jr z, .en
            push hl
            push de
            call fc_drop                    ; (the frame forgotten, all its cells free)
            pop de
            pop hl
.en:        ld [hl], 0
            inc l
            dec e
            jr nz, .ev
            ld a, b
            ld [fc_rr], a
            ld a, c
            and a
            ret
.busy:      ld a, l                         ; past the busy cell
            inc a
            ld [fc_rr], a
            ld hl, fc_try
            dec [hl]
            jr nz, .t
            scf
            ret
; frame A - 1 forgotten: its entry cleared, its run of cells freed, its queued upload void
fc_drop:    push af
            dec a
            call fc_void
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl+], a
            ld e, [hl]                      ; (its cells: a run, as fc_slot frees them)
            inc hl
            ld a, [hl]
            and $7F
            ld d, a
            pop af
            push af
            add a, low(FCK) - 1
            ld l, a
            ld h, high(FCK)
            ld [hl], 0
            pop af
            ld l, e
            ld h, high(FC_OWN0)
            ld e, d
.d:         cp [hl]
            jr nz, .dn
            ld [hl], 0
.dn:        inc l
            dec e
            jr nz, .d
            ret
; the queued uploads of frame A made void (count 0: skipped); A, BC, DE kept
fc_void:    push af
            push bc
            ld c, a
            ld a, [upq_n]
            and a
            jr z, .x
            ld b, a
            ld hl, UPQ + 6
.l:         ld a, [hl]
            cp c
            jr nz, .n
            ld [hl], $FF
            dec hl
            ld [hl], 0
            inc hl
.n:         ld a, l
            add a, 8
            ld l, a
            dec b
            jr nz, .l
.x:         pop bc
            pop af
            ret
; FC entry A -> HL (8 A)
fc_ent:     add a, a
            add a, a
            ld l, a
            ld h, high(FC) >> 1
            add hl, hl
            ret
; a free FC entry (sprite 0, or the oldest unused for 2 steps, its cells freed) -> HL, A = its
; number (carry: none)
fc_slot:    push de                         ; (round robin from fc_rs: the first free one, or
            ld a, [fc_rs]                   ;   the first unused for 2 steps)
            ld b, a
            ld e, FC_N
.l:         inc b
            ld a, b
            cp FC_N
            jr c, .w
            ld b, 0
.w:         ld a, b
            call fc_ent
            ld a, [hl+]
            or [hl]
            jr z, .got
            inc hl
            inc hl
            inc hl
            ldh a, [fc_tick]
            sub [hl]
            cp 2
            jr nc, .old
            dec e
            jr nz, .l
            pop de
            scf
            ret
.old:       ld a, b
.ev:        ld b, a                         ; the oldest: its cells free, its upload void
            call fc_void
            ld a, b
            call fc_ent
            inc hl
            inc hl
            ld a, [hl+]
            ld e, a                         ; (cell)
            ld a, [hl]                      ; (count)
            and $7F
            ld c, a
            ld l, e
            ld h, high(FC_OWN0)
            ld a, b
            inc a
            ld e, a
.fr:        ld a, [hl]
            cp e
            jr nz, .fn
            ld [hl], 0
.fn:        inc l
            dec c
            jr nz, .fr
.got:       ld a, b
            ld [fc_rs], a
            call fc_ent
            xor a
            ld [hl+], a
            ld [hl-], a
            ld a, b
            pop de
            and a
            ret

; ---- in the V-Blank: the queued frame uploads (general DMA) while the V-Blank lasts
fc_upload:  ld a, [upq_n]
            and a
            ret z
            ld a, 6
            ldh [rSVBK], a
            ld hl, UPQ
.u:         ldh a, [rHDMA5]                 ; (an H-Blank copy still running: next V-Blank)
            bit 7, a
            jr z, .stop
            push hl                         ; (its copy over by line 152: cells / 4 lines, about)
            ld de, 5
            add hl, de
            ld a, [hl]
            pop hl
            srl a
            srl a
            ld e, a
            ldh a, [rLY]
            cp 144
            jr c, .stop
            add a, e
            cp 152
            jr nc, .stop
            ld a, [hl+]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA1], a
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]                     ; tile -> $8000 + 16 tile
            ld e, a
            swap a
            and $0F
            or $80
            ldh [rHDMA3], a
            ld a, e
            swap a
            and $F0
            ldh [rHDMA4], a
            ld a, [hl+]                     ; count cells x 32 bytes: 2 count - 1 blocks
            and a
            jr z, .void
            add a, a
            dec a
            ldh [rHDMA5], a
            call dma_wait
            ei
            ld a, [hl+]                     ; ready (frame number)
            inc hl                          ; (8 bytes an entry)
            push hl
            call fc_ent
            ld a, l
            add a, 3
            ld l, a
            set 7, [hl]
            pop hl
.vn:        ld a, [upq_n]
            dec a
            ld [upq_n], a
            jr nz, .u
            jr .stop
.void:      ei                              ; (a void one: skipped)
            inc hl
            inc hl
            jr .vn
.stop:      xor a
            ldh [rVBK], a
            ld a, [upq_n]                   ; (the rest moved to the front)
            and a
            jr z, .x
            ld a, l
            and $F8
            ld l, a
            ld de, UPQ
            ld a, [upq_n]
            add a, a
            add a, a
            add a, a
            ld b, a
.mv:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .mv
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; ---- the OAM after Sonic: each request's frame, if ready (DE = the next OAM entry)
spr_objs:   ld a, [sprq_n]
            ld hl, SPRQ
; the requests (so_n = A) at HL (one page) into OAM at DE
spr_q:      and a
            ret z
            ld [so_n], a
            ld a, l
            ld [so_qb], a
            ld a, h
            ld [so_qb + 1], a
            xor a
            ld [so_i], a
.r:         ld a, e
            cp 160
            ret nc
            push de                         ; (the OAM pointer)
            ld a, 4
            ldh [rSVBK], a
            ld a, [so_qb]
            ld l, a
            ld a, [so_qb + 1]
            ld h, a
            ld a, [so_i]
            add a, a
            add a, a
            add a, a
            add a, l
            ld l, a
            ld a, [hl+]                     ; the sprite
            ldh [s_spr], a
            ld a, [hl+]
            ldh [s_spr + 1], a
            ld a, [hl+]                     ; X -> BC, Y -> DE
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]                     ; flags: H (bit 7), V (bit 6)
            ldh [s_fl], a
            ld a, [hl]                      ; the palette; bits 3-7 the object (o_putspr, an_put); into bit 4
            and $0F                         ;   (unused on the Color) the object's parity: objs.s sp_ovf's units
            cp 8
            jr c, .pp
            add a, 8
.pp:        ldh [s_attr], a
            ld a, [so_mid]                  ; the picture between: the object's half move (+7D, +7E; obj.s
            and a                           ;   o_hd), or what stands still in the level
            jr z, .nm
            ld a, [hl]
            rrca
            rrca
            rrca
            and $1F
            cp NOBJ
            jr nc, .st
            ld l, $7D
            srl a
            jr nc, .ev
            ld l, $FD
.ev:        add a, high(OBJS)
            ld h, a
            ld a, [hl+]
            ldh [m_hx], a
            ld a, [hl]
            jr .sy
.st:        ld a, [hs_x]
            ldh [m_hx], a
            ld a, [hs_y]
.sy:        ldh [m_hy], a
.nm:
            ld hl, 64                       ; (more than 64 px off the screen: nothing to show, no
            add hl, bc                      ;   frame to load: X + 64 >= 160 + 128)
            ld a, h
            and a
            jr z, .xo
            dec a
            jr nz, .off
            ld a, l
            cp 32
            jr nc, .off
.xo:        ld hl, 64
            add hl, de
            ld a, h
            and a
            jr z, .yo
            dec a
            jr nz, .off
            ld a, l
            cp 16
            jr nc, .off
.yo:        ldh a, [s_fl]                   ; the cells' bases: Y + 16 + dy, or Y + 1 + ~dy (V);
            bit 6, a                        ;   X + 8 + dx, or X + 1 + ~dx (H)
            ld hl, 16
            ld a, 0
            jr z, .v
            ld l, 1
            dec a
.v:         ldh [s_ym], a
            add hl, de
            ld a, l
            ldh [s_yl], a
            ld a, h
            ldh [s_yh], a
            ldh a, [s_fl]
            bit 7, a
            ld hl, 8
            ld a, 0
            jr z, .hf
            ld l, 1
            dec a
.hf:        ldh [s_xm], a
            add hl, bc
            ld a, l
            ldh [s_xl], a
            ld a, h
            ldh [s_xh], a
            ldh a, [s_spr]
            ld e, a
            ldh a, [s_spr + 1]
            ld d, a
            call fc_get                     ; -> A frame (carry: not ready)
            jr c, .off
            call fc_ent                     ; (WRAM 6) the frame: cell, count, bank, address
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            and $7F
            ldh [s_cnt], a
            inc hl
            ld a, [hl+]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [s_attr]                 ; the attribute: palette, flips (H: bit 5, V: bit 6),
            ld b, a                         ;   VRAM bank
            ldh a, [s_fl]
            bit 7, a
            jr z, .a1
            set 5, b
.a1:        bit 6, a
            jr z, .a2
            set 6, b
.a2:
            ld a, c                         ; tile: cell < 64: 2 c (bank 0), else 2 (c - 64) + 32
            cp 64
            jr c, .t0
            sub 64 - 16
            set 3, b
.t0:        add a, a
            ldh [s_tile], a
            ld a, b
            ldh [s_attr], a
            ld a, 1
            ldh [rSVBK], a
            pop de
            ld a, e
            ldh [m_st], a
            ; the usual case: the bases in 0-191 (a cell's offset is -64 .. 63: 8 bits hold the place and
            ; the test below is exact), the tiles all in one VRAM bank, room in the OAM
            ldh a, [s_yh]                   ;   (V flips: the loop at .c)
            ld c, a
            ldh a, [s_xh]
            or c
            ld c, a
            ldh a, [s_ym]
            or c
            jr nz, .c
            ldh a, [s_yl]
            cp 192
            jr nc, .c
            ldh a, [s_xl]
            cp 192
            jr nc, .c
            ldh a, [s_cnt]
            add a, a
            ld c, a
            ldh a, [s_tile]
            add a, c
            cp 129
            jr nc, .c
            ld a, c
            add a, a
            add a, e
            jr c, .c
            cp 161
            jr nc, .c
            ldh a, [s_cnt]
            ld b, a
            ldh a, [s_tile]
            ld c, a
            ldh a, [s_xm]
            and a
            jr z, .k
            ldh a, [s_xl]                   ; (H: base + ~dx = base - 1 - dx)
            dec a
            ldh [s_xl], a
.g:         ldh a, [s_yl]
            add a, [hl]
            inc hl
            ld [de], a
            dec a
            cp 159
            jr nc, .g1
            ldh a, [s_xl]
            sub [hl]
            inc hl
            dec a
            cp 167
            jr nc, .g2
            inc a
            inc e
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            ldh a, [s_attr]
            ld [de], a
            inc e
.g2:        inc c
            inc c
            dec b
            jr nz, .g
            jr .nx2
.g1:        inc hl
            jr .g2
.k:         ldh a, [s_yl]
            add a, [hl]
            inc hl
            ld [de], a
            dec a
            cp 159
            jr nc, .k1
            ldh a, [s_xl]
            add a, [hl]
            inc hl
            dec a
            cp 167
            jr nc, .k2
            inc a
            inc e
            ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            ldh a, [s_attr]
            ld [de], a
            inc e
.k2:        inc c
            inc c
            dec b
            jr nz, .k
            jr .nx2
.k1:        inc hl
            jr .k2
.c:         ld a, e
            cp 160
            jr nc, .nx2
            ldh a, [s_ym]                   ; y = base + (dy ^ mask): 1-159
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_yl]
            add a, c
            ld b, a
            ldh a, [s_yh]
            adc a, 0
            bit 7, c
            jr z, .y1
            dec a
.y1:        jr nz, .sk1
            ld a, b
            dec a
            cp 159
            jr nc, .sk1
            ld a, b
            ld [de], a
            ldh a, [s_xm]                   ; x = base + (dx ^ mask): 1-167
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_xl]
            add a, c
            ld b, a
            ldh a, [s_xh]
            adc a, 0
            bit 7, c
            jr z, .x1
            dec a
.x1:        jr nz, .sk
            ld a, b
            dec a
            cp 167
            jr nc, .sk
            inc e
            ld a, b
            ld [de], a
            inc e
            ldh a, [s_tile]
            ld [de], a
            inc e
            ldh a, [s_attr]
            ld [de], a
            inc e
            jr .sk
.sk1:       inc hl
.sk:        ldh a, [s_tile]                 ; the next cell (cell 64: VRAM bank 1, tile 32)
            add a, 2
            cp 128
            jr nz, .t
            ldh a, [s_attr]
            set 3, a
            ldh [s_attr], a
            ld a, 32
.t:         ldh [s_tile], a
            ldh a, [s_cnt]
            dec a
            ldh [s_cnt], a
            jp nz, .c
.nx2:       ld a, [so_mid]
            and a
            call nz, mid_seg
            jr .nx
.off:       ld a, 1
            ldh [rSVBK], a
            pop de
.nx:        ld hl, so_i
            inc [hl]
            ld a, [so_n]
            cp [hl]
            jr nz, .r
            ret

; (for the objects' bank, objs.s hud_go: its bank mapped again after)
fc_get_r:   call fc_get
            jp rbank
spr_q_r:    call spr_q
            jp rbank

ospr_end:

section wram, $C6C8
so_n:       ds 1
so_i:       ds 1
so_qb:      ds 2
fc_num:     ds 2
fc_hp:      ds 1
fc_sb:      ds 1
fc_sa:      ds 2
fc_cnt:     ds 1
fc_cell:    ds 1
fc_up:      ds 1
fc_rr:      ds 1
fc_try:     ds 1
fc_old:     ds 1
fc_oage:    ds 1
fc_rs:      ds 1
upq_n:      ds 1

section wram, $C1C0
hud_fn:     ds HUD_N
hud_pd:     ds HUD_N
hud_off:    ds HUD_N
hud_len:    ds HUD_N
hud_i:      ds 1
hud_j:      ds 1
hud_on:     ds 1
hud_qn:     ds 1

section hram, $FFED
fc_tick:    ds 1

section hram, $FFF0
s_spr:      ds 2
s_fl:       ds 1
s_attr:     ds 1
s_ym:       ds 1
s_yl:       ds 1
s_yh:       ds 1
s_xm:       ds 1
s_xl:       ds 1
s_xh:       ds 1
s_tile:     ds 1
s_cnt:      ds 1
