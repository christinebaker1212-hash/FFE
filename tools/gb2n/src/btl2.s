; FF2 native engine: battle, the screen (bank BTL2_BANK). Our own code: the approved layout
; (docs/ff2-gb-screens.md): the battlefield on BG rows 0-11 (FF2's nametable rows 6-17, x 20-159 ->
; GB x 0-139: SCX 20, SCY 48), the party's column at x 140 (back row 144), members at y 0 / 24 / 48
; / 72, the acting member a step forward; the window layer on rows 12-17 (WY 96): the monsters'
; names (cols 0-7, the commands over them), the party (cols 8-19: name, HP current/max, MP), messages
; over both in style A (attacker > target / hits or spell / damage / message). The windows are the
; menus' (ui.s, vwf.s: FF2's frame, the gradient on the Color, proportional letters), drawn in smap
; rows 12-17 with screen tiles $80-$DF; monster tiles $00-$7E at $9000 (one per FF2 tile and
; palette used, made at the battle's start from the graphics set, btldata.py), $7F blank; the
; members' sprites 6 tiles each at $20 + 6 k (FF2's pose tables, 0B/9288).

BS_MBLANK  = $7F            ; the battlefield's blank tile
BS_CHR     = $20            ; the members' sprite tiles
BS_OAM     = oam_buf + 4 * 8 ; the members' sprites (OAM 8-31)
BS_PALA    = 1              ; the monsters' Color palettes (FF2's palette 0 / 1)
BS_PALB    = 3
BS_WROW    = 12             ; the windows' first row
BS_SCX     = 20
BS_SCY     = 48

section wram, $DD90         ; (shared) the battle screen
c_on:       ds 4            ; the member is shown
c_pose:     ds 4            ; FF2's pose (1-8)
c_ldp:      ds 4            ; the pose whose tiles are loaded
c_x:        ds 4            ; position (screen pixels)
c_y:        ds 4
c_id:       ds 4            ; character id
c_pal:      ds 4            ; FF2's sprite palette (0 / 1)
bs_k:       ds 1            ; the command under the hand
bs_t0:      ds 1            ; targeting: on the monsters ($FF) / members (0); member; slot
bs_tc:      ds 1
bs_td:      ds 1
bs_te:      ds 1            ; (fight: front row only)
bs_n:       ds 1
bs_i:       ds 1
bs_map:     ds 1            ; the plain Game Boy: pal 0 members' re-coding (2 bits per index)
bs_line:    ds 44           ; a text being put together
bs_qln:     ds 1            ; the line the queue's messages use (3 after an action, 0 alone)

section bank BTL2_BANK, $4000
; ==== the battle's screen: the field fades out, everything is loaded with the LCD off, the monsters
; are shown, the battle's song, a fade in, the party comes in from the right
bs_open:    call bs_fadeout
            call bs_lcdoff
            ld hl, oam_buf
            ld bc, 160
            xor a
            call memset
            ld hl, $9800                    ; the battlefield blank, the window layer outside
            ld bc, $400
            ld a, BS_MBLANK
            call memset
            ld hl, $9C00
            ld bc, 32 * 6
            ld a, T_OUTS
            call memset
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $400
            ld a, BS_PALA
            call memset
            ld hl, $9C00
            ld bc, 32 * 6
            xor a
            call memset
            xor a
            ldh [rVBK], a
.nc:        ld a, UIGFX_BANK                ; the menus' shared tiles, FF2's hand (sprite tiles 0-3)
            ld hl, UG_SHARED
            ld de, $8E00
            ld bc, 32 * 16
            call far_copy
            ld a, UIGFX_BANK
            ld hl, UG_HAND
            ld de, $8000
            ld bc, 64
            call far_copy
            ld hl, $97F0                    ; the blank tile: colour 0 (the Color) / index 2 (black
            ld b, 8                         ;   on the plain Game Boy's BGP $36)
            ldh a, [is_cgb]
            ld c, a
.bl:        xor a
            ld [hl+], a
            ld a, c
            and a
            ld a, 0
            jr nz, .b0
            dec a
.b0:        ld [hl+], a
            dec b
            jr nz, .bl
            ld hl, tsum                     ; (the screen tiles hold something else now)
            ld bc, 2 * T_PRIV
            xor a
            call memset
            call bs_pals
            call bs_mtiles
            call bs_pinit
            xor a
            ld [gr_cur], a
            call bs_wbuild                  ; the names and the party
            call bs_wup
            ld a, BS_SCX
            ld [scx_v], a
            ldh [rSCX], a
            ld a, BS_SCY
            ld [scy_v], a
            ldh [rSCY], a
            ld a, 8 * BS_WROW
            ldh [rWY], a
            ld a, 7
            ldh [rWX], a
            ld a, 3
            ld [fade_lv], a
            call pal_upd
            ld a, $E3                       ; LCD on: window map $9C00, BG tiles $8800 mode
            ldh [rLCDC], a
            ld a, 1
            ld [menu_snd], a
            ld a, [gr_next]
            ld [gr_cur], a
            ld a, [b_cls]                   ; the song (0B/9306: a boss's unless the B battle)
            ld e, 0
            cp 9
            jr c, .s
            ld a, [b_id]
            bit 7, a
            jr nz, .s
            inc e
.s:         ld d, 0
            ld hl, BD_SONGS
            add hl, de
            ld a, BD11
            call far_byte
            ld [MZ + $E0], a
            ld a, 2                         ; fade in
.fi:        push af
            ld [fade_lv], a
            call pal_upd
            call wait_vbl
            call wait_vbl
            pop af
            dec a
            cp $FF
            jr nz, .fi
.in:        call wait_vbl                   ; the party comes in (2 px a frame)
            ld c, 0
            ld b, 0
.im:        ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            push hl
            ld a, b
            call bs_basex
            pop hl
            cp [hl]
            jr z, .id
            dec [hl]
            dec [hl]
            inc c
.id:        inc b
            ld a, b
            cp 4
            jr nz, .im
            push bc
            call bs_sprites
            pop bc
            ld a, c
            and a
            jr nz, .in
            ret

; ---- the battle over: fade out, the field takes over (it loads its map again)
bs_leave:   call bs_fadeout
            call bs_lcdoff
            xor a
            ld [gr_cur], a
            ld [gr_next], a
            ld [scx_v], a
            ld [scy_v], a
            ld hl, oam_buf
            ld bc, 160
            xor a
            call memset
            ld hl, tsum
            ld bc, 2 * T_PRIV
            xor a
            call memset
            xor a
            ld [menu_snd], a
            ld a, LCDC_UI                   ; (the LCD on again, black: the field draws its map)
            ldh [rLCDC], a
            ret

bs_fadeout: ld a, [fade_lv]
            cp 3
            ret nc
            inc a
.l:         push af
            ld [fade_lv], a
            call pal_upd
            call wait_vbl
            call wait_vbl
            pop af
            inc a
            cp 4
            jr nz, .l
            ret

; the LCD off in V-Blank
bs_lcdoff:  ldh a, [rLCDC]
            bit 7, a
            ret z
            di
.w:         ldh a, [rLY]
            cp 144
            jr c, .w
            cp 153
            jr nc, .w
            xor a
            ldh [rLCDC], a
            ei
            ret

; ---- palettes: the menus' (the window colour from Config), the monsters' (BG 1 / 3), the members'
; (OBJ 1 / 2); the plain Game Boy: BGP $36 (the monster tiles are shaded for it), OBP0 the hand,
; OBP1 from the members' palette 1, palette 0 members re-coded to it
bs_pals:    ld a, UIGFX_BANK
            ld hl, UG_PALS
            ld de, pal_buf
            ld bc, 128
            call far_copy
            FAR UI_BANK, cf_apply
            ld a, [b_pal]
            ld de, pal_buf + 8 * BS_PALA
            call bs_bgpal
            ld a, [b_pal + 1]
            ld de, pal_buf + 8 * BS_PALB
            call bs_bgpal
            ld a, $7E                       ; (0B/A08D: the members' palettes $7E, $7F)
            ld de, pal_buf + 64 + 8
            call bs_bgpal
            ld a, $7F
            ld de, pal_buf + 64 + 16
            call bs_bgpal
            xor a
            ld [bs_map], a
            ld a, $36
            ld [dmg_b0], a
            ld a, %00011000
            ld [dmg_o0], a
            ld a, $7F                       ; OBP1: the shades of palette $7F's colours 1-3
            call bs_shades
            ld a, b
            ld [bs_line + 1], a
            ld a, c
            ld [bs_line + 2], a
            ld a, d
            ld [bs_line + 3], a
            swap a                          ; OBP: index 3 bits 7-6, 2 bits 5-4, 1 bits 3-2
            add a, a
            add a, a
            ld e, a
            ld a, c
            swap a
            or e
            ld e, a
            ld a, b
            add a, a
            add a, a
            or e
            ld [dmg_o1], a
            ld a, $7E                       ; palette 0's colours: each to OBP1's index nearest in
            call bs_shades                  ;   shade (bs_map: 2 bits per index, index 0 kept)
            ld a, b
            ld [bs_line + 5], a
            ld a, c
            ld [bs_line + 6], a
            ld a, d
            ld [bs_line + 7], a
            ld e, 0
            ld c, 3                         ; index 3 down to 1
.m:         ld hl, bs_line + 4
            ld b, 0
            ld a, c
            ld e, a
            ld d, b
            add hl, de
            ld a, [hl]                      ; the shade wanted
            ld [bs_line + 8], a
            ld a, $FF
            ld [bs_line + 9], a             ; best distance
            ld d, 1                         ; best index
            ld b, 1
.c:         ld hl, bs_line
            ld a, l
            add a, b
            ld l, a
            ld a, [bs_line + 8]
            sub [hl]
            jr nc, .ab
            cpl
            inc a
.ab:        ld hl, bs_line + 9
            cp [hl]
            jr nc, .nb
            ld [hl], a
            ld d, b
.nb:        inc b
            ld a, b
            cp 4
            jr nz, .c
            ld a, [bs_map]                  ; (built from index 3 down)
            add a, a
            add a, a
            or d
            ld [bs_map], a
            dec c
            jr nz, .m
            ld a, [bs_map]                  ; index 0 -> 0
            add a, a
            add a, a
            ld [bs_map], a
            ld a, 1
            ld [pal_pend], a
            ret
; A = battle palette id: its colours 1-3 (00/9700, 9780, 9800) -> B, C, D shades (BX_SSH)
bs_shades:  ld e, a
            ld d, 0
            ld hl, BX_PAL1
            add hl, de
            call .one
            ld b, a
            ld hl, BX_PAL2
            add hl, de
            call .one
            ld c, a
            ld hl, BX_PAL3
            add hl, de
            call .one
            ld d, a
            ret
.one:       ld a, BX_BANK
            call far_byte
            and $3F
            push de
            ld e, a
            ld d, 0
            ld hl, BX_SSH
            add hl, de
            pop de
            ld a, BX_BANK
            jp far_byte
; A = battle palette id -> 4 RGB555 colours at DE (colour 0 black)
bs_bgpal:   push af
            ld a, $0F
            call bs_rgb
            pop af
            ld c, a
            ld b, 0
            ld hl, BX_PAL1
            add hl, bc
            call .one
            ld hl, BX_PAL2
            add hl, bc
            call .one
            ld hl, BX_PAL3
            add hl, bc
.one:       ld a, BX_BANK
            call far_byte
bs_rgb:     and $3F                         ; NES colour A -> RGB555 at DE (DE += 2)
            add a, a
            push bc
            ld c, a
            ld b, 0
            ld hl, BX_RGB
            add hl, bc
            ld a, BX_BANK
            call far_byte
            ld [de], a
            inc de
            inc hl
            ld a, BX_BANK
            call far_byte
            ld [de], a
            inc de
            pop bc
            ret

; ---- the monsters' tiles and map: per slot its class's tiles (classes 0-8: sequential from
; 0B/9FA5's first tile; bosses: 0B/8DDE maps, the block palettes 0B/9216), one Game Boy tile per
; (FF2 tile, palette) (the heap: a table of 2 x 224 entries)
bs_mtiles:  ld hl, heap
            ld bc, 2 * $E0
            ld a, $FF
            call memset
            xor a
            ld [bs_n], a                    ; the next tile id
            ld [bs_i], a
.slot:      ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            inc a
            jp z, .ns
            ld hl, b_cls
            add hl, de
            ld a, [hl]
            ld [z_00], a                    ; class
            ld hl, b_spal
            add hl, de
            ld a, [hl]
            ld [z_00 + 1], a                ; palette
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [z_00 + 2], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [z_00 + 3], a
            ld hl, b_x                      ; the map cell: $9800 + 32 (y - 6) + x
            add hl, de
            ld a, [hl]
            ld [z_00 + 4], a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            ld [z_00 + 5], a
            ld a, [z_00]
            cp 9
            jr c, .norm
            sub 9                           ; a boss: its map (0B/8DDE + $90 (c - 9))
            ld e, a
            ld d, 0
            ld h, 0
            ld l, a
            add hl, hl                      ; x $90 = x 144
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            add hl, hl
            add hl, hl
            add hl, hl
            pop de
            add hl, de
            ld de, $4DDE
            add hl, de
            jr .map
.norm:      ld e, a                         ; first tile (0B/9FA5)
            ld d, 0
            ld hl, $5FA5
            add hl, de
            ld a, BD11
            call far_byte
            ld [z_00 + 6], a
            ld hl, 0
.map:       ld a, l                         ; (z_00 + 8: the boss map pointer; 0: sequential)
            ld [z_00 + 8], a
            ld a, h
            ld [z_00 + 9], a
            xor a
            ld [z_00 + 7], a                ; row
.row:       xor a
            ld [bs_line], a                 ; column
.col:       ld a, [z_00 + 9]
            and a
            jr z, .seq
            ld a, [z_00 + 8]
            ld l, a
            ld a, [z_00 + 9]
            ld h, a
            ld a, BD11
            call far_byte
            inc hl
            ld c, a
            ld a, l
            ld [z_00 + 8], a
            ld a, h
            ld [z_00 + 9], a
            call bs_bpal                    ; the boss block's palette -> z_00 + 1
            ld a, c
            jr .tile
.seq:       ld a, [z_00 + 6]
            ld c, a
            inc a
            ld [z_00 + 6], a
            ld a, c
.tile:      call bs_tid                     ; A = FF2 tile -> the Game Boy tile id
            ld c, a
            ld a, [z_00 + 7]                ; the cell: $9800 + 32 (y + row) + x + column (SCY 48)
            ld l, a
            ld a, [z_00 + 5]
            add a, l
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [z_00 + 4]
            ld e, a
            ld a, [bs_line]
            add a, e
            ld e, a
            ld d, $98
            add hl, de
            ld [hl], c
            ldh a, [is_cgb]
            and a
            jr z, .na
            ld a, 1
            ldh [rVBK], a
            ld a, [z_00 + 1]
            and a
            ld a, BS_PALA
            jr z, .pa
            ld a, BS_PALB
.pa:        ld [hl], a
            xor a
            ldh [rVBK], a
.na:        ld a, [bs_line]
            inc a
            ld [bs_line], a
            ld hl, z_00 + 2
            cp [hl]
            jp nz, .col
            ld a, [z_00 + 7]
            inc a
            ld [z_00 + 7], a
            ld hl, z_00 + 3
            cp [hl]
            jp nz, .row
.ns:        ld a, [bs_i]
            inc a
            ld [bs_i], a
            cp 8
            jp nz, .slot
            ret
; the boss block's palette (0B/9216 + 9 (class - 9)): block (row / 2) x (width / 2) + column / 2
bs_bpal:    push bc
            ld a, [z_00 + 7]
            srl a
            ld b, a
            ld a, [z_00 + 2]
            srl a
            ld e, a
            ld d, b
            push de
            call bmul8                       ; HL = (row / 2) (width / 2)
            pop de
            ld a, [bs_line]
            srl a
            add a, l
            ld c, a                         ; block
            srl a
            srl a
            ld e, a
            ld a, [z_00]
            sub 9
            ld b, a
            add a, a
            add a, a
            add a, a
            add a, b
            add a, e
            ld e, a
            ld d, 0
            ld hl, $5216
            add hl, de
            ld a, BD11
            call far_byte
            ld b, a
            ld a, c                         ; 2 bits, the first block in the top bits
            and 3
            inc a
.sh:        rlc b
            rlc b
            dec a
            jr nz, .sh
            ld a, b
            and 1
            ld [z_00 + 1], a
            pop bc
            ret
; A = FF2 tile ($20-$FF; lower: blank) with palette z_00 + 1 -> A = its Game Boy tile (loaded now
; if new: from the converted graphics set; the plain Game Boy: shaded by the palette)
bs_tid:     cp $20
            jr c, .blank
            sub $20
            ld e, a
            ld d, 0
            ld a, [b_gset]                  ; the same pixels as an earlier tile (BX_CANON + 224 set)
            ld h, a
            ld l, 0
            swap a
            add a, a
            ld c, a
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc a, 0
            ld h, a
            add hl, de
            ld de, BX_CANON
            add hl, de
            ld a, BX_BANK
            call far_byte
            and a
            jr z, .blank
            sub $20
            ld e, a                         ; E = canonical tile - $20
            ld l, a
            ld h, 0
            add hl, hl
            ld a, [z_00 + 1]
            or l
            ld l, a
            ld bc, heap
            add hl, bc
            ld a, [hl]
            cp $FF
            ret nz
            ld a, [bs_n]
            cp BS_MBLANK
            jr nc, .blank
            ld [hl], a
            inc a
            ld [bs_n], a
            dec a
            push af
            ld l, e                         ; the source: BGFX bank (set / 4), (set & 3) $0E00 + 16 t
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [b_gset]
            and 3
            ld b, a
            add a, a
            add a, a
            add a, a
            add a, b
            add a, b
            add a, b
            add a, b
            add a, b
            add a, b                        ; x 14 ($0E)
            add a, h
            add a, $40
            ld h, a
            ld de, bs_line + 16
            ld bc, 16
            ld a, [b_gset]
            srl a
            srl a
            add a, BGFX_BANK
            call far_copy
            ldh a, [is_cgb]
            and a
            jr nz, .cp
            ld a, [z_00 + 1]                ; the shade map: BX_SHADE + 8 bid + 4 pal
            ld e, a
            ld a, [b_id]
            and $7F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, e
            add a, a
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld de, BX_SHADE + 3
            add hl, de
            ld e, 0
            ld b, 4
.sm:        ld a, BX_BANK
            call far_byte
            dec hl
            sla e
            sla e
            or e
            ld e, a
            dec b
            jr nz, .sm
            ld hl, bs_line + 16
            ld b, 8
.rc:        push bc
            push de
            ld c, [hl]
            inc hl
            ld b, [hl]
            dec hl
            call recode
            ld [hl+], a
            ld [hl], d
            inc hl
            pop de
            pop bc
            dec b
            jr nz, .rc
.cp:        pop af
            push af
            ld l, a                         ; VRAM $9000 + 16 id
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9000
            add hl, de
            ld d, h
            ld e, l
            ld hl, bs_line + 16
            ld bc, 16
            call vram_copy
            pop af
            ret
.blank:     ld a, BS_MBLANK
            ret

; ---- the party: ids, palettes, poses from status, positions (off the screen to the right), tiles
bs_pinit:   xor a
.m:         ld [bs_i], a
            ld e, a
            ld d, 0
            rrca                            ; character id: record 1 + 0 (low nibble)
            rrca
            and $C0
            ld l, a
            ld h, high(save_page) + 1
            ld a, [hl]
            and $0F
            ld hl, c_id
            add hl, de
            ld [hl], a
            ld c, a                         ; palette: 0B/925A bit
            ld hl, BD_CHPAL
            cp 8
            jr c, .lo
            inc hl
            sub 8
.lo:        ld b, a
            ld a, BD11
            call far_byte
            inc b
.sh:        dec b
            jr z, .sd
            rrca
            jr .sh
.sd:        and 1
            ld hl, c_pal
            add hl, de
            ld [hl], a
            ld hl, c_on                     ; shown (the fourth member: unless away)
            add hl, de
            ld [hl], 1
            ld a, e
            cp 3
            jr nz, .on
            ld a, [save_page + $2F5]
            bit 7, a
            jr z, .on
            ld [hl], 0
.on:        ld a, e
            ld hl, c_y                      ; y 24 k
            add hl, de
            add a, a
            add a, a
            add a, a
            ld b, a
            add a, a
            add a, b
            ld [hl], a
            ld hl, c_x
            add hl, de
            ld [hl], 168
            ld hl, c_ldp
            add hl, de
            ld [hl], 0
            ld a, e
            call bs_spose
            ld a, [bs_i]
            inc a
            cp 4
            jr nz, .m
            ret
; A = member: its standing pose by status (dead: lying; ailments or low HP: kneeling) and tiles
bs_spose:   ld [bs_i], a
            call ent
            ld de, 8
            add hl, de
            ld a, [hl+]
            ld c, 1
            bit 7, a
            jr nz, .dead
            and $7E
            jr nz, .kn
            ld a, [hl]
            and $FE
            jr z, .s
.kn:        ld c, 7
            jr .s
.dead:      ld c, 8
.s:         ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld [hl], c
            ; fall through
; member bs_i: its pose's six tiles (0B/9288 + 6 (pose - 1)) from its graphics (BX_CHR + 512 id)
bs_ptile:   ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            ld hl, c_ldp
            add hl, de
            cp [hl]
            ret z
            ld [hl], a
            dec a
            ld c, a
            add a, a
            add a, c
            add a, a
            ld c, a                         ; 6 (pose - 1)
            ld hl, c_id
            add hl, de
            ld a, [hl]
            add a, a
            add a, high(BX_CHR)
            ld [bs_line + 40], a            ; the graphics' high byte
            ld b, 0
.t:         push bc
            ld hl, $5288                    ; 0B/9288
            ld e, c
            ld d, 0
            add hl, de
            ld a, BD11
            call far_byte
            swap a                          ; 16 index
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld a, [bs_line + 40]
            add a, h
            ld h, a
            pop bc
            push bc
            ld a, b
            swap a
            ld e, a
            ld d, 0
            push hl
            ld hl, rowbuf
            add hl, de
            ld d, h
            ld e, l
            pop hl
            push bc
            ld bc, 16
            ld a, BX_BANK
            call far_copy
            pop bc
            pop bc
            inc c
            inc b
            ld a, b
            cp 6
            jr nz, .t
            ldh a, [is_cgb]                 ; the plain Game Boy: palette 0 re-coded to OBP1
            and a
            jr nz, .up
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pal
            add hl, de
            ld a, [hl]
            and a
            jr nz, .up
            ld hl, rowbuf
            ld b, 48
.rc:        push bc
            ld c, [hl]
            inc hl
            ld b, [hl]
            dec hl
            ld a, [bs_map]
            ld e, a
            call recode
            ld [hl+], a
            ld [hl], d
            inc hl
            pop bc
            dec b
            jr nz, .rc
.up:        ld a, [bs_i]                    ; VRAM $8000 + 16 ($20 + 6 k)
            ld e, a
            add a, a
            add a, e
            add a, a
            add a, BS_CHR
            ld l, a
            ld h, $08
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld hl, rowbuf
            ld bc, 96
            jp vram_copy

; A = member -> A = its x when standing (front 140, back 144)
bs_basex:   rrca
            rrca
            and $C0
            ld l, a
            ld h, high(save_page) + 2
            ld a, l
            add a, $35
            ld l, a
            ld a, [hl]
            rrca
            ld a, 140
            ret nc
            ld a, 144
            ret

; ---- the members' sprites (OAM 8-31): 2 x 3 (lying: 3 x 2), attributes: Color palette 1 / 2
bs_sprites: ld hl, BS_OAM
            xor a
.m:         ld [bs_i], a
            ld e, a
            ld d, 0
            push hl
            ld hl, c_on
            add hl, de
            ld a, [hl]
            pop hl
            and a
            jr z, .hide
            push hl
            ld hl, c_pal
            add hl, de
            ld a, [hl]
            and a
            ld b, $11                       ; (palette 0 members: OBJ 1, OBP1 after re-coding)
            jr z, .p0
            ld b, $12
.p0:        ld hl, c_x
            add hl, de
            ld c, [hl]
            ld hl, c_y
            add hl, de
            ld a, [hl]
            ld [bs_line + 41], a
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            ld [bs_line + 42], a
            ld a, e                         ; first tile
            add a, a
            add a, e
            add a, a
            add a, BS_CHR
            ld e, a
            pop hl
            ld d, 0                         ; sprite 0-5
.s:         push de
            ld a, [bs_line + 42]
            cp 8
            jr z, .lying
            ld a, d                         ; 2 x 3: x + 8 (d & 1), y + 8 (d / 2)
            and 1
            add a, a
            add a, a
            add a, a
            ld e, a
            ld a, d
            srl a
            add a, a
            add a, a
            add a, a
            jr .put
.lying:     ld a, d                         ; 3 x 2: x - 4 + 8 (d % 3), y + 8 + 8 (d / 3)
            ld e, 0
.dv:        cp 3
            jr c, .dd
            sub 3
            inc e
            jr .dv
.dd:        add a, a
            add a, a
            add a, a
            sub 4
            ld d, e
            ld e, a
            ld a, d
            inc a
            add a, a
            add a, a
            add a, a
.put:       push bc
            ld b, a
            ld a, [bs_line + 41]
            add a, b
            add a, 16
            ld [hl+], a
            ld a, c
            add a, e
            add a, 8
            ld [hl+], a
            pop bc
            pop de
            ld a, e
            add a, d
            ld [hl+], a
            ld a, b
            ld [hl+], a
            inc d
            ld a, d
            cp 6
            jr nz, .s
            jr .n
.hide:      ld b, 24
            xor a
.h:         ld [hl+], a
            dec b
            jr nz, .h
.n:         ld a, [bs_i]
            inc a
            cp 4
            jp nz, .m
            ret

; ---- the windows ------------------------------------------------------------------------------
; a fresh set of windows on rows 12-17 (smap): nothing drawn yet
bs_wnew:    ld hl, smap + 32 * BS_WROW
            ld bc, 32 * 6
            ld a, T_OUTS
            call memset
            xor a
            ld [wl_n], a
            ld [dl_n], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ret
; the idle windows: the monsters' names (cols 0-7) and the party (cols 8-19)
bs_wbuild:  call bs_wnew
            call bs_wnames
            jp bs_wparty
bs_wnames:  ld bc, 0 * 256 + BS_WROW        ; names: the distinct monsters alive, slot order
            ld de, 8 * 256 + 6
            FAR UI_BANK, win
            xor a
            ld [bs_i], a
            ld [bs_n], a
.l:         ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .n
            ld c, a                         ; already listed (an earlier slot with this monster)?
            ld b, e
            ld hl, b_slot
.d:         ld a, b
            and a
            jr z, .new
            ld a, [hl+]
            cp c
            jr z, .n
            dec b
            jr .d
.new:       ld a, [bs_n]
            cp 4
            jr nc, .n
            ld a, c
            ld hl, BT_MON
            call bs_str
            ld a, [bs_n]
            add a, BS_WROW + 1
            ld c, a
            ld b, 7
            ld hl, bs_line
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx
            ld hl, bs_n
            inc [hl]
.n:         ld a, [bs_i]
            inc a
            ld [bs_i], a
            cp 8
            jr nz, .l
            ret
bs_wparty:  ld bc, 8 * 256 + BS_WROW        ; the party: name, HP current/max, MP
            ld de, 12 * 256 + 6
            FAR UI_BANK, win
            xor a
.m:         ld [bs_i], a
            ld e, a
            ld d, 0
            ld hl, c_on
            add hl, de
            ld a, [hl]
            and a
            jp z, .n
            ld a, e                         ; the name (record 1 + 2, 6 letters)
            rrca
            rrca
            and $C0
            add a, 2
            ld l, a
            ld h, high(save_page) + 1
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, 73
            ld e, 6
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx_n
            ld a, [bs_i]
            call ent
            ld de, $0A
            add hl, de
            push hl
            ld de, $0E - $0A                ; HP current / max (dead: Dead for the maximum)
            add hl, de
            ld a, [hl+]
            ld [bs_line + 2], a
            ld a, [hl]
            ld [bs_line + 3], a
            pop hl
            ld a, [hl+]
            ld [bs_line], a
            ld a, [hl]
            ld [bs_line + 1], a
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, 134
            ld hl, bs_line
            ld a, S_WHITE | S_RIGHT | S_COND
            FAR UI_BANK, tx_cm
            ld a, [bs_i]                    ; MP
            call ent
            ld de, $0C
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, 151
            ld a, S_DIM | S_RIGHT | S_COND
            FAR UI_BANK, tx_num
.n:         ld a, [bs_i]
            inc a
            cp 4
            jp nz, .m
            ret
; A = string id, HL = its table (BT bank) -> bs_line (0-terminated)
bs_str:     ld e, a
            ld d, 0
            add hl, de
            add hl, de
            ld a, BT_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, BT_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, bs_line
; HL (BT bank) -> DE, up to its 0 (DE left at the 0)
bs_cat:     ld a, BT_BANK
            call far_byte
            ld [de], a
            and a
            ret z
            inc hl
            inc de
            ld a, e
            cp low(bs_line + 38)
            jr nz, bs_cat
            xor a
            ld [de], a
            ret
; the windows drawn: texts to tiles ($80-$DF), the Color's gradient, rows 12-17 -> the window layer
bs_wup:     ld hl, smap + 32 * BS_WROW      ; the windows first without their texts (no old text
            ld de, $9C00                    ;   shown on tiles being drawn again)
            call bs_rows
bs_wup2:    ld a, $80
            ld [vw_base], a
            ld a, $E0
            ld [vw_cap], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            xor a
            ld [vw_base], a
            ld [vw_cap], a
            FAR UI_BANK, gr_build
            ld hl, smap + 32 * BS_WROW
            ld de, $9C00
            call bs_rows
            ldh a, [is_cgb]
            and a
            jr z, .g
            ld a, 1
            ldh [rVBK], a
            ld hl, sattr + 32 * BS_WROW
            ld de, $9C00
            call bs_rows
            xor a
            ldh [rVBK], a
.g:         call wait_vbl
            ld a, [gr_next]
            ld [gr_cur], a
            ret
bs_rows:    ld c, 6
.r:         push bc
            push hl
            push de
            ld bc, 20
            call vram_copy
            pop de
            pop hl
            ld bc, 32
            add hl, bc
            push hl
            ld h, d
            ld l, e
            add hl, bc
            ld d, h
            ld e, l
            pop hl
            pop bc
            dec c
            jr nz, .r
            ret

; ---- the party window again (HP, MP after a round)
bs_party:   call bs_wbuild
            jp bs_wup
bs_windows: ret                             ; (drawn by bs_open)

; ---- 0C/9187: member z_9E's command. Dead or stone: none; confused: fights a random member;
; paralyzed, asleep or confused: no choice. Fight: a target (0B/A6A2); Run; B: the member before
bs_command: ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_cf1
            add hl, de
            ld [hl], 0
            ld hl, b_cf2
            add hl, de
            ld [hl], 0
            ld a, [z_9E]
            call ent
            ld de, 8
            add hl, de
            ld a, [hl+]
            and $C0
            jr nz, .skip
            ld a, [hl]                      ; status 2
            bit 7, a
            jr z, .nc
            push af
            ld b, 0
            ld a, 3
            call brnd
            ld b, a
            ld a, [z_9E]
            call ent
            ld de, $2A
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], b
            pop af
.nc:        and $C8
            jr nz, .skip
            ld a, [z_9E]                    ; a step forward
            call bs_step
            xor a
            ld [bs_k], a
            call bs_cmdwin
.in:        call bs_cmdhand
            call wait_frame
            ld a, [pad_new]
            bit 0, a
            jr nz, .a
            bit 1, a
            jr nz, .b
            ld b, a
            ld a, [bs_k]
            bit 6, b
            jr z, .d
            dec a
.d:         bit 7, b
            jr z, .s
            inc a
.s:         and 3
            ld [bs_k], a
            jr .in
.a:         ld a, [bs_k]
            and a
            jr z, .fight
            cp 1
            jr z, .run
            ld a, SFX_ERR                   ; (Magic, Gear: not yet)
            call snd_err
            jr .in
.run:       ld a, [z_9E]                    ; 0C/9486
            call ent
            ld de, $2A
            add hl, de
            ld [hl], $FE
            jr .done
.fight:     ld a, [z_9E]                    ; 0C/945A: fight, a target
            call ent
            ld de, $2A
            add hl, de
            ld [hl], 0
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_patk
            add hl, de
            inc [hl]
            call bs_target
            jr nc, .done
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_patk
            add hl, de
            dec [hl]
            jr .in
.done:      call bs_handoff
            ld a, [z_9E]
            call bs_back
.skip:      ld hl, z_9E
            inc [hl]
            ret
.b:         call bs_handoff                 ; the member before (skipping those with no choice)
            ld a, [z_9E]
            call bs_back
.bk:        ld a, [z_9E]
            and a
            ret z
            dec a
            ld [z_9E], a
            call ent
            ld de, 8
            add hl, de
            ld a, [hl+]
            and $C0
            jr nz, .bk
            ld a, [hl]
            and $C8
            jr nz, .bk
            ret
; the command window over the names
bs_cmdwin:  call bs_wnew
            ld bc, 0 * 256 + BS_WROW
            ld de, 8 * 256 + 6
            FAR UI_BANK, win
            xor a
.l:         ld [bs_i], a
            ld hl, BT_MSG
            call bs_str
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, 16
            ld hl, bs_line
            ld a, S_WHITE
            FAR UI_BANK, tx
            ld a, [bs_i]
            inc a
            cp 4
            jr nz, .l
            call bs_wparty
            jp bs_wup
bs_cmdhand: ld a, [bs_k]
            add a, BS_WROW + 1
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, -3 & $FF                  ; (over the window's left frame)
            jr bs_hand
bs_handoff: ld b, $FF
bs_hand:    FAR UI_BANK, hand_at
            ret
; the command window closed: the names again
bs_cmdoff:  call bs_handoff
            call bs_wbuild
            jp bs_wup

; A = member: a step forward (8 px, the walking pose) / back to its place
bs_step:    ld [bs_i], a
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            cp 8
            ret z
            ld [hl], 2
            call bs_ptile
            ld b, 4
.l:         push bc
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            dec [hl]
            dec [hl]
            call bs_sprites
            call wait_frame
            pop bc
            dec b
            jr nz, .l
            ret
bs_back:    ld [bs_i], a
            call bs_basex
            ld c, a
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld [hl], c
            ld a, [bs_i]
            call bs_spose
            jp bs_sprites

; ---- 0B/A6A2 (fight): a target: the front-row monsters, or the members (FF2's cursor rules):
; up / down a slot, left / right two slots; past the first or last column: the members. A: carry
; clear and the target set (+$2B); B: carry
bs_target:  ld a, $FF
            ld [bs_t0], a
            ld [bs_te], a
            ld a, 7                         ; the last front-row monster
.f:         ld [bs_td], a
            call bs_mok
            jr nc, .go
            ld a, [bs_td]
            dec a
            bit 7, a
            jr z, .f
            xor a
            ld [bs_td], a
.go:        xor a
            ld [bs_tc], a
.loop:      call bs_thand
            call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 0, b
            jp nz, .a
            bit 1, b
            jp nz, .b
            ld a, [bs_t0]
            and a
            jp z, .chars
            bit 7, b                        ; on the monsters
            jr nz, .down
            bit 6, b
            jr nz, .up
            bit 4, b
            jr nz, .right
            bit 5, b
            jr nz, .left
            jr .loop
.up:        ld a, [bs_td]
            and a
            jr z, .loop
            dec a
            call .try
            jr .up2
.up2:       jr .loop
.down:      ld a, [bs_td]
            cp 7
            jr nc, .loop
            inc a
            call .try
            jr .loop
.right:     ld a, [bs_td]
            add a, 2
            cp 8
            jr nc, .tochr
            call .try
            jr .loop
.left:      ld a, [bs_td]
            sub 2
            jr c, .tochrl
            call .try
            jr .loop
.tochr:     xor a
            ld [bs_t0], a
            ld [bs_tc], a
            jr .loop
.tochrl:    xor a
            ld [bs_t0], a
            ld a, 3
            ld [bs_tc], a
            jr .loop
.try:       push af                         ; A = a slot: taken if a monster (fight: front row)
            call bs_mok
            jr c, .tn
            pop af
            ld [bs_td], a
            ret
.tn:        pop af
            ret
.chars:     ld a, [bs_tc]
            bit 6, b
            jr z, .cd
            dec a
.cd:        bit 7, b
            jr z, .cs
            inc a
.cs:        and 3
            ld [bs_tc], a
            ld a, b
            and $30
            jp z, .loop
            ld a, $FF
            ld [bs_t0], a
            jp .loop
.a:         ld a, [bs_t0]
            and a
            ld a, [bs_tc]
            jr z, .set
            ld a, [bs_td]
            or $80
.set:       ld b, a
            ld a, [z_9E]
            call ent
            ld de, $2B
            add hl, de
            ld [hl], b
            and a
            ret
.b:         scf
            ret
; A = slot: carry when no monster there (or, fighting, in the back row)
bs_mok:     ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .no
            ld hl, b_rowf
            add hl, de
            ld a, [hl]
            and a
            jr nz, .no
            and a
            ret
.no:        scf
            ret
; the hand on the target: left of the monster's middle, or of the member
bs_thand:   ld a, [bs_t0]
            and a
            jr z, .c
            ld a, [bs_td]
            ld e, a
            ld d, 0
            ld hl, b_x
            add hl, de
            ld a, [hl]
            add a, a
            add a, a
            add a, a
            sub BS_SCX + 12
            jr nc, .x
            xor a
.x:         ld b, a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            add a, a
            add a, a
            ld c, a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            sub 6
            add a, a
            add a, a
            add a, a
            add a, c
            sub 8
            ld c, a
            jp bs_hand
.c:         ld a, [bs_tc]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            sub 14
            ld b, a
            ld hl, c_y
            add hl, de
            ld a, [hl]
            add a, 4
            ld c, a
            jp bs_hand
; ---- messages ---------------------------------------------------------------------------------
; the full-width message window (rows 12-17), lines 0-3 from bs_l0 .. (texts in WRAM)
bs_mwin:    call bs_wnew
            ld bc, 0 * 256 + BS_WROW
            ld de, 20 * 256 + 6
            FAR UI_BANK, win
            ret
; A = line (0-3), HL = text (WRAM): drawn on the message window
bs_mline:   add a, BS_WROW + 1
            ld c, a
            ld b, 8
            ld a, S_WHITE
            FAR UI_BANK, tx
            ret
bs_mlinec:  add a, BS_WROW + 1              ; (condensed letters: the long messages)
            ld c, a
            ld b, 8
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx
            ret
; A = message id: alone in the window for 32 frames (the strike-first messages)
bs_msg1:    push af
            call bs_mwin
            pop af
            ld hl, BT_MSG
            call bs_str
            xor a
            ld hl, bs_line
            call bs_mlinec
            call bs_wup
            ld b, 32
            call bs_wait
            jp bs_party
; the queue's messages, one after another (0C/AB0D), then the idle windows
bs_msgq:    call bs_mwin
            xor a
            ld [bs_qln], a
            call bs_queue
            jp bs_party
bs_wait:    push bc
            call wait_frame
            pop bc
            dec b
            jr nz, bs_wait
            ret
; the message queue shown (FF2's order: from the last one added; an entry with bit 7 follows the one
; before it on the same line), each on line 3 for the message speed's frames
bs_queue:   ld a, [b_msgq]
            cp $FF
            jr nz, .go
            ld a, [z_AB]
            ld b, a
            jp bs_wait
.go:        ld a, [z_AD]
            and a
            jr z, .one
            dec a
            ld [z_AD], a
.one:       ld a, [z_AD]
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .nx
            call bs_mtext                   ; -> bs_line
            ld a, [bs_qln]                  ; (the line's cells blank first)
            inc a
            add a, BS_WROW
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, smap + 1
            add hl, de
            ld b, 18
            ld a, T_BLANK
.bl:        ld [hl+], a
            dec b
            jr nz, .bl
            call bs_mclr3
            ld a, [bs_qln]
            ld hl, bs_line
            call bs_mlinec
            call bs_wup
            ld a, [b_mesc]                  ; a monster ran: taken off now
            and a
            jr z, .w
            xor a
            ld [b_mesc], a
            ld a, [b_actm]
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld [hl], $FF
            ld hl, b_slot2
            add hl, de
            set 7, [hl]
            ld a, e
            call bs_mgone
            ld hl, b_left
            dec [hl]
.w:         ld a, [z_AB]
            ld b, a
            call bs_wait
.nx:        ld a, [z_AD]
            and a
            jr nz, .go
            ret
; drop line 3's text items (a new message replaces the last)
bs_mclr3:   ld a, [bs_qln]
            add a, BS_WROW + 1
            ld c, a
            ld a, [dl_n]
            and a
            ret z
            ld b, a
            ld hl, dl + 2
.l:         ld a, [hl]
            cp c
            jr nz, .n
            dec hl
            dec hl
            ld [hl], 0
            inc hl
            inc hl
.n:         ld de, 8
            add hl, de
            dec b
            jr nz, .l
            ret
; A = a queue entry -> bs_line: names first for $15 (the target monster), $16 / $17 (a member)
bs_mtext:   bit 7, a
            jr nz, .cont
            ld c, a
            cp $15
            jr nz, .n15
            ld a, [z_E3]
            and $7F
            ld hl, BT_MON
            call bs_str
            jr .msg
.n15:       cp $16
            jr z, .mem
            cp $17
            jr nz, .plain
.mem:       ld a, [z_E3]
            and 3
            ld de, bs_line
            call bs_ename
.msg:       push de
            ld a, c
            ld hl, BT_MSG
            call bs_sid
            pop de
            jp bs_cat
.plain:     ld a, c
            ld hl, BT_MSG
            jp bs_str
.cont:      and $7F                         ; the entry before, then this one
            ld c, a
            ld a, [z_AD]
            dec a
            ld [z_AD], a
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld a, [hl]
            push bc
            ld hl, BT_MSG
            call bs_str
            pop bc
            jr .msg
; A = string id, HL = table -> HL = the string (BT bank)
bs_sid:     ld e, a
            ld d, 0
            add hl, de
            add hl, de
            ld a, BT_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, BT_BANK
            call far_byte
            ld h, a
            ld l, e
            ret
; A = member -> bs_line = its name (6 letters, trailing blanks dropped); DE at the end
bs_mname:   and 3
            rrca
            rrca
            add a, 2
            ld l, a
            ld h, high(save_page) + 1
            ld de, bs_line + 30
            ld b, 6
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
.t:         dec de
            ld a, [de]
            cp $FF
            jr z, .t
            inc de
            xor a
            ld [de], a
            ret
; A = slot: the monster taken off the battlefield (its cells blank, row by row)
bs_mgone:   ld e, a
            ld d, 0
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [z_00 + 2], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [z_00 + 3], a
            ld hl, b_x
            add hl, de
            ld a, [hl]
            ld [z_00 + 4], a
            ld hl, b_y
            add hl, de
            ld l, [hl]
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [z_00 + 4]
            ld e, a
            ld d, $98
            add hl, de
            push hl
            ld hl, bs_line + 20             ; a row of blanks
            ld b, 20
            ld a, BS_MBLANK
.f:         ld [hl+], a
            dec b
            jr nz, .f
            pop de                          ; DE = the first cell
.r:         push de
            ld hl, bs_line + 20
            ld a, [z_00 + 2]
            ld c, a
            ld b, 0
            call vram_copy
            call wait_frame
            pop de
            ld a, [z_00 + 3]
            dec a
            ld [z_00 + 3], a
            ret z
            ld a, e
            add a, 32
            ld e, a
            jr nc, .r
            inc d
            jr .r

; ---- 0C/A98C: an action shown (style A): attacker > target / hits or spell / damage or Miss /
; the messages; the monsters killed taken off (0C/AAA7); the windows back
bs_show:    ld a, [z_E1]
            cp $FF
            ret z
            call bs_mwin
            ld a, [z_E1]                    ; line 0: attacker (> target)
            ld de, bs_line
            call bs_ename
            ld a, [z_E3]
            cp 8
            jr z, .l0
            ld a, $FF                       ;  > 
            ld [de], a
            inc de
            ld a, ARROW
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            ld a, [z_E3]
            call bs_ename
.l0:        xor a
            ld hl, bs_line
            call bs_mline
            ld a, [z_E4]                    ; line 1: hits, or the spell's name
            and a
            jr z, .l2
            cp $64
            jr nc, .spell
            ld l, a
            ld h, 0
            call bs_num
            push de
            ld a, $0B                       ; hits (1: the word without its s)
            ld hl, BT_MSG
            call bs_sid
            pop de
            call bs_cat
            ld a, [z_E4]
            dec a
            jr nz, .l1
            dec de
            xor a
            ld [de], a
            jr .l1
.spell:     sub $64
            ld hl, BT_ATK
            call bs_str
.l1:        ld a, 1
            ld hl, bs_line
            call bs_mline
.l2:        ld a, [z_AE + 1]                ; line 2: damage / Miss (bit 7: none)
            bit 7, a
            jr nz, .l3
            ld a, [z_E4]
            and a
            jr nz, .dmg
            ld a, $0E
            ld hl, BT_MSG
            call bs_str
            jr .l2s
.dmg:       ld a, [z_AE]
            ld l, a
            ld a, [z_AE + 1]
            ld h, a
            call bs_num
            push de
            ld a, $0C                       ;  damage
            ld hl, BT_MSG
            call bs_sid
            pop de
            call bs_cat
.l2s:       ld a, 2
            ld hl, bs_line
            call bs_mline
.l3:        call bs_wup
            call bs_anim
            call bs_kill
            ld a, 3
            ld [bs_qln], a
            call bs_queue
            ld a, [z_26]                    ; (the attacker back in its place)
            cp 4
            jr nc, .w
            call bs_back
.w:         jp bs_party
; A = an attacker / target as shown (members 0-3, monster id | $80) -> its name at DE (DE at its 0)
bs_ename:   bit 7, a
            jr nz, .m
            push de
            call bs_mname                   ; (into bs_line + 30, then copied)
            pop de
            ld hl, bs_line + 30
.c:         ld a, [hl+]
            ld [de], a
            and a
            ret z
            inc de
            jr .c
.m:         and $7F
            push de
            ld hl, BT_MON
            call bs_sid
            pop de
            jp bs_cat

; HL = a number -> its digits at bs_line (FF2 letter codes); DE at the end
bs_num:     ld de, bs_line
            ld bc, 10000
            call .d
            ld bc, 1000
            call .d
            ld bc, 100
            call .d
            ld bc, 10
            call .d
            ld a, l
            add a, T_DIGIT0
            ld [de], a
            inc de
            xor a
            ld [de], a
            ret
.d:         ld a, $FF                       ; (leading zeros dropped)
            ld [bs_n], a
            xor a
.s:         push af
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc a, b
            ld h, a
            jr c, .u
            pop af
            inc a
            jr .s
.u:         add hl, bc
            pop af
            and a
            jr nz, .w
            ld a, e
            cp low(bs_line)
            ret z
            xor a
.w:         add a, T_DIGIT0
            ld [de], a
            inc de
            ret

; the action's animation: the acting member steps forward; the target member flinches
bs_anim:    ld a, [z_26]
            cp 4
            jr nc, .mon
            ld b, a
            call bs_basex                   ; at its place: a step forward
            ld c, a
            ld a, b
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            cp c
            ret nz
            ld a, b
            jp bs_step
.mon:       ld a, [z_27]                    ; a monster's attack: the target member shakes
            cp 4
            ret nc
            ld [bs_i], a
            ld b, 6
.sh:        push bc
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            bit 0, b
            jr z, .r
            inc [hl]
            inc [hl]
            jr .p
.r:         dec [hl]
            dec [hl]
.p:         call bs_sprites
            call wait_frame
            call wait_frame
            pop bc
            dec b
            jr nz, .sh
            ret

; 0C/AAA7: after the action: a monster target dead, stone, toad or mini is taken off (and counted)
bs_kill:    ld a, [z_E1]
            cp $FF
            ret z
            ld a, [z_27]
            cp 4
            jr nc, .m
            call ent                        ; a member target: its low-HP status, its pose
            SETP p_A1
            FAR BTL_BANK, bt_lowhp
            ld a, [z_27]
            jp bs_spose2
.m:         ld a, [z_27]
            call ent
            ld de, 8
            add hl, de
            ld a, [hl+]
            and $E0
            jr nz, .k
            ld a, [hl]
            and $20
            ret z
.k:         ld a, [z_27]
            sub 4
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            ret z
            ld [hl], $FF
            ld a, [z_27]
            call ent
            ld de, 8
            add hl, de
            ld [hl], $80
            ld a, [z_27]
            sub 4
            call bs_mgone
            ld hl, b_left
            dec [hl]
            ret
bs_spose2:  call bs_spose
            jp bs_sprites

; ---- the party ran (0B/AE6E): they turn and run off to the right
bs_runoff:  ld b, 12
.l:         push bc
            ld hl, c_x
            ld b, 4
.m:         ld a, [hl]
            add a, 2
            ld [hl+], a
            dec b
            jr nz, .m
            call bs_sprites
            call wait_frame
            pop bc
            dec b
            jr nz, .l
            ret

; ---- victory messages ---------------------------------------------------------------------------
; HL = gil found: "<n> Gil obtained" (05/A4C8)
bs_gilmsg:  push hl
            call bs_mwin
            pop hl
            call bs_num
            push de
            ld a, $6B
            ld hl, BT_MSG
            call bs_sid
            pop de
            call bs_cat
            xor a
            ld hl, bs_line
            call bs_mlinec
            call bs_wup
            ld a, [z_AB]
            ld b, a
            jp bs_wait
; member z_9E's growth messages (05/A724): its name on line 0, each message on line 2 (from the last
; queued): a spell (< $5B) or weapon skill ($6C-$73): + level went up; $5B-$6B: + went up!!; bit 7:
; + went down
bs_growmsg: call bs_mwin
            ld a, [z_9E]
            ld de, bs_line
            call bs_ename
            xor a
            ld hl, bs_line
            call bs_mline
.m:         ld a, [z_AD]
            and a
            jp z, bs_party
            dec a
            ld [z_AD], a
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld a, [hl]
            ld c, $3C                       ; (level went up)
            cp $5B
            jr nc, .n1
            ld hl, BT_ATK
            jr .t
.n1:        cp $6C
            jr nc, .n2
            ld c, $66                       ; (went up!!)
            jr .tm
.n2:        cp $74
            jr c, .tm
            and $7F
            ld c, $67                       ; (went down)
.tm:        ld hl, BT_MSG
.t:         push bc
            call bs_str
            pop bc
            push de
            ld a, c
            ld hl, BT_MSG
            call bs_sid
            pop de
            call bs_cat
            ld hl, smap + 32 * (BS_WROW + 3) + 1  ; (line 2's cells blank first)
            ld b, 18
            ld a, T_BLANK
.bl:        ld [hl+], a
            dec b
            jr nz, .bl
            call bs_mclr2
            ld a, 2
            ld hl, bs_line
            call bs_mlinec
            call bs_wup
            ld a, [z_AB]
            ld b, a
            call bs_wait
            jr .m
bs_mclr2:   ld a, [dl_n]                    ; (line 2's text dropped)
            and a
            ret z
            ld b, a
            ld hl, dl + 2
.l:         ld a, [hl]
            cp BS_WROW + 3
            jr nz, .n
            dec hl
            dec hl
            ld [hl], 0
            inc hl
            inc hl
.n:         ld de, 8
            add hl, de
            dec b
            jr nz, .l
            ret
; the items found (b_slot2, 05/A193's loot): each into the bag, its name shown
bs_loot:    xor a
            ld [bs_i], a
.l:         ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, b_slot2
            add hl, de
            ld a, [hl]
            and a
            jr z, .n
            push af
            call item_add
            pop bc
            jr c, .n                        ; (the bag full: left behind)
            call bs_mwin
            ld a, b
            ld b, 8
            ld c, BS_WROW + 1
            ld d, S_WHITE
            FAR UI_BANK, tx_name
            call bs_wup
            ld a, [z_AB]
            ld b, a
            call bs_wait
.n:         ld a, [bs_i]
            inc a
            ld [bs_i], a
            cp 8
            jr nz, .l
            ret
