; FF2 native engine: the party's reflection in the towns' water (owner, 2026-12-03: re-use FF1's town
; water and reflection logic for all towns; FF1: tools/gbn/src/refl.s). In a town whose tile set has
; FF2's town water (fdata.py town_water), the leader's four sprites are mirrored about its foot onto
; the water below, each reflection pixel shown only over a water tile (a water flag per metatile
; quarter: the clip follows the map pixel by pixel while the party steps), the far row wavering a
; pixel. The Color: the leader's palettes blended half way to the town water's colour (OBJ 5 / 6);
; the plain Game Boy / Super Game Boy: each shade one step lighter (the lightest gone, the water
; showing through). Its four tiles are made in rf_buf when what they show changes and copied to the
; hidden set of sprite tiles ($70-$73 / $74-$77) by the next V-Blank's handler (rf_vcopy, core.s:
; FF2's music timer drifts through the V-Blank and held the main loop past it), its sprites already
; pointing at that set; its OAM entries come after the people's (dropped when there is no room).
RF_T       = $70            ; the reflection's sprite tiles ($8700)
RF_Y       = $7C            ; its NES y (the party's $6C + 16), x $70
RF_LINE    = 76             ; the reflection's first screen line: its copy must end before it
RF_LATE    = 100            ; from this line on a frame has no room to clip the tiles
RF_BLATE   = 76             ;   or to make their base

section wram, $DD90         ; (shared) the field's reflection, over the battle screen's own RAM
rf_buf:     ds 64           ; the four tiles as shown (near left, near right, far left, far right)
rf_key:     ds 16           ; what they were made from: frame, leader, the plain Game Boy's OBP0 /
rf_new:     ds 16           ;   OBP1, each sprite's clip (above the split, below it, the rows above)
rf_bcg:     ds 1            ; gr_gen when rf_bc was kept (a gradient built since: not kept)
rf_vis:     ds 1            ; the sprites with a pixel over water (bits 0-3), their palettes (4-7)
rf_tc:      ds 1            ; the flags' first tile column / row ($FF: none kept)
rf_tr:      ds 1
rf_wave:    ds 1            ; the far row's wave the tiles were made with

section wram, $DEFD         ; (free: after fld.s's people)
rf_fl:      ds 3            ; the water bits of the 4 x 3 tiles about the reflection (a row each)

section wram, $D5C1         ; (shared) work bytes, under the battle's random table
rf_sl:      ds 1            ; the town's slot
rf_px:      ds 2            ; the reflection's map pixel (left, top; 0-1023)
rf_py:      ds 2
rf_nw:      ds 1            ; this frame's wave
rf_k:       ds 1            ; rf_one: the sprite, its flags, the clip's parts
rf_f:       ds 1
rf_o:       ds 1
rf_a:       ds 1
rf_mt:      ds 1
rf_mb:      ds 1
rf_oy:      ds 1
rf_any:     ds 1
rf_rp:      ds 2            ; the recode masks in use
rf_r0:      ds 6            ; the plain Game Boy's recode masks for OBP0 / OBP1 (index 1-3: low, high)
rf_r1:      ds 6
rf_set:     ds 1            ; (kept on the field) the tile set shown: 0 ($70-$73) or 4 ($74-$77)
rf_bk:      ds 4            ;   what rf_base was made from (rf_key 0-3)
rf_bpal:    ds 1            ;   the four sprites' palettes (bits 4-7)

section wram, $C540         ; (shared) under the battle's zero page: kept on the field
rf_base:    ds 64           ; the four tiles flipped and (the plain Game Boy) lighter, before the clip

section wram, $D562         ; (not shared: the V-Blank handler reads it in battles too)
rf_pend:    ds 1            ; 64: rf_buf made, copied by the next V-Blank (rf_vcopy, core.s)

section wram, $DD00         ; (shared) over the gradient's records: menus only (refl_new after one)
rf_bc:      ds 64           ; the base before the last one (walking: the other step's), with its
rf_bck:     ds 5            ;   rf_bk / rf_bpal
rf_bcv:     ds 1            ;   $A5: kept
rf_lk:      ds 2            ; the OBPs rf_r0 / rf_r1 were made for
rf_lkv:     ds 1            ;   $A5: made

section wram, $DDFE         ; (free: after btl2.s)
rf_gid:     ds 1            ; the leader's graphics
rf_fo:      ds 1            ; its frame (offset into FD_PFRM)

section bank RF_BANK, $4000
; ---- after the people's sprites: HL = the OAM pointer, returned past the reflection's entries
refl_draw:  ld a, [f_wld]
            and a
            ret nz
            ld a, [f_map]
            ld e, l
            ld l, a
            ld h, high(RF_TAB)
            ld a, [hl]
            ld l, e
            ld h, high(oam_buf)
            cp $FF
            ret z
            ld [rf_sl], a
            push hl
            ldh a, [rLY]                    ; (a frame already busy: what was made stays a frame
            cp RF_LATE                      ;   longer, no frame lost; FF1's rule)
            jr nc, .oam
            ld a, [rf_pend]                 ; (a copy still pending: what was made stays)
            and a
            jr nz, .oam
            call rf_keys
            ld a, [rf_fl]                   ; (no water about: nothing)
            ld hl, rf_fl + 1
            or [hl]
            inc hl
            or [hl]
            jr z, .none
            ld hl, rf_key
            ld de, rf_new
            ld b, 16
.cmp:       ld a, [de]
            cp [hl]
            jr nz, .make
            inc hl
            inc de
            dec b
            jr nz, .cmp
            jr .oam
.make:      ld hl, rf_bk                    ; (a new base: only early in a frame)
            ld de, rf_new
            ld b, 4
.bc:        ld a, [de]
            cp [hl]
            jr nz, .nb
            inc hl
            inc de
            dec b
            jr nz, .bc
            jr .mk
.nb:        ld a, [rf_bcv]                  ; (the base before: the walk's other step, kept: the
            cp $A5                          ;   plain Game Boy took 69 lines to make one, and the
            jr nz, .nk                      ;   reflection lagged its steps by 3 frames; owner,
            ld a, [gr_gen]                  ;   2026-12-03; not when a screen's gradient records
            ld hl, rf_bcg                   ;   have been over it since)
            cp [hl]
            jr nz, .nk
            ld hl, rf_bck
            ld de, rf_new
            ld b, 4
.kc:        ld a, [de]
            cp [hl]
            jr nz, .nk
            inc hl
            inc de
            dec b
            jr nz, .kc
            call rf_bswap
            jr .mk
.nk:        ldh a, [rLY]
            cp RF_BLATE
            jr nc, .oam
            ld a, [rf_bk]                   ; (the base now kept as the one before)
            inc a
            jr z, .nv
            call rf_bswap
            ld a, $A5
            ld [rf_bcv], a
            ld a, [gr_gen]
            ld [rf_bcg], a
.nv:        ld hl, rf_new
            ld de, rf_bk
            ld bc, 4
            call memcpy
            call rf_base_mk
.mk:        ld hl, rf_new
            ld de, rf_key
            ld bc, 16
            call memcpy
            ld a, [rf_nw]
            ld [rf_wave], a
            call rf_make
            ld a, 64
            ld [rf_pend], a
.oam:       pop hl
            ld a, [rf_vis]
            ld c, a
            ld b, 0                         ; B = the sprite
.e:         ld a, l
            cp 160
            ret nc
            bit 0, c
            jr z, .n
            ld a, [f_wtop]                  ; (behind the dialogue window: hidden, as spr4)
            dec a
            ld d, RF_Y
            bit 1, b
            jr z, .y
            ld d, RF_Y + 8
.y:         cp d
            jr c, .n
            ld a, d
            sub 31
            ld [hl+], a
            ld a, b                         ; x: $70 - 32 (+ 8 right), the far row + its wave
            and 1
            add a, a
            add a, a
            add a, a
            add a, $70 - 32
            bit 1, b
            jr z, .x
            ld e, a
            ld a, [rf_wave]
            add a, e
.x:         ld [hl+], a
            ld a, [rf_pend]                 ; (a copy pending: the set it fills, copied by the
            and a                           ;   next V-Blank's handler right after this OAM: the
            ld a, [rf_set]                  ;   reflection in step with the party's frame)
            jr z, .ts
            xor 4
.ts:        and 4
            add a, b
            add a, RF_T
            ld [hl+], a
            ld a, c                         ; the source's palette (bit 4)
            swap a
            and 1
            ld e, a
            ldh a, [is_cgb]
            and a
            ld a, e
            jr z, .dm
            add a, 5                        ; (the Color: OBJ 5 / 6)
            jr .at
.dm:        swap a                          ; (OBP0 / OBP1)
.at:        ld [hl+], a
.n:         ld a, c                         ; (the next sprite's bits down)
            and $EE
            rrca
            ld e, a
            ld a, c
            and $11
            rlca
            rlca
            rlca
            or e
            ld c, a
            inc b
            ld a, b
            cp 4
            jr nz, .e
            ret
.none:      xor a
            ld [rf_vis], a
            pop hl
            ret

; each reflection sprite's source in the party's frame (TL, BL, TR, BR): the near row its bottom
rf_srce:    db 1, 3, 0, 2

; ---- rf_new: the frame, the leader, the plain Game Boy's OBPs, each sprite's clip from the water flags
; of the 4 x 3 tiles about the reflection's map position (and the far row's wave)
rf_keys:    ld a, [rf_fo]
            ld [rf_new], a
            ld a, [rf_gid]
            ld [rf_new + 1], a
            ld a, [dmg_o0]
            ld [rf_new + 2], a
            ld a, [dmg_o1]
            ld [rf_new + 3], a
            ld a, [f_x]                     ; PX = 16 ((f_x + 7) & 63) + f_sx
            add a, 7
            and $3F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [f_sx]
            add a, l
            ld l, a
            ld [rf_px], a
            ld a, h
            ld [rf_px + 1], a
            ld a, [f_y]                     ; PY = 16 ((f_y + 8) & 63) + f_sy - 3 (the party's foot:
            add a, 8                        ;   its sprite stands 3 lines above its cell)
            and $3F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [f_sy]
            ld e, a
            ld d, 0
            add hl, de
            ld de, -3
            add hl, de
            ld a, h
            and 3
            ld h, a
            ld a, l
            ld [rf_py], a
            ld a, h
            ld [rf_py + 1], a
            ld a, [frames]                  ; the far row's wave (FF1's refl_wv)
            rrca
            rrca
            rrca
            and 7
            ld e, a
            ld d, 0
            ld hl, rf_wv
            add hl, de
            ld a, [hl]
            ld [rf_nw], a
            ld a, [rf_px]                   ; the flags' first column (PX - 1) / 8, row PY / 8
            ld l, a
            ld a, [rf_px + 1]
            ld h, a
            dec hl
            call rf_div8
            and $7F
            ld d, a
            ld a, [rf_py]
            ld l, a
            ld a, [rf_py + 1]
            ld h, a
            call rf_div8
            and $7F
            ld e, a
            ld a, [rf_tc]                   ; (the same tiles as last time: their flags kept)
            cp d
            jr nz, .fl
            ld a, [rf_tr]
            cp e
            jr z, .clip
.fl:        ld a, d
            ld [rf_tc], a
            ld a, e
            ld [rf_tr], a
            ld hl, rf_fl
            ld c, 3
.row:       push bc
            push hl
            ld a, [rf_tr]                   ; the row: rf_tr + 3 - C
            add a, 3
            sub c
            and $7F
            ld e, a                         ; E = tile row
            ld b, 0                         ; B = column 0-3
            ld c, 0                         ; C = the row's bits
.col:       push bc
            ld a, [rf_tc]
            add a, b
            and $7F
            ld d, a                         ; D = tile column
            call rf_wtile
            pop bc
            jr z, .dry
            ld a, b                         ; C |= 1 << B
            inc a
            ld d, a
            ld a, $80
.sh:        rlca
            dec d
            jr nz, .sh
            or c
            ld c, a
.dry:       inc b
            ld a, b
            cp 4
            jr nz, .col
            pop hl
            ld [hl], c
            inc hl
            pop bc
            dec c
            jr nz, .row
.clip:      ld b, 0                         ; the four sprites' clips -> rf_new + 4
            ld hl, rf_new + 4
.cl:        push bc
            push hl
            call rf_masks
            pop hl
            ld a, [rf_mt]
            ld [hl+], a
            ld a, [rf_mb]
            ld [hl+], a
            ld a, [rf_oy]
            ld [hl+], a
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .cl
            ret
rf_div8:    srl h                           ; HL (0-1023) / 8 -> A
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, l
            ret
rf_wv:      db 0, 1, 1, 1, 0, -1, -1, -1

; D = tile column, E = tile row (0-127) -> NZ when it is water (the metatile's quarter flag)
rf_wtile:   ld a, d
            srl a
            ld b, a
            ld a, e
            srl a
            ld c, a
            push de
            call map_mt                     ; (cells 32-63: the fill tile, never water)
            pop de
            and $7F
            ld l, a
            ld a, [rf_sl]
            rrca                            ; RF_WF + 128 slot + metatile
            ld h, a
            and $80
            or l
            ld l, a
            ld a, h
            and $7F
            add a, high(RF_WF)
            ld h, a
            ld a, [hl]
            bit 0, e                        ; quarter (column & 1) + 2 (row & 1)
            jr z, .t
            rrca
            rrca
.t:         bit 0, d
            jr z, .l
            rrca
.l:         and 1
            ret

; ---- the base: the leader's four tiles flipped top to bottom (and as the frame flips them sideways),
; the plain Game Boy's one shade lighter (rf_bk: frame, leader, OBP0, OBP1)
rf_base_mk: ldh a, [is_cgb]
            and a
            jr nz, .c
            ld a, [rf_lkv]                  ; (the recode masks kept while the OBPs are)
            cp $A5
            jr nz, .lm
            ld a, [rf_lk]
            ld hl, rf_bk + 2
            cp [hl]
            jr nz, .lm
            ld a, [rf_lk + 1]
            inc hl
            cp [hl]
            jr z, .c
.lm:        ld a, [rf_bk + 2]
            ld [rf_lk], a
            call rf_lite
            ld hl, rf_r0
            call rf_rm
            ld a, [rf_bk + 3]
            ld [rf_lk + 1], a
            call rf_lite
            ld hl, rf_r1
            call rf_rm
            ld a, $A5
            ld [rf_lkv], a
.c:         xor a
            ld [rf_bpal], a
            ld b, 0
.s:         push bc
            call rf_one
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .s
            ret

; ---- rf_buf: the base, each row clipped to the water under it (rf_key 4-15); rf_vis
rf_make:    ld a, [rf_bpal]
            ld [rf_vis], a
            ld b, 0
.s:         push bc
            call rf_clip
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .s
            ret

; B = the sprite: rows 0 .. rf_oy - 1 through rf_mt, the rest through rf_mb
rf_clip:    ld a, b
            ld [rf_k], a
            ld e, a
            add a, a
            add a, e
            add a, low(rf_key + 4)
            ld l, a
            ld a, high(rf_key + 4)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld c, a                         ; C = rf_mt
            ld a, [hl+]
            ld [rf_mb], a
            ld a, [hl]
            ld [rf_oy], a
            ld a, b
            swap a
            ld e, a
            add a, low(rf_base)
            ld l, a
            ld a, high(rf_base)
            adc a, 0
            ld h, a
            ld a, e
            add a, low(rf_buf)
            ld e, a
            ld a, high(rf_buf)
            adc a, 0
            ld d, a
            push de
            ld a, [rf_oy]
            ld b, a
            inc b
            jr .t1
.l1:        ld a, [hl+]
            and c
            ld [de], a
            inc de
            ld a, [hl+]
            and c
            ld [de], a
            inc de
.t1:        dec b
            jr nz, .l1
            ld a, [rf_mb]
            ld c, a
            ld a, [rf_oy]
            ld b, a
            ld a, 8
            sub b
            ld b, a
            inc b
            jr .t2
.l2:        ld a, [hl+]
            and c
            ld [de], a
            inc de
            ld a, [hl+]
            and c
            ld [de], a
            inc de
.t2:        dec b
            jr nz, .l2
            pop hl                          ; (a pixel shows: the sprite is shown)
            xor a
            ld b, 16
.o:         or [hl]
            inc hl
            dec b
            jr nz, .o
            and a
            ret z
            ld a, [rf_k]
            inc a
            ld b, a
            ld a, $80
.vb:        rlca
            dec b
            jr nz, .vb
            ld b, a
            ld a, [rf_vis]
            or b
            ld [rf_vis], a
            ret

; A = a lighter map -> the six masks at HL: for index 1-3 its target's low and high bit ($FF / 0)
rf_rm:      rrca
            rrca
            ld c, a
            ld b, 6
.l:         srl c
            sbc a, a
            ld [hl+], a
            dec b
            jr nz, .l
            ret

; B = the sprite (0 near left, 1 near right, 2 far left, 3 far right) -> its base tile
rf_one:     ld a, b
            ld [rf_k], a
            ld e, a
            ld d, 0                         ; the source (tile, flags) in the frame
            ld hl, rf_srce
            add hl, de
            ld a, [hl]
            add a, a
            ld e, a
            ld a, [rf_bk]
            add a, e
            ld e, a
            ld hl, FD_PFRM
            add hl, de
            ld a, FD_BANK
            call far_byte
            ld c, a                         ; C = tile
            inc hl
            ld a, FD_BANK
            call far_byte
            ld [rf_f], a                    ; the flags
            and 1                           ; (its recode masks; its palette in rf_bpal bit 4 + k)
            ld hl, rf_r0
            jr z, .r0
            ld hl, rf_r1
            ld a, [rf_k]
            inc a
            ld b, a
            ld a, 8
.pb:        add a, a
            dec b
            jr nz, .pb
            ld b, a
            ld a, [rf_bpal]
            or b
            ld [rf_bpal], a
.r0:        ld a, l
            ld [rf_rp], a
            ld a, h
            ld [rf_rp + 1], a
            ld a, c                         ; the 16 bytes: SPR_ADDR + 256 gid + 16 tile
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld a, [rf_bk + 1]
            add a, h
            ld h, a
            ld de, SPR_ADDR
            add hl, de
            ld a, [rf_k]
            swap a
            add a, low(rf_base)
            ld e, a
            ld a, high(rf_base)
            adc a, 0
            ld d, a
            push de
            ld a, SPR_BANK
            ld bc, 16
            call far_copy
            pop hl                          ; HL = the tile in rf_base
            push hl                         ; top to bottom: rows r and 7 - r swapped
            ld d, h
            ld e, l
            ld a, e
            add a, 14
            ld e, a
            ld b, 4
.v:         ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            dec de
            dec de
            dec de
            dec b
            jr nz, .v
            pop hl
            ld b, 8                         ; B = rows
.r:         ld a, [rf_f]                    ; sideways
            bit 6, a
            jr z, .nx
            ld d, high(RF_REV)
            ld e, [hl]
            ld a, [de]
            ld [hl+], a
            ld e, [hl]
            ld a, [de]
            ld [hl-], a
.nx:        ldh a, [is_cgb]                 ; the plain Game Boy: one shade lighter
            and a
            jr nz, .nl
            push bc
            call rf_rec
            pop bc
.nl:        inc hl
            inc hl
            dec b
            jr nz, .r
            ret

; the row at HL (low, high plane) through the recode masks at rf_rp (index -> index; 0 stays 0)
rf_rec:     ld a, [hl+]
            ld c, a                         ; C = low
            ld b, [hl]                      ; B = high
            dec hl
            push hl
            ld a, [rf_rp]
            ld l, a
            ld a, [rf_rp + 1]
            ld h, a
            ld a, b                         ; D = index 1 (low only), E = 2 (high only), C = 3 (both)
            cpl
            and c
            ld d, a
            ld a, c
            cpl
            and b
            ld e, a
            ld a, c
            and b
            ld c, a
            ld a, [hl+]
            and d
            ld b, a                         ; B = new low
            ld a, [hl+]
            and d
            ld d, a                         ; D = new high
            ld a, [hl+]
            and e
            or b
            ld b, a
            ld a, [hl+]
            and e
            or d
            ld d, a
            ld a, [hl+]
            and c
            or b
            ld b, a
            ld a, [hl]
            and c
            or d
            pop hl
            ld [hl], b
            inc hl
            ld [hl-], a
            ret

; the clip of sprite B: its map pixel (PX + 8 (k & 1) + the wave on the far row, PY + 8 (k >> 1)), the
; tiles' flags about it -> rf_mt (rows above the tile split), rf_mb (below), rf_oy (8 - (y & 7): the
; rows above it; 0 when both clips are alike)
rf_masks:   ld a, b
            ld [rf_k], a
            and 1
            add a, a
            add a, a
            add a, a
            ld e, a
            ld a, [rf_k]
            bit 1, a
            jr z, .nw
            ld a, [rf_nw]
            add a, e
            ld e, a
.nw:        ld a, [rf_px]                   ; sx = PX + E (E -1 .. 9)
            ld l, a
            ld a, [rf_px + 1]
            ld h, a
            ld d, 0
            bit 7, e
            jr z, .p
            dec d
.p:         add hl, de
            ld a, l
            and 7
            ld [rf_o], a
            call rf_div8                    ; column within the flags: sx / 8 - rf_tc (0-3)
            ld hl, rf_tc
            sub [hl]
            and $7F
            ld [rf_a], a
            ld a, [rf_k]                    ; sy = PY + 8 (k >> 1): its row within the flags
            and 2
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld a, [rf_py]
            ld l, a
            ld a, [rf_py + 1]
            ld h, a
            add hl, de
            ld a, l
            and 7
            ld b, a
            ld a, 8
            sub b
            ld [rf_oy], a                   ; (8: no split, all above)
            call rf_div8
            ld hl, rf_tr
            sub [hl]
            and $7F                         ; (0-1)
            ld e, a
            ld d, 0
            ld hl, rf_fl
            add hl, de
            ld a, [hl+]                     ; the upper tiles' row, the lower's
            ld b, a
            ld c, [hl]
            ld a, [rf_o]                    ; L = $FF << o: the left tile's columns
            ld e, a
            ld a, $FF
            inc e
.l:         dec e
            jr z, .lk
            add a, a
            jr .l
.lk:        ld e, a                         ; E = L
            ld a, b
            call .one
            ld [rf_mt], a
            ld b, a
            ld a, [rf_oy]                   ; (no split: the lower row unused)
            cp 8
            jr z, .same
            ld a, c
            call .one
            ld [rf_mb], a
            cp b
            ret nz
.same:      ld a, b
            ld [rf_mb], a
            xor a
            ld [rf_oy], a
            ret
.one:       push bc                         ; A = the row's 4 bits -> its clip: L where column a
            ld b, a                         ;   is water, ~L where a + 1 is
            ld a, [rf_a]
            inc a
.sb:        dec a
            jr z, .sd
            srl b
            jr .sb
.sd:        ld c, 0
            bit 0, b
            jr z, .s1
            ld c, e
.s1:        bit 1, b
            jr z, .s2
            ld a, e
            cpl
            or c
            ld c, a
.s2:        ld a, c
            pop bc
            ret

; A = an OBP -> the map (2 bits per colour index) giving each colour of it the next lighter one it
; has (none: colour 0, the water showing through)
rf_lite:    ld [rf_o], a
            ld d, 0                         ; D = the map
            ld c, 1                         ; C = index
.i:         ld a, c
            call .sh                        ; B = its shade
            ld b, a
            ld e, 0                         ; E = the best index, H its shade + 1
            ld h, 0
            ld l, 1
.k:         ld a, l
            call .sh
            cp b
            jr nc, .nk
            inc a
            cp h
            jr c, .nk
            jr z, .nk
            ld h, a
            ld e, l
.nk:        inc l
            ld a, l
            cp 4
            jr nz, .k
            ld a, e                         ; D |= E << 2 C
            ld b, c
.p:         add a, a
            add a, a
            dec b
            jr nz, .p
            or d
            ld d, a
            inc c
            ld a, c
            cp 4
            jr nz, .i
            ld a, d
            ret
.sh:        push bc                         ; the shade of index A in rf_o
            ld b, a
            ld a, [rf_o]
            inc b
.s:         dec b
            jr z, .sd
            rrca
            rrca
            jr .s
.sd:        and 3
            pop bc
            ret

; ---- the Color's reflection palettes: OBJ 0 / 1 half way to the town water's colour (BG palette 2,
; colour 2) -> OBJ 5 / 6 (fld_pal)
refl_pal:   ldh a, [is_cgb]
            and a
            ret z
            ld hl, pal_buf + 64
            ld de, pal_buf + 64 + 40
            call .p
            ld hl, pal_buf + 64 + 8
            ld de, pal_buf + 64 + 48
.p:         ld b, 4
.c:         push bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC = the colour
            push hl
            ld a, [pal_buf + 16 + 4]        ; (the water)
            ld l, a
            ld a, [pal_buf + 16 + 5]
            ld h, a
            ld a, c                         ; (c + w) / 2 = (c & w) + ((c ^ w) & $7BDE) / 2
            xor l
            and $DE
            ld [rf_o], a
            ld a, b
            xor h
            and $7B
            srl a
            ld [rf_a], a
            ld a, [rf_o]
            rra
            ld [rf_o], a
            ld a, c
            and l
            ld c, a
            ld a, b
            and h
            ld b, a
            ld a, [rf_o]
            add a, c
            ld [de], a
            inc de
            ld a, [rf_a]
            adc a, b
            ld [de], a
            inc de
            pop hl
            pop bc
            dec b
            jr nz, .c
            ret

; ---- the base and the one before swapped (rf_base / rf_bc, rf_bk + rf_bpal / rf_bck)
rf_bswap:   ld hl, rf_base
            ld de, rf_bc
            ld b, 64
            call .sw
            ld hl, rf_bk
            ld de, rf_bck
            ld b, 5
.sw:        ld c, [hl]
            ld a, [de]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .sw
            ret

; ---- a map's sprites loaded (fld_gfx_spr): nothing kept
refl_new:   xor a                           ; (the tile set: rf_set lies under the battle's random
            ld [rf_set], a                  ;   table, and a value besides 0 / 4 pointed the
            ld a, $FF                       ;   reflection at people's tiles after any battle)
            ld [rf_key], a
            ld [rf_tc], a
            ld [rf_bk], a
            ld [rf_bcv], a
            ld [rf_lkv], a
            xor a
            ld [rf_pend], a
            ld [rf_vis], a
            ret
