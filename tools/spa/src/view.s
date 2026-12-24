section bank 0, game_end
; ---- the level on screen: one background merged from the NGPC's two planes (tools/spa/convert.py),
; a tile cache of 512 VRAM slots (VRAM banks 0 and 1, tiles $8800-$97FF: LCDC bit 4 off), filled
; as the camera scrolls. A drawn region of 21 x 19 cells covers the screen at any offset; columns
; and rows entering it get their cells (a cell's slot, its tile uploaded by DMA from ROM the first
; time), those leaving it release theirs (a slot with no cell on screen can be reused).
;
; Level data (build.py): header bank LVL_BANK $4000: size_x, size_y, cells, merged blocks; $4008 the
; merged blocks' first bank, $4009 the cells' first bank; $4010 palettes; $4100 cell attributes;
; $4E00 the grid rows (bank, address).

; WRAM 1 $D000: per cell (2048) its slot: low byte, then its map attribute (palette, bit 3 the
; slot's bit 8 = VRAM bank) bit 7 = BG priority) with bit 6 set while it has a slot
CELL_SLOT  = $D000
; WRAM 2: per slot its cell + 1 (2 bytes, $D000), its count of map cells (1 byte, $D400); the map's
; slots are the mirror's (MAPT the slot's low byte; MAPA bit 3 its bit 8, bit 4: counted)
SLOT_CELL  = $D000
; The BG map has a mirror in WRAM 0 (tiles MAPT, attributes MAPA), written by the frame; when it
; changed it is copied to VRAM by H-Blank DMA during the next frame (tiles from line 0, attributes
; from line 72: map_copy, stat_isr). The cells that change are always in the region's margin, 2 cells
; past the screen on every side, so the copy never shows a half-made picture.
; The queue of tile uploads (WRAM 3): a ring of 128 slot (2), bank, address (2) in 8 bytes, written
; by the frame, read in the V-Blank as far as the V-Blank lasts (the rest in the next one).
TILEQ      = $D000          ; (WRAM 3) the tile uploads: 255 x 8 bytes (slot, ROM bank, address)
IDBUF      = $C500          ; a line of cell ids (up to 32)

; the 8 BG palettes from the level header
bg_pals:    ld a, $80
            ldh [rBCPS], a
            ld hl, $4010
            ld b, 64
.p:         ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .p
            ret

; ncam_y (height - 152 - cam_y) -> HL
cam_ny:     ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, [lv_h]
            sub 152
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ret
; [de] = min([de], hl)
add16:      ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ret
sub16:      ld a, [hl]
            sub c
            ld [hl+], a
            ld a, [hl]
            sbc b
            ld [hl], a
            ret

; carry: the step would not end in time with the region's lines still to draw (C: this direction's, signed; B: the
; other direction's still to come): in its second frame, the line now + SC_LN a line to draw + SC_RES for what
; follows (the sprites) past line 144 (in its first frame: past 298 lines from its start); or later still. The
; drawn region may then lag SC_DEF line behind the camera. Not more: the map shows a frame or two after it is
; drawn (map_copy, and after its tiles), and the camera moves up to two cells a step; the margin is RM cells.
; C kept
sc_late:    ldh a, [vbl_last]
            ld l, a
            ldh a, [vbl_cnt]
            sub l
            cp 2
            ccf
            ret c
            dec a
            jr nz, .f1
            ldh a, [rLY]
            cp 144
            jr nc, .e                       ; (its V-Blank: early in the frame)
            ld l, a
            call sc_res
            add a, l
            ld l, a
            ld a, c
            bit 7, a
            jr z, .p
            cpl
            inc a
.p:         add a, b
            ld b, a                         ; (B = the lines to draw: 1 or more)
            ld a, l
.l:         add a, SC_LN
            ret c
            dec b
            jr nz, .l
            cp 145
            ccf
            ret
.e:         and a
            ret
.f1:        ldh a, [rLY]                    ; the first frame: the line now + 154 (to the second) as above,
            cp 144                          ;   against 298 (its V-Blank at the start: early)
            jr nc, .e
            sub 298 - 255
            jr c, .e
            ld l, a
            ld a, c
            bit 7, a
            jr z, .fp
            cpl
            inc a
.fp:        add a, b
            ld b, a
            call sc_res
.fl:        add a, SC_LN
            ret c
            dec b
            jr nz, .fl
            add a, l
            ret
; the lines kept for what follows the region's in the step: the sprites, and the boss's map (main.s bo_step)
sc_res:     ld a, [pre_f]                   ; (drawn ahead in the spare time, tails.s sc_ahd: nothing follows)
            and a
            ret nz
            ldh a, [bo_v]
            rra
            ld a, SC_RES
            ret nc
            ld a, SC_RES + SC_BO
            ret
; the rows still to draw (|cy - dr0|, the low byte: few) -> B (C kept)
sc_rows:    ld a, [cy]
            ld hl, dr0
            sub [hl]
            bit 7, a
            jr z, .p
            cpl
            inc a
.p:         ld b, a
            ret
set_scroll: ld a, [cam_x]
            ldh [rSCX], a
            ld a, [cam_y]
            ldh [rSCY], a
            ret

; ---- the drawn region: columns dc0 .. dc0 + RW - 1, rows dr0 .. dr0 + RH - 1 (cell coordinates)
; the camera's cell position - RM -> cx, cy (16 bits each)
cam_cells:  ld a, [cam_x]
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld de, -RM
            add hl, de
            ld a, l
            ld [cx], a
            ld a, h
            ld [cx + 1], a
            ld a, [cam_y]
            ld l, a
            ld a, [cam_y + 1]
            ld h, a
            srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld de, -RM
            add hl, de
            ld a, l
            ld [cy], a
            ld a, h
            ld [cy + 1], a
            ret

; every cell without a slot; each cell's map attribute (palette) from the level header (LCD off)
cells_init: xor a                           ; (no released line pending)
            ld [oq_n], a
            dec a                           ; (no block looked up: row $FF)
            ld [bp_r], a
            ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld hl, $4100
            ld de, CELL_SLOT
            ld bc, 2048
.c:         xor a
            ld [de], a
            inc de
            ld a, [hl+]
            and $97
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .c
            ret

; the whole region at the camera (the first screen)
draw_all:   call cam_cells
            ld a, [cx]
            ld [dc0], a
            ld a, [cx + 1]
            ld [dc0 + 1], a
            ld a, [cy]
            ld [dr0], a
            ld a, [cy + 1]
            ld [dr0 + 1], a
            ld a, RH
            ld [vk], a
            ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
.r:         call put_rowr
            call fl_rows
            ld hl, vy
            call inc16
            ld hl, vk
            dec [hl]
            jr nz, .r
            ret

; after a row of draw_all: with the display off, the tiles at once (the map once, at the end: game.s
; lv_flush); with it on, the queue kept short: emptied in the V-Blanks once it holds 128 (game.s lv_flush
; does the rest and the map)
fl_rows:    ldh a, [rLCDC]
            bit 7, a
            jp z, fl_tiles
.w:         ld a, [tq_n]
            cp 128
            ret c
            call lv_vbl
            call flush
            jr .w

; columns / rows entering and leaving as the camera moves (one cell a step, both ways)
scroll_cells:
            ld a, [cur_level]               ; (Chaotic Space's map is whole: chaos.s cs_draw)
            cp 13 - LVL_BASE
            ret z
            call cam_cells
.x:         ld a, [cx]                      ; cx - dc0 (16 bits, signed: cx is -2 at the left
            ld hl, dc0                      ;   edge): < 0 left, > 0 right
            sub [hl]
            ld c, a
            ld a, [cx + 1]
            inc hl
            sbc [hl]
            bit 7, a
            jr nz, .left
            or c
            jr z, .y
            call sc_rows
            call sc_late                    ; (a long step: a column may wait for the next)
            jr nc, .rgo
            ld a, c
            cp SC_DEF + 1
            jr c, .y
.rgo:       ld a, [dc0]                     ; right: column dc0 leaves, dc0 + RW enters
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            call col_defer
            ld hl, dc0
            call inc16
            ld a, [dc0]
            add a, RW - 1
            ld [vx], a
            ld a, [dc0 + 1]
            adc a, 0
            ld [vx + 1], a
            call put_col
            jr .x
.left:      call sc_rows
            call sc_late
            jr nc, .lgo
            ld a, c
            cp 256 - SC_DEF
            jr nc, .y
.lgo:       ld a, [dc0]                     ; left: column dc0 + RW - 1 leaves, dc0 - 1 enters
            add a, RW - 1
            ld [vx], a
            ld a, [dc0 + 1]
            adc a, 0
            ld [vx + 1], a
            call col_defer
            ld hl, dc0
            call dec16
            ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            call put_col
            jr .x
.y:         ld a, [cy]                      ; (signed, as X)
            ld hl, dr0
            sub [hl]
            ld c, a
            ld a, [cy + 1]
            inc hl
            sbc [hl]
            bit 7, a
            jr nz, .up
            or c
            ret z
            ld b, 0
            call sc_late                    ; (a long step: a row may wait for the next)
            jr nc, .dgo
            ld a, c
            cp SC_DEF + 1
            ret c
.dgo:       ld a, [dr0]                     ; down: row dr0 leaves, dr0 + RH enters
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call row_defer
            ld hl, dr0
            call inc16
            ld a, [dr0]
            add a, RH - 1
            ld [vy], a
            ld a, [dr0 + 1]
            adc a, 0
            ld [vy + 1], a
            call put_rowr
            jr .y
.up:        ld b, 0
            call sc_late
            jr nc, .ugo
            ld a, c
            cp 256 - SC_DEF
            ret nc
.ugo:       ld a, [dr0]                     ; up: row dr0 + RH - 1 leaves, dr0 - 1 enters
            add a, RH - 1
            ld [vy], a
            ld a, [dr0 + 1]
            adc a, 0
            ld [vy + 1], a
            call row_defer
            ld hl, dr0
            call dec16
            ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call put_rowr
            jr .y

inc16:      inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret
dec16:      ld a, [hl]
            sub 1
            ld [hl+], a
            ret nc
            dec [hl]
            ret

; ---- a line of the region: a column (vx; rows dr0 ..) or a row (vy; columns dc0 ..)
; the map offset of cell (vx, vy): (vy & 31) * 32 + (vx & 31) -> HL (0-1023)
map_ofs:    ld a, [vy]
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [vx]
            and 31
            or l
            ld l, a
            ret

; ---- lines leaving the region: their slots' counts go down later (oq: up to OQ_N lines: step 32 / 1,
; vx, vy), in a step's spare time (oq_idle, from wait_vbl), or at once before the same map line is
; drawn again (oq_conf: a turn back; or 5 lines on). The map mirror keeps their cells until then.
OQ_N       = 4
col_defer:  ld a, [dr0]                     ; (column vx, rows from dr0)
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            ld c, 32
            jr oq_push
row_defer:  ld a, [dc0]                     ; (row vy, columns from dc0)
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld c, 1
oq_push:    ld a, [oq_n]
            cp OQ_N
            jr c, .r
            push bc
            call oq_save
            call oq_one                     ; (full: the oldest now)
            call oq_rest
            pop bc
.r:         ld a, [oq_n]
            ld l, a
            add a, a
            add a, a
            add a, l
            add a, low(oq)
            ld l, a
            ld a, 0
            adc a, high(oq)
            ld h, a
            ld a, c
            ld [hl+], a
            ld a, [vx]
            ld [hl+], a
            ld a, [vx + 1]
            ld [hl+], a
            ld a, [vy]
            ld [hl+], a
            ld a, [vy + 1]
            ld [hl], a
            ld hl, oq_n
            inc [hl]
            ret
; the oldest pending line released (vx, vy clobbered)
oq_one:     ld hl, oq
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld [vx], a
            ld a, [hl+]
            ld [vx + 1], a
            ld a, [hl+]
            ld [vy], a
            ld a, [hl+]
            ld [vy + 1], a
            ld de, oq                       ; (the rest moves up)
            ld b, 5 * (OQ_N - 1)
.m:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .m
            ld hl, oq_n
            dec [hl]
            ld a, c
            jp line_out
oq_save:    ld a, [vx]
            ld [oq_sv], a
            ld a, [vx + 1]
            ld [oq_sv + 1], a
            ld a, [vy]
            ld [oq_sv + 2], a
            ld a, [vy + 1]
            ld [oq_sv + 3], a
            ret
oq_rest:    ld a, [oq_sv]
            ld [vx], a
            ld a, [oq_sv + 1]
            ld [vx + 1], a
            ld a, [oq_sv + 2]
            ld [vy], a
            ld a, [oq_sv + 3]
            ld [vy + 1], a
            ret
; before drawing a line (C = 32: column vx, 1: row vy): pending lines of the same direction on the
; same map line (& 31) released first, with all older ones
oq_conf:    ld a, [oq_n]
            and a
            ret z
            ld b, a
            ld hl, oq
            ld e, 0                         ; E = how many to release (up to the last match)
            ld d, 0
.l:         inc d
            ld a, [hl+]
            cp c
            jr nz, .n
            ld a, c
            cp 1
            jr z, .row
            ld a, [vx]
            xor [hl]
            jr .t
.row:       inc hl
            inc hl
            ld a, [vy]
            xor [hl]
            dec hl
            dec hl
.t:         and 31
            jr nz, .n
            ld e, d
.n:         inc hl
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .l
            ld a, e
            and a
            ret z
            call oq_save
.r:         push de
            call oq_one
            pop de
            dec e
            jr nz, .r
            jp oq_rest
; all pending lines now (test builds: ref_chk)
oq_flush:   ld a, [oq_n]
            and a
            ret z
            call oq_one
            jr oq_flush
; spare time at the step's end (wait_vbl): pending lines while the step is early (its first frame, or
; its second before line 96)
oq_idle:    ld a, [oq_n]
            and a
            ret z
            ldh a, [rSVBK]                  ; (the WRAM bank kept: line_out leaves bank 1)
            push af
            call .l
            pop af
            ldh [rSVBK], a
            ret
.l:         ld a, [oq_n]
            and a
            ret z
            ldh a, [vbl_last]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            jr z, .go
            dec a
            ret nz
            ldh a, [rLY]
            cp 96
            ret nc
.go:        call oq_one
            jr .l

; column vx released: rows dr0 .. dr0 + RH - 1
col_out:    ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            ld a, 32
            jr line_out
; row vy released: columns dc0 .. dc0 + RW - 1
row_out:    ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld a, 1
; the line's map cells from (vx, vy), A = 32 (down) or 1 (right): each slot's count down
line_out:   ld b, RH
            cp 1
            jr nz, line_out_n
            ld b, RW
; (A = the step, B = the count)
line_out_n: ld c, a                          ; (column: + 32 wrapping in the 1 KB; row: + 1 in the
            call map_ofs                    ;   row's 32)
            ld a, h
            add a, high(MAPA)
            ld h, a                         ; HL = the mirror's attribute (bit 4: counted, bit 3:
            ld a, 2                         ;   slot bit 8; the tile byte at - $400: slot low)
            ldh [rSVBK], a
            ld a, c
            cp 1
            jr z, .r
.c:         ld a, [hl]
            bit 4, a
            jr z, .cx
            res 2, h
            ld e, [hl]
            set 2, h
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld d, a
            ld a, [de]
            inc a                           ; (255: stuck, see line_put)
            jr z, .cx
            dec a
            dec a
            ld [de], a
.cx:        ld a, l
            add a, 32
            ld l, a
            jr nc, .cn
            inc h
            ld a, h
            and $03
            or high(MAPA)
            ld h, a
.cn:        dec b
            jr nz, .c
            jr .x
.r:         ld a, [hl]
            bit 4, a
            jr z, .rx
            res 2, h
            ld e, [hl]
            set 2, h
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld d, a
            ld a, [de]
            inc a                           ; (255: stuck, see line_put)
            jr z, .rx
            dec a
            dec a
            ld [de], a
.rx:        ld a, l
            and $E0
            ld c, a
            ld a, l
            inc a
            and $1F
            or c
            ld l, a
            dec b
            jr nz, .r
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; column vx placed: rows dr0 .. dr0 + RH - 1
put_col:    call .go
            ret nc                          ; (carry: a slot taken twice, line_put: the line once again)
            ld a, 32
            ld b, RH
            call line_out_n
.go:        ld c, 32
            call oq_conf
            ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call fetch_col
            ld a, 32
            ld b, RH
            jr line_put
; row vy placed: columns dc0 .. dc0 + RW - 1
put_rowr:   call .go
            ret nc
            ld a, 1
            ld b, RW
            call line_out_n
.go:        ld c, 1
            call oq_conf
            ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            call fetch_row
            ld a, 1
            ld b, RW

; the line's cells (IDBUF, $FFFF: none) on the map from (vx, vy), A = 32 (down) or 1 (right), B
; cells: first (WRAM 1) each cell's slot into IDBUF (a new one: its tile queued; slot low, attribute
; | in use; none: 0, 0), then (WRAM 2) the slots' counts up, the map's slots and the map mirror
; Carry: a cell found its old slot with no map cell on it, and a new cell later in the line took that very slot (few
; are free in a big boss's arena): the caller releases the line and puts it again
line_put:   ldh [t_step], a
            ld a, [slot_rr]
            ldh [lp_rr], a
            ld a, [slot_rr + 1]
            ldh [lp_rr + 1], a
            xor a
            ldh [lp_bad], a
            ld a, b
            add a, a
            ldh [t_end], a                  ; (IDBUF is page-aligned: the line's end)
            ld de, IDBUF
.a:         ld a, [de]                      ; the cell
            add a, a
            ld l, a
            inc e
            ld a, [de]
            adc a, a
            jr c, .an                       ; ($FFFF)
            add a, high(CELL_SLOT)          ; CELL_SLOT (WRAM 1, page-aligned): slot low, attribute | in use
            ld h, a                         ;   (bit 4: a ring's or a wall's cell)
            ld c, [hl]
            inc l
            ld b, [hl]
            bit 4, b
            jr nz, .ring
            bit 6, b
            jr z, .new
.ak:        ld a, b
            ld [de], a
            dec e
            ld a, c
            ld [de], a
            inc e
.aw:        inc e
            ldh a, [t_end]
            cp e
            jr nz, .a
            jr .map
.an:        xor a
            ld [de], a
            dec e
            ld [de], a
            inc e
            jr .aw
.new:       ld a, $FF                       ; no slot yet (not a ring: t_rk none): DE = the cell, HL = its
            ldh [t_rk], a                   ;   CELL_SLOT + 1
            push de
            ld a, [de]
            ld b, a
            dec e
            ld a, [de]
            ld e, a
            ld d, b
.rnew:      call slot_new
            pop de
            set 5, b                        ; (lp_z: not an old one)
            jr .ak
.ring:      ld a, e                         ; (the cell's number along the line, for its level position)
            srl a
            ldh [t_c2], a
            push de
            ld a, [de]
            ld b, a
            dec e
            ld a, [de]
            ld e, a
            ld d, b
            call .pos
            call ring_sub                   ; (a ring: collected -> its variant; t_rk)
            ld h, d
            ld l, e
            add hl, hl
            ld bc, CELL_SLOT
            add hl, bc
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            bit 6, b                        ; (a ring with a slot: its frame up to date)
            jr z, .rnew
            ldh a, [t_rk]
            cp 184
            call c, ring_fresh
            pop de
            jr .ak
.map:       call map_ofs                    ; then the map (WRAM 2: SLOT_REF; the mirror MAPT + ofs, its
            ld a, h                         ;   attributes at + $400: bit 4 = counted, for line_out)
            add a, high(MAPT)
            ld d, a
            ld e, l
            ld a, 2
            ldh [rSVBK], a
            ld hl, IDBUF
            ldh a, [t_step]
            dec a
            jr z, .br
.bc:        ld a, [hl+]                     ; a column: slot low, attribute | in use
            ld c, a
            ld a, [hl+]
            bit 6, a
            jr z, .bcn                      ; (none: the mirror keeps its tile, not counted)
            ld b, a
            ld a, c
            ld [de], a
            set 2, d
            ld a, b
            and $8F
            or $10
            ld [de], a
            ld a, b                         ; the slot's count up (SLOT_REF + slot)
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld b, a
            ld a, [bc]
            inc a                           ; (255 sticks: a cell on 255+ map places keeps its slot;
            jr z, .bco                      ;   8 bits would wrap and free it while in use)
            ld [bc], a
            dec a
            call z, lp_z
.bco:       ld a, e                         ; (down: + 32, wrapping in the 1024)
            add a, 32
            ld e, a
            jr nc, .cd
            ld a, d
            inc a
            and 3
            or high(MAPT)
            ld d, a
            jr .ce
.cd:        res 2, d
.ce:        ldh a, [t_end]
            cp l
            jr nz, .bc
            jr .bx
.bcn:       set 2, d
            ld a, [de]
            res 4, a
            ld [de], a
            jr .bco
.br:        ld a, [hl+]                     ; a row
            ld c, a
            ld a, [hl+]
            bit 6, a
            jr z, .brn
            ld b, a
            ld a, c
            ld [de], a
            set 2, d
            ld a, b
            and $8F
            or $10
            ld [de], a
            ld a, b
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld b, a
            ld a, [bc]
            inc a
            jr z, .bro
            ld [bc], a
            dec a
            call z, lp_z
.bro:       res 2, d                        ; (right: + 1 in the row of 32)
            ld a, e
            inc a
            xor e
            and $1F
            xor e
            ld e, a
            ldh a, [t_end]
            cp l
            jr nz, .br
.bx:        ld a, 1
            ldh [rSVBK], a
            ld [map_dirty], a
            ldh a, [lp_bad]
            add a, $FF
            ret
.brn:       set 2, d
            ld a, [de]
            res 4, a
            ld [de], a
            jr .bro
; the cell's level position: (vx, vy) + the cells done along the line -> t_wx, t_wy (BC, DE, HL kept)
.pos:       push hl
            ldh a, [t_c2]                   ; (the cells done)
            ld l, a
            ld h, 0
            ld a, [vx]
            ldh [t_wx], a
            ld a, [vx + 1]
            ldh [t_wx + 1], a
            ld a, [vy]
            ldh [t_wy], a
            ld a, [vy + 1]
            ldh [t_wy + 1], a
            ldh a, [t_step]
            cp 1
            ld a, l
            jr z, .px
            ldh a, [t_wy]
            add a, l
            ldh [t_wy], a
            jr nc, .pd
            ldh a, [t_wy + 1]
            inc a
            ldh [t_wy + 1], a
            jr .pd
.px:        ldh a, [t_wx]
            add a, l
            ldh [t_wx], a
            jr nc, .pd
            ldh a, [t_wx + 1]
            inc a
            ldh [t_wx + 1], a
.pd:        pop hl
            ret

; (line_put) slot BC - SLOT_REF had no map cell: an old one (IDBUF's bit 5 clear, before HL) among those this line took
; (after lp_rr to slot_rr) is another cell's now: lp_bad. BC changed
lp_z:       dec l
            ld a, [hl]
            inc l                           ; (its Z is not the bit's)
            bit 5, a
            ret nz
            push hl
            push de
            ld hl, lp_rr
            ld a, [hl+]
            ld d, [hl]
            ld e, a                         ; DE = the last one before
            ld a, [slot_rr]                 ; HL = how many were passed
            sub e
            ld l, a
            ld a, [slot_rr + 1]
            sbc d
            and 1
            ld h, a
            ld a, c                         ; BC = this one's place after it - 1
            scf
            sbc e
            ld c, a
            ld a, b
            sbc d
            and 1
            cp h
            jr nz, .c
            ld a, c
            cp l
.c:         jr nc, .n
            ld a, 1
            ldh [lp_bad], a
.n:         pop de
            pop hl
            ret

; a slot for cell DE (HL = its CELL_SLOT + 1, WRAM 1): the next one round the 512 with no map cell;
; its old cell forgets it; the tile queued. Out: BC = slot low, attribute | in use (bit 6)
slot_new:   push hl
            ld a, 2
            ldh [rSVBK], a
            ld a, [slot_rr]
            ld l, a
            ld a, [slot_rr + 1]
            ld h, a
            push de
            ld de, 512                      ; (none free in 512: the next one all the same,
.f:         inc hl                          ;   never a hang; slot_rr: the last one taken)
            res 1, h
            dec de
            ld a, d
            or e
            jr z, .g
            ld a, h
            add a, high(SLOT_REF)
            ld b, a
            ld c, l
            ld a, [bc]
            and a
            jr nz, .f
.g:         pop de
            ld a, l
            ld [slot_rr], a
            ld a, h
            ld [slot_rr + 1], a
            push hl                         ; (the slot)
            add hl, hl                      ; its old cell (SLOT_CELL: cell + 1)
            ld bc, SLOT_CELL
            add hl, bc
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            ld b, a
            ld a, e                         ; now this cell
            add a, 1
            dec hl
            ld [hl+], a
            ld a, d
            adc a, 0
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            ld a, b
            or c
            jr z, .new
            dec bc                          ; the old cell: no slot (its attribute kept)
            ld h, b
            ld l, c
            add hl, hl
            push de
            ld d, b
            ld e, c
            ld bc, CELL_SLOT + 1
            add hl, bc
            res 6, [hl]
            bit 4, [hl]                     ; (a ring cell: off the animation list)
            call nz, ring_evict
            pop de
.new:       pop bc                          ; BC = slot
            pop hl                          ; this cell: slot low; attribute | bank << 3 | in use
            ld a, [hl]
            and $97
            bit 0, b
            jr z, .b0
            or 8
.b0:        or $40
            ld [hl-], a
            ld [hl], c
            push af
            push bc
            call ring_slot                  ; a ring: its current frame (A, DE)
            jr nc, .q
            ld a, d                         ; the cell: cell bank + cell >> 10,
            srl a                           ;   $4000 + 16 (cell & 1023)
            srl a
            ld b, a
            ld a, [cl_bank]
            add a, b
            push af
            ld a, d
            and 3
            ld d, a
            ld a, e
            sla a
            rl d
            sla a
            rl d
            sla a
            rl d
            sla a
            rl d
            ld e, a
            ld a, d
            add a, $40
            ld d, a
            pop af
.q:         pop bc
            push bc
            call tq_add
            pop bc
            pop af
            ld b, a
            ret

; a tile upload queued: slot BC, ROM bank A, address DE (TILEQ, WRAM 3: 255 entries of 8 bytes). The
; queue is emptied in the step's V-Blank (flush), in the V-Blank in the middle of the step (main.s
; vbl_isr) and in the H-Blanks of the lines the frame wait has free (idle_up). A full queue is emptied
; first: no upload is ever dropped. Leaves WRAM 1.
tq_add:     push hl
            push af
.chk:       ld a, [tq_n]
            inc a
            jr nz, .ok
            call tq_drain
            jr .chk
.ok:        ld a, 3
            ldh [rSVBK], a
            ld a, [tq_w]
            ld l, a
            inc a
            ld [tq_w], a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, high(TILEQ)
            ld h, a
            ld [hl], c
            inc l
            ld [hl], b
            inc l
            pop af
            ld [hl+], a
            ld [hl], e
            inc l
            ld [hl], d
            ld hl, tq_n                     ; (complete before it counts: one instruction)
            inc [hl]
            ld a, 1
            ldh [rSVBK], a
            pop hl
            ret
; the queue full: emptied now with the LCD off, else in the next V-Blank (the step is late)
tq_drain:   push bc
            push de
            ldh a, [rLCDC]
            bit 7, a
            jr z, .off
            ldh a, [vbl_cnt]
            ld b, a
            call wait_chg
            ld hl, tq_late
            inc [hl]
            call hd_pause
            call flush
            call hd_resume
            jr .x
.off:       call flush_all
.x:         pop de
            pop bc
            ret
; the next queued tile's DMA registers set (WRAM 3): VRAM bank, ROM bank, source, destination
tq_prep:    ld a, [tq_r]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, high(TILEQ)
            ld h, a
            ld a, [hl+]                     ; slot -> VRAM bank, address ($9000 + 16 t for t < 128,
            ld e, a                         ;   $8800 + 16 (t - 128) above)
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl]
            ldh [rHDMA1], a
            ld a, e
            swap a
            ld d, a
            and $F0
            ldh [rHDMA4], a
            ld a, d                         ; (bits 12-4 of the address: t >> 4, + $10 below 128)
            and $0F
            bit 7, e
            jr nz, .hi
            or $10
.hi:        ldh [rHDMA3], a
            ret
; the tile set up by tq_prep: its general DMA, the queue on (one instruction each: safe from the
; interrupts' uploads)
tq_go:      xor a
            ldh [rHDMA5], a
            call dma_wait
            ld hl, tq_r
            inc [hl]
            ld hl, tq_n
            dec [hl]
            ret
; the frame wait's free lines: queued tiles, one in each H-Blank (set up before it, the DMA started
; as it begins), while no H-Blank copy runs, before line 142 and away from the line interrupts
idle_up:    ld a, [tq_n]
            and a
            ret z
            ld a, 3
            ldh [rSVBK], a
.l:         ld a, [tq_n]
            and a
            jr z, .x
            ldh a, [rHDMA5]
            bit 7, a
            jr z, .x
            ldh a, [rLY]
            cp 141
            jr nc, .x
            ld b, a                         ; (not within 2 lines before the next line interrupt:
            ldh a, [rLYC]                   ;   HUD_TOP, 72, HUD_BOT, the results' colour lines)
            sub b
            cp 3
            jr c, .l
            di
            call tq_prep
.m3:        ldh a, [rSTAT]                  ; (drawing, then the H-Blank's start)
            and 3
            cp 3
            jr nz, .m3
.m0:        ldh a, [rSTAT]
            and 3
            jr nz, .m0
            call tq_go
            ei
            jr .l
.x:         xor a
            ldh [rVBK], a
            ldh a, [cur_rb]
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [rSVBK], a
            ret

; ---- the cells of a line into IDBUF ($FFFF outside the level). The level's grid: one word per block of 4 x 4
; cells (its row's bank and address at $4E00 + 3 row in the level's bank); a block: 32 bytes (bank mb_bank + id >> 9,
; $4000 + 32 (id & 511)), its cells by row, 2 bytes each
; column vx from row vy, RH cells
fetch_col:  ld hl, IDBUF
            ld a, RH
            ldh [t_n], a
            ld a, [vx]                      ; the block column, the cell column in it
            ld e, a
            and 3
            add a, a
            ldh [t_cc], a
            ld a, [vx + 1]
            ld d, a
            sra d
            rr e
            sra d
            rr e
            ld a, e
            ldh [t_bx], a
            ld a, d
            ldh [t_bx + 1], a
            bit 7, d                        ; (left of the level, or past its width: none)
            jr nz, .alln
            ld a, [lv_sx]
            ld c, a
            ld a, [lv_sx + 1]
            ld b, a
            ld a, e
            sub c
            ld a, d
            sbc b
            jr nc, .alln
            ld a, [vy]
            ld c, a
            ld a, [vy + 1]
            ld b, a                         ; BC = the row (16 bits)
.blk:       ld a, b                         ; the block of row BC (0-1023: block rows to 255)
            cp 4
            jr nc, .out                     ; (negative, or past)
            push hl
            ld a, c
            ld h, b
            srl h
            rra
            srl h
            rra
            ld e, a                         ; E = the block row
            ld a, [lv_sy]
            dec a
            cp e
            jr c, .outp
            ld a, [lvl_bank]                ; the grid row
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld l, e
            ld h, 0
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4E00
            add hl, de
            ld a, [hl+]
            ldh [t_gb], a                   ; (its bank)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [t_bx]                   ; + 2 block column
            ld e, a
            ldh a, [t_bx + 1]
            ld d, a
            add hl, de
            add hl, de
            jr .gr
.outp:      pop hl
.out:       ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc bc
            jr .blk
.alln:      ld a, $FF
            ld b, RH * 2
.af:        ld [hl+], a
            dec b
            jr nz, .af
            ret
.gr:        ldh a, [t_gb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]                     ; the block's id
            ld e, a
            ld d, [hl]
            ld a, d
            srl a
            ld l, a
            ld a, [mb_bank]
            add a, l
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld l, e
            ld a, d
            and 1
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 6, h
            ld a, c                         ; + 2 column + 8 (row & 3)
            and 3
            add a, a
            add a, a
            add a, a
            ld e, a
            ldh a, [t_cc]
            add a, e
            add a, l
            ld e, a
            ld d, h
            pop hl
.cl:        ld a, [de]                      ; this block's cells down the column
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            ld a, e
            add a, 7
            ld e, a
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc bc
            ld a, c
            and 3
            jr nz, .cl
            jr .blk

; row vy from column vx, RW cells
fetch_row:  ld a, RW
; (A = the count)
fetch_row_n:
            ld hl, IDBUF
            ldh [t_n], a
            ld a, [vy + 1]                  ; (rows 0-1023; negative or past: none)
            cp 4
            jr nc, .alln
            ld b, a
            ld a, [vy]
            ld c, a
            and 3
            add a, a
            add a, a
            add a, a
            ldh [t_cc], a                   ; (8 (row & 3))
            ld a, c
            srl b
            rra
            srl b
            rra
            ld c, a                         ; C = the block row
            ld a, [lv_sy]
            dec a
            cp c
            jr c, .alln
            ld a, [lvl_bank]                ; the grid row's bank and address (t_gb, t_ga)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            push hl
            ld l, c
            ld h, 0
            ld b, h
            add hl, hl
            add hl, bc
            ld bc, $4E00
            add hl, bc
            ld a, [hl+]
            ldh [t_gb], a
            ld a, [hl+]
            ldh [t_ga], a
            ld a, [hl]
            ldh [t_ga + 1], a
            pop hl
            ld a, [vx]
            ld e, a
            ld a, [vx + 1]
            ld d, a                         ; DE = the column (16 bits)
.blk:       ld a, e                         ; BC = the block column
            ld b, d
            sra b
            rra
            sra b
            rra
            ld c, a
            bit 7, b
            jr nz, .out
            push hl
            ld hl, lv_sx
            sub [hl]
            inc hl
            ld a, b
            sbc [hl]
            jr nc, .outp
            ldh a, [t_gb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh a, [t_ga]
            ld l, a
            ldh a, [t_ga + 1]
            ld h, a
            add hl, bc
            add hl, bc
            ld a, [hl+]                     ; the block's id
            ld c, a
            ld b, [hl]
            ld a, b
            srl a
            ld l, a
            ld a, [mb_bank]
            add a, l
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld l, c
            ld a, b
            and 1
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 6, h
            ld a, e                         ; + 8 (row & 3) + 2 (column & 3)
            and 3
            jr nz, .part
            ldh a, [t_n]                    ; a whole block's row: 4 cells at once
            cp 4
            jr c, .part0
            sub 4
            ldh [t_n], a
            ldh a, [t_cc]
            add a, l
            ld c, a
            ld b, h
            pop hl
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            ldh a, [t_n]
            and a
            ret z
            inc de
            inc de
            inc de
            inc de
            jr .blk
.part0:     xor a
.part:      add a, a
            ld c, a
            ldh a, [t_cc]
            add a, c
            add a, l
            ld c, a
            ld b, h
            pop hl
.cl:        ld a, [bc]                      ; this block's cells along the row
            ld [hl+], a
            inc c
            ld a, [bc]
            ld [hl+], a
            inc c
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc de
            ld a, e
            and 3
            jr nz, .cl
            jr .blk
.outp:      pop hl
.out:       ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc de
            jr .blk
.alln:      ld a, $FF
            ld b, RW * 2
.f:         ld [hl+], a
            dec b
            jr nz, .f
            ret

; the merged block at block column DE (16 bits, signed), block row C: HL = its 32 bytes, its ROM
; bank mapped; carry: outside the level
blk_ptr:    bit 7, d
            jr nz, .out
            ld a, [lv_sy]
            dec a
            cp c
            jr c, .out
            ld a, [lv_sx]
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            ld a, e
            sub l
            ld a, d
            sbc h
            jr nc, .out
            ld a, [lvl_bank]                 ; the grid row: (bank, address) at $4E00 + 3 row
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld l, c
            ld h, 0
            ld b, h
            add hl, hl
            add hl, bc
            ld bc, $4E00
            add hl, bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, de
            add hl, de
            ld a, c
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]                     ; the merged block: bank mb_bank + id >> 9,
            ld e, a                         ;   $4000 + 32 (id & 511)
            ld d, [hl]
            ld a, d
            srl a
            ld b, a
            ld a, [mb_bank]
            add a, b
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld l, e
            ld a, d
            and 1
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            set 6, h
            and a
            ret
.out:       scf
            ret
; blk_ptr with the last block kept (cell_at: the ring points fall in the same block mostly)
blk_ptrc:   ld a, [bp_r]
            cp c
            jr nz, .blk
            ld a, [bp_x]
            cp e
            jr nz, .blk
            ld a, [bp_x + 1]
            cp d
            jr nz, .blk
            ld a, [bp_b]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [bp_hl]
            ld l, a
            ld a, [bp_hl + 1]
            ld h, a
            and a
            ret
.blk:       ld a, c
            ld [bp_r], a
            ld a, e
            ld [bp_x], a
            ld a, d
            ld [bp_x + 1], a
            call blk_ptr
            jr nc, .k
            ld a, $FF                       ; (outside: nothing kept)
            ld [bp_r], a
            scf
            ret
.k:         ld a, l
            ld [bp_hl], a
            ld a, h
            ld [bp_hl + 1], a
            ldh a, [cur_rb]
            ld [bp_b], a
            and a
            ret

; ---- the queues to VRAM: in the V-Blank while it lasts (flush), or all with the LCD off (flush_all)
flush_all:  ld a, 1
            jr fl_go
fl_tiles:   ld a, 2                         ; (LCD off: the tiles only, the map later)
            jr fl_go
flush:      xor a
fl_go:      ldh [t_flall], a
            ld a, 3
            ldh [rSVBK], a
            ldh a, [t_flall]                ; (LCD off: the map mirror too, by DMA)
            dec a
            jr nz, .t0
            call map_gdma
.t0:        ld a, 3                         ; tiles: one DMA each from ROM
            ldh [rSVBK], a
.t:         ld a, [tq_n]
            and a
            jr z, .stop
            call fl_time
            jr c, .stop
            ldh a, [rHDMA5]                 ; (an H-Blank copy still running: later)
            bit 7, a
            jr z, .stop
            di                              ; (no line interrupt between the DMA registers)
            call tq_prep
            call tq_go
            ei
            jr .t
.stop:      xor a
            ldh [rVBK], a
            ldh a, [cur_rb]                 ; (the bank the caller had)
            ld [MBC5_BANKL], a
            ld a, 1
            ldh [rSVBK], a
            ret
; the map mirror into VRAM by general DMA (LCD off)
map_gdma:   xor a
            ldh [rVBK], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, high(MAPT)
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ld a, $98
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, 63
            ldh [rHDMA5], a
            call dma_wait
            ei
            ld a, 1
            ldh [rVBK], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, high(MAPA)
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ld a, $98
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, 63
            ldh [rHDMA5], a
            call dma_wait
            ei
            xor a
            ldh [rVBK], a
            ld [map_dirty], a
            ret

; in the V-Blank: a changed mirror copied during the coming frame by H-Blank DMA (tiles now,
; attributes from the line 72 interrupt) into the hidden one of the two BG maps ($9800 / $9C00:
; map_bk); the next V-Blank after both copies shows it (main.s vbl_isr: LCDC bit 3), so a changed cell
; never shows its new tile with its old attributes for a frame (the map is drawn RM cells ahead of
; the view: the frame's delay never shows)
map_copy:   ld a, [map_dirty]
            and a
            ret z
            ld a, [tq_n]                    ; (tiles still to come: the map waits for them)
            and a
            ret nz
            ldh a, [rs_mc]                  ; (the act's results: res.s's own)
            and a
            ld hl, rs_mcp
            jr nz, rs_far
            xor a
            ld [map_dirty], a
            ldh [map_fl], a                  ; (into the hidden map: shown once whole, vbl_isr)
            ldh [rVBK], a
            di                              ; (no line interrupt between the DMA registers)
            ld a, high(MAPT)
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ldh a, [map_bk]
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, $80 | 63
            ldh [rHDMA5], a
            ei
            ld a, 1
            ld [hd_attr], a
            ret

; a map copy that ran into the V-Blank (a long step) is stopped for the V-Blank's general DMAs
; (one would stop it anyway) and goes on afterwards from where it was (hd_resume)
hd_pause:   xor a
            ld [hd_rem], a
            ldh a, [rHDMA5]
            bit 7, a
            ret nz
            and $7F
            inc a
            ld [hd_rem], a                  ; (blocks left)
            xor a
            ldh [rHDMA5], a                 ; (stops it)
            ret
rs_far:     ld b, c                         ; (C kept in B: far_call takes C)
            ld a, CARDB
            jp far_call
hd_resume:  ld a, [hd_rem]
            and a
            ret z
            ld c, a
            xor a
            ld [hd_rem], a
            ld a, [map_dirty]               ; (a new copy is due: it covers this one, unless it waits for tiles still
            and a                           ;   to come (map_copy): this one half made, map_fl set, would be shown)
            jr z, .g
            ld a, [tq_n]
            and a
            ret z
.g:
            ldh a, [rs_mc]                  ; (the act's results: res.s's own)
            and a
            ld hl, rs_rsm
            jr nz, rs_far
            ld a, 64                        ; done = 64 - left: source and destination on by 16 done
            sub c
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [hd_attr]                 ; (tiles copy still due to finish: 1; else attributes)
            and a
            ld b, high(MAPT)
            ld a, 0
            jr nz, .t
            ld b, high(MAPA)
            ld a, 1
.t:         ldh [rVBK], a
            ld a, b
            di                              ; (no line interrupt between the DMA registers)
            add a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ldh a, [map_bk]
            add a, h
            ldh [rHDMA3], a
            ld a, l
            ldh [rHDMA4], a
            ld a, c
            dec a
            or $80
            ldh [rHDMA5], a
            ei
            ret

; the line 72 interrupt: the attributes copy after the tiles copy (VRAM bank 1 stays selected; the
; V-Blank code sets the bank it needs)
; and the HUD's lines (NGPC: the HUD's sprites in front of both planes; on the GBC a BG cell's
; priority covers every sprite, so from V-Blank to HUD_TOP and from HUD_BOT on, LCDC bit 0 is off:
; sprites over everything there)
stat_isr:   push af
            ldh a, [rw_k]                   ; (a boss row's colours: rw_ev)
            and a
            jr nz, rw_ev
stat_k:     ldh a, [rLYC]
            cp HUD_TOP
            jr nz, .nt
            ldh a, [rLCDC]
            set 0, a
            ldh [rLCDC], a
            ld a, 72
            call set_lyc
            ld a, 1
            call hud_dry
            xor a                           ; (the sound's banks: 0-255; cur_rbh)
            ld [MBC5_BANKH], a
            ei                              ; the frame's sound (snd.s), the line 72 interrupt
            call snd_frame                  ;   free to come in
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            ret
.nt:        cp HUD_BOT
            jr nz, .at
            ldh a, [rLCDC]
            res 0, a
            ldh [rLCDC], a
            ld a, 200                       ; (none: the boss's rows only)
            call set_lyc
            ld a, 2
            call hud_dry
            pop af
            reti
.at:        ld a, HUD_BOT
            call set_lyc
            ld a, [hd_attr]
            and a
            jr z, .x
.w:         ldh a, [rHDMA5]                 ; (the tiles copy ends at line 64)
            bit 7, a
            jr z, .w
            xor a
            ld [hd_attr], a
            ld a, 1
            ldh [rVBK], a
            ld a, high(MAPA)
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ldh a, [map_bk]
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, $80 | 63
            ldh [rHDMA5], a
            ld a, 1                         ; (the hidden map whole when this ends: vbl_isr shows it)
            ldh [map_fl], a
.x:         pop af
            reti

; the line interrupt's next line: A the fixed one (fx_lyc), or a boss row's before it (rw_ln; rw_k 1)
set_lyc:    ldh [fx_lyc], a
            push bc
            ld b, a
            ldh a, [rw_ln]
            dec a                           ; (0: none)
            cp b
            ld a, b
            ld b, 0
            jr nc, .f
            ldh a, [rw_ln]
            inc b
.f:         ldh [rLYC], a
            ld a, b
            ldh [rw_k], a
            pop bc
            ret
; a boss row's line (an arena of several colours: boss.s bo_rwb): its palettes' colour 0 in the H-Blank before it
; (n up to 3: BCPS, low, high), then the next line; one already passed: its interrupt now
rw_ev:      push hl
            push bc
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ldh a, [rw_p]
            ld l, a
            ldh a, [rw_p + 1]
            ld h, a
            ld a, [hl+]
            ld b, a
            ld c, low(rBCPS)
            and a
            jr z, .nx
.w:         ldh a, [rSTAT]
            and 3
            jr nz, .w
.l:         ld a, [hl+]
            ldh [c], a
            inc c
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec c
            dec b
            jr nz, .l
.nx:        call bw_rnx                     ; (res.s: rw_p, rw_ln)
            pop af
            ldh [rSVBK], a
            ldh a, [fx_lyc]
            call set_lyc
            ldh a, [rLY]
            ld b, a
            ldh a, [rLYC]
            dec a
            cp b
            pop bc
            pop hl
            jr nc, .x
            ldh a, [rIF]
            res 1, a
            ldh [rIF], a
            jp stat_k
.x:         pop af
            reti

; carry: no time left in this V-Blank for one more (LY 152-153, or the display already on again)
fl_time:    ldh a, [t_flall]
            and a
            ret nz                          ; (carry clear)
            ldh a, [rLY]
            cp 144
            ret c
            cp 151
            ccf
            ret

view_end:

section hram, $FFD0
t_flall:    ds 1
t_step:     ds 1
t_n:        ds 1
lp_rr:      ds 2                ; (line_put) slot_rr at the line's start; a slot taken twice
t_cc:       ds 1
t_c2:       ds 1
t_bx:       ds 2
lp_bad:     ds 1
t_gb:       ds 1                ; (fetch_row: the grid row's bank, address)
t_ga:       ds 2
t_end:      ds 1                ; (line_put: the line's end in IDBUF)
lv_dark:    ds 1                ; (game.s: the level's steps still to run behind black)

section wram, $C100
hd_rem:     ds 1
lim_en:     ds 1                            ; camera limits (SetCameraLimits): bit 0 X, 1 Y
lim_x0:     ds 2
lim_x1:     ds 2
lim_y0:     ds 2
lim_y1:     ds 2
cam_x:      ds 2
cam_y:      ds 2
lv_sx:      ds 2
lv_sy:      ds 1
mb_bank:    ds 1
cl_bank:    ds 1
cx:         ds 2
cy:         ds 2
dc0:        ds 2
dr0:        ds 2
vx:         ds 2
vy:         ds 2
vn:         ds 1
vk:         ds 1
slot_rr:    ds 2
map_dirty:  ds 1
hd_attr:    ds 1
tq_r:       ds 1
tq_w:       ds 1
tq_n:       ds 1
tq_late:    ds 1
oq_n:       ds 1
oq:         ds 5 * 4
oq_sv:      ds 4
bp_r:       ds 1                ; (blk_ptr: the last block: row, 2 column, bank, address)
bp_x:       ds 2
bp_b:       ds 1
bp_hl:      ds 2
