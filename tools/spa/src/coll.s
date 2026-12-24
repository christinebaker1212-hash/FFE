section bank 0, view_end
; ---- Sonic Pocket Adventure for Game Boy Color: background collision, written from what spa.asms
; GetLevelTileXY / GetCollValue / GetCollDataPtr / BGCollChk1-4 do.
;
; A level tiles collision value (the levels Tile Collision Data) picks a line of the games
; CollisionData (two lines a value: plain, mirrored); build.py stores per merged block the line of each
; of its 16 cells on plane 1 and on plane 2. The lines are in LINE_BANK, 256 bytes each: [0] the angle
; the horizontal scans return, [1] the vertical scans, [2..65] the horizontal scans 8 x 8 values,
; [66..129] the vertical scans. A value $7F at the scans start means nothing in this row / column of
; the tile: the scan skips to the next tile.
;
; Positions are the games: X left to right, Y bottom-up (0 at the levels bottom row); the tile rows
; count top-down (row = level height - 1 - Y), so a tiles row inside it is 7 - (Y & 7).
;
; In: c_x, c_y (16 bits), c_n (pixels to scan, 1-16), the plane from the players +$29 (0 plane 1,
; else plane 2). Out: HL = the distance to the surface (signed: the scans value + the pixels moved),
; 0 if none within c_n; E = the lines angle; carry set when found.
; (The originals fall-backs to the objects push boxes, sub_39BF02 etc., come with the objects.)

; the collision line of the tile at (c_x, c_y) -> A (cached by tile)
c_line:     ldh a, [c_x]                    ; (16 entries by (x / 8 ^ y / 8) & 15: x, y, x high,
            and $F8                         ;   y high, plane, line)
            ld b, a
            ldh a, [c_y]
            and $F8
            ld c, a
            xor b
            and $78
            add a, low(CK8)
            ld l, a
            ld h, high(CK8)
            ld a, [hl+]
            cp b
            jr nz, .miss
            ld a, [hl+]
            cp c
            jr nz, .miss
            ldh a, [c_x + 1]
            cp [hl]
            jr nz, .miss
            inc hl
            ldh a, [c_y + 1]
            cp [hl]
            jr nz, .miss
            inc hl
            ld a, [P_PLANE]
            cp [hl]
            jr nz, .miss
            inc hl
            ld a, [hl]
            ret
.miss:      ld a, l
            and $F8
            ld l, a
            ld [hl], b
            inc l
            ld [hl], c
            inc l
            ldh a, [c_x + 1]
            ld [hl+], a
            ldh a, [c_y + 1]
            ld [hl+], a
            ld a, [P_PLANE]
            ld [hl+], a
            push hl
            call c_look
            pop hl
            ld [hl], a
            ret

; the lookup: top-down y = height - 1 - Y; outside the level: line 0 (no collision)
c_look:     ld a, [lv_h]                    ; y = height - 1 - c_y  (c_y >= height: none)
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            ldh a, [c_y]
            ld e, a
            ldh a, [c_y + 1]
            ld d, a
            ld a, e
            sub l
            ld a, d
            sbc h
            jr nc, .none
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            dec hl                          ; HL = y (top-down)
            ld a, l
            ldh [c_ty], a                   ; (low byte: the row in the block, the tile row)
            ld a, l                         ; block row = y >> 5 (< 256)
            srl h
            rra
            srl h
            rra
            srl h
            rra
            srl h
            rra
            srl h
            rra
            ld c, a
            ldh a, [c_x + 1]                ; X >= width: none
            ld b, a
            ld a, [lv_w + 1]
            ld d, a
            ldh a, [c_x]
            ld e, a
            ld a, [lv_w]
            ld l, a
            ld a, e
            sub l
            ld a, b
            sbc d
            jr nc, .none
            ldh a, [c_x]                    ; DE = 2 (X >> 5)
            ld e, a
            ldh a, [c_x + 1]
            ld d, a
            srl d
            rr e
            srl d
            rr e
            srl d
            rr e
            srl d
            rr e
            res 0, e
            ld a, [cb_r]                    ; (the last block looked up: its collision data again)
            cp c
            jr nz, .blk
            ld a, [cb_x]
            cp e
            jr nz, .blk
            ld a, [cb_x + 1]
            cp d
            jr nz, .blk
            ld a, [cb_b]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [cb_hl]
            ld l, a
            ld a, [cb_hl + 1]
            ld h, a
            jr .rc
.blk:       ld a, c
            ld [cb_r], a
            ld a, e
            ld [cb_x], a
            ld a, d
            ld [cb_x + 1], a
            ld a, [lvl_bank]                 ; the grid row (bank, address) at $4E00 + 3 row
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
            ld a, c
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]                     ; the merged block
            ld e, a
            ld d, [hl]
            ld a, d                         ; its collision: bank coll + id >> 9,
            srl a                           ;   $4000 + 32 (id & 511) + 16 plane + 4 row + column
            ld b, a
            ld a, [lv_coll]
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
            ld a, l
            ld [cb_hl], a
            ld a, h
            ld [cb_hl + 1], a
            ldh a, [cur_rb]
            ld [cb_b], a
.rc:        ldh a, [c_ty]                   ; row in the block = (y >> 3) & 3
            rrca
            and $0C
            ld c, a
            ldh a, [c_x]
            rrca
            rrca
            rrca
            and 3
            or c
            ld c, a
            ld a, [P_PLANE]
            and a
            jr z, .p1
            ld a, 16
.p1:        add a, c
            ld c, a
            ld b, $40
            add hl, bc
            ld a, [hl]
            ret
.none:      xor a
            ret

; the scans start in the tile: HL = line + base + 8 (7 - (c_y & 7)) + (c_x & 7), LINE_BANK mapped
; (base 2: horizontal table, 66: vertical); B = c_x & 7, C = c_y & 7
c_ptr_h:    ld a, 2
            jr c_ptr
c_ptr_v:    ld a, 66
c_ptr:      ldh [c_base], a
            call c_line
            add a, $40
            ld h, a
            ld a, LINE_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh a, [c_y]
            and 7
            ld c, a
            cpl
            and 7
            add a, a
            add a, a
            add a, a
            ld l, a
            ldh a, [c_base]
            add a, l
            ld l, a
            ldh a, [c_x]
            and 7
            ld b, a
            add a, l
            ld l, a
            ret

; scans: c_d = pixels moved (signed), c_n = pixels left; found: HL = value + c_d, E = angle
c_found_h:  ld e, a                         ; (A = the value; H = the lines page)
            ld l, 0
            jr c_fin
c_found_v:  ld e, a
            ld l, 1
c_fin:      ld d, [hl]                      ; the angle
            ldh a, [hbank]                  ; (the callers bank back)
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh a, [c_d]
            add a, e
            ld l, a
            rla                             ; HL = sign-extended (8-bit sum, as the original)
            sbc a, a
            ld h, a
            ld e, d
            scf
            ret
c_none:     ldh a, [hbank]                  ; nothing in the background: the push boxes
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld b, a
            ld a, [pb_n]
            and a
            jr z, pb_no0
            ld a, b
            cp OBJ2B                        ; (the checks in bank OBJ2B: tails.s pb_go)
            jp z, pb_go
            ld hl, pb_far
            ld a, OBJ2B
            call far_call
            ld h, b
            ld l, c
            ret
pb_no0:     ld hl, 0
            and a
            ret
; the scan's kind A and start (for the push boxes)
c_mark:     ld [c_kind], a
            ld a, [pb_n]                    ; (none about: its start not needed)
            and a
            jr z, .nb
            ldh a, [c_x]
            ld [pb_x], a
            ldh a, [c_x + 1]
            ld [pb_x + 1], a
            ldh a, [c_y]
            ld [pb_y], a
            ldh a, [c_y + 1]
            ld [pb_y + 1], a
.nb:        ldh a, [hbank]                  ; no collision in the point's block or those round it (a bit a block, 32
            dec a                           ;   bytes a row of blocks from the bottom up, at $5000 of the level's header
            jr nz, .go                      ;   bank: build.py): the scan finds nothing: out of it, to its end. Not for
            ld a, [lv_cfr]                  ;   the player (bank 1; the ground is nearly always near), but in Sky Chase
            and a
            ret z
.go:        ldh a, [c_y]
            and $E0
            ld l, a
            ldh a, [c_y + 1]
            cp 16
            ret nc
            add a, $50
            ld h, a
            ldh a, [c_x + 1]
            cp 32
            ret nc
            add a, l
            ld l, a
            ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld b, [hl]
            ldh a, [c_x]                    ; (bit c_x / 32 & 7 of it: the 128s, the 64s, the 32s)
            bit 7, a
            jr z, .b1
            swap b
.b1:        bit 6, a
            jr z, .b2
            srl b
            srl b
.b2:        bit 5, a
            jr z, .b3
            srl b
.b3:        bit 0, b
            ret nz
            pop hl
            ld a, [c_kind]
            cp 4
            jp nz, c_none
            ld a, [pb_n]
            and a
            jp z, chk4.none
            call c_none
            ret c
            jp chk4.none

; the scan position: c_x = X + BC, c_y = Y + DE
cpos:       ld a, [P_X]
            add a, c
            ldh [c_x], a
            ld a, [P_X + 1]
            adc a, b
            ldh [c_x + 1], a
            ld a, [P_Y]
            add a, e
            ldh [c_y], a
            ld a, [P_Y + 1]
            adc a, d
            ldh [c_y + 1], a
            ret
; BGCollChk1: left (X down) for a value < 0 in the horizontal table
chk1_10:    ld a, 16
            ldh [c_n], a
chk1:       xor a
            ldh [c_d], a
            ld a, 1
            call c_mark
.t:         call c_ptr_h
            ld a, [hl]
            cp $7F
            jr z, .skip
.lp:        ld a, [hl]
            bit 7, a
            jr nz, c_found_h
            ldh a, [c_n]
            dec a
            ldh [c_n], a
            jr z, c_none
            dec l
            call c_xdec
            ldh a, [c_d]
            dec a
            ldh [c_d], a
            dec b
            bit 7, b
            jr z, .lp
            jr .t
.skip:      inc b                           ; (x & 7) + 1 pixels to the previous tile
            ldh a, [c_n]
            sub b
            ldh [c_n], a
            jr z, c_none
            bit 7, a
            jr nz, c_none
            ldh a, [c_d]
            sub b
            ldh [c_d], a
            ldh a, [c_x]
            sub b
            ldh [c_x], a
            jr nc, .t
            ldh a, [c_x + 1]
            dec a
            ldh [c_x + 1], a
            jr .t

; BGCollChk2: right (X up) for a value > 0 in the horizontal table
chk2_10:    ld a, 16
            ldh [c_n], a
chk2:       xor a
            ldh [c_d], a
            ld a, 2
            call c_mark
.t:         call c_ptr_h
            ld a, b                         ; B = 7 - (x & 7)
            cpl
            and 7
            ld b, a
            ld a, [hl]
            cp $7F
            jr z, .skip
.lp:        ld a, [hl]
            and a                           ; (> 0: 1-127)
            jr z, .no
            bit 7, a
            jr z, c_found_h
.no:        ldh a, [c_n]
            dec a
            ldh [c_n], a
            jr z, c_none
            inc l
            call c_xinc
            ldh a, [c_d]
            inc a
            ldh [c_d], a
            dec b
            bit 7, b
            jr z, .lp
            jr .t
.skip:      inc b
            ldh a, [c_n]
            sub b
            ldh [c_n], a
            jr z, c_none2
            bit 7, a
            jr nz, c_none2
            ldh a, [c_d]
            add a, b
            ldh [c_d], a
            ldh a, [c_x]
            add a, b
            ldh [c_x], a
            jr nc, .t
            ldh a, [c_x + 1]
            inc a
            ldh [c_x + 1], a
            jr .t
c_none2:    jp c_none

; BGCollChk3: down (Y down) for a value < 0 in the vertical table
chk3_10:    ld a, 16
            ldh [c_n], a
chk3:       xor a
            ldh [c_d], a
            ld a, 3
            call c_mark
.t:         call c_ptr_v
            ld b, c                         ; B = Y & 7
            ld a, [hl]
            cp $7F
            jr z, .skip
.lp:        ld a, [hl]
            bit 7, a
            jr nz, c_found_v
            ldh a, [c_n]
            dec a
            ldh [c_n], a
            jr z, c_none2
            ld a, l
            add a, 8
            ld l, a
            call c_ydec
            ldh a, [c_d]
            dec a
            ldh [c_d], a
            dec b
            bit 7, b
            jr z, .lp
            jr .t
.skip:      inc b
            ldh a, [c_n]
            sub b
            ldh [c_n], a
            jr z, c_none2
            bit 7, a
            jr nz, c_none2
            ldh a, [c_d]
            sub b
            ldh [c_d], a
            ldh a, [c_y]
            sub b
            ldh [c_y], a
            jr nc, .t
            ldh a, [c_y + 1]
            dec a
            ldh [c_y + 1], a
            jr .t

; BGCollChk4: up (Y up) for a value > 0 in the vertical table
chk4_10:    ld a, 16
            ldh [c_n], a
chk4:       xor a
            ldh [c_d], a
            ld a, 4
            call c_mark
            ld a, [pb_n]                    ; (here the push boxes' tops come first, over the background)
            and a
            jr z, .t
            call c_none
            ret c
.t:         call c_ptr_v
            ld a, c                         ; B = 7 - (Y & 7)
            cpl
            and 7
            ld b, a
            ld a, [hl]
            cp $7F
            jr z, .skip
.lp:        ld a, [hl]
            and a
            jr z, .no
            bit 7, a
            jp z, c_found_v
.no:        ldh a, [c_n]
            dec a
            ldh [c_n], a
            jr z, .none
            ld a, l
            sub 8
            ld l, a
            call c_yinc
            ldh a, [c_d]
            inc a
            ldh [c_d], a
            dec b
            bit 7, b
            jr z, .lp
            jr .t
.skip:      inc b
            ldh a, [c_n]
            sub b
            ldh [c_n], a
            jr z, .none
            bit 7, a
            jr nz, .none
            ldh a, [c_d]
            add a, b
            ldh [c_d], a
            ldh a, [c_y]
            add a, b
            ldh [c_y], a
            jr nc, .t
            ldh a, [c_y + 1]
            inc a
            ldh [c_y + 1], a
            jr .t

.none:      ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            jp pb_no0

c_xdec:     ldh a, [c_x]
            sub 1
            ldh [c_x], a
            ret nc
            ldh a, [c_x + 1]
            dec a
            ldh [c_x + 1], a
            ret
c_xinc:     ldh a, [c_x]
            add a, 1
            ldh [c_x], a
            ret nc
            ldh a, [c_x + 1]
            inc a
            ldh [c_x + 1], a
            ret
c_ydec:     ldh a, [c_y]
            sub 1
            ldh [c_y], a
            ret nc
            ldh a, [c_y + 1]
            dec a
            ldh [c_y + 1], a
            ret
c_yinc:     ldh a, [c_y]
            add a, 1
            ldh [c_y], a
            ret nc
            ldh a, [c_y + 1]
            inc a
            ldh [c_y + 1], a
            ret

coll_end:

section wram, $C480
c_kind:     ds 1
lv_cfr:     ds 1                ; the player's scans look at the places without collision too (Sky Chase; c_mark)
            ds 5
lv_h:       ds 2
lv_w:       ds 2
lv_coll:    ds 1
cb_r:       ds 1                ; (c_look: the last block: row, 2 column, collision bank, address)
cb_x:       ds 2
cb_b:       ds 1
cb_hl:      ds 2

section hram, $FF8C
hbank:      ds 1
bo_scy:     ds 1
bo_shk:     ds 1                            ; (the camera's shake: boss.s)

section hram, $FF90
c_x:        ds 2
c_y:        ds 2
c_n:        ds 1
c_d:        ds 1
c_ty:       ds 1
c_base:     ds 1
