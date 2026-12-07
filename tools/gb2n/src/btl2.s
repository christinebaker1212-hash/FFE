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
bs_two:     ds 2            ; the names window: two-line names; drawing (bit 7) or counting
c_look:     ds 4            ; FF2's graphics type (0 normal, 1 mini, 2 toad) | 4 stone
c_bub:      ds 4            ; the status bubble (0B/92E5: 0-6, $FF none)
c_bld:      ds 4            ;   the one whose tiles are loaded
bs_ntile:   ds 1            ; the monster tiles loaded (0 .. bs_ntile - 1; the next free one)
bs_wlh:     ds 2            ; the windows shown (a sum of the window list: bs_wup)
bs_nw:      ds 1            ; targeting: the names window shown in place of the commands
bs_tt:      ds 1            ;   the target kind asked (0 fight)
bs_tmp:     ds 1            ; the names window: the first item of a name
bs_mc:      ds 4            ; each member's last command (Cursor Memory)
bs_mt:      ds 4            ;   and last monster targeted ($FF none)
bs_gl:      ds 1            ; the results page's growth lines so far (1-3)

section wram, $C59D          ; (free) the party window kept (bs_wup2)
bs_kdl:     ds 2            ; the drawing's check there (vw_ksd)
bs_kok:     ds 1            ;   valid
section wram, $D6DD          ; (free)
bs_kcl:     ds 2            ;   and its cells' (vw_ksn)
bs_gk:      ds 1            ; bs_wup: the same windows as shown (the gradient's lists kept)

section wram, $C5BA          ; (free)
bs_itm:     ds 4            ; each member's item / weapon used this round ($FF none): its name on top

section hram, $FF99         ; (free)
bs_ppend:   ds 1            ; the party window's frame drawn, its texts not yet (bs_wup: only when
bs_kph:     ds 1            ;   its cells are not kept); bs_kdl is the party's check (bs_ph), not vw_ksd's
bs_kpk:     ds 1            ;   (this drawing's kind)
bs_rw:      ds 1            ; bs_rows: the columns copied (8: the party window kept as shown)
section hram, $FFD8         ; (free) bs_tdir's search
bt_dx:      ds 1
bt_dy:      ds 1
bt_dd:      ds 1
bt_db:      ds 1
bt_ds:      ds 1

section bank BTL2_BANK, $4000
; ==== the battle's screen: the field fades out, everything is loaded with the LCD off, the monsters
; are shown, the battle's song, a fade in, the party comes in from the right
bs_open:    call bn_off                     ; (the field's place-name banner down first)
            xor a
            ld [fx_act], a
            ld [bs_kok], a
            ld a, UIGFX_BANK                ; (the windows' cache void: vwf.s vw_lget)
            ld hl, vw_linv
            call bank_call
            ld a, $36
            ld [fx_w + $F6], a              ; (fx.s fx_dmgb)
            call bs_fadeout
            xor a
            ld [gr_next], a
            ld a, 4                         ; (black whatever the screen before left: the Color's
            ld [fade_lv], a                 ;   load is seen through the palettes)
            call pal_upd
            call wait_vbl
            call wait_vbl
            ldh a, [is_cgb]                 ; the plain Game Boy / SGB: the load with the LCD off;
            and a                           ;   the Color: on, behind black palettes (an LCD that
            call z, bs_lcdoff               ;   is off is white on a Color: no white frames)
            ld a, [b_id]                    ; (a Super Game Boy: the battle's colours)
            call sgb_btl
            ld hl, oam_buf
            ld bc, 160
            xor a
            call memset
            ld hl, $9800                    ; the battlefield blank, the window layer outside
            ld bc, $400
            ld a, BS_MBLANK
            call vram_set
            ld hl, $9C00
            ld bc, 32 * 6
            ld a, T_OUTS
            call vram_set
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800
            ld bc, $400
            ld a, BS_PALA
            call vram_set
            ld hl, $9C00
            ld bc, 32 * 6
            xor a
            call vram_set
            xor a
            ldh [rVBK], a
.nc:        ld a, UIGFX_BANK                ; the menus' shared tiles, FF2's hand (sprite tiles 0-3)
            ld hl, UG_SHARED
            ld de, $8E00
            ld bc, 32 * 16
            call bs_vcopy
            ld a, UIGFX_BANK
            ld hl, UG_HAND
            ld de, $8000
            ld bc, 64
            call bs_vcopy
            ld a, BX_BANK                   ; the popping numbers' tiles (sprite tiles $04-$10) and
            ld hl, BX_POP                   ;   the labels' (CRITICAL! $11-$16, HITS $17-$19, HIT
            ld de, $8000 + 16 * 4           ;   $1A-$1C)
            ld bc, 25 * 16
            call bs_vcopy
            ld hl, bs_line + 16             ; the blank tile: colour 0 (the Color) / index 2 (black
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
            ld hl, bs_line + 16
            ld de, $97F0
            ld bc, 16
            call vram_copy
            ld hl, tsum                     ; (the screen tiles hold something else now)
            ld bc, 2 * T_PRIV
            xor a
            call memset
            ld a, $FF                       ; (no windows shown yet)
            ld [bs_wlh], a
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
            FAR OL_BANK, ol_off             ; (the menus' portrait outlines off: 8 x 8 sprites)
            ld a, $E3                       ; LCD on: window map $9C00, BG tiles $8800 mode
            ldh [rLCDC], a
            xor a                           ; (cursor sounds: on while commands are chosen, btl.s)
            ld [menu_snd], a
            ld a, [tr_wh]                   ; (after the encounter transition: the gradient once
            and a                           ;   the fade from white is done)
            jr nz, .ng
            ld a, [gr_next]
            ld [gr_cur], a
.ng:        xor a                           ; (the music back: trans.s held it)
            ld [tr_mute], a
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
            ld a, [tr_wh]
            and a
            jr z, .in
            xor a
            ld [tr_wh], a
            ld a, [gr_next]
            ld [gr_cur], a
.in:        ret                             ; (the party comes in with bs_walkin, btl.s: once)

; ---- from ROM bank A: HL -> VRAM DE, BC bytes (a multiple of 16), the LCD on or off (16 at a time
; through bs_line + 16)
bs_vcopy:   push af
            push bc
            push de
            ld de, bs_line + 16
            ld bc, 16
            call far_copy
            pop de
            push hl
            ld hl, bs_line + 16
            ld bc, 16
            call vram_copy
            pop hl                          ; (far_copy moved HL on)
            pop bc
            ld a, c
            sub 16
            ld c, a
            ld a, b
            sbc a, 0
            ld b, a
            or c
            jr z, .x
            pop af
            jr bs_vcopy
.x:         pop af
            ret

; ---- the battle over: fade out, the field takes over (it loads its map again)
bs_leave:   xor a
            ld [tr_mute], a
            ld [tr_wh], a
            ld [pad_aon], a
            ld [bub_on], a
            ld [dmg_spl], a                 ; (the plain Game Boy's split off)
            call bs_fadeout
            xor a                           ; (the LCD stays on: off is white on a Color; the
            ld [gr_cur], a                  ;   palettes are black / the plain Game Boy's white)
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
            call wait_vbl                   ; (the field's LCDC from the V-Blank: no torn frame)
            ld a, LCDC_UI
            ldh [rLCDC], a
            ret

bs_fadeout: call wait_vbl                   ; (the gradient off while fading, as ui.s fade_out;
            xor a                           ;   from a V-Blank on: no half-drawn frame)
            ld [gr_cur], a
            ld a, [fade_lv]
            cp 4
            ret nc
            inc a
.l:         push af
            ld [fade_lv], a
            call pal_upd
            call wait_vbl
            call wait_vbl
            pop af
            inc a
            cp 5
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
; OBP1 and palette 0 members' re-coding made at build time (btldata.party_obj)
bs_pals:    ld a, UIGFX_BANK
            ld hl, UG_PALS
            ld de, pal_buf
            ld bc, 128
            call far_copy
            FAR UI_BANK, cf_apply
            ld a, $3D                       ; (the accents' colour 1 red in battle, both window groups:
            ld [pal_buf + 2 * 8 + 2], a     ;   the party lines' Dead / Stone, FF1's rule; battle text
            ld [pal_buf + 7 * 8 + 2], a     ;   has no green)
            ld a, $25
            ld [pal_buf + 2 * 8 + 3], a
            ld [pal_buf + 7 * 8 + 3], a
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
            ld a, $7D                       ; (0B/A08D: stone, sprite palette 3)
            ld de, pal_buf + 64 + 24
            call bs_bgpal
            ld a, $7C                       ; (0B/AF9F: the bubbles, sprite palette 2)
            ld de, pal_buf + 64 + 32
            call bs_bgpal
            ld hl, bs_popal                 ; the popping numbers (Color OBJ 6 white, 7 green)
            ld de, pal_buf + 64 + 48
            ld bc, 16
            call memcpy
            xor a
            ld [bs_map], a
            ld a, $36
            ld [dmg_b0], a
            ld a, %00011000
            ld [dmg_o0], a
            ld hl, BX_POBJ                  ; OBP1 and palette 0 members' re-coding, by brightness
            ld a, BX_BANK                   ;   rank in each palette (btldata.party_obj)
            call far_byte
            ld [dmg_o1], a
            inc hl
            ld a, BX_BANK
            call far_byte
            ld [bs_map], a
            ld a, 1
            ld [pal_pend], a
            ret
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
            call bs_vput                    ; (the Color: the LCD on)
            ldh a, [is_cgb]
            and a
            jr z, .na
            ld a, 1
            ldh [rVBK], a
            ld a, [z_00 + 1]
            and a
            ld c, BS_PALA
            jr z, .pa
            ld c, BS_PALB
.pa:        call bs_vput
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
            ld a, [bs_n]                    ; (kept: the next free tile, for fx.s's death copies)
            ld [bs_ntile], a
            ret
; [HL] = C in VRAM, the LCD on or off (in STAT mode 0 / 1)
bs_vput:    di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld [hl], c
            ei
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
            ld hl, c_bld
            add hl, de
            ld [hl], $FE
            ld a, e
            call bs_spose
            ld a, [bs_i]
            inc a
            cp 4
            jr nz, .m
            ret
; A = member: its look by status as FF2 (0B/9BB4): the graphics type (dead: normal; toad 2, mini 1),
; the status by priority (dead, stone, else the first of 0B/92B8's bits set) -> the status pose
; (0B/92D6: 0 standing, 2 kneeling, 3 stone, 4 dead) and bubble (0B/92E5), the pose (0B/934B); stone:
; FF2's grey palette $7D. Then its tiles and its bubble's
bs_spose:   ld [bs_i], a
            call ent
            ld de, 8
            add hl, de
            ld a, [hl+]
            and $FE
            ld b, a                         ; status 1
            ld a, [hl]
            and $FE
            ld c, a                         ; status 2
            ld e, 0                         ; the graphics type
            bit 7, b
            jr nz, .gt
            ld e, 2
            bit 5, b
            jr nz, .gt
            dec e
            bit 5, c
            jr nz, .gt
            dec e
.gt:        ld a, b
            and $DE
            ld b, a
            ld a, c
            and $DE
            ld c, a
            ld d, 14
            bit 7, b
            jr nz, .y
            dec d
            bit 6, b
            jr nz, .y
            ld a, b
            and $1E
            ld b, a
            ld d, 14
.l:         ld hl, $52B8                    ; 0B/92B8 + Y: the status's bit (0-7 status 1, 8-15 2)
            ld a, l
            add a, d
            ld l, a
            ld a, BD11
            call far_byte
            ld h, b
            cp 8
            jr c, .lo
            sub 8
            ld h, c
.lo:        inc a
            ld l, a
            ld a, h
.sh:        dec l
            jr z, .t
            rrca
            jr .sh
.t:         rrca
            jr c, .y
            dec d
            jr nz, .l
.y:         ld hl, $52E5                    ; 0B/92E5: the bubble
            ld a, l
            add a, d
            ld l, a
            ld a, BD11
            call far_byte
            ld b, a
            ld hl, $52D6                    ; 0B/92D6: the status pose
            ld a, l
            add a, d
            ld l, a
            ld a, BD11
            call far_byte
            cp 3
            jr c, .ns
            ld b, $FF                       ; (stone / dead: no bubble)
            jr nz, .ns
            set 2, e                        ; stone
.ns:        ld hl, $534B                    ; 0B/934B: the pose
            add a, l
            ld l, a
            ld a, BD11
            call far_byte
            ld c, a
            ld a, e
            and 3
            jr z, .bk
            ld b, $FF                       ; (toad / mini: no bubble)
.bk:        ld a, [bs_i]
            push de
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld [hl], c
            ld hl, c_bub
            add hl, de
            ld [hl], b
            pop bc
            ld hl, c_look
            add hl, de
            ld [hl], c
            call bs_btile
            ; fall through
; member bs_i: its tiles for (pose, look) when changed: a pose's six (0B/9288 + 6 (pose - 1)) from
; its graphics (BX_CHR + 512 id); toad / mini (not lying dead): 09/9DC0 / 9D80's first frame
; (BX_CHR0 + $180 + 64 (type - 1)), one sprite; the plain Game Boy: palette 0 members re-coded to OBP1, stone ones by
; their own map (BX_POBJ + 2)
bs_ptile:   ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_look
            add hl, de
            ld a, [hl]
            swap a
            ld hl, c_pose
            add hl, de
            or [hl]
            ld hl, c_ldp
            add hl, de
            cp [hl]
            ret z
            ld [hl], a
            ld [bs_line + 43], a            ; the key: pose | look << 4
            and $30
            jr z, .norm
            ld a, [bs_line + 43]
            and $0F
            cp 8
            jr z, .norm
            ld hl, rowbuf + 16
            ld bc, 80
            xor a
            call memset
            ld a, [bs_line + 43]
            and $30
            add a, a
            add a, a                        ; 64 type
            add a, low(BX_CHR0 + $180 - 64)
            ld l, a
            ld a, high(BX_CHR0 + $180 - 64)
            adc a, 0
            ld h, a
            ld de, rowbuf                   ; (its first frame: one 8 x 8 sprite)
            ld bc, 16
            ld a, BX_BANK
            call far_copy
            jr .dmg
.norm:      ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld a, [hl]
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
.dmg:       ldh a, [is_cgb]
            and a
            jr nz, .up
            ld a, [bs_line + 43]
            bit 6, a
            jr z, .p0
            ld hl, BX_POBJ + 2              ; stone
            ld a, BX_BANK
            call far_byte
            jr .rm
.p0:        ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pal
            add hl, de
            ld a, [hl]
            and a
            jr nz, .up
            ld a, [bs_map]
.rm:        ld [bs_line + 42], a
            ld hl, rowbuf
            ld b, 48
.rc:        push bc
            ld c, [hl]
            inc hl
            ld b, [hl]
            dec hl
            ld a, [bs_line + 42]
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

; member bs_i: its bubble's four tiles (09/9BC0 + 64 type: BX_BUB) at $38 + 4 k when changed
bs_btile:   ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_bub
            add hl, de
            ld a, [hl]
            ld hl, c_bld
            add hl, de
            cp [hl]
            ret z
            ld [hl], a
            cp $FF
            ret z
            ld l, a                         ; 64 type
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, BX_BUB
            add hl, bc
            ld de, rowbuf
            ld bc, 64
            ld a, BX_BANK
            call far_copy
            ld a, [bs_i]
            add a, a
            add a, a
            add a, $38
            ld l, a
            ld h, $08
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld hl, rowbuf
            ld bc, 64
            jp vram_copy

; every member's look again (after an action, at a round's end), shown
bs_sall:    xor a
.l:         push af
            call bs_spose
            pop af
            inc a
            cp 4
            jr nz, .l
            jp bs_sprites

; A = member -> A = its x when standing (front 140, back 144)
; damage to the target: a member who can move is knocked back 8 px (FF1, owner 2026-11-22) and slides
; back 1 px a frame while the number pops (b4_pop: bs_flslide)
bs_flinch:  ld a, [z_27]
            cp 4
            ret nc
            ld b, a
            call bs_canmv
            ret nz
            ld a, b
            ld [fl_m], a
            call bs_flamt                   ; (as far as the blow is heavy: owner, 2026-12-07)
            ld [fl_x], a
            ld c, a
            ld a, [fl_m]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, c
            ld [hl], a
            jp bs_sprites
; A = the knock-back in pixels (= its frames sliding back), 1-8: 8 x the damage (bs_hv) / the member's
; max HP, rounded up; a blow of the max HP or more (one that kills from full health) 8, a glancing one 1
bs_flamt:   ld a, [fl_m]
            call ent
            ld de, $0E
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = max HP
            ld a, [bs_hv]
            ld e, a
            ld a, [bs_hv + 1]
            ld d, a                         ; DE = the damage
            ld a, h
            or l
            jr z, .max
            ld a, e
            sub l
            ld a, d
            sbc a, h
            jr nc, .max
.sc:        ld a, h                         ; (both under 4096: 8 x the damage in 16 bits)
            cp $10
            jr c, .go
            srl h
            rr l
            srl d
            rr e
            jr .sc
.go:        sla e
            rl d
            sla e
            rl d
            sla e
            rl d
            ld b, h
            ld c, l
            ld a, 1
.k:         push af                         ; the least k with k x max HP >= 8 x damage
            ld a, l
            sub e
            ld a, h
            sbc a, d
            jr nc, .kd
            add hl, bc
            pop af
            inc a
            cp 8
            jr c, .k
            ret
.kd:        pop af
            ret
.max:       ld a, 8
            ret
; one frame of the slide (A = 0: all of it at once)
bs_flslide: ld b, a
            ld a, [fl_x]
            and a
            ret z
            ld c, a
            ld a, [fl_m]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, b
            and a
            jr nz, .one
            ld a, [hl]
            sub c
            ld [hl], a
            xor a
            jr .st
.one:       dec [hl]
            ld a, c
            dec a
.st:        ld [fl_x], a
            jp bs_sprites

; carry: member bs_i drawn mirrored (bs_flip; A, F only)
bs_isfl:    push bc
            ld a, [bs_i]
            inc a
            ld b, a
            ld a, [bs_flip]
.r:         rrca
            dec b
            jr nz, .r
            pop bc
            ret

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
.p0:        ld hl, c_look
            add hl, de
            ld a, [hl]
            bit 2, a
            jr z, .p1
            ld b, $13                       ; (stone: OBJ 3, its tiles re-coded on the plain GB)
.p1:        and 3
            ld [bs_line + 43], a            ; toad / mini: one sprite at the feet (not lying dead)
            ld hl, c_x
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
            cp 8
            jr nz, .p2
            xor a
            ld [bs_line + 43], a
.p2:
            ld a, e                         ; first tile
            add a, a
            add a, e
            add a, a
            add a, BS_CHR
            ld e, a
            pop hl
            ld d, 0                         ; sprite 0-5
.s:         push de
            ld a, [bs_line + 43]
            and a
            jr z, .big
            ld a, d
            and a
            jr nz, .off
            ld e, 4                         ; one sprite: x + 4, y + 16 (at the member's feet)
            ld a, 16
            jr .put
.off:       xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            pop de
            jr .nx
.big:       ld a, [bs_line + 42]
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
            call bs_isfl                    ; (mirrored: the columns the other way, X flip)
            ld a, e
            jr nc, .uf
            ld a, 8
            sub e
.uf:        add a, c
            add a, 8
            ld [hl+], a
            pop bc
            pop de
            ld a, e
            add a, d
            ld [hl+], a
            call bs_isfl
            ld a, b
            jr nc, .ua
            or $20
.ua:        ld [hl+], a
.nx:        inc d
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
            ; fall through
; the status bubbles (0B/AFCB): OAM 32-39, two sprites at the member's x, y - 4 (bubble 0: y + 8;
; confusion, 6: y - 8), tiles $38 + 4 k (+ 2: the other frame, swapped by bub_tick), Color OBJ 4 /
; OBP0; none for a member hidden, a toad / mini, stone or dead
bs_bubs:    ld a, [fx_act]                  ; (an attack animation owns these sprites now)
            and a
            ret nz
            xor a
            ld [bs_line + 39], a            ; bub_on being built
.m:         ld [bs_i], a
            add a, a
            add a, a
            add a, a
            add a, low(oam_buf + 4 * 32)
            ld l, a
            ld h, high(oam_buf)
            push hl
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_on
            add hl, de
            ld a, [hl]
            and a
            jr z, .no
            ld hl, c_bub
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .no
            ld hl, c_bld
            add hl, de
            cp [hl]
            jr nz, .no                      ; (its tiles not loaded)
            ld b, a                         ; the bubble
            ld hl, bs_bit
            add hl, de
            ld c, [hl]
            cp 6
            jr nz, .f
            ld a, c
            swap a
            or c
            ld c, a
.f:         ld a, [bs_line + 39]
            or c
            ld [bs_line + 39], a
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, 8
            ld c, a                         ; x
            ld hl, c_y
            add hl, de
            ld a, [hl]
            add a, 16 - 4
            ld d, a
            ld a, b
            and a
            jr nz, .y6
            ld a, d
            add a, 12
            ld d, a
.y6:        ld a, b
            cp 6
            jr nz, .yy
            ld a, d
            sub 4
            ld d, a
.yy:        ld a, e
            add a, a
            add a, a
            add a, $38
            ld e, a                         ; the tile
            pop hl
            ld a, d
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld a, [hl]
            and 2
            or e
            ld [hl+], a
            ld a, 4
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, c
            add a, 8
            ld [hl+], a
            ld a, [hl]
            and 2
            or e
            inc a
            ld [hl+], a
            ld a, 4
            ld [hl+], a
            jr .nx
.no:        pop hl
            xor a
            ld b, 8
.z:         ld [hl+], a
            dec b
            jr nz, .z
.nx:        ld a, [bs_i]
            inc a
            cp 4
            jr nz, .m
            ld a, [bub_on]
            and a
            jr nz, .on
            ld a, 5
            ld [bub_cnt], a
.on:        ld a, [bs_line + 39]
            ld [bub_on], a
            ret
bs_bit:     db 1, 2, 4, 8
bs_popal:   dw $0000, $0000, $4210, $7FFF, $0000, $0000, $4210, $33EC

; ---- the windows ------------------------------------------------------------------------------
; a fresh set of windows on rows 12-17 (smap): nothing drawn yet
bs_wnew:    ld hl, smap + 32 * BS_WROW
            ld c, 6
            call smap_keep
            xor a
            ldh [bs_ppend], a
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
bs_wnames:  ld bc, 0 * 256 + BS_WROW        ; names: the distinct monsters alive, slot order; a
            ld de, 8 * 256 + 6              ;   name too wide on two lines (btldata: BT_MONW) when
            FAR UI_BANK, win                ;   they all fit the four rows so, else one line each
            xor a
            ld [bs_two], a
            call .pass                      ; (the rows they need)
            ld a, [bs_n]
            cp 5
            ld a, 0
            jr nc, .one
            inc a
.one:       ld [bs_two], a
            ld a, $80                       ; (drawing)
            ld [bs_two + 1], a
            call .pass
            xor a
            ld [bs_two + 1], a
            ret
.pass:      xor a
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
.new:       ld a, [bs_two + 1]
            and a
            jr nz, .draw
            ld hl, BT_MONN                  ; counting: its rows
            ld a, l
            add a, c
            ld l, a
            jr nc, .nh
            inc h
.nh:        ld a, BT_BANK
            call far_byte
            ld hl, bs_n
            add a, [hl]
            ld [hl], a
            jr .n
.draw:      ld a, [bs_n]
            cp 4
            jr nc, .n
            ld a, c
            ld hl, BT_MONS                  ; (one line each: the short form, cut with '.')
            push bc
            ld a, [bs_two]
            and a
            ld a, c
            jr z, .s1
            ld hl, BT_MONW
.s1:        call bs_str
            pop bc
            ld a, [dl_n]                    ; (its items: cut short of the count)
            ld [bs_tmp], a
            ld a, [bs_n]
            add a, BS_WROW + 1
            ld c, a
            ld b, 8
            ld hl, bs_line
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx
            call bs_ncut
            ld hl, bs_line                  ; (rows used: a line break makes two)
            ld b, 1
.cr:        ld a, [hl+]
            and a
            jr z, .cx
            cp $01
            jr nz, .cr
            inc b
            jr .cr
.cx:        ld a, [bs_n]
            add a, b
            ld [bs_n], a
            ld a, [bs_i]                    ; the count on the name's last row (FF1's rule): one
            call bs_ncount                  ;   letter (1-8) of its own width (tx_num's wider field
            add a, $80                      ;   cleared the name's last pixels)
            ld [bs_line], a
            xor a
            ld [bs_line + 1], a
            ld a, [bs_n]
            add a, BS_WROW
            ld c, a
            ld b, 54
            ld hl, bs_line
            ld a, S_DIM | S_COND | S_RIGHT
            FAR UI_BANK, tx
.n:         ld a, [bs_i]
            inc a
            ld [bs_i], a
            cp 8
            jr nz, .l
            ret
BP_NAME    = 72             ; the party window's columns (owner, 2026-12-04: names, HP, MP and the
BP_CUR     = 117            ;   ailment never move with their length): the name from 72; HP current
BP_SLASH   = 119            ;   ending at 117 (four narrow digits), the slash, the maximum ending at
BP_MAX     = 137            ;   137, MP ending at 151; an ailment: "HP/word", the word after the
BP_MP      = 151            ;   slash in place of the maximum and MP
BP_WORD    = 123            ; (an ailment: "HP/word", FF1's party lines)
N_DIGIT0   = $D0            ; (gfx.py: the narrow digits, slash)
N_SLASH    = $DA
bs_hpc     = bs_line + 4    ; (the HP's ink, while its line is drawn)
bs_wparty:  ld bc, 8 * 256 + BS_WROW        ; the party: name, HP current/max, MP (the window
            ld de, 12 * 256 + 6             ;   now, its texts in bs_wup: none while its cells are
            FAR UI_BANK, win                ;   kept as shown)
            ld a, 1
            ldh [bs_ppend], a
            ret
; the party window's texts (bs_wup)
bs_wptxt:   xor a
            ldh [bs_ppend], a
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
            ld b, BP_NAME
            ld e, 6
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx_n
            ld a, [bs_i]                    ; an ailment (status 1): current HP and its word in
            call ent                        ;   place of the maximum, no MP
            ld de, 8
            add hl, de
            ld a, [hl]
            FAR UI_BANK, status_word
            jr nz, .wd
            ld a, [bs_i]                    ; (else the battle's own (status 2: Poison, Sleep, ...),
            call ent                        ;   owner 2026-12-04: a poisoned member showed nothing)
            ld de, 9
            add hl, de
            ld a, [hl]
            FAR UI_BANK, status_word2
            jr z, .hp
.wd:        push de
            ld a, [bs_i]
            call ent
            ld de, $0A
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_CUR
            ld a, S_WHITE | S_RIGHT
            call bs_nnum
            FAR UI_BANK, gl_clear           ; the slash (FF1's "HP/word" party lines)
            ld a, N_SLASH
            FAR UI_BANK, gl_add
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_SLASH
            ld a, S_WHITE
            call bs_ngl
            ld a, [bs_i]                    ; (Dead / Stone in red on the Color, other ailments gold)
            call ent
            ld bc, 8
            add hl, bc
            ld a, [hl]
            and $C0
            ld e, S_GOLD | S_COND
            jr z, .gd
            ldh a, [is_cgb]
            and a
            jr z, .gd
            ld e, S_ACC | S_COND
.gd:        ld a, e
            pop de                          ; D = the word
            ld e, a
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_WORD
            ld a, d
            ld d, e
            FAR UI_BANK, tx_sys
            jp .n
.hp:        ld a, [bs_i]
            call ent
            ld de, $0A
            add hl, de
            push hl
            ld de, $0E - $0A                ; HP current / max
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
            ld hl, bs_line                  ; (under a quarter: yellow on the Color, grey ink on the
            FAR UI_BANK, hp_low             ;   plain Game Boy: FF1's rule)
            ld a, d
            ld [bs_hpc], a
            ld a, [bs_i]                    ; current HP, slash, maximum: fixed columns (narrow digits)
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_CUR
            ld hl, bs_line
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bs_hpc]
            or S_RIGHT
            call bs_nnum
            FAR UI_BANK, gl_clear
            ld a, N_SLASH
            FAR UI_BANK, gl_add
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_SLASH
            ld a, [bs_hpc]
            call bs_ngl
            ld a, [bs_i]
            add a, BS_WROW + 1
            ld c, a
            ld b, BP_MAX
            ld hl, bs_line + 2
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bs_hpc]
            or S_RIGHT
            call bs_nnum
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
            ld b, BP_MP
            ld a, S_DIM | S_RIGHT
            call bs_nnum
.n:         ld a, [bs_i]
            inc a
            cp 4
            jp nz, .m
            ret
; DE = a check of everything the party window's texts show (bs_wptxt: who is in, names, ailments,
; HP, MP; the accents, the shadow) and of the windows from column 8 (Fletcher's sums)
bs_ph:      ld de, 0
            ld hl, c_on
            ld b, 4
            call .add
            ld hl, save_page + $100 + 2     ; (names: records 1 + 2, 64 bytes apart)
            ld c, 4
.nm:        ld b, 6
            push hl
            call .add
            pop hl
            ld a, l
            add a, 64
            ld l, a
            jr nc, .nh
            inc h
.nh:        dec c
            jr nz, .nm
            ld hl, btl_recs + 8             ; (status 1, 2, HP, MP, HP max: 48 bytes apart)
            ld c, 4
.rc:        ld b, 8
            push hl
            call .add
            pop hl
            ld a, l
            add a, 48
            ld l, a
            jr nc, .rh
            inc h
.rh:        dec c
            jr nz, .rc
            ld hl, acc_a
            ld b, 2
            call .add
            ld hl, vw_shd
            ld b, 1
            call .add
            ld a, [wl_n]
            and a
            ret z
            ld c, a
            ld hl, wl
.w:         push hl                         ; (the windows reaching column 8)
            ld a, [hl+]
            inc hl
            add a, [hl]
            pop hl
            cp 9
            jr c, .wn
            ld b, 4
            call .add
            jr .wx
.wn:        inc hl
            inc hl
            inc hl
            inc hl
.wx:        ld a, c
            add a, e
            ld e, a
            dec c
            jr nz, .w
            ret
.add:       ld a, [hl+]
            add a, d
            ld d, a
            add a, e
            ld e, a
            dec b
            jr nz, .add
            ret
; HL = a number, B = x (S_RIGHT: its last pixel), C = row, A = style: in the narrow digits
bs_nnum:    push af
            push bc
            FAR UI_BANK, gl_clear
            FAR UI_BANK, gl_num
            pop bc
            pop af
; the glyph list (gl) with FF2's digits and slash made narrow, as a text (A, B, C as tx)
bs_ngl:     push af
            push bc
            FAR UI_BANK, gl_narrow
            pop bc
            pop af
            FAR UI_BANK, tx_glv
            ret
; A = string id, HL = its table (BT bank) -> bs_line (0-terminated)
bs_str:     cp 128                          ; (an id past the tables' 128: nothing; FF1's guard
            jr c, .ok                       ;   against a window of garbage, owner 2026-11-26)
            ld hl, BT_EMPTY
            ld de, bs_line
            jr bs_cat
.ok:        ld e, a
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
bs_wup:     ld hl, wl_n                     ; the same windows as shown: their texts change in
            ld b, 1 + 4 * WL_MAX            ;   place (the old ones stay up until the new are drawn:
            ld de, 0                        ;   kept cells keep their tiles, new pictures go to tiles
.h:         ld a, [hl+]                     ;   no cell shows)
            add a, e
            ld e, a
            xor d
            rlca
            ld d, a
            dec b
            jr nz, .h
            ld hl, bs_wlh
            ld a, [hl+]
            cp e
            jr nz, .chg
            ld a, [hl]
            cp d
            jr z, .same
.chg:       ld a, d
            ld [hl-], a
            ld [hl], e
            ld de, 0                        ; other windows: the text tiles shown now ($80-$DF in
            ld hl, vw_cur + $10             ;   the last drawing) and every inner cell of the new
            ld b, 12                        ;   windows fit in the 96: drawn in place too
.pc:        ld a, [hl+]
            ld c, 8
.pb:        rlca
            jr nc, .p0
            inc de
.p0:        dec c
            jr nz, .pb
            dec b
            jr nz, .pc
            ld a, [wl_n]
            and a
            jr z, .fit
            ld b, a
            ld hl, wl + 2
.wi:        ld a, [hl+]                     ; w - 2 cells, h - 2 times
            sub 2
            ld c, a
            ld a, [hl+]
            sub 2
            jr z, .wn
            jr c, .wn
.wr:        push af
            ld a, e
            add a, c
            ld e, a
            jr nc, .wc
            inc d
.wc:        pop af
            dec a
            jr nz, .wr
.wn:        inc hl
            inc hl
            dec b
            jr nz, .wi
.fit:       ld a, d
            and a
            jr nz, .blank
            ld a, e
            cp $E0 - $80 + 1
            jr c, bs_wup2
.blank:     ld hl, smap + 32 * BS_WROW      ;   else shown first without their texts (no old text
            ld de, $9C00                    ;   on tiles being drawn again)
            call bs_rows
            jr bs_wup2
.same:      ld a, 1
            jr bs_wup3
bs_wup2:    xor a
bs_wup3:    ld [bs_gk], a
            ld a, $80
            ld [vw_base], a
            ld a, [bb_on]                   ; (the top window up: its letters' tiles, from $DF down,
            cp 1                            ;   kept from the renderer: btl5.s bb_take)
            ld a, $E0
            jr nz, .cap
            ld a, [bb_ids]
            and a
            ld a, $E0
            jr z, .cap
            ld a, [bb_ids]
            inc a
.cap:       ld [vw_cap], a
            ld a, 8                         ; (the party window: its cells kept as shown when
            ld [vw_kc], a                   ;   nothing in it or on its cells changed since the
            ld a, BS_WROW                   ;   last drawing; the commands / names window beside
            ld [vw_kr], a                   ;   it changes at once: owner, 2026-12-07)
            ldh a, [bs_ppend]               ; (the party window: its check from what it shows;
            ldh [bs_kpk], a                 ;   else the display list's, vw_ksd)
            and a
            jr z, .kd
            call bs_ph
            jr .kq
.kd:        ld a, UIGFX_BANK
            ld hl, vw_ksd
            call bank_call
.kq:        push de
            ld a, [bs_kok]
            and a
            jr z, .nk
            ldh a, [bs_kpk]
            ld hl, bs_kph
            cp [hl]
            jr nz, .nk
            ld hl, bs_kdl
            ld a, [hl+]
            cp e
            jr nz, .nk
            ld a, [hl]
            cp d
            jr nz, .nk
            ld a, UIGFX_BANK
            ld hl, vw_ksk
            call bank_call
            ld hl, bs_kcl
            ld a, [hl+]
            cp e
            jr nz, .nk
            ld a, [hl]
            cp d
            jr z, .kk
.nk:        xor a
            ld [vw_kc], a
            ldh a, [bs_ppend]               ; (not kept: the party's texts drawn)
            and a
            call nz, bs_wptxt
.kk:        ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            ld a, [vw_kc]                   ; (the kept tiles out of range after all, vw_kpre: drawn
            and a                           ;   again whole, the party's texts too)
            jr nz, .kr
            ldh a, [bs_ppend]
            and a
            jr z, .kr
            call bs_wptxt
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
.kr:        ld a, [vw_kc]                   ; (kept: the cells as they were, vw_ksk's check holds)
            and a
            ld a, 20
            jr z, .kw
            ld a, 8
.kw:        ldh [bs_rw], a
            ld a, [vw_kc]
            and a
            ld a, 8
            ld [vw_kc], a
            pop de
            ld hl, bs_kdl
            ld a, e
            ld [hl+], a
            ld [hl], d
            jr nz, .ks
            ld a, UIGFX_BANK
            ld hl, vw_ksn
            call bank_call
            ld hl, bs_kcl
            ld a, e
            ld [hl+], a
            ld [hl], d
.ks:        ldh a, [bs_kpk]
            ldh [bs_kph], a
            ld a, 1
            ld [bs_kok], a
            xor a
            ld [vw_kc], a
            ld [vw_base], a
            ld [vw_cap], a
            ld a, [bs_gk]                   ; (the same windows over a gradient shown: its lists
            and a                           ;   as they are, the cells' palettes only)
            jr z, .gb
            ld a, [gr_cur]
            and a
            jr z, .gb
            FAR UI_BANK, gr_keep
            jr .gd
.gb:        ld a, 20                        ; (new windows: every cell's palette may change)
            ldh [bs_rw], a
            FAR UI_BANK, gr_build
.gd:
            ld hl, smap + 32 * BS_WROW
            ld de, $9C00
            call bs_rowsn
            ldh a, [is_cgb]
            and a
            jr z, .g
            ld a, 1
            ldh [rVBK], a
            ld hl, sattr + 32 * BS_WROW
            ld de, $9C00
            call bs_rowsn
            xor a
            ldh [rVBK], a
.g:         ld a, [bs_gk]                   ; (the same windows: no V-Blank waited for, the hand and
            and a                           ;   the target's window drawn in this frame too)
            jr z, .gw
            ld a, [tr_wh]
            and a
            jr nz, .gw
            ldh a, [is_cgb]
            and a
            ret z
            ld a, [gr_cur]
            and a
            ret nz
.gw:        call wait_vbl
            ld a, [tr_wh]                   ; (fading in from the encounter transition's white:
            and a                           ;   the gradient after it, bs_open)
            ret nz
            ld a, [gr_next]
            ld [gr_cur], a
            ret
bs_rows:    ld a, 20
            ldh [bs_rw], a
bs_rowsn:   ld c, 6
.r:         push bc
            push hl
            push de
            ldh a, [bs_rw]
            ld c, a
            ld b, 0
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
            ld hl, bs_itm                   ; (no item chosen yet)
            add hl, de
            ld [hl], $FF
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
            call bs_mem                     ; (Cursor Memory: the member's last command, FF1's rule;
            ld [bs_k], a                    ;   else Fight, FF2's start)
            call bs_cmdwin                  ; (the commands up first, then the step: FF1, owner)
            call bs_cmdhand
            ld a, [z_9E]                    ; a step forward
            call bs_step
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
.a:         ld a, [z_9E]                    ; (remembered)
            ld e, a
            ld d, 0
            ld hl, bs_mc
            add hl, de
            ld a, [bs_k]
            cp 1                            ; (Run is never remembered: FF1, owner)
            jr nz, .rm
            xor a
.rm:        ld [hl], a
            ld a, [bs_k]
            and a
            jr z, .fight
            cp 1
            jr z, .run
            cp 2
            jr z, .magic
            call bs_gear                    ; 0C/9F78
            jr nc, .done
            call bs_cmdwin
            jr .in
.magic:     call bs_magic                   ; 0C/9D44
            jr nc, .done
            call bs_cmdwin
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
            xor a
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
bs_cmdoff:  call bs_handoff                 ; (FF1's quiet window: the round shows the names and the
            jp bs_party                     ;   party, not a message window)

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
            ld a, [bs_i]                    ; (C = the member: bs_sprites counts in bs_i)
            ld c, a
            ld b, 2                         ; (FF1's dart: 4 px a frame, 2 frames)
.l:         push bc
            ld e, c
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            sub 4
            ld [hl], a
            call bs_sprites
            call wait_frame
            pop bc
            dec b
            jr nz, .l
            ret
bs_back:    ld b, a                         ; (walks back, 2 px a frame, as FF2's 0B/A512 moves;
            ld e, a                         ;   it jumped back before: owner, 2026-12-03)
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            cp 8
            ld a, b
            jr z, .snap
            push bc
            call bs_basex
            pop bc
            ld c, a                         ; B = member, C = its place
            ld hl, c_x
            add hl, de
            ld a, [hl]
            cp c
            ld a, b
            jr nc, .snap
            ld hl, c_pose                   ; the walking pose
            add hl, de
            ld [hl], 2
            ld [bs_i], a
            push bc
            call bs_ptile
            pop bc
.l:         ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, 4                        ; (FF1's dart back: 4 px a frame)
            cp c
            jr c, .mv
            ld a, c
.mv:        ld [hl], a
            push bc
            call bs_sprites                 ; (it counts in bs_i: the member stays in B)
            call wait_frame
            pop bc
            ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            cp c
            jr c, .l
            ld a, b
.snap:      ld [bs_i], a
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

; ---- 0B/A6A2: a target, by FF2's cursor rules. A = 0 fight (front-row monsters, never all), 1 the
; members first, 2 the monsters first. Up / down a slot, left / right two slots; past the ends the
; members (and back); above the first or below the last: all (not fighting). A: the target (+$2B:
; member, $80 | slot, $08 all members, $88 all monsters), NC; B: carry
bs_target:  ld [bs_tt], a
            FAR BTL5_BANK, bb_tclose        ; (bb_tl: none shown)
            ld a, [bs_tt]
            ld b, a
            xor a
            ld [bs_nw], a
            ld [bs_tc], a
            ld [bs_td], a
            ld [bs_te], a
            ld a, $FF
            ld [bs_t0], a
            ld a, b
            and a
            jr nz, .nf
            ld a, $FF                       ; fight: the last front-row monster
            ld [bs_te], a
            ld c, 7
.ff:        ld a, c
            call bs_mok
            jr nc, .fs
            dec c
            bit 7, c
            jr z, .ff
.fs:        ld a, c
            ld [bs_td], a
            call bs_tmem
            jr .loop
.nf:        cp 1
            jr nz, .mon
            xor a
            ld [bs_t0], a
            jr .loop
.mon:       ld c, 0                         ; the first monster
.mf:        ld a, c
            call bs_mok0
            jr nc, .ms
            inc c
            ld a, c
            cp 8
            jr nz, .mf
.ms:        ld a, c
            ld [bs_td], a
            call bs_tmem
.loop:      call bs_tnames                  ; (on the monsters: their names window, FF1's rule)
            call bs_thand
            call bs_tbn                     ; (the target's name: FF1's window, at the bottom)
            call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 0, b
            jp nz, .a
            bit 1, b
            jp nz, .b
            bit 2, b                        ; (SELECT: the name window off / on: FF1, owner)
            jr z, .ns
            ld a, [bb_hide]
            xor 1
            ld [bb_hide], a
            jr .loop
.ns:
            ld a, [bs_t0]
            and a
            jp z, .chars
            bit 7, b
            jr nz, .down
            bit 6, b
            jr nz, .up
            bit 4, b
            jr nz, .right
            bit 5, b
            jp nz, .left
            jr .loop
.up:        ld d, 0                         ; (a single monster: the nearest one in the pressed
            call bs_tdir                    ;   direction on the screen, owner 2026-12-04; none
            jr nc, .loop                    ;   that way: FF2's own steps)
            call bs_tup
            jr .loop
.down:      ld d, 1
            call bs_tdir
            jr nc, .loop
            call bs_tdown
            jr .loop
.right:     ld d, 3                         ; (none that way from a single monster: the members,
            call bs_tdir                    ;   FF2's past the end)
            jp nc, .loop
            ld a, [bs_td]
            bit 7, a
            jr z, .toc0
.rt2:       ld a, [bs_td]                   ; (A798)
            cp 6
            jr nc, .toc0
            add a, 2
            ld [bs_td], a
            call bs_mok0
            jr c, .rt2
            jr .loop
.toc0:      xor a
            ld [bs_t0], a
            ld [bs_tc], a
            jr .loop
.left:      ld d, 2
            call bs_tdir
            jp nc, .loop
            ld a, [bs_td]
            bit 7, a
            jr z, .tocn
.lt2:       ld a, [bs_td]                   ; (A7B3)
            bit 7, a
            jr nz, .tocn
            cp 2
            jr c, .tocn
            sub 2
            ld [bs_td], a
            call bs_mtry
            jr c, .lt2
            jp .loop
.tocn:      xor a
            ld [bs_t0], a
            call bs_nchar
            dec a
            ld [bs_tc], a
            jp .loop
.chars:     bit 6, b                        ; (A7F1)
            jr nz, .cu
            bit 7, b
            jr nz, .cd
            bit 4, b
            jr nz, .cr
            bit 5, b
            jr nz, .cl
            jp .loop
.cu:        ld a, [bs_tc]
            and 7
            jr z, .cu0
            dec a
            ld [bs_tc], a
            jp .loop
.cu0:       call bs_nchar
            ld c, a
            ld a, [bs_te]
            and a
            ld a, c
            jr nz, .cu1
            or $80
            ld [bs_tc], a
            jp .loop
.cu1:       dec a
            ld [bs_tc], a
            jp .loop
.cd:        ld a, [bs_tc]
            bit 7, a
            jr z, .cd1
            xor a
            ld [bs_tc], a
            jp .loop
.cd1:       ld c, a
            call bs_nchar
            sub 2
            cp c
            jr c, .cd2
            ld a, c
            inc a
            ld [bs_tc], a
            jp .loop
.cd2:       ld a, [bs_te]
            and a
            ld a, $80
            jr z, .cd3
            xor a
.cd3:       ld [bs_tc], a
            jp .loop
.cr:        ld a, $FF                       ; to the monsters: as down from all
            ld [bs_t0], a
            ld a, $80
            ld [bs_td], a
            call bs_tdown
            jp .loop
.cl:        ld a, $FF                       ; as up from below the last
            ld [bs_t0], a
            ld a, 8
            ld [bs_td], a
            call bs_tup
            jp .loop
.a:         ld a, [bs_t0]
            and a
            jr nz, .am
            ld a, [bs_tc]
            bit 7, a
            jr z, .set
            ld a, $08
            jr .set
.am:        ld a, [bs_td]
            push af                         ; (remembered: a single monster)
            ld e, a
            ld a, [z_9E]
            ld c, a
            ld b, 0
            ld hl, bs_mt
            add hl, bc
            ld [hl], e
            pop af
            bit 7, a
            jr z, .am1
            ld a, $08
.am1:       or $80
.set:       ld b, a
            ld a, [z_9E]
            call ent
            ld de, $2B
            add hl, de
            ld [hl], b
            FAR BTL5_BANK, bb_tclose
            call bs_handoff
            ld b, $FF
            FAR UI_BANK, hand2_at
            and a
            ret
.b:         FAR BTL5_BANK, bb_tclose
            call bs_handoff
            ld b, $FF
            FAR UI_BANK, hand2_at
            ld a, [bs_nw]                   ; (the commands back for Fight; spells redraw their list)
            and a
            jr z, .bx
            ld a, [bs_tt]
            and a
            call z, bs_cmdwin
.bx:        scf
            ret
; the target's name in FF1's window (btl5.s bb_tname) while the hand is on one monster or member;
; none for all, or after SELECT
bs_tbn:     ld a, [bb_hide]
            and a
            ld a, $FF
            jr nz, .k
            ld a, [bs_t0]
            and a
            jr z, .c
            ld a, [bs_td]
            bit 7, a
            ld a, $FF
            jr nz, .k
            ld a, [bs_td]                   ; (a monster in the field's upper half: the window at
            and 7                           ;   the bottom, else at the top: FF1's first rule,
            push af                         ;   the window never over the hand)
            call bs_mhpos
            pop af
            or $10
            ld b, a
            ld a, c
            cp 48
            ld a, b
            jr c, .k
            or $40
            jr .k
.c:         ld a, [bs_tc]
            bit 7, a
            ld a, $FF
            jr nz, .k
            ld a, [bs_tc]
            and 3
            or $20
.k:         ld hl, bb_tl
            cp [hl]
            ret z
            ld [hl], a
            cp $FF
            jr z, .off
            ld b, 72                        ; (bb_tyn: the line)
            bit 6, a
            jr z, .ty
            ld b, 0
.ty:        push af
            ld a, b
            ld [bb_tyn], a
            pop af
            bit 4, a
            jr z, .mem
            and 7                           ; (a slot no monster holds: no window; FF1's guard)
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .off
            or $80
            jr .nm
.mem:       and 3
            ld e, a
            ld a, [c_on + 3]                ; (no fourth member: no window)
            add a, 3
            dec a
            cp e
            jr c, .off
            ld a, e
.nm:        ld de, bs_line
            call bs_ename
            xor a
            ld [de], a
            ld hl, bs_line
            FAR BTL5_BANK, bb_tname
            ret
.off:       FAR BTL5_BANK, bb_tclose
            ret
; the fight's targeting: the monsters' names window in place of the commands while the hand is on
; the monsters, the commands back on the members (spells: their list stays)
bs_tnames:  ld a, [bs_tt]
            and a
            ret nz
            ld a, [bs_t0]
            and a
            jr z, .c
            ld a, [bs_nw]
            and a
            ret nz
            inc a
            ld [bs_nw], a
            ld b, $FF                       ; (the parked command hand away with its window)
            FAR UI_BANK, hand2_at
            call bs_handoff                 ; (and the command hand: not a frame over the names)
            jp bs_party
.c:         ld a, [bs_nw]
            and a
            ret z
            xor a
            ld [bs_nw], a
            jp bs_cmdwin
; (A74A) up among the monsters
bs_tup:     ld a, [bs_td]
            and $0F
            ld [bs_td], a
            jr z, .all
            dec a
            ld [bs_td], a
            call bs_mtry
            jr c, bs_tup
            ret
.all:       ld a, $88
            ld [bs_td], a
            ld a, [bs_te]
            and a
            jr nz, bs_tup
            ret
; (A76E) down among the monsters
bs_tdown:   ld a, [bs_td]
            bit 7, a
            jr z, .n
            xor a
            ld [bs_td], a
            jr .chk
.n:         cp 7
            jr nc, .all
            inc a
            ld [bs_td], a
.chk:       call bs_mtry
            jr c, bs_tdown
            ret
.all:       ld a, $80
            ld [bs_td], a
            ld a, [bs_te]
            and a
            jr nz, bs_tdown
            ret
; D = 0 up, 1 down, 2 left, 3 right: from the single monster bs_td to the nearest one that way on
; the screen (picture middles in half cells; the distance that way + twice the distance across), a
; fight's back row left out. NC: bs_td set; carry: none that way (or all monsters chosen)
bs_tdir:    ld a, d
            ldh [bt_dd], a
            ld a, [bs_td]
            bit 7, a
            jr nz, .none
            ld e, a
            call .mid                       ; B, C = its middle
            ld a, b
            ldh [bt_dx], a
            ld a, c
            ldh [bt_dy], a
            ld a, $FF
            ldh [bt_db], a                  ; (the best distance so far)
            ldh [bt_ds], a                  ; (its slot)
            ld e, 7
.sl:        ld a, [bs_td]
            cp e
            jr z, .nx
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .nx
            ld a, [bs_te]
            and a
            jr z, .ok
            ld hl, b_rowf
            add hl, de
            ld a, [hl]
            and a
            jr nz, .nx
.ok:        call .mid
            ldh a, [bt_dx]                  ; B = dx, C = dy (signed: this one less the first)
            ld d, a
            ld a, b
            sub d
            ld b, a
            ldh a, [bt_dy]
            ld d, a
            ld a, c
            sub d
            ld c, a
            ldh a, [bt_dd]                  ; -> B = that way, C = across (left / right: as
            cp 2                            ;   they are)
            jr nc, .h
            ld a, b                         ; (up / down: B = dy, C = dx)
            ld b, c
            ld c, a
.h:         ldh a, [bt_dd]
            and 1
            jr nz, .p
            xor a                           ; (up / left: that way is negative)
            sub b
            ld b, a
.p:         ld a, b
            and a
            jr z, .nx
            bit 7, a
            jr nz, .nx
            ld a, c                         ; |across| x 2 + that way
            bit 7, a
            jr z, .ab
            cpl
            inc a
.ab:        add a, a
            jr c, .nx
            add a, b
            jr c, .nx
            ld b, a
            ldh a, [bt_db]
            cp b
            jr c, .nx
            jr z, .nx
            ld a, b
            ldh [bt_db], a
            ld a, e
            ldh [bt_ds], a
.nx:        dec e
            bit 7, e
            jr z, .sl
            ldh a, [bt_ds]
            cp $FF
            jr z, .none
            ld [bs_td], a
            and a
            ret
.none:      scf
            ret
; E = slot -> B = 2 b_x + b_w, C = 2 b_y + b_h (its picture's middle in half cells); D = 0, E kept
.mid:       ld d, 0
            ld hl, b_x
            add hl, de
            ld a, [hl]
            add a, a
            ld hl, b_w
            add hl, de
            add a, [hl]
            ld b, a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            add a, a
            ld hl, b_h
            add hl, de
            add a, [hl]
            ld c, a
            ret

; bs_td: carry when no monster there or (fighting) in the back row
bs_mtry:    ld a, [bs_td]
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .no
            ld a, [bs_te]
            and a
            ret z
            ld hl, b_rowf
            add hl, de
            ld a, [hl]
            and a
            ret z
.no:        scf
            ret
; A = slot: carry when empty
bs_mok0:    ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .no
            and a
            ret
.no:        scf
            ret
; A = the members taking part (3: the fourth away)
bs_nchar:   ld a, [c_on + 3]
            add a, 3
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
; the hands on the target: left of the monster's middle, or of the member; all: the first and the
; last (the second hand)
bs_thand:   ld a, [bs_t0]
            and a
            jr z, .c
            ld a, [bs_td]
            bit 7, a
            jr z, .m1
            ld c, 0                         ; all monsters: the first, the last
.f:         ld a, c
            call bs_mok0
            jr nc, .ff
            inc c
            ld a, c
            cp 8
            jr nz, .f
.ff:        ld a, c
            call bs_mhpos
            call bs_hand
            ld c, 7
.l:         ld a, c
            call bs_mok0
            jr nc, .lf
            dec c
            jr nz, .l
.lf:        ld a, c
            call bs_mhpos
            FAR UI_BANK, hand2_at
            ret
.m1:        call bs_mhpos
            call bs_hand
            ld b, $FF
            FAR UI_BANK, hand2_at
            ret
.c:         ld a, [bs_tc]
            bit 7, a
            jr z, .c1
            xor a                           ; all members: the first, the last
            call bs_chpos
            call bs_hand
            call bs_nchar
            dec a
            call bs_chpos
            FAR UI_BANK, hand2_at
            ret
.c1:        call bs_chpos
            call bs_hand
            ld b, $FF
            FAR UI_BANK, hand2_at
            ret
; A = slot -> B, C = the hand's place
bs_mhpos:   ld e, a
            ld d, 0
            push de
            call bs_mleft                   ; (the picture's first inked column in its middle
            pop de                          ;   rows: FF1's boss hand at the real left edge)
            ld hl, b_x
            add hl, de
            add a, [hl]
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
            ret
; E = slot -> A = the first column (from b_x) holding a tile other than the blank in the picture's
; middle rows (its height less a quarter at the top and bottom); 0 when none (BG map in VRAM)
bs_mleft:   ld hl, b_w
            add hl, de
            ld a, [hl]
            and a
            ret z
            ld [bb_gl], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld c, a
            srl a
            srl a
            ld b, a
            ld a, c
            sub b
            sub b
            jr nz, .h
            inc a
.h:         ld [bb_gl + 1], a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            add a, b
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $98
            ld h, a
            push hl
            ld hl, b_x
            add hl, de
            ld a, [hl]
            pop hl
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld b, 0
.col:       push hl
            ld a, [bb_gl + 1]
            ld c, a
.row:       di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, [hl]
            ei
            cp BS_MBLANK
            jr nz, .got
            ld de, 32
            add hl, de
            dec c
            jr nz, .row
            pop hl
            inc hl
            inc b
            ld a, [bb_gl]
            cp b
            jr nz, .col
            xor a
            ret
.got:       pop hl
            ld a, b
            ret
; A = member -> B, C
bs_chpos:   and 3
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
            ret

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
            jp bs_wait                      ; (the actions follow: their messages replace it)
; the queue's messages, one after another (0C/AB0D), then the idle windows
bs_msgq:    call bs_msgk
            jp bs_party
bs_msgk:    call bs_mwin                    ; (the window kept: "You won!" through the victory poses)
            xor a
            ld [bs_qln], a
            jp bs_queue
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
            call bs_fit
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
            ld a, [hl]                      ; (already off: not counted twice)
            cp $FF
            jr z, .w
            ld [hl], $FF
            ld hl, b_slot2
            add hl, de
            set 7, [hl]
            ld a, e
            ld b, 2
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
; bs_line within the window's 144 pixels (condensed): trailing '!' dropped while wider (a joined
; message: "Transformation attack is blocked!!")
bs_fit:     ld de, bs_line
            ld hl, 0
.l:         ld a, [de]
            and a
            jr z, .e
            push de
            push hl
            ld l, a
            ld h, 0
            ld de, BT_WID
            add hl, de
            ld a, BT_BANK
            call far_byte
            pop hl
            ld e, a
            ld d, 0
            add hl, de
            pop de
            inc de
            jr .l
.e:         ld a, h                         ; (sum of advances - 1 = the width)
            and a
            jr nz, .w
            ld a, l
            cp 146
            ret c
.w:         ld a, e
            cp low(bs_line)
            jr nz, .t
            ld a, d
            cp high(bs_line)
            ret z
.t:         dec de
            push de
            ld hl, BT_WID + 256
            ld a, BT_BANK
            call far_byte
            pop de
            ld b, a
            ld a, [de]
            cp b
            ret nz
            xor a
            ld [de], a
            jr bs_fit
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
bs_sid:     cp 128                          ; (past the tables: the empty string)
            jr c, .ok
            ld hl, BT_EMPTY
            ret
.ok:        ld e, a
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
; A = an item / weapon code -> bs_line = its name (the menus' names, NAMES_BANK)
bs_iname:   ld l, a
            ld h, 0
            add hl, hl
            ld de, $4000
            add hl, de
            ld a, NAMES_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, NAMES_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, bs_line
            ld bc, 24
            ld a, NAMES_BANK
            call far_copy
            xor a
            ld [bs_line + 24], a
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
; A = a slot, B = the kind (1 killed, 2 ran away): FF2's death (0B/A970: fx.s fx_die)
bs_mgone:   FAR FX_BANK, fx_die
            ret

; ---- 0C/A98C: an action shown, FF1's way (owner, 2026-12-04: "a true evolution of FF1's system"): a
; spell, ability or item named in the top window (btl5.s) while it is cast; no window for what the
; numbers show (the hits: a gold "n HITS" over the attacker; the damage, healing or MISS popping over
; the target, CRITICAL! above it); the bottom window only for what the numbers cannot show (FF2's
; status messages); the monsters killed taken off (0C/AAA7); the names / party windows up to date
bs_show:    ld a, [z_E1]
            cp $FF
            ret z
            FAR BTL5_BANK, bq_filt          ; (the queue without what the numbers show)
            ld a, [z_E4]                    ; a spell: its name and level in the top window
            cp $64
            jr c, .nb
            ld a, [z_26]                    ; (an item or a weapon used: its own name, FF1's
            cp 4                            ;   rule; the spell's for magic)
            jr nc, .sp
            ld e, a
            ld d, 0
            ld hl, bs_itm
            add hl, de
            ld a, [hl]
            cp $FF
            jr z, .sp
            call bs_iname
            ld a, [bs_line]
            and a
            jr z, .nb
            jr .op
.sp:        ld a, [z_E4]
            sub $64                         ; (0C/ACF3)
            ld hl, BT_ATK
            call bs_str
            ld a, [bs_line]                 ; (no name: no window)
            and a
            jr z, .nb
            ld a, $FF
            ld [de], a
            inc de
            push de
            GET p_9F, $25
            ld l, a
            ld h, 0
            pop de
            call bs_num
.op:        ld hl, bs_line
            FAR BTL5_BANK, bb_open
.nb:        call bs_anim
            ld a, [z_27]                    ; (FF1: the top window closes before an effect drawn
            and a                           ;   under it: the first member stands there)
            jr nz, .nu
            FAR BTL5_BANK, bb_close
.nu:        GET p_9F, $2A                   ; (none for $FE, nor a paralyzed or sleeping attacker)
            cp $FE
            jr z, .na
            GET p_9F, 9
            and $48
            jr nz, .na
            FAR FX_BANK, fx_attack
            ld a, 1
            ld [z_2B], a
.na:        ld a, [z_E4]                    ; (a fight's hits: the label over the attacker)
            and a
            jr z, .l2
            cp $64
            jr nc, .l2
            ld [pop_hc], a
            ld a, [pop_lb]
            or 2
            ld [pop_lb], a
.l2:        ld a, $FF                       ; the result as a popping number: healing in green, the
            ld [fz + 20], a                 ;   damage, or MISS
            ld a, [bs_hf]
            and a
            jr z, .l2d
            xor a
            ld [bs_hf], a
            ld a, 1
            jr .pk
.l2d:       ld a, [z_AE + 1]                ; (bit 7: no damage shown)
            bit 7, a
            jr nz, .l3
            ld a, [z_E4]
            and a
            ld a, 2                         ; (no hits: MISS)
            jr z, .pk
            ld a, [z_AE]
            ld [bs_hv], a
            ld a, [z_AE + 1]
            ld [bs_hv + 1], a
            xor a
.pk:        ld [fz + 20], a
.l3:        ld a, [fz + 20]
            cp $FF
            jr nz, .pp
            ld a, [pop_lb]                  ; (no number: the labels alone)
            and a
            jr z, .np
            ld a, 3
.pp:        push af                         ; (the numbers never under the top window)
            FAR BTL5_BANK, bb_close
            pop af
            push af
            and a                           ; (damage to a member: FF1's flinch)
            call z, bs_flinch
            pop af
            FAR BTL4_BANK, b4_pop
.np:        call bs_kill
            ld a, [b_msgq]                  ; what the numbers cannot show
            cp $FF
            jr z, .nm
            call bs_mwin
            xor a
            ld [bs_qln], a
            call bs_queue
.nm:        ld a, [z_26]                    ; (the attacker back in its place)
            cp 4
            jr nc, .w
            call bs_back
.w:         ld a, [z_A6]                    ; (an action on all: the top window stays for the
            cp 2                            ;   next target)
            jr nc, .x
            FAR BTL5_BANK, bb_close
            xor a                           ; (the next action may open it again)
            ld [bb_dn], a
.x:         jp bs_party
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

; HL = a number -> its digits at DE (FF2 letter codes, 0 after); DE left at the 0
bs_num:     ld a, e
            ld [bs_te + 0], a               ; (the start: leading zeros dropped until a digit)
            ld a, $FF
            ld [bs_n], a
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
.d:         xor a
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
            ld a, [bs_n]                    ; (no digit yet: a zero dropped)
            inc a
            ret z
            xor a
.w:         ld c, a
            xor a
            ld [bs_n], a
            ld a, c
            add a, T_DIGIT0
            ld [de], a
            inc de
            ret
; the action's start: the acting member steps forward (0B/A620); the rest is fx.s
bs_anim:    ld a, [z_26]
            cp 4
            ret nc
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
            ld b, 1
            call bs_mgone
            ld hl, b_left
            dec [hl]
            ret
bs_spose2:  call bs_spose
            jp bs_sprites

; ---- the party ran (0B/AE6E; FF1's run off, owner 2026-11-23): the members who can move turn
; round (mirrored), a step sound, a moment, then run off to the right 3 px a frame, the walking pose
; every 4 frames; the fallen and the stone stay
bs_runoff:  ld a, SFX_MOVE
            ld [sfx_req], a
            xor a
            ld b, a
.t:         call bs_canmv
            jr nz, .tn
            ld e, b
            ld d, 0
            ld hl, bs_bit
            add hl, de
            ld a, [bs_flip]
            or [hl]
            ld [bs_flip], a
.tn:        inc b
            ld a, b
            cp 4
            jr c, .t
            call bs_sprites
            ld b, 10
.w:         push bc
            call wait_frame
            pop bc
            dec b
            jr nz, .w
.f:         ld c, 0                         ; members still on the screen
            ld b, 0
.m:         call bs_canmv
            jr nz, .nx
            ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            cp 168
            jr nc, .nx
            add a, 3
            ld [hl], a
            inc c
            call bs_wpose
.nx:        inc b
            ld a, b
            cp 4
            jr c, .m
            ld a, c
            and a
            ret z
            push bc
            call bs_sprites
            call wait_frame
            pop bc
            jr .f
; member B's pose: walking (2) / standing (1) every 4 frames
bs_wpose:   push bc
            ld a, b
            ld [bs_i], a
            ld hl, c_pose
            add hl, de
            ld a, [frames]
            and 4
            rrca
            rrca
            inc a                           ; (1 / 2)
            cp [hl]
            ld [hl], a
            call nz, bs_ptile
            pop bc
            ret
bs_canmv:   ld a, b                         ; NZ: member B cannot move (off, fallen, stone)
            push bc
            ld e, a
            ld d, 0
            ld hl, c_on
            add hl, de
            ld a, [hl]
            and a
            jr z, bs_cn
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            cp 8
            jr z, bs_cn
            ld hl, c_look
            add hl, de
            ld a, [hl]
            and 4
            pop bc
            ret
bs_cn:        or 1
            pop bc
            ret
; ---- the party walks in from the right before the first command (FF1, owner 2026-11-22): each
; member who can move from past the screen's edge (8 px apart), 2 px a frame, the walking pose every
; 4 frames; then everyone's natural pose
bs_walkin:  xor a
            ld [bs_flip], a
            ld [fl_x], a
            ld [bb_dn], a
            ld b, a
.i:         call bs_canmv
            jr nz, .p
            ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, 160
            ld [hl], a
            jr .n
.p:         ld a, b                         ; (one who cannot move: at its place from the start)
            push bc
            call bs_basex
            pop bc
            ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld [hl], a
.n:         inc b
            ld a, b
            cp 4
            jr c, .i
.f:         ld c, 0
            ld b, 0
.m:         call bs_canmv
            jr nz, .nx
            ld a, b
            push bc
            call bs_basex
            pop bc
            ld l, a                         ; L = its place
            ld e, b
            ld d, 0
            push hl
            ld hl, c_x
            add hl, de
            ld a, [hl]
            pop de
            cp e
            jr z, .nx0
            jr c, .nx0
            sub 2
            cp e
            jr nc, .s
            ld a, e
.s:         ld e, b
            ld d, 0
            ld hl, c_x
            add hl, de
            ld [hl], a
            inc c
            call bs_wpose
            jr .nx
.nx0:       ld e, b
            ld d, 0
.nx:        inc b
            ld a, b
            cp 4
            jr c, .m
            ld a, c
            and a
            jr z, .d
            push bc
            call bs_sprites
            call wait_frame
            pop bc
            jr .f
.d:         call bs_sall                    ; (their natural poses)
            jp bs_sprites

; ---- the party's victory (0B/ADBF, after "You won!"): FF2's victory song (0B/9309), the able members'
; victory pose (5) and back (pose xor 4) three times 24 frames apart; then their poses by status again
bs_vsong:   ld hl, BD_SONGS + 3             ; (the song with "Won the battle!!", not after it:
            ld a, BD11                      ;   owner, 2026-12-04, it started late)
            call far_byte
            ld [MZ + $E0], a
            ret
bs_vdance:  ld bc, $0005
            call .pose
            ld a, 3
.r:         push af
            ld b, 24
.w:         push bc
            call wait_frame
            pop bc
            dec b
            jr nz, .w
            ld bc, $FF04
            call .pose
            pop af
            dec a
            jr nz, .r
            jp bs_sall
; every member not dead or stone (FF2: status pose < 3): pose = (pose & B) xor C, shown
.pose:      xor a
.p:         ld [bs_i], a
            push bc
            call ent
            ld de, 8
            add hl, de
            ld a, [hl]
            pop bc
            and $C0
            jr nz, .pn
            ld a, [bs_i]
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld a, [hl]
            and b
            xor c
            ld [hl], a
            push bc
            call bs_ptile
            pop bc
.pn:        ld a, [bs_i]
            inc a
            cp 4
            jr nz, .p
            jp bs_sprites

; ---- victory messages ---------------------------------------------------------------------------
; HL = gil found: "<n> Gil obtained" (05/A4C8)
bs_gilmsg:  push hl
            call bs_mwin
            pop hl
            ld de, bs_line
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
            xor a                           ; (pages: the name, then up to three of FF2's growth
            ld [bs_gl], a                   ;   lines, FF1's one results window)
.m:         ld a, [z_AD]
            and a
            jr nz, .mm
            ld a, [bs_gl]                   ; (the last page shown)
            and a
            jp z, bs_party
            call bs_wup
            ld a, [z_AB]
            ld b, a
            call bs_wait
            jp bs_party
.mm:        dec a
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
            ld hl, bs_gl                    ; the next line of the page
            inc [hl]
            ld a, [hl]
            ld hl, bs_line
            call bs_mlinec
            ld a, [bs_gl]
            cp 3
            jr c, .m
            call bs_wup                     ; (a full page: held, then its lines cleared)
            ld a, [z_AB]
            ld b, a
            call bs_wait
            call bs_gclr
            xor a
            ld [bs_gl], a
            jr .m
; the results page's lines 1-3 cleared (cells blank, their texts dropped)
bs_gclr:    ld c, BS_WROW + 2
.r:         push bc
            ld l, c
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
            pop bc
            push bc
            ld a, [dl_n]
            and a
            jr z, .nx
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
.nx:        pop bc
            inc c
            ld a, c
            cp BS_WROW + 5
            jr nz, .r
            ret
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

; ---- 0C/9D44: Magic. The member's 16 spells (record 1 + $30) in two columns, three rows a page
; (the approved list: names at x 17 / 89, the hand at x 0 / 72; MP and the cost below). A spell:
; its level (record 2 + $10 + 2 k, + 1) is the cost and the record's +$25, the command its id + 1;
; the target by the spell's side (0B/9350); counted (0C/9E46). B: carry (back to the commands)
bs_magic:   FAR BTL_BANK, bt_ptrs
            ld b, 0                         ; any spell?
            ld c, 16
            ld a, $30
            call bs_r1
.any:       ld a, [hl+]
            or b
            ld b, a
            dec c
            jr nz, .any
            ld a, b
            and a
            jr z, .cant
            GET p_80, 8                     ; amnesia, curse; mute
            and $30
            jr nz, .cant
            inc hl
            ld a, [hl]
            and $10
            jr z, .ok
.cant:      ld a, $08                       ; Magic can't be used
            call bs_msg1
            call bs_party
            call bs_cmdwin
            scf
            ret
.ok:        xor a
            ld [bs_k], a
            ld a, $FF
            ld [bs_td], a
.draw:      call bs_mlist
.in:        call bs_mhand
            call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [bs_k]
            bit 4, b
            jr nz, .lr
            bit 5, b
            jr nz, .lr
            bit 7, b
            jr nz, .dn
            bit 6, b
            jr nz, .up
            jr .in
.lr:        xor 1
            cp 16
            jr nc, .in
            ld [bs_k], a
            jr .draw
.dn:        add a, 2
            cp 16
            jr nc, .in
            jr .pg
.up:        sub 2
            jr c, .in
.pg:        ld [bs_k], a
            jr .draw
.b:         call bs_handoff
            scf
            ret
.a:         ld a, [bs_k]                    ; an empty slot: no
            add a, $30
            call bs_r1
            ld a, [hl]
            and a
            jr z, .err
            sub $BF                         ; the command, the level (the cost)
            PUT p_80, $2A
            ld a, [bs_k]
            add a, a
            add a, $10
            call bs_r2
            ld a, [hl]
            inc a
            ld [bs_i], a
            PUT p_80, $25
            GET p_80, $0C                   ; MP >= the cost
            ld c, a
            inc hl
            ld b, [hl]
            ld a, [bs_i]
            ld e, a
            ld a, c
            sub e
            ld a, b
            sbc a, 0
            jr c, .err
            GET p_80, $2A                   ; its side: 0B/9350, bit (command - 1)
            dec a
            ld c, a
            srl a
            srl a
            srl a
            ld e, a
            ld d, 0
            ld hl, $5350
            add hl, de
            ld a, BD11
            call far_byte
            ld b, a
            ld a, c
            and 7
            inc a
.bt:        dec a
            jr z, .bd
            srl b
            jr .bt
.bd:        ld a, b
            and 1
            inc a                           ; 1 members, 2 monsters
            call bs_target
            jr c, .redo
            ld a, [z_9E]                    ; counted: spells used, black / white magic
            swap a
            ld b, a
            ld a, [bs_k]
            add a, b
            ld e, a
            ld d, 0
            ld hl, b_spuse
            add hl, de
            inc [hl]
            ld a, [z_9E]
            ld e, a
            GET p_80, $2A
            cp $15
            ld hl, b_blk
            jr c, .bk
            ld hl, b_wht
.bk:        add hl, de
            inc [hl]
            and a
            ret
.err:       call snd_err
            jp .in
.redo:      ld a, $FF
            ld [bs_td], a
            jp .draw
; A = list position -> A = its page (/ 6)
bs_page:    ld c, 0
.l:         cp 6
            jr c, .x
            sub 6
            inc c
            jr .l
.x:         ld a, c
            ret
; the spell list's page (bs_k's): window, names, MP cur/max, MP Cost
bs_mlist:   ld a, [bs_k]                    ; page = k / 6
            ld c, 0
.p:         cp 6
            jr c, .pd
            sub 6
            inc c
            jr .p
.pd:        ld a, c
            ld [bs_n], a
            call bs_mwin
            ld a, [bs_n]                    ; the six slots
            ld b, a
            add a, a
            add a, b
            add a, a
            ld [bs_i], a
            ld c, 0
.s:         push bc
            ld a, [bs_i]
            add a, c
            cp 16
            jr nc, .sn
            add a, $30
            call bs_r1
            ld a, [hl]
            and a
            jr z, .sn
            pop bc
            push bc
            push af
            ld a, c
            srl a
            add a, BS_WROW + 1
            ld c, a
            pop af
            pop de
            push de
            bit 0, e
            ld b, 17
            jr z, .x
            ld b, 89
.x:         ld d, S_WHITE
            FAR UI_BANK, tx_name
.sn:        pop bc
            inc c
            ld a, c
            cp 6
            jr nz, .s
            ld hl, s_mp                     ; MP cur/max
            ld bc, 8 * 256 + BS_WROW + 4
            ld a, S_DIM
            FAR UI_BANK, tx
            GET p_80, $0C
            ld [bs_line], a
            inc hl
            ld a, [hl]
            ld [bs_line + 1], a
            GET p_80, $10
            ld [bs_line + 2], a
            inc hl
            ld a, [hl]
            ld [bs_line + 3], a
            ld hl, bs_line
            ld bc, 70 * 256 + BS_WROW + 4
            ld a, S_WHITE | S_RIGHT | S_COND
            FAR UI_BANK, tx_cm
            call bs_cost
            ld a, [bs_n]                    ; (the same page: drawn in place)
            ld hl, bs_td
            cp [hl]
            ld [hl], a
            jp z, bs_wup2
            jp bs_wup
; the cost of the spell under the hand, at the window's bottom right
bs_cost:    ld a, [bs_k]
            add a, $30
            call bs_r1
            ld a, [hl]
            and a
            ret z
            ld a, $07                       ; MP Cost
            ld hl, BT_MSG
            call bs_str
            ld a, $FF
            ld [de], a
            inc de
            push de
            ld a, [bs_k]
            add a, a
            add a, $10
            call bs_r2
            ld a, [hl]
            inc a
            ld l, a
            ld h, 0
            pop de
            call bs_num
            ld hl, bs_line
            ld bc, 151 * 256 + BS_WROW + 4
            ld a, S_DIM | S_RIGHT | S_COND
            FAR UI_BANK, tx
            ret
bs_mhand:   ld a, [bs_k]
            ld c, a
            ld b, 0
.r:         ld a, c                         ; position on the page
            cp 6
            jr c, .rd
            sub 6
            ld c, a
            jr .r
.rd:        ld a, c
            and 1
            ld b, -3 & $FF
            jr z, .x
            ld b, 72
.x:         ld a, c
            srl a
            add a, BS_WROW + 1
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            jp bs_hand
; record 1 / 2 of z_9E + A -> HL
bs_r1:      ld e, a
            ld d, 0
            ld a, [p_7A]
            ld l, a
            ld a, [p_7A + 1]
            ld h, a
            add hl, de
            ret
bs_r2:      ld e, a
            ld d, 0
            ld a, [p_7E]
            ld l, a
            ld a, [p_7E + 1]
            ld h, a
            add hl, de
            ret

; ---- 0C/9F78: Gear: the hands and the two item slots (record 1 + $1C-$1F). A slot, then another:
; the same one: used (its spell: 0C/8336; a weapon's: 0C/80F6 byte 8), turn taken (NC); two: swapped
; by FF2's rules (0C/A05B), the equipment worked out again, back to the commands (carry). B: carry
bs_gear:    FAR BTL_BANK, bt_ptrs
            xor a
            ld [bs_k], a
            ld a, $FF
            ld [bs_tc], a                   ; (the first pick: none)
.draw:      call bs_glist
.in:        call bs_ghand
            call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [bs_k]
            bit 7, b
            jr z, .u
            inc a
.u:         bit 6, b
            jr z, .s
            dec a
.s:         and 3
            ld [bs_k], a
            jr .in
.b:         ld a, [bs_tc]                   ; a pick undone, else back
            inc a
            jr z, .bx
            ld a, $FF
            ld [bs_tc], a
            jr .in
.bx:        call bs_handoff
            ld b, $FF
            FAR UI_BANK, hand2_at
            scf
            ret
.a:         ld a, [bs_tc]
            inc a
            jr nz, .two
            ld a, [bs_k]                    ; the first pick
            ld [bs_tc], a
            jr .in
.two:       ld a, [bs_tc]
            ld b, a
            ld a, [bs_k]
            cp b
            jr z, .use
            call bs_swap
            jr c, .bad
            call bs_handoff
            ld b, $FF
            FAR UI_BANK, hand2_at
            scf
            ret
.bad:       call snd_err
            ld a, $FF
            ld [bs_tc], a
            jr .in
.use:       ld a, $FF
            ld [bs_tc], a
            call bs_use
            jr c, .bad
            call bs_handoff
            ld b, $FF
            FAR UI_BANK, hand2_at
            and a
            ret
; the gear window: labels (grey), names
bs_glist:   call bs_mwin
            ld a, $04
            ld c, BS_WROW + 1
            call .lab
            ld a, $05
            ld c, BS_WROW + 2
            call .lab
            ld a, $06
            ld c, BS_WROW + 3
            call .lab
            xor a
.n:         push af
            add a, $1C
            call bs_r1
            ld a, [hl]
            and a
            jr z, .nn
            cp $30                          ; (bare hands: nothing shown)
            jr z, .nn
            pop bc
            push bc
            push af
            ld a, b
            add a, BS_WROW + 1
            ld c, a
            pop af
            push af                         ; (a name too wide for x 62-151 in the regular
            push bc                         ;   letters: condensed; btldata BT_NWIDE)
            ld c, a
            srl a
            srl a
            srl a
            ld e, a
            ld d, 0
            ld hl, BT_NWIDE
            add hl, de
            ld a, BT_BANK
            call far_byte
            ld b, a
            ld a, c
            and 7
            inc a
            ld c, a
            ld a, b
.bt:        rrca
            dec c
            jr nz, .bt
            rlca                            ; (the bit into bit 0... carry: the bit)
            and 1
            add a, a
            add a, a                        ; (S_COND = 4)
            ld d, a
            pop bc
            pop af
            ld b, 62
            FAR UI_BANK, tx_name
.nn:        pop af
            inc a
            cp 4
            jr nz, .n
            jp bs_wup
.lab:       push bc
            ld hl, BT_MSG
            call bs_str
            pop bc
            ld b, 16
            ld hl, bs_line
            ld a, S_DIM | S_COND            ; (condensed: the names from x 62)
            FAR UI_BANK, tx
            ret
bs_ghand:   ld a, [bs_k]
            add a, BS_WROW + 1
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, -3 & $FF
            call bs_hand
            ld a, [bs_tc]                   ; the first pick: the second hand
            cp $FF
            ld b, a
            jr z, .h
            add a, BS_WROW + 1
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 60
.h:         FAR UI_BANK, hand2_at
            ret
; 0C/A141: use slot bs_k: carry when it cannot be
bs_use:     ld a, [bs_k]
            add a, $1C
            call bs_r1
            ld a, [hl]
            and a
            jr z, .no
            cp $30
            jr z, .no
            cp $2F
            jr nc, .n1
            sub $0E                         ; an item: its spell id - $0E
            jr .prop
.n1:        cp $98
            jr c, .wpn
            sub $77
            jr .prop
.wpn:       sub $30                         ; a weapon: byte 8 of 0C/80F6 + 9 (id - $30)
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, $40F6 + 8
            add hl, de
            ld a, BD12
            call far_byte
.prop:      ld l, a                         ; 0C/8336 + 5 x
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, BD_ATTACK
            add hl, de
            ld de, z_00
            ld bc, 5
            ld a, BD12
            call far_copy
            ld a, [z_00]
            cp $FF
            jr z, .no
            PUT p_80, $2A
            ld a, [z_00 + 1]
            PUT p_80, $25
            ld a, [z_00 + 2]
            PUT p_80, $26
            ld a, [z_00 + 3]                ; target: 1 all monsters, 5 itself, 6 all members,
            cp 1                            ;   else one of the 12 at random
            ld b, $88
            jr z, .t
            cp 5
            jr nz, .t6
            ld a, [z_9E]
            ld b, a
            jr .t
.t6:        cp 6
            ld b, $08
            jr z, .t
            ld b, 0
            ld a, $0B
            call brnd
            cp 4
            ld b, a
            jr c, .t
            sub 4
            or $80
            ld b, a
.t:         ld a, b
            PUT p_80, $2B
            ld b, 0                         ; used up: a roll under byte 4
            ld a, $63
            call brnd
            ld b, a
            ld a, [z_00 + 4]
            sub b
            jr c, .keep
            ld a, [bs_k]
            inc a
            ld c, a
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_cf2
            add hl, de
            ld [hl], c
            ld a, c
.keep:      ld c, a                         ; (FF2: the last value: no MP cost when nonzero)
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, b_cf1
            add hl, de
            ld [hl], c
            ld a, [bs_k]                    ; (the item, for its name in the top window: FF1)
            add a, $1C
            call bs_r1
            ld b, [hl]
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, bs_itm
            add hl, de
            ld [hl], b
            and a
            ret
.no:        scf
            ret
; 0C/A05B: swap slots bs_tc and bs_k by FF2's rules; carry when not allowed
bs_swap:    ld a, [bs_tc]
            ld b, a
            ld a, [bs_k]
            ld c, a
            cp 2                            ; both item slots: no
            jr c, .o
            ld a, b
            cp 2
            jr nc, .no
.o:         ld a, b                         ; B < C
            cp c
            jr c, .s
            ld a, b
            ld b, c
            ld c, a
.s:         ld a, b
            add a, $1C
            ld b, a
            ld a, c
            add a, $1C
            ld c, a
            push bc
            ld a, b
            call bs_r1
            ld a, [hl]
            ld [z_00], a                    ; $64
            pop bc
            push bc
            ld a, c
            call bs_r1
            ld a, [hl]
            ld [z_00 + 1], a                ; $65
            pop bc
            ld a, [z_00]
            ld d, a
            ld a, [z_00 + 1]
            cp d
            jr z, .no
            and a
            jr z, .t
            cp $30
            jr c, .no
.t:         ld a, c                         ; the second an item slot: hands' rules
            cp $1E
            jr c, .ok
            ld a, [z_00 + 1]
            cp $68
            jr c, .w
            push bc                         ; a shield ($68-): both hands bare, or the other bare
            ld a, $1C
            call bs_r1
            ld a, [hl+]
            or [hl]
            pop bc
            cp $30
            jr z, .ok
            ld a, b
            xor 1
            push bc
            call bs_r1
            pop bc
            ld a, [hl]
            cp $30
            jr z, .ok
            jr .no
.w:         push bc                         ; a weapon: this hand a shield, or the other not one
            ld a, b
            call bs_r1
            pop bc
            ld a, [hl]
            cp $68
            jr nc, .ok
            ld a, b
            xor 1
            push bc
            call bs_r1
            pop bc
            ld a, [hl]
            cp $68
            jr c, .ok
.no:        scf
            ret
.ok:        push bc                         ; swapped; bare hands $30, empty item slots 0
            ld a, b
            call bs_r1
            ld a, [z_00 + 1]
            ld [hl], a
            pop bc
            ld a, c
            call bs_r1
            ld a, [z_00]
            ld [hl], a
            ld a, $1C
            call bs_r1
            ld b, 2
.h:         ld a, [hl]
            and a
            jr nz, .h1
            ld [hl], $30
.h1:        inc hl
            dec b
            jr nz, .h
            ld b, 2
.i:         ld a, [hl]
            cp $30
            jr nz, .i1
            ld [hl], 0
.i1:        inc hl
            dec b
            jr nz, .i
            ld a, [z_9E]                    ; the equipment's values again (battle mode)
            FAR UI_BANK, eq_update
            and a
            ret

; the names window: the items from bs_tmp on (one name's lines) cut at pixel 47, short of the count
bs_ncut:    ld a, [bs_tmp]
            ld b, a
            ld a, [dl_n]
            sub b
            ret z
            ld c, a
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, dl + 6
            add hl, de
.l:         ld [hl], 48                     ; (the pen's limit, x 48: names fit x 8-47 by their forms
                                            ;   (btldata), the count's cell 6 its own)
            ld de, 8
            add hl, de
            dec c
            jr nz, .l
            ret
; A = slot -> A = how many living slots hold its monster
bs_ncount:  ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld c, [hl]
            ld hl, b_slot
            ld b, 8
            ld e, 0
.l:         ld a, [hl+]
            cp c
            jr nz, .n
            inc e
.n:         dec b
            jr nz, .l
            ld a, e
            ret

; Cursor Memory (Config, on by default): member z_9E's last command -> A (0 Fight when off or new)
bs_mem:     ld a, [CF_FLAGS]
            bit 0, a
            ld a, 0
            ret nz
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, bs_mc
            add hl, de
            ld a, [hl]
            and 3
            ret
; the targeting's start: member z_9E's last monster when Cursor Memory is on and it still stands
; (else FF2's own start, already in bs_td)
bs_tmem:    ld a, [CF_FLAGS]
            bit 0, a
            ret nz
            ld a, [z_9E]
            ld e, a
            ld d, 0
            ld hl, bs_mt
            add hl, de
            ld a, [hl]
            cp 8
            ret nc
            ld c, a
            push bc
            call bs_mok0
            pop bc
            ret c
            ld a, [bs_te]                   ; (fight: the front row only, FF2's rule)
            and a
            jr z, .ok
            ld a, c
            call bs_mok
            ret c
.ok:        ld a, c
            ld [bs_td], a
            ret
