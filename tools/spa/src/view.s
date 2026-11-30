section bank 0, $1000
; ---- the level on screen: one background merged from the NGPC's two planes (tools/spa/convert.py),
; a tile cache of 512 VRAM slots (VRAM banks 0 and 1, tiles $8800-$97FF: LCDC bit 4 off), filled
; as the camera scrolls. A drawn region of 21 x 19 cells covers the screen at any offset; columns
; and rows entering it get their cells (a cell's slot, its tile uploaded by DMA from ROM the first
; time), those leaving it release theirs (a slot with no cell on screen can be reused).
;
; Level data (build.py): header bank LVL_BANK $4000: size_x, size_y, cells, merged blocks; $4008 the
; merged blocks' first bank, $4009 the cells' first bank; $4010 palettes; $4100 cell attributes;
; $4E00 the grid rows (bank, address).

; WRAM 1 $D000: per cell its slot + 1 (0: none), 2 bytes (2048 cells)
CELL_SLOT  = $D000
; WRAM 2: per slot its cell + 1 (2 bytes, $D000), its count of map cells (1 byte, $D400); the map's
; slots: 32 x 32 x 2 bytes ($D800)
SLOT_CELL  = $D000
SLOT_REF   = $D400
MAP_SLOT   = $D800
MAPQ       = $C200          ; V-Blank queue of map writes: address (2), tile, attribute
MAPQ_MAX   = 63
TILEQ      = $C300          ; queue of tile uploads: slot (2), bank, address (2)
TILEQ_MAX  = 48

view_main:  ld a, LVL_BANK
            ld [MBC5_BANKL], a
            ld a, [$4000]
            ld [lv_sx], a
            ld a, [$4001]
            ld [lv_sx + 1], a
            ld a, [$4002]
            ld [lv_sy], a
            ld a, [$4008]
            ld [mb_bank], a
            ld a, [$4009]
            ld [cl_bank], a
            call bg_pals
            ld a, low(START_X)
            ld [cam_x], a
            ld a, high(START_X)
            ld [cam_x + 1], a
            ld a, low(START_Y)
            ld [cam_y], a
            ld a, high(START_Y)
            ld [cam_y + 1], a
            call cam_clamp
            call draw_all
            call flush_all                  ; (LCD off: everything at once)
            call set_scroll
            ld a, %10000011                 ; LCD on, BG + sprites, tiles $8800 mode, map $9800
            ldh [rLCDC], a
.loop:      call wait_vbl
            call flush                      ; the frame's VRAM work, in the V-Blank
            call set_scroll
            call read_pad
            call cam_move
            call scroll_cells
            jr .loop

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

; Control Pad: 2 pixels a frame, 8 with A held
cam_move:   ldh a, [pad]
            ld c, 2
            bit 4, a
            jr z, .s
            ld c, 8
.s:         ld b, 0
            bit 0, a
            jr z, .l
            ld hl, cam_x
            call add16
.l:         ldh a, [pad]
            bit 1, a
            jr z, .u
            ld hl, cam_x
            call sub16
.u:         ldh a, [pad]
            bit 2, a
            jr z, .d
            ld hl, cam_y
            call sub16
.d:         ldh a, [pad]
            bit 3, a
            jr z, cam_clamp
            ld hl, cam_y
            call add16
            ; (fall through)
; the camera inside the level: 0 .. size * 32 - 160 / - 144
cam_clamp:  ld a, [cam_x + 1]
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
            ; (fall through)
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

set_scroll: ld a, [cam_x]
            ldh [rSCX], a
            ld a, [cam_y]
            ldh [rSCY], a
            ret

; ---- the drawn region: columns dc0 .. dc0 + 20, rows dr0 .. dr0 + 18 (cell coordinates)
; the camera's cell position -> cx, cy (16 bits each)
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
            ld a, l
            ld [cy], a
            ld a, h
            ld [cy + 1], a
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
            ld a, 19
            ld [vk], a
            ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
.r:         ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld a, 21
            ld [vn], a
            call put_row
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
.x:         ld a, [cx]                      ; cx - dc0 (16 bits): < 0 left, > 0 right
            ld hl, dc0
            sub [hl]
            ld c, a
            ld a, [cx + 1]
            inc hl
            sbc [hl]
            jr c, .left
            or c
            jr z, .y
            call col_left_out               ; right: column dc0 leaves, dc0 + 21 enters
            ld hl, dc0
            call inc16
            ld a, [dc0]
            add a, 20
            ld [vx], a
            ld a, [dc0 + 1]
            adc a, 0
            ld [vx + 1], a
            call put_col
            jr .x
.left:      ld a, [dc0]                     ; left: column dc0 + 20 leaves, dc0 - 1 enters
            add a, 20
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
.y:         ld a, [cy]
            ld hl, dr0
            sub [hl]
            ld c, a
            ld a, [cy + 1]
            inc hl
            sbc [hl]
            jr c, .up
            or c
            ret z
            ld a, [dr0]                     ; down: row dr0 leaves, dr0 + 19 enters
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            call row_out
            ld hl, dr0
            call inc16
            ld a, [dr0]
            add a, 18
            ld [vy], a
            ld a, [dr0 + 1]
            adc a, 0
            ld [vy + 1], a
            call put_rowr
            jr .y
.up:        ld a, [dr0]                     ; up: row dr0 + 18 leaves, dr0 - 1 enters
            add a, 18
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

col_left_out:
            ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ; (fall through)
; column vx of the region (rows dr0 .. dr0 + 18) released
col_out:    ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            ld a, 19
            ld [vn], a
.c:         call cell_out
            ld hl, vy
            call inc16
            ld hl, vn
            dec [hl]
            jr nz, .c
            ret
; row vy of the region (columns dc0 .. dc0 + 20) released
row_out:    ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld a, 21
            ld [vn], a
.c:         call cell_out
            ld hl, vx
            call inc16
            ld hl, vn
            dec [hl]
            jr nz, .c
            ret
; column vx placed (rows dr0 .. dr0 + 18)
put_col:    ld a, [dr0]
            ld [vy], a
            ld a, [dr0 + 1]
            ld [vy + 1], a
            ld a, 19
            ld [vn], a
.c:         call cell_put
            ld hl, vy
            call inc16
            ld hl, vn
            dec [hl]
            jr nz, .c
            ret
; row vy placed (columns dc0 .. dc0 + 20)
put_rowr:   ld a, [dc0]
            ld [vx], a
            ld a, [dc0 + 1]
            ld [vx + 1], a
            ld a, 21
            ld [vn], a
; vn cells of row vy from column vx
put_row:
.c:         call cell_put
            ld hl, vx
            call inc16
            ld hl, vn
            dec [hl]
            jr nz, .c
            ret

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

; the map cell (vx, vy) released: its slot's count down
cell_out:   call map_ofs
            add hl, hl
            ld de, MAP_SLOT
            add hl, de
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl+]                     ; slot + 1 (0: none)
            ld e, a
            ld a, [hl]
            ld d, a
            or e
            jr z, .x
            dec de
            ld hl, SLOT_REF
            add hl, de                      ; (slots 0-511: SLOT_REF + slot)
            dec [hl]
.x:         ld a, 1
            ldh [rSVBK], a
            ret

; the level cell (vx, vy) put on the map: the merged block from the grid, its cell, the cell's slot
; (a new one: the tile queued), the map write queued
cell_put:   ld a, [vy + 1]                  ; outside the level: nothing
            and a
            jr nz, .no
            ld a, [vy]
            srl a
            srl a                           ; block row
            ld b, a
            ld a, [lv_sy]
            dec a
            cp b
            jr c, .no
            ld a, [vx]                      ; block column = vx >> 2 (16 bits)
            ld l, a
            ld a, [vx + 1]
            ld h, a
            srl h
            rr l
            srl h
            rr l
            ld a, [lv_sx]                   ; inside: column < sx
            ld e, a
            ld a, [lv_sx + 1]
            ld d, a
            ld a, l
            sub e
            ld a, h
            sbc d
            jr nc, .no
            push hl                         ; (the block column)
            ld a, LVL_BANK                  ; the grid row: (bank, address) at $4E00 + 3 row
            ld [MBC5_BANKL], a
            ld l, b
            ld h, 0
            ld e, l
            ld d, h
            add hl, hl
            add hl, de
            ld de, $4E00
            add hl, de
            ld a, [hl+]
            ld c, a                         ; grid bank
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop de                          ; + 2 column
            add hl, de
            add hl, de
            ld a, c
            ld [MBC5_BANKL], a
            ld a, [hl+]                     ; merged block id
            ld e, a
            ld d, [hl]
            ld a, e                         ; its bank: mb_bank + id >> 9, address $4000 + 32 (id & 511)
            and a
            ld a, d
            rra
            ld b, a
            ld a, [mb_bank]
            add a, b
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
            ld a, [vy]                      ; + 8 (row & 3) + 2 (column & 3)
            and 3
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [vx]
            and 3
            add a, a
            add a, c
            ld c, a
            ld b, $40
            add hl, bc
            ld a, [hl+]
            ld e, a
            ld d, [hl]                      ; DE = the cell
            jp cell_place
.no:        call map_ofs                    ; (outside the level: the map cell holds no slot)
            add hl, hl
            ld de, MAP_SLOT
            add hl, de
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [hl+], a
            ld [hl], a
            inc a
            ldh [rSVBK], a
            ret

; cell DE at map cell (vx, vy): its slot (allocated and its tile queued when it has none), the
; slot's count up, the map's slot and the map write queued
cell_place: ld a, e
            ld [cur_cell], a
            ld a, d
            ld [cur_cell + 1], a
            push de
            ld h, d
            ld l, e
            add hl, hl
            ld bc, CELL_SLOT
            add hl, bc
            ld a, [hl+]                     ; (WRAM 1) slot + 1
            ld c, a
            ld b, [hl]
            or b
            jr nz, .has
            pop de
            push de
            call slot_new                   ; -> BC = slot + 1
.has:       pop de
            push bc                         ; (slot + 1)
            ld a, 2
            ldh [rSVBK], a
            dec bc
            ld hl, SLOT_REF
            add hl, bc
            inc [hl]
            call map_ofs                    ; the map's slot
            push hl
            add hl, hl
            ld de, MAP_SLOT
            add hl, de
            pop de                          ; (DE = map offset)
            pop bc
            ld a, c
            ld [hl+], a
            ld [hl], b
            ld a, 1
            ldh [rSVBK], a
            dec bc                          ; the queue: $9800 + offset, tile, attribute
            ld hl, mapq_n
            ld a, [hl]
            cp MAPQ_MAX
            call nc, flush_wait
            ld a, [mapq_n]
            ld l, a
            inc a
            ld [mapq_n], a
            ld h, 0
            add hl, hl
            add hl, hl
            push bc
            ld bc, MAPQ
            add hl, bc
            pop bc
            ld a, e
            ld [hl+], a
            ld a, d
            add a, $98
            ld [hl+], a
            ld a, c                         ; tile = slot & 255
            ld [hl+], a
            push hl
            ld a, LVL_BANK                  ; attribute: palette | bank (slot >> 8) << 3
            ld [MBC5_BANKL], a
            ld hl, cur_cell
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, $4100
            add hl, de
            ld a, b
            add a, a
            add a, a
            add a, a
            or [hl]
            pop hl
            ld [hl], a
            ret

; a slot for cell DE: the next one round the 512 with no map cell -> BC = slot + 1; its old cell
; forgets it; the tile queued
slot_new:   ld a, e
            ld [cur_cell], a
            ld a, d
            ld [cur_cell + 1], a
            ld a, 2
            ldh [rSVBK], a
.f:         ld a, [slot_rr]                 ; slot_rr 0-511
            ld l, a
            ld a, [slot_rr + 1]
            ld h, a
            push hl
            inc hl
            ld a, h
            and 1
            ld h, a
            ld a, l
            ld [slot_rr], a
            ld a, h
            ld [slot_rr + 1], a
            pop hl
            push hl
            ld de, SLOT_REF
            add hl, de
            ld a, [hl]
            pop bc                          ; (BC = slot)
            and a
            jr nz, .f
            ld h, b                         ; its old cell
            ld l, c
            add hl, hl
            ld de, SLOT_CELL
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl]
            ld d, a
            or e
            jr z, .new
            dec de                          ; (old cell + 1 -> old cell)
            push hl
            ld a, 1
            ldh [rSVBK], a
            ld h, d
            ld l, e
            add hl, hl
            ld de, CELL_SLOT
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], a
            ld a, 2
            ldh [rSVBK], a
            pop hl
.new:       dec hl                          ; this cell + 1
            ld a, [cur_cell]
            add a, 1
            ld [hl+], a
            ld a, [cur_cell + 1]
            adc a, 0
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            inc bc                          ; the cell's slot + 1
            ld a, [cur_cell]
            ld l, a
            ld a, [cur_cell + 1]
            ld h, a
            add hl, hl
            ld de, CELL_SLOT
            add hl, de
            ld a, c
            ld [hl+], a
            ld [hl], b
            push bc                         ; the tile queued: slot, cell bank + cell >> 10,
            ld a, [tileq_n]                 ;   $4000 + 16 (cell & 1023)
            cp TILEQ_MAX
            call nc, flush_wait
            ld a, [tileq_n]
            ld l, a
            inc a
            ld [tileq_n], a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de                      ; 5 bytes an entry
            ld de, TILEQ
            add hl, de
            pop bc
            push bc
            dec bc
            ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [cur_cell + 1]
            srl a
            srl a
            ld b, a
            ld a, [cl_bank]
            add a, b
            ld [hl+], a
            ld a, [cur_cell]
            ld e, a
            ld a, [cur_cell + 1]
            and 3
            ld d, a
            sla e
            rl d
            sla e
            rl d
            sla e
            rl d
            sla e
            rl d
            ld a, e
            ld [hl+], a
            ld a, d
            add a, $40
            ld [hl], a
            pop bc
            ret

; ---- the queues to VRAM: in the V-Blank (flush), or at once with the LCD off (flush_all)
flush_wait: push bc
            push de
            push hl
            call wait_vbl
            call flush
            pop hl
            pop de
            pop bc
            ret
flush_all:
flush:      ld a, [tileq_n]                 ; tiles: one DMA each from ROM
            and a
            jr z, .m
            ld b, a
            ld hl, TILEQ
.t:         ld a, [hl+]                     ; slot -> VRAM bank, address ($9000 + 16 t for
            ld e, a                         ;   t < 128, $8800 + 16 (t - 128) above)
            ld a, [hl+]
            ldh [rVBK], a
            ld a, [hl+]
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ldh [rHDMA2], a
            ld a, [hl+]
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
            xor a
            ldh [rHDMA5], a
            dec b
            jr nz, .t
            xor a
            ld [tileq_n], a
            ldh [rVBK], a
.m:         ld a, [mapq_n]                  ; map: tiles in bank 0, then attributes in bank 1
            and a
            ret z
            ld b, a
            ld hl, MAPQ
.a:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld [de], a
            inc hl
            dec b
            jr nz, .a
            ld a, 1
            ldh [rVBK], a
            ld a, [mapq_n]
            ld b, a
            ld hl, MAPQ
.b:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .b
            xor a
            ldh [rVBK], a
            ld [mapq_n], a
            ret

section wram, $C100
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
cur_cell:   ds 2
slot_rr:    ds 2
mapq_n:     ds 1
tileq_n:    ds 1
