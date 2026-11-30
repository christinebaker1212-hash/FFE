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
; slots: 32 x 32 x 2 bytes ($D800), as CELL_SLOT (bit 6 clear: none)
SLOT_CELL  = $D000
; The BG map has a mirror in WRAM 0 (tiles MAPT, attributes MAPA), written by the frame; when it
; changed it is copied to VRAM by H-Blank DMA during the next frame (tiles from line 0, attributes
; from line 72: map_copy, stat_isr). The cells that change are always in the region's margin, 2 cells
; past the screen on every side, so the copy never shows a half-made picture.
; The queue of tile uploads (WRAM 3): a ring of 128 slot (2), bank, address (2) in 8 bytes, written
; by the frame, read in the V-Blank as far as the V-Blank lasts (the rest in the next one).
MAPT       = $C800
MAPA       = $CC00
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

; the camera: SetCameraLimits' limits, then inside the level: 0 .. size * 32 - 160 / - 144 (last:
; a camera outside the level would make scroll_cells redraw thousands of lines)
cam_clamp:  call cam_lim
            ld a, [cam_x + 1]
            bit 7, a
            jr z, .x1
            xor a
            ld [cam_x], a
            ld [cam_x + 1], a
.x1:        ld a, [lv_sx]                   ; max x = sx * 32 - 160
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, -160
            add hl, de
            ld de, cam_x
            call clamp_hi
            ld a, [cam_y + 1]
            bit 7, a
            jr z, .y1
            xor a
            ld [cam_y], a
            ld [cam_y + 1], a
.y1:        ld a, [lv_sy]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, -144
            add hl, de
            ld de, cam_y
            jp clamp_hi
; SetCameraLimits' limits (the original's coordinates: X as cam_x, Y as the screen bottom's level Y
; - 1, ncam_y)
cam_lim:    ld a, [lim_en]
            bit 0, a
            jr z, .y
            ld a, [cam_x]
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            ld a, [lim_x1]
            ld e, a
            ld a, [lim_x1 + 1]
            ld d, a
            call cps                        ; x < end, else end
            jr c, .x0
            ld h, d
            ld l, e
.x0:        ld a, [lim_x0]
            ld e, a
            ld a, [lim_x0 + 1]
            ld d, a
            call cps                        ; x >= start, else start
            jr nc, .xs
            ld h, d
            ld l, e
.xs:        ld a, l
            ld [cam_x], a
            ld a, h
            ld [cam_x + 1], a
.y:         ld a, [lim_en]
            bit 1, a
            ret z
            call cam_ny                     ; HL = ncam_y
            ld a, [lim_y1]
            ld e, a
            ld a, [lim_y1 + 1]
            ld d, a
            call cps
            jr c, .y0
            ld h, d
            ld l, e
.y0:        ld a, [lim_y0]
            ld e, a
            ld a, [lim_y0 + 1]
            ld d, a
            call cps
            jr nc, .ys
            ld h, d
            ld l, e
.ys:        ld d, h                         ; cam_y = height - 152 - ncam_y
            ld e, l
            ld a, [lv_h]
            sub 152
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub e
            ld [cam_y], a
            ld a, h
            sbc d
            ld [cam_y + 1], a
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
clamp_hi:   ld a, [de]
            sub l
            inc de
            ld a, [de]
            sbc h
            dec de
            ret c
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            ret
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

; carry: the step has run long (past line 90 of its second frame, or later): the drawn region may
; lag up to two lines behind the camera (the margin is 3 cells: the screen stays covered)
sc_late:    ldh a, [vbl_last]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            cp 2
            ccf
            ret c
            dec a
            ret nz                          ; (the first frame: carry clear)
            ldh a, [rLY]
            cp 144
            jr nc, .e                       ; (its V-Blank: early in the frame)
            cp 90
            ccf
            ret
.e:         and a
            ret
set_scroll: ld a, [cam_x]
            ldh [rSCX], a
            ld a, [cam_y]
            ldh [rSCY], a
            ret

; ---- the drawn region: columns dc0 .. dc0 + RW - 1, rows dr0 .. dr0 + RH - 1 (cell coordinates)
; the camera's cell position - 3 -> cx, cy (16 bits each)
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
            dec hl
            dec hl
            dec hl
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
            dec hl
            dec hl
            dec hl
            ld a, l
            ld [cy], a
            ld a, h
            ld [cy + 1], a
            ret

; every cell without a slot; each cell's map attribute (palette) from the level header (LCD off)
cells_init: ld a, [lvl_bank]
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
            ld a, 2                         ; no slot in use, none on the map
            ldh [rSVBK], a
            ld hl, SLOT_CELL
            ld bc, $1000
            call memclr
            ld a, 1
            ldh [rSVBK], a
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
            call flush_all
            ld hl, vy
            call inc16
            ld hl, vk
            dec [hl]
            jr nz, .r
            ret

; columns / rows entering and leaving as the camera moves (one cell a step, both ways)
scroll_cells:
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
            call sc_late                    ; (a long step: two columns may wait for the next)
            jr nc, .rgo
            ld a, c
            cp 3
            jr c, .y
.rgo:       ld a, [dc0]                     ; right: column dc0 leaves, dc0 + RW enters
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            call col_out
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
.left:      call sc_late
            jr nc, .lgo
            ld a, c
            cp $FE
            jr nc, .y
.lgo:       ld a, [dc0]                     ; left: column dc0 + RW - 1 leaves, dc0 - 1 enters
            add a, RW - 1
            ld [vx], a
            ld a, [dc0 + 1]
            adc a, 0
            ld [vx + 1], a
            call col_out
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
            call sc_late                    ; (a long step: two rows may wait for the next)
            jr nc, .dgo
            ld a, c
            cp 3
            ret c
.dgo:       ld a, [dr0]                     ; down: row dr0 leaves, dr0 + RH enters
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call row_out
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
.up:        call sc_late
            jr nc, .ugo
            ld a, c
            cp $FE
            ret nc
.ugo:       ld a, [dr0]                     ; up: row dr0 + RH - 1 leaves, dr0 - 1 enters
            add a, RH - 1
            ld [vy], a
            ld a, [dr0 + 1]
            adc a, 0
            ld [vy + 1], a
            call row_out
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
line_out_n: ld c, a                          ; (column: + 64 bytes wrapping in the 2 KB; row:
            call map_ofs                    ;   + 2 in the row's 64)
            add hl, hl
            ld a, h
            add a, high(MAP_SLOT)
            ld h, a
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            cp 1
            jr z, .r
.c:         ld a, [hl+]                     ; slot (low), bit 6 of the next: in use
            ld e, a
            ld a, [hl-]
            bit 6, a
            jr z, .cx
            and 8                           ; (bit 3: slot bit 8)
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld d, a
            ld a, [de]
            inc a                           ; (255: stuck, see line_put)
            jr z, .rd0
            dec a
            dec a
            ld [de], a
.rd0:
.cx:        ld a, l
            add a, 64
            ld l, a
            jr nc, .cn
            inc h
            ld a, h
            and $07
            or high(MAP_SLOT)
            ld h, a
.cn:        dec b
            jr nz, .c
            jr .x
.r:         ld a, [hl+]
            ld e, a
            ld a, [hl-]
            bit 6, a
            jr z, .rx
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld d, a
            ld a, [de]
            inc a                           ; (255: stuck, see line_put)
            jr z, .rd1
            dec a
            dec a
            ld [de], a
.rd1:
.rx:        ld a, l
            and $C0
            ld c, a
            ld a, l
            add a, 2
            and $3F
            or c
            ld l, a
            dec b
            jr nz, .r
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; column vx placed: rows dr0 .. dr0 + RH - 1
put_col:    ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call fetch_col
            ld a, 32
            ld b, RH
            jr line_put
; row vy placed: columns dc0 .. dc0 + RW - 1
put_rowr:   ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            call fetch_row
            ld a, 1
            ld b, RW

; the line's cells (IDBUF, $FFFF: none) on the map from (vx, vy), A = 32 (down) or 1 (right), B
; cells: first (WRAM 1) each cell's slot into IDBUF (a new one: its tile queued; slot low, attribute
; | in use; none: 0, 0), then (WRAM 2) the slots' counts up, the map's slots and the map mirror
line_put:   ldh [t_step], a
            ld a, b
            ldh [t_n], a
            ldh [t_c2], a
            ld hl, IDBUF
.a:         ld a, [hl+]
            ld e, a
            ld a, [hl-]
            ld d, a
            and e
            inc a
            jr z, .an                       ; ($FFFF)
            push hl
            ld h, d                         ; CELL_SLOT (WRAM 1): slot low, attribute | in use
            ld l, e                         ;   (bit 4: a ring's or a wall's cell)
            add hl, hl
            ld bc, CELL_SLOT
            add hl, bc
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            bit 4, b
            jr z, .ar
            call .pos                       ; (its level position, for the ring's bit)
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
            jr z, .as
            ldh a, [t_rk]
            cp 184
            call c, ring_fresh
            jr .ak
.ar:        ld a, $FF                       ; (not a ring: t_rk none)
            ldh [t_rk], a
.as:        bit 6, b
            call z, slot_new                ; (DE = the cell, HL = its CELL_SLOT + 1)
.ak:        pop hl
            ld [hl], c
            inc l
            ld [hl], b
            inc l
            jr .aw
.an:        xor a
            ld [hl+], a
            ld [hl+], a
.aw:
.wn:        ldh a, [t_c2]
            dec a
            ldh [t_c2], a
            jr nz, .a
            call map_ofs                    ; then the map (WRAM 2: MAP_SLOT, SLOT_REF; the mirror)
            ld a, l
            ldh [t_ofs], a
            ld a, h
            ldh [t_ofs + 1], a
            ld a, 2
            ldh [rSVBK], a
            ld de, IDBUF
            ldh a, [t_step]
            cp 1
            jr z, .br
.bc:        ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            inc e
            ldh a, [t_ofs]                  ; MAP_SLOT ($D800 + 2 ofs): the slot as CELL_SLOT has it
            ld l, a
            ldh a, [t_ofs + 1]
            ld h, a
            add hl, hl
            ld a, h
            add a, high(MAP_SLOT)
            ld h, a
            ld [hl], c
            inc l
            ld [hl], b
            bit 6, b
            jr z, .bco                       ; (none: the mirror keeps what it had)
            ld a, b                         ; the slot's count up (SLOT_REF + slot)
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld h, a
            ld l, c
            inc [hl]                        ; (255 sticks: a cell on 255+ map places keeps its slot;
            jr nz, .rk0                      ;   8 bits would wrap and free it while in use)
            dec [hl]
.rk0:
            ldh a, [t_ofs]                  ; the mirror: tile, attribute
            ld l, a
            ldh a, [t_ofs + 1]
            add a, high(MAPT)
            ld h, a
            ld [hl], c
            add a, 4                        ; (MAPA = MAPT + $400)
            ld h, a
            ld a, b
            and $8F
            ld [hl], a
.bco:        ldh a, [t_ofs]                  ; (down: + 32, wrapping in the 1024)
            add a, 32
            ldh [t_ofs], a
            jr nc, .cd
            ldh a, [t_ofs + 1]
            inc a
            and 3
            ldh [t_ofs + 1], a
.cd:        ldh a, [t_n]
            dec a
            ldh [t_n], a
            jr nz, .bc
            jr .bx
.br:        ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            inc e
            ldh a, [t_ofs]                  ; MAP_SLOT ($D800 + 2 ofs): the slot as CELL_SLOT has it
            ld l, a
            ldh a, [t_ofs + 1]
            ld h, a
            add hl, hl
            ld a, h
            add a, high(MAP_SLOT)
            ld h, a
            ld [hl], c
            inc l
            ld [hl], b
            bit 6, b
            jr z, .bro                       ; (none: the mirror keeps what it had)
            ld a, b                         ; the slot's count up (SLOT_REF + slot)
            and 8
            rrca
            rrca
            rrca
            add a, high(SLOT_REF)
            ld h, a
            ld l, c
            inc [hl]                        ; (255 sticks: a cell on 255+ map places keeps its slot;
            jr nz, .rk1                      ;   8 bits would wrap and free it while in use)
            dec [hl]
.rk1:
            ldh a, [t_ofs]                  ; the mirror: tile, attribute
            ld l, a
            ldh a, [t_ofs + 1]
            add a, high(MAPT)
            ld h, a
            ld [hl], c
            add a, 4                        ; (MAPA = MAPT + $400)
            ld h, a
            ld a, b
            and $8F
            ld [hl], a
.bro:        ldh a, [t_ofs]                  ; (right: + 1 in the row of 32)
            ld l, a
            and $E0
            ld c, a
            ld a, l
            inc a
            and 31
            or c
            ldh [t_ofs], a
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            jr nz, .br
.bx:        ld a, 1
            ldh [rSVBK], a
            ld [map_dirty], a
            ret
; the cell's level position: (vx, vy) + the cells done along the line -> t_wx, t_wy (BC, DE, HL kept)
.pos:       push hl
            ldh a, [t_c2]                   ; done = count - left
            ld l, a
            ldh a, [t_n]
            sub l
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
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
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
            cp HUD_TOP - 2                  ; (LYC lines HUD_TOP, 72, HUD_BOT: not near them)
            jr c, .ok
            cp HUD_TOP + 1
            jr c, .l
            cp 70
            jr c, .ok
            cp 73
            jr c, .l
            cp HUD_BOT - 2
            jr c, .ok
            cp HUD_BOT + 1
            jr c, .l
.ok:        di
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

; ---- the cells of a line into IDBUF ($FFFF outside the level)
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
            ld a, [vy]
            ld c, a
            ld a, [vy + 1]
            ld b, a                         ; BC = the row (16 bits)
.blk:       push hl                         ; the block of row BC (0-1023: block rows to 255)
            push bc
            ld a, b
            cp 4
            jr nc, .out                     ; (negative, or past)
            ld a, c
            srl b
            rra
            srl b
            rra
            ld c, a
            ldh a, [t_bx]
            ld e, a
            ldh a, [t_bx + 1]
            ld d, a
            call blk_ptr
            jr c, .out
            ldh a, [t_cc]                   ; + 2 column + 8 (row & 3)
            add a, l
            ld l, a
            pop bc
            push bc
            ld a, c
            and 3
            add a, a
            add a, a
            add a, a
            add a, l
            ld l, a
            ld d, h
            ld e, l
            pop bc
            pop hl
.cl:        ld a, [de]                      ; this block's cells down the column
            ld [hl+], a
            inc de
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
.out:       pop bc
            pop hl
            ld a, $FF
            ld [hl+], a
            ld [hl+], a
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc bc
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
            ldh [t_by], a
            ld a, [vx]
            ld e, a
            ld a, [vx + 1]
            ld d, a                         ; DE = the column (16 bits)
.blk:       push hl
            push de
            ld a, e
            ld b, d
            sra b
            rr e
            sra b
            rr e
            ld d, b
            and 3
            add a, a
            ldh [t_c2], a                   ; (2 (column & 3))
            ldh a, [t_by]
            ld c, a
            call blk_ptr
            jr c, .out
            ldh a, [t_cc]
            add a, l
            ld l, a
            ldh a, [t_c2]
            add a, l
            ld l, a
            ld b, h
            ld c, l
            pop de
            pop hl
.cl:        ld a, [bc]                      ; this block's cells along the row
            ld [hl+], a
            inc bc
            ld a, [bc]
            ld [hl+], a
            inc bc
            ldh a, [t_n]
            dec a
            ldh [t_n], a
            ret z
            inc de
            ld a, e
            and 3
            jr nz, .cl
            jr .blk
.out:       pop de
            pop hl
            ld a, $FF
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

; ---- the queues to VRAM: in the V-Blank while it lasts (flush), or all with the LCD off (flush_all)
flush_all:  ld a, 1
            jr fl_go
flush:      xor a
fl_go:      ldh [t_flall], a
            ld a, 3
            ldh [rSVBK], a
            ldh a, [t_flall]                ; (LCD off: the map mirror too, by DMA)
            and a
            jr z, .t0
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
; attributes from the line 72 interrupt)
map_copy:   ld a, [map_dirty]
            and a
            ret z
            ld a, [tq_n]                    ; (tiles still to come: the map waits for them)
            and a
            ret nz
            xor a
            ld [map_dirty], a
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
hd_resume:  ld a, [hd_rem]
            and a
            ret z
            ld c, a
            xor a
            ld [hd_rem], a
            ld a, [map_dirty]               ; (a new copy is due: it covers this one)
            and a
            ret nz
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
            ld a, $98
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
            ldh a, [rLYC]
            cp HUD_TOP
            jr nz, .nt
            ldh a, [rLCDC]
            set 0, a
            ldh [rLCDC], a
            ld a, 72
            ldh [rLYC], a
            pop af
            reti
.nt:        cp HUD_BOT
            jr nz, .at
            ldh a, [rLCDC]
            res 0, a
            ldh [rLCDC], a
            pop af
            reti
.at:        ld a, HUD_BOT
            ldh [rLYC], a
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
            ld a, $98
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, $80 | 63
            ldh [rHDMA5], a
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
t_ofs:      ds 2
t_cc:       ds 1
t_c2:       ds 1
t_bx:       ds 2
t_by:       ds 1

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
