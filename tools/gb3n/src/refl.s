; refl.s (CODE9): the party's reflection in the towns' water (owner, 2026-12-03: FF1's town water and
; reflection logic for all towns - FF1's tools/gbn/src/refl.s). On a town map with moving water
; (twater.py, M_ENT + 14), the leader's four sprites mirrored below the party's tile - its feet at the
; tile's lower edge, as standing at the water - and cut to the water pixel by pixel: each sprite's eight
; screen rows get the water under them from the map (map_at, the metatile's quarter, twater's mask of that
; tile), the sprite's tile is masked into a free sprite tile (VRAM bank 1 $F8-$FB / $FC-$FF, the set not
; shown) and sent in the next V-Blank (reflv.s rf_vbl), the OAM entries pointing at it from that frame
; on; a sprite over water only keeps its own tile, one over none is hidden. Its far row (the head)
; wavers a pixel (FF1's refl_wv). Colours: OBJ palettes 6 / 7 = the party's 0 / 1 blended into the
; water's colour - FF1's 3/8 of the sprite's at full strength, which rises over 12 frames while some of
; it shows and falls while none does. The entries go after the people's (oam_p), when there is room.
RF_STG     = $DC40              ; WRAM 1 (free above M_TT): the tiles made (4 x 16, aligned for the DMA)
RF_REC     = $DC80              ;   (wsel.s wt_now's record; refl's source tile: 18)
RF_OAM     = $DCA0              ;   the four entries made (16)
rf_pend    = $DCB0              ;   1 + the set whose tiles wait for the V-Blank (0: none)
rf_cur     = $DCB1              ;   the set the OAM shows
rf_lv      = $DCB2              ;   the strength, 0-12
rf_plv     = $DCB3              ;   the strength the palettes have
rf_cb      = $DCB4              ;   the walking character's graphics (SPR_BANK, high byte)
rf_i       = $DCB5              ;   the sprite being made
rf_nm      = $DCB6              ;   tiles made this frame
rf_vis     = $DCB7              ;   some part shown
rf_set     = $DCB8              ;   the set being made
rf_k       = $DCB9              ;   twater's table page (0 / 1)
rf_bx      = $DCBA              ;   the screen's map pixel (2 + 2: the party's - (72, 64))
rf_by      = $DCBC
rf_x0      = $DCBE              ;   the sprite's map pixel (2 + 2)
rf_y0      = $DCC0
rf_cls     = $DCC2              ;   the four tiles' water under it: columns a / b x rows c / d (4)
rf_m       = $DCC6              ;   its screen rows' water (8)
RF_W       = $DCCE              ;   the water's colour (2)
RF_SC      = $DCD0              ;   the party's colours 1-3 of OBJ 0 and 1 (12)
rf_xf      = $DCDC              ;   the sprite's X flip
rf_wave    = $DCDD              ;   the far row's waver this frame
TW_STG     = $DE40              ; the towns' water step staged (wsel.s tw_stage): its tiles (TW_MAX x 16, aligned),
TW_DST     = $DEA0              ;   their VRAM addresses (TW_MAX x 2), how many, the map's water entry it is for
tw_n       = $DEAC              ;   (WRAM 1, free between anim.s's an_ab and DG_COL)
tw_b       = $DEAD
tw_o       = $DEAE
TW_MAX     = 6

; ---- each frame (main.s main loop, after the people): the reflection's sprites at oam_p
rf_frame:   ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            call rf_go
            pop af
            ldh [rSVBK], a
            ret
rf_go:      call rf_cond
            jr nc, .off
            ld a, [rf_pend]                 ; (last frame's tiles not sent yet: none this frame)
            and a
            ret nz
            call rf_make
            ld a, [rf_vis]                  ; the strength
            and a
            ld hl, rf_lv
            ld a, [hl]
            jr z, .dn
            cp 12
            jr nc, .lv
            inc [hl]
            jr .lv
.dn:        and a
            jr z, .lv
            dec [hl]
.lv:        ld a, [rf_plv]
            cp [hl]
            call nz, rf_colsd
            ld a, [rf_lv]                   ; (0: none shown)
            and a
            jr nz, .put
            ld hl, RF_OAM
            ld [hl], a
            ld l, low(RF_OAM + 4)
            ld [hl], a
            ld l, low(RF_OAM + 8)
            ld [hl], a
            ld l, low(RF_OAM + 12)
            ld [hl], a
            jr .oam
.put:       ld a, [rf_nm]                   ; the tiles made: sent in the V-Blank (reflv.s)
            and a
            jr z, .oam
            ld a, [rf_set]
            inc a
            ld [rf_pend], a
.oam:       ld a, [oam_p]                   ; the entries after the people's
            ld e, a
            ld d, high(oam_buf)
            ld hl, RF_OAM
            ld b, 16
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ret
.off:       xor a
            ld [rf_lv], a
            ret

; C set when the reflection can show: a town's moving water, the party shown, room after the people
rf_cond:    ldh a, [is_world]
            and a
            ret nz
            ld a, [M_ENT + 14]
            and a
            ret z
            ld a, [pl_hide]
            bit 7, a
            ret nz
            ld a, [oam_buf]
            and a
            ret z
            ld a, [oam_p]
            cp 145
            ret

; the four sprites mirrored (RF_OAM) and cut to the water (rf_nm tiles made into set rf_set, rf_vis)
rf_make:    ld a, [rf_cur]
            xor 1
            ld [rf_set], a
            xor a
            ld [rf_nm], a
            ld [rf_vis], a
            ld a, [M_ENT + 15]
            rlca
            and 1
            ld [rf_k], a
            ld a, [ppx_pix]                 ; the screen's map pixel
            sub PX0
            ld [rf_bx], a
            ld a, [ppx_pix + 1]
            sbc a, 0
            ld [rf_bx + 1], a
            ld a, [ppy_pix]
            sub PY0
            ld [rf_by], a
            ld a, [ppy_pix + 1]
            sbc a, 0
            ld [rf_by + 1], a
            call rf_char
            ld a, [M_ENT + 14]
            ldh [wa_bk], a
            ldh a, [vbl_cnt]                ; the far row's waver (FF1's refl_wv)
            rrca
            rrca
            rrca
            and 7
            ld e, a
            ld d, 0
            ld hl, rf_wv
            add hl, de
            ld a, [hl]
            ld [rf_wave], a
            ld hl, oam_buf                  ; mirrored about the line 156 (the party's lowest row 76
            ld de, RF_OAM                   ;   onto 80): y' = 181 - y
            ld b, 0
.e:         ld a, [hl+]
            and a
            jr z, .y
            cpl
            add a, 182
.y:         ld [de], a
            inc de
            ld a, [hl+]                     ; x (the party's upper sprites, TL / TR: the far row)
            bit 0, b
            jr nz, .x
            ld c, a
            ld a, [rf_wave]
            add a, c
.x:         ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]                     ; attributes: flipped upside down, OBJ 6 / 7, in front
            xor $40
            ld c, a
            and $68
            ld [de], a
            ld a, c
            and 1
            or 6
            ld c, a
            ld a, [de]
            or c
            ld [de], a
            inc de
            inc b
            ld a, b
            cp 4
            jr nz, .e
            xor a
.s:         ld [rf_i], a
            call rf_one
            ld a, [rf_i]
            inc a
            cp 4
            jr nz, .s
            ret
rf_wv:      db 0, 1, 1, 1, 0, $FF, $FF, $FF

; the walking character's graphics: rf_cb (as select.s char_gfx)
rf_char:    ld a, [GS + $0E]
            ld l, a
            ld h, high(GS + $100)
            inc l
            inc l
            ld a, [hl]
            dec l
            dec l
            ld b, $16
            bit 5, a
            jr nz, .g
            inc b
            bit 3, a
            jr nz, .g
            ld a, [hl]
            and $3F
            ld b, a
.g:         ld a, b
            add a, $40
            ld [rf_cb], a
            ret

; sprite rf_i (RF_OAM + 4 i): its rows' water; all: as it is, none: hidden, some: its tile masked
rf_one:     ld a, [rf_i]
            add a, a
            add a, a
            add a, low(RF_OAM)
            ld l, a
            ld h, high(RF_OAM)
            ld a, [hl]
            and a
            ret z                           ; (hidden already)
            sub 16                          ; the sprite's map pixel: the screen's + (x - 8, y - 16)
            ld e, a
            ld a, [rf_by]
            add a, e
            ld [rf_y0], a
            ld a, [rf_by + 1]
            adc a, 0
            ld [rf_y0 + 1], a
            inc l
            ld a, [hl]
            sub 8
            ld e, a
            ld a, [rf_bx]
            add a, e
            ld [rf_x0], a
            ld a, [rf_bx + 1]
            adc a, 0
            ld [rf_x0 + 1], a
            inc l
            inc l
            ld a, [hl]
            and $20
            ld [rf_xf], a
            ld de, 0                        ; the four tiles: (a, c) (b, c) (a, d) (b, d)
            call rf_tile
            ld [rf_cls], a
            ld de, 8
            call rf_tile
            ld [rf_cls + 1], a
            ld de, $0800
            call rf_tile
            ld [rf_cls + 2], a
            ld de, $0808
            call rf_tile
            ld [rf_cls + 3], a
            ld a, [rf_y0]                   ; each screen row: its tile row, both tiles' masks, shifted
            and 7
            ld c, a                         ; C = the row in the tile
            ld b, 0                         ; B = the screen row
            ld hl, rf_m
.r:         push hl
            push bc
            ld hl, rf_cls
            bit 3, c
            jr z, .rc
            inc l
            inc l
.rc:        ld a, c
            and 7
            ld c, a
            ld a, [hl+]
            push hl
            call rf_mrow
            pop hl
            ld d, a                         ; D = column a's
            ld a, [hl]
            call rf_mrow
            ld e, a                         ; E = column b's
            ld a, [rf_x0]
            and 7
            jr z, .s0
.sh:        sla e                           ; (a << s | b >> (8 - s): the pair shifted left s)
            rl d
            dec a
            jr nz, .sh
.s0:        pop bc
            pop hl
            ld a, d
            ld [hl+], a
            inc c
            inc b
            ld a, b
            cp 8
            jr nz, .r
            ld hl, rf_m                     ; all water / none
            ld a, $FF
            ld b, 8
            ld c, 0
.al:        and [hl]
            ld d, a
            ld a, c
            or [hl]
            ld c, a
            ld a, d
            inc hl
            dec b
            jr nz, .al
            inc a
            jr z, .vis                      ; (all: the sprite as it is)
            ld a, c
            and a
            jr nz, .msk
            ld a, [rf_i]                    ; (none: hidden)
            add a, a
            add a, a
            add a, low(RF_OAM)
            ld l, a
            ld h, high(RF_OAM)
            ld [hl], 0
            ret
.msk:       call rf_mask
.vis:       ld a, 1
            ld [rf_vis], a
            ret

; A = the water class of the BG tile at the sprite's map pixel + (E, D) (rf_x0 / rf_y0): 0 none, 1 all,
; n twater's mask n - 2
rf_tile:    ld a, [rf_x0]
            add a, e
            ld e, a
            ld a, [rf_x0 + 1]
            adc a, 0
            ld b, a                         ; BE = x
            ld a, [rf_y0]
            add a, d
            ld d, a
            ld a, [rf_y0 + 1]
            adc a, 0
            ld c, a                         ; CD = y
            ld a, e                         ; the quarter: (y bit 3) 2 + (x bit 3)
            and 8
            rrca
            rrca
            rrca
            ld h, a
            ld a, d
            and 8
            rrca
            rrca
            or h
            add a, high(M_TL)
            push af
            ld a, e                         ; E = x >> 4 (& 63), D = y >> 4
            srl b
            rra
            srl b
            rra
            srl b
            rra
            srl b
            rra
            and 63
            ld e, a
            ld a, d
            srl c
            rra
            srl c
            rra
            srl c
            rra
            srl c
            rra
            and 63
            ld d, a
            call map_at
            ld l, a
            pop af
            ld h, a
            ld l, [hl]                      ; the tile
            ld a, [rf_k]
            add a, $41
            ld h, a
            ldh a, [wa_bk]
            jp rd_byte

; A = class, C = the row in the tile -> A = its mask row
rf_mrow:    and a
            ret z
            dec a
            jr nz, .m
            dec a                           ; ($FF)
            ret
.m:         dec a                           ; $4400 + $100 k + 8 (n - 2) + row
            add a, a
            add a, a
            add a, a
            add a, c
            ld l, a
            ld a, [rf_k]
            add a, $44
            ld h, a
            ldh a, [wa_bk]
            jp rd_byte

; sprite rf_i's tile masked by rf_m into set rf_set (upside down: tile row j at screen row 7 - j; X flip:
; the mask's bits reversed), the entry pointing at it
rf_mask:    ld a, [rf_i]
            add a, a
            add a, a
            add a, low(RF_OAM + 2)
            ld l, a
            ld h, high(RF_OAM)
            ld a, [hl]                      ; the party's tile -> its 16 bytes from ROM
            push hl
            swap a
            ld e, a
            and $0F
            ld d, a
            ld a, e
            and $F0
            ld l, a
            ld a, [rf_cb]
            add a, d
            ld h, a
            ld de, RF_REC
            ld bc, 16
            ld a, SPR_BANK
            call rd_copy
            pop hl
            ld a, [rf_set]                  ; the entry: tile $F8 + 4 set + i
            add a, a
            add a, a
            ld b, a
            ld a, [rf_i]
            add a, b
            add a, $F8
            ld [hl], a
            ld a, [rf_i]                    ; DE = RF_STG + 16 i
            swap a
            add a, low(RF_STG)
            ld e, a
            ld d, high(RF_STG)
            ld hl, RF_REC
            ld b, 0                         ; tile row j
.j:         ld a, 7
            sub b
            add a, low(rf_m)
            ld c, a
            push hl
            ld h, high(rf_m)
            ld l, c
            ld c, [hl]
            pop hl
            ld a, [rf_xf]
            and a
            jr z, .nf
            push bc
            ld a, c
            ld b, 8
.rv:        rr c
            rla
            dec b
            jr nz, .rv
            pop bc
            ld c, a
.nf:        ld a, [hl+]
            and c
            ld [de], a
            inc e
            ld a, [hl+]
            and c
            ld [de], a
            inc e
            inc b
            ld a, b
            cp 8
            jr nz, .j
            ld hl, rf_nm
            inc [hl]
            ret

; ---- OBJ palettes 6 / 7 at strength rf_lv: the party's colours 1-3 (RF_SC) blended into the water's
; (RF_W): each channel the water's + (the sprite's - the water's) lv / 32 (12: FF1's 3/8)
rf_colsd:   call rf_cols                    ; (during play: shown in the next V-Blank)
            ld a, 1
            ldh [pal_dirty], a
            ret
rf_cols:    ld a, [rf_lv]
            ld [rf_plv], a
            ld hl, RF_SC
            ld de, pal_sh + 64 + 48 + 2
            ld b, 3
            call .p
            ld de, pal_sh + 64 + 56 + 2
            ld b, 3
            jr .p
.p:         push bc
            ld a, [hl+]                     ; a colour: its channels
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            push de
            call rf_blend
            pop de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            pop hl
            pop bc
            dec b
            jr nz, .p
            ret
; BC = the sprite's colour -> HL = blended
rf_blend:   ld a, c                         ; red
            and 31
            ld d, a
            ld a, [RF_W]
            and 31
            call rf_ch
            ld [rf_x0], a                   ; (scratch)
            ld a, b                         ; green
            and 3
            ld d, a
            ld a, c
            srl d
            rra
            srl d
            rra
            srl d
            rra
            srl d
            rra
            srl d
            rra
            and 31
            ld d, a
            push de
            ld a, [RF_W + 1]
            and 3
            ld e, a
            ld a, [RF_W]
            srl e
            rra
            srl e
            rra
            srl e
            rra
            srl e
            rra
            srl e
            rra
            and 31
            pop de
            call rf_ch
            ld [rf_x0 + 1], a
            ld a, b                         ; blue
            rrca
            rrca
            and 31
            ld d, a
            ld a, [RF_W + 1]
            rrca
            rrca
            and 31
            call rf_ch
            add a, a                        ; HL = b << 10 | g << 5 | r
            add a, a
            ld h, a
            ld a, [rf_x0 + 1]
            swap a
            rlca
            ld l, a
            and 3
            or h
            ld h, a
            ld a, l
            and $E0
            ld l, a
            ld a, [rf_x0]
            or l
            ld l, a
            ret
; D = the sprite's channel, A = the water's -> A = water + (sprite - water) lv / 32
rf_ch:      push bc
            ld b, a
            ld a, d
            sub b
            ld c, 0                         ; C = 1: the sprite's darker
            jr nc, .p
            cpl
            inc a
            inc c
.p:         ld e, a                         ; |d| * lv
            push hl
            ld hl, 0
            ld d, 0
            ld a, [rf_lv]
            and a
            jr z, .z
.m:         add hl, de
            dec a
            jr nz, .m
.z:         ld a, l                         ; >> 5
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
            pop hl
            ld e, a
            ld a, c
            and a
            ld a, b
            jr nz, .n
            add a, e
            pop bc
            ret
.n:         sub e
            pop bc
            ret

; ---- the party's and the water's colours kept (main.s map_pals / select.s char_pal, ui.s u_closeb after
; the menus' palettes): RF_SC, RF_W; OBJ 6 / 7 written at the strength there is
rf_pal:     ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            ld a, [M_ENT + 14]
            and a
            jr z, .x
            ldh [wa_bk], a
            ld a, [M_ENT + 15]              ; the water's BG palette (twater: $4300 + $10 k)
            rlca
            and 1
            swap a
            ld l, a
            ld h, $43
            ldh a, [wa_bk]
            call rd_byte
            and 7
            add a, a
            add a, a
            add a, a
            add a, low(pal_sh + 4)          ; its colour 2
            ld l, a
            ld h, high(pal_sh)
            ld a, [hl+]
            ld [RF_W], a
            ld a, [hl]
            ld [RF_W + 1], a
            ld hl, pal_sh + 64 + 2          ; OBJ 0 / 1 colours 1-3
            ld de, RF_SC
            ld b, 3
.c:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld hl, pal_sh + 64 + 8 + 2
            ld de, RF_SC + 6
            ld b, 3
.c1:        ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c1
            call rf_cols
.x:         pop af
            ldh [rSVBK], a
            ret

; ---- (ui.s u_closeb, the screen black, the field's sprites in oam_buf: uflush.s fld_spr) the reflection
; at once: made, its tiles sent now by H-Blank DMA, so it fades in with the field
rf_now:     ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [rf_pend], a
            call rf_go
            ld a, [rf_pend]
            and a
            jr z, .x
            dec a
            ld [rf_cur], a
            ld de, $8F80
            jr z, .d
            ld e, $C0
.d:         ld hl, RF_STG
            ld a, 1
            ld [vc_blk], a
            ld b, 4
            call vcopy
            xor a
            ld [vc_blk], a
            ld [rf_pend], a
.x:         pop af
            ldh [rSVBK], a
            ret
