; ---- ttl.s (bank CODE15, on the UI copy): the title screen (docs/gb-title-screen.md; owner, 2026-12-02):
; the Final Fantasy I-II cartridge's SquareSoft logo and FINAL FANTASY logo, laid out at build time for FF III
; (title.py title_bank -> bank TTL_BANK: tools/gbtitle's art in the menus' small letters).
; VRAM: the title's tiles in bank 1 from TT_T0 ($48; $18-$47 stay the menus' icons, frames and hand), every
; cell attribute $08 (bank 1, palette 0); FINAL's 40 sprites (8 x 8, 8 columns x 5 rows) in bank 0 tiles 0-39
; (free on the title: the prophecy's letters are $70-$FF). Colours: BG palette 0 = grey, red, blue, white
; (FF3's NES $00 / $16 / $02 / $30 - the prophecy's blue), OBJ palette 0 = white for FINAL, OBJ palette 7 =
; the menus' hand. The LCD stays on throughout (a Color shows white with it off): every VRAM copy by the
; general-purpose DMA in the V-Blank (main.s vcopy), the palettes by the V-Blank's upload.
; The menus' V-Blank copies are stopped while the title owns VRAM (hufl), and at the end both VRAM banks'
; pool tiles are marked missing (as bst.s bs_dirty): the next menu sends every tile it shows.
tt_s       = xtr_k + 1          ; (the slide's frame: the encounter transition's bytes, free here)

; ---- SquareSoft: faded in from black, held 150 frames (A / START: on at once), the logo faded into the blue
; (the prophecy follows on the same blue: no black between them)
t_logo:     call tt_init
            ld a, 167                       ; (the window hidden: still the V-Blank)
            ldh [rWX], a
            ld a, 1                         ; the title's tiles
            ld hl, TT_TILES
            ld de, $8000 + 16 * TT_T0
            ld b, TT_NT
            call tt_vc
            xor a                           ; the logo's map, its attributes
            ld hl, TT_LOGO
            ld de, $9800
            ld b, 36
            call tt_vc
            ld a, 1
            ld hl, TT_ATR
            ld de, $9800
            ld b, 36
            call tt_vc
            ld a, 3                         ; fade in (from the boot's black)
.fi:        push af
            call tt_pl
            call tt_w4
            pop af
            dec a
            cp $FF
            jr nz, .fi
            ld b, 150                       ; held
.h:         push bc
            call wait_vbl
            call u_keys
            pop bc
            ld a, [m_new]
            and $09                         ; (A, START)
            jr nz, .fo
            dec b
            jr nz, .h
.fo:        ld a, 1                         ; the logo into the blue
.fl:        push af
            call tt_plb
            call tt_w4
            pop af
            inc a
            cp 5
            jr nz, .fl
            ret

; ---- the title. tt_q = 0: after the prophecy (its canvas all blue over the screen): FINAL slides in from
; the right (sprites) and FANTASY III from the left (the BG scrolled; the window, blue, hides its wrap round
; the 256-pixel map), 64 frames eased; FINAL drawn onto the map; the underline a cell a frame; the (c) line,
; the menu. tt_q = 1 (back from Extras, the file screen, the suspend question): the finished title faded in.
; Menu: New Game / Continue (greyed with nothing to continue: tt_ok); one Down past the last choice shows
; "Extras" alone (owner), Up shows the two again. A / START: tt_k = 0 New Game, 1 Continue, 2 Extras
t_title:    call tt_init
            ld a, 1
            ld hl, TT_TILES
            ld de, $8000 + 16 * TT_T0
            ld b, TT_NT
            call tt_vc
            call u_tiles                    ; (the hand: VRAM bank 1 $40-$43)
            xor a                           ; FINAL's sprites
            ld hl, TT_SPR
            ld de, $8000
            ld b, 40
            call tt_vc
            ld hl, TT_MAP0                  ; the map: FANTASY III alone (the slide), or all of it
            ld a, [tt_q]
            and a
            jr z, .m0
            ld hl, TT_MAPF
.m0:        xor a
            ld de, $9800
            ld b, 36
            call tt_vc
            ld a, 1
            ld hl, TT_ATR
            ld de, $9800
            ld b, 36
            call tt_vc
            ld hl, U_PALS + 64 + 7 * 8      ; (the hand's colours: OBJ palette 7)
            ld de, pal_sh + 64 + 7 * 8
            ld bc, 8
            call memcpy
            ld a, [tt_q]                    ; (back from Extras: the choice kept - Extras shown alone)
            and a
            jr nz, .kk
            ld [tt_k], a
.kk:        ld a, [tt_q]
            and a
            jp nz, .quick
            xor a                           ; the colours (the screen still the prophecy's blue canvas)
            call tt_pl
            xor a                           ; frame 0: FANTASY scrolled out of sight, FINAL's sprites
            ld [tt_s], a                    ;   off the right edge
            call tt_frame
            call wait_vbl
            ld a, TT_WY                     ; the window from FANTASY's top (its blue canvas the mask),
            ldh [rWY], a                    ;   the map shown above it
            ld a, [tt_wx]
            ldh [rWX], a
            xor a                           ; the window's map: the title's blue (palette 0), the
            ld hl, TT_WIN                   ;   prophecy's canvas (palette 4, blue too) replaced
            ld de, $9C00
            ld b, 36
            call tt_vc
            ld a, 1
            ld hl, TT_ATR
            ld de, $9C00
            ld b, 36
            call tt_vc
.sl:        ld a, [tt_s]                    ; the slide
            inc a
            cp TT_N
            jr z, .land
            ld [tt_s], a
            call tt_frame
            call wait_vbl
            ld a, [tt_wx]
            ldh [rWX], a
            jr .sl
.land:      xor a                           ; FINAL onto the map (the same pixels), then its sprites off
            ld hl, TT_FIN
            ld de, $9800 + 32 * TT_FR0
            ld b, 2 * TT_FRN
            call tt_vc
            call oam_hide
            call wait_vbl
            ld a, 167
            ldh [rWX], a
            xor a                           ; the underline, a cell a frame from the left
            ld [tt_s], a
.ul:        ld a, [tt_s]                    ; (32 bytes a step: steps 16-19 too - a swap
            ld l, a                         ;   only covers 0-15)
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, TT_ULS
            add hl, de
            xor a
            ld de, $9800 + 32 * TT_UL
            ld b, 2
            call tt_vc
            call wait_vbl
            ld hl, tt_s
            inc [hl]
            ld a, [hl]
            cp 20
            jr nz, .ul
            xor a                           ; the (c) line
            ld hl, TT_CP
            ld de, $9800 + 32 * TT_CPR
            ld b, 2
            call tt_vc
            call tt_rows
            jr .menu
.quick:     ld a, 4                         ; (black, as u_fadeout left it)
            call tt_pl
            call tt_rows
            call wait_vbl
            ld a, 167                       ; the menus' window off: the map alone
            ldh [rWX], a
            ld a, 3                         ; faded in
.qf:        push af
            call tt_pl
            call tt_w4
            pop af
            dec a
            cp $FF
            jr nz, .qf
.menu:      ld a, [tt_k]                    ; the hand: Continue when there is something (Extras
            cp 2                            ;   when back from it)
            jr z, .mh
            ld a, [tt_ok]
            ld [tt_k], a
.mh:        call tt_hand
.ml:        call wait_vbl
            call u_keys
            ld a, [m_new]
            ld b, a
            and $09                         ; A, START: chosen
            jr nz, .go
            ld a, [tt_k]
            bit 7, b
            jr nz, .dn
            bit 6, b
            jr z, .ml
            and a                           ; up
            jr z, .ml
            cp 2
            jr z, .ue
            xor a                           ; (Continue -> New Game)
            jr .mv
.ue:        ld a, [tt_ok]                   ; (Extras -> the two again: Continue, or New Game)
            ld [tt_k], a
            call tt_rows
            jr .snd
.dn:        cp 2                            ; down
            jr z, .ml
            and a
            jr nz, .de
            ld a, [tt_ok]                   ; (New Game -> Continue when it can be chosen)
            and a
            jr z, .de
            ld a, 1
            jr .mv
.de:        ld a, 2                         ; (the last one -> Extras alone)
            ld [tt_k], a
            call tt_rows
            jr .snd
.mv:        ld [tt_k], a
.snd:       ld a, $98                       ; (the cursor's sound)
            ld [S49], a
            jr .mh
.go:        ld a, $85
            ld [S49], a
            call wait_vbl
; the menus' state for what follows (the hand stays until their fade-out: ui.s u_open hides it)
tt_done:    ld a, 2
            ldh [rSVBK], a
            ld hl, UF_DBM                   ; (every pool tile missing in both banks: the title's tiles
            ld b, 23                        ;   are over bank 1's pool, its sprites over bank 0's start)
            call .f
            ld hl, UF_DBM + $20
            ld b, 23
            call .f
            xor a
            ld [uf_shok], a
            ld [uf_dark], a                 ; (shown, not black: Extras' fade-out left it 1, and the
                                            ;   V-Blank's fill then sent the next screen's tiles into
                                            ;   bank 1 - over the title's - during its fade-out; the
                                            ;   fade-out sets it again once black)
            ld hl, hufl
            set 0, [hl]
            ret
.f:         ld a, $FF
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ret

; the start of either screen: no sprites, the menus' V-Blank work stopped (it would write the pool's tiles
; over the title's), no gradient, no scroll, no canvas copy due
tt_init:    xor a
            ldh [hufl], a
            ld [uf_pl], a
            ld [uf_shok], a
            ld [m_dirty], a
            ldh [scx], a
            ldh [scy], a
            ld a, [wp_on]
            cp 2
            jr nz, .g
            xor a
            ld [wp_on], a
            ld a, WIN_LINE - 1
            ldh [rLYC], a
.g:         xor a
            ldh [gr_held], a
            call oam_hide
            call wait_vbl
            ld a, [tt_q]                    ; (the window hidden: the SquareSoft screen, the title shown
            and a                           ;   again - after the prophecy it covers the screen until
            ret z                           ;   the slide's first frame)
            ld a, 167
            ldh [rWX], a
            ret
; A = VRAM bank, HL = source (bank TTL_BANK), DE = VRAM, B = blocks of 16 bytes
tt_vc:      push af
            ld a, TTL_BANK
            ld [vc_src], a
            pop af
            jp vcopyx
; A = level 0 (full) - 4 (black): the title's colours into BG / OBJ palette 0, shown at the next V-Blank
tt_pl:      swap a
            ld e, a
            ld d, 0
            ld hl, TT_PAL
            add hl, de
            push hl
            ld de, pal_sh
            ld bc, 8
            ld a, TTL_BANK
            call rd_copy
            pop hl
            ld de, 8
            add hl, de
            ld de, pal_sh + 64
            ld bc, 8
            ld a, TTL_BANK
            call rd_copy
            ld a, 1
            ldh [pal_dirty], a
            ret
; A = level 1-4: the SquareSoft logo's colours toward the blue (4: all blue), BG palette 0
tt_plb:     add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, TT_PALB
            add hl, de
            ld de, pal_sh
            ld bc, 8
            ld a, TTL_BANK
            call rd_copy
            ld a, 1
            ldh [pal_dirty], a
            ret
tt_w4:      ld b, 4
.w:         push bc
            call wait_vbl
            pop bc
            dec b
            jr nz, .w
            ret
; the slide's frame tt_s: FINAL's 40 sprites at its x, FANTASY's scroll (scx, written by the V-Blank), the
; window's x for the wrap (tt_wx: written right after the frame's V-Blank)
tt_frame:   ld a, [tt_s]
            ld e, a
            ld d, 0
            ld hl, TT_SLX
            add hl, de
            ld a, TTL_BANK
            call rd_byte
            ld c, a                         ; FINAL's x (168: off the right edge)
            ld hl, oam_buf
            ld b, 0
.s:         ld a, b                         ; y = 8 row + TT_SPY + 16
            and $F8
            add a, TT_SPY + 16
            ld [hl+], a
            ld a, b                         ; x = FINAL's x + 8 column + 8 (232 at most)
            and 7
            add a, a
            add a, a
            add a, a
            add a, c
            add a, 8
            ld [hl+], a
            ld a, b                         ; tile = the sprite's number, bank 0, palette 0
            ld [hl+], a
            xor a
            ld [hl+], a
            inc b
            ld a, b
            cp 40
            jr nz, .s
            ld hl, TT_SLD
            add hl, de
            ld a, TTL_BANK
            call rd_byte
            ldh [scx], a
            ld hl, TT_WXT
            add hl, de
            ld a, TTL_BANK
            call rd_byte
            ld [tt_wx], a
            ret
; the menu's rows (13-15): New Game / Continue (Continue greyed with nothing to continue), or Extras alone
tt_rows:    ld a, [tt_k]
            cp 2
            ld a, 2
            jr z, .v
            ld a, [tt_ok]
            xor 1
.v:         ld e, a                         ; HL = TT_MN + 96 variant
            add a, a
            add a, e
            swap a
            add a, a
            ld l, a
            ld h, 0
            ld de, TT_MN
            add hl, de
            xor a
            ld de, $9800 + 32 * TT_MN0
            ld b, 6
            jp tt_vc
; the hand at the choice (the menus' rule: the fingertip just before the word)
tt_hand:    ld a, [tt_k]
            ld c, TT_NY - 4
            and a
            jr z, .h
            ld c, TT_CY - 4
            dec a
            jr z, .h
            ld c, TT_EY - 4
.h:         ld b, TT_NX - 2
            jp u_handp
