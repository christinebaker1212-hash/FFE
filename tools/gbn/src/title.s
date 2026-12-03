; FF1 native engine: the title (owner, 2026-12-02; docs/gb-title-screen.md, the same look in every
; port): the Final Fantasy I-II cartridge's SquareSoft logo, FF1's prologue (screens.s pro_show,
; the crystal theme from its first page on), then the title: FINAL slides in from the right as 24
; 8 x 16 sprites, FANTASY I from the left by the scroll (the window hides its 256-pixel wrap), the
; underline a cell a frame, the (c) line and the menu. New Game / Continue; one Down past Continue
; (past New Game when there is nothing to continue) shows Extras alone, Up brings the two back:
; the only way into the Extras (owner). The art and its layout: tools/gbtitle, laid out by
; build.py title_source in this bank from $6000 (TT_*).
; BG tiles: the title's in $8800 mode (0-127 at $9000, the rest at $8800), on the Color in VRAM
; bank 0 with palette 0; FINAL's sprite tiles at $8040 (tiles 4-51), OBJ palette 4 (Color; palette 3
; is the hand's: white there made it a blob, owner 2026-12-03) / OBP1 (kept and put back).

section wram, $CCEB                         ; (free: rammap.py)
tt_k:       ds 1                            ; the hand: 0 New Game, 1 Continue, 2 Extras
tt_ok:      ds 1                            ; 1: a file or a suspend point to continue
tt_bc:      ds 1                            ; 1: the Bestiary complete (its line at the top)
tt_t:       ds 1                            ; the slide: WX for the frame (167: the window off)
section wram, $DBB5                         ; (free: rammap.py)
tt_q:       ds 1                            ; t_title: 0 the slide, 1 at once, 2 at once on Extras
tt_o1:      ds 1                            ; OBP1 before the title

section bank 88, $4000

; ---- SquareSoft: faded in, held 150 frames (A or START: on at once); the prologue's first page
; fades it out (scr_open). Silent, as the cartridge.
t_logo:     call scr_open
            call tt_load
            ldh a, [is_cgb]                 ; (the Color shows the first screen after power-on
            and a                           ;   without the usual fade, main.s fd_on_off: black
            jr z, .s                        ;   first, then faded in here)
            ld hl, TT_ZERO
            ld a, $80
            ld b, 8
            call pal_blk
.s:         ld hl, TT_LOGO
            call tt_all
            call scr_show
            ldh a, [is_cgb]
            and a
            jr z, .f
            ld hl, TT_PAL
            ld a, $80
            ld b, 8
            call pal_blk
            ld a, 1
            ld [fd_in], a
            call fade_in
.f:
            ld b, 150
.h:         push bc
            call scr_frame
            pop bc
            ldh a, [pad_new]
            and $09
            ret nz
            dec b
            jr nz, .h
            ret

; ---- the title (tt_q: 0 the slide; 1 the finished title at once, after Extras / a question
; answered No; 2 the same with the hand on Extras). A = 0 New Game, 1 Continue, 2 Extras; the
; screen faded out and switched off (in V-Blank), OBP1 as it was.
t_title:    xor a
            ld [scr_mus], a                 ; (no jingle's song to bring back)
            ld [sfx_menu], a                ; (no menu sounds while it draws)
            ld a, [mus_cur]                 ; the crystal theme on from the prologue (after a soft
            cp TR_MINIMAP                   ;   reset, the Extras: started again)
            jr z, .m
            ld a, TR_MINIMAP
            call snd_track
.m:         ldh a, [rOBP1]
            ld [tt_o1], a
            call scr_open
            ld a, EXTRA_BANK                ; the Bestiary complete: its line, the gold SGB border
            ld hl, tm_draw                  ;   (a VRAM transfer: before the title's tiles)
            call bank_call
            ld [tt_bc], a
            call tt_load
            xor a                           ; (OBP1: FINAL's letters white)
            ldh [rOBP1], a
            ld hl, TT_SPR                   ; FINAL as 8 x 16 sprites (tiles 4-51)
            ld de, $8040
            ld bc, 24 * 32
            call memcpy
            ld a, SCR_BANK                  ; something to continue: a file or a good suspend point
            ld hl, ng_cont
            call bank_call
            ld a, 0
            jr c, .n
            inc a
.n:         ld [tt_ok], a
            ld [tt_k], a                    ; (the hand: Continue when there is something)
            ld a, [tt_q]
            and a
            jp nz, .now
            call scr_show                   ; the blue faded in (from white after a soft reset)
            xor a
            call tt_frame                   ; FANTASY I on the map, scrolled out of sight
            ld b, TT_FN0
            ld c, TT_FN1
            call tt_rows
            ld a, TT_FN0
            ld [sf_row], a
            xor a                           ; the slide (A or START: its end at once)
.sl:        push af
            call tt_frame
            call scr_frame
            call tt_lcdc
            pop af
            inc a
            ld b, a
            ldh a, [pad_new]
            and $09
            ld a, b
            jr z, .sn
            cp TT_N
            jr nc, .sn
            ld a, TT_N - 1
.sn:        cp TT_N
            jr c, .sl
            ld b, TT_FR0                    ; FINAL onto the map, then its sprites off
            ld c, TT_FR1
            call tt_rows
            ld a, TT_FR0
            ld [sf_row], a
.fw:        call scr_frame
            call tt_lcdc
            ld a, [sf_row]
            cp 18
            jr c, .fw
            ld hl, oam_buf + 32
            ld b, 24 * 4
            xor a
.hs:        ld [hl+], a
            dec b
            jr nz, .hs
            ld a, 167
            ld [tt_t], a
            call scr_frame
            ld a, LCDC_ON                   ; (the menus' LCDC: 8 x 8 sprites for the hand)
            ldh [rLCDC], a
            ld c, 0                         ; the underline, a cell a frame from the left
.ul:        push bc
            ld b, 0
            ld hl, TT_MAP + 20 * TT_UL
            add hl, bc
            ld a, [hl]
            ld [tw_qt], a
            ld hl, smap + 32 * TT_UL
            add hl, bc
            ld [hl], a
            ld hl, $9800 + 32 * TT_UL
            add hl, bc
            ld a, l
            ld [tw_ql], a
            ld a, h
            ld [tw_qh], a
            call scr_frame
            pop bc
            inc c
            ld a, c
            cp 20
            jr c, .ul
            ld b, TT_CP                     ; the (c) line and the menu
            ld c, TT_CP + 1
            call tt_rows
            call tt_two
            call tt_best
            xor a
            ld [sf_row], a
            jr .menu
.now:       ld hl, TT_MAP                   ; at once: the finished title
            call tt_all
            call tt_two
            call tt_best
            ld a, [tt_q]
            cp 2
            jr nz, .nx
            ld [tt_k], a
            call tt_one
.nx:        call scr_show
.menu:      xor a                           ; (a white fade-in after a soft reset is over: the
            ld [fd_wh], a                   ;   hand-over fades to black, as every screen)
            inc a
            ld [sfx_menu], a
.ml:        call tt_hand
            call scr_frame
            ldh a, [pad_new]
            ld b, a
            and $09                         ; A or START picks
            jr nz, .go
            bit 7, b
            jr nz, .dn
            bit 6, b
            jr z, .ml
            ld a, [tt_k]                    ; up
            cp 2
            jr z, .ue
            and a
            jr z, .ml
            xor a                           ; Continue -> New Game
            ld [tt_k], a
            jr .ml
.ue:        ld a, [tt_ok]                   ; Extras -> the two words (Continue when there is
            ld [tt_k], a                    ;   something, else New Game)
            call tt_two
            ld a, TT_MN0
            ld [sf_row], a
            jr .ml
.dn:        ld a, [tt_k]                    ; down
            cp 2
            jr z, .ml
            and a
            jr nz, .de                      ; Continue -> Extras
            ld a, [tt_ok]
            and a
            jr z, .de                       ; New Game, nothing to continue -> Extras
            ld a, 1
            ld [tt_k], a
            jr .ml
.de:        ld a, 2
            ld [tt_k], a
            call tt_one
            ld a, TT_MN0
            ld [sf_row], a
            jr .ml
.go:        ld a, SFX_SEL
            ld [sfx_req], a
            call hand_hide                  ; the hand-over: the hand off, faded out, the LCD off
            call fade_out                   ;   in V-Blank (the next screen fades in)
            call lcd_off
            ld a, [tt_o1]
            ldh [rOBP1], a
            ld a, [tt_k]
            ret

; the title's tiles, both maps blue, the map copy blue in palette 0, the colours (LCD off)
tt_load:    xor a
            ld [gr_wn], a                   ; (no windows: no gradient)
            ld hl, TT_TILES                 ; tiles 0-127 at $9000, the rest at $8800
            ld de, $9000
            ld bc, TT_NT1 * 16
            call memcpy
            ld de, $8800
            ld bc, TT_NT2 * 16
            call memcpy
            ld hl, $9800                    ; both maps: tile 0 (the blue), every cell
            ld b, 64
            xor a
            call fill32
            ldh a, [is_cgb]
            and a
            jr z, .s
            ld a, 1                         ; (the Color: palette 0, VRAM bank 0)
            ldh [rVBK], a
            ld hl, $9800
            ld b, 64
            xor a
            call fill32
            xor a
            ldh [rVBK], a
.s:         ld hl, smap
            ld b, 18
            xor a
            call fill32
            ld hl, sattr
            ld b, 18
            xor a
            call fill32
            ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld hl, TT_PAL                   ; BG palette 0: the title's colours (the LCD colour
            ld de, scr_buf                  ;   mode applied: pal_blk)
            ld bc, 8
            call memcpy
            ld hl, scr_buf
            ld a, $80
            ld b, 8
            call pal_blk
            ld a, $A0                       ; OBJ palette 4: white (FINAL's letters)
            call ocps_w
            ld b, 4
.ow:        ld a, $FF
            call ocpd_w
            ld a, $7F
            call ocpd_w
            dec b
            jr nz, .ow
            ret
.dmg:       ld a, %00110110                 ; the plain Game Boy / Super Game Boy: grey, light
            jp bgp_w                        ;   grey, black (the background), white

; the whole 20 x 18 map at HL to the map copy
tt_all:     ld b, 0
            ld c, 18
; rows B to C - 1 of the 20 x 18 map at HL (TT_MAP when tt_rows) to the map copy
tt_rws:     push hl
            push bc
            call tt_row
            pop bc
            pop hl
            inc b
            ld a, b
            cp c
            jr c, tt_rws
            ret
tt_rows:    ld hl, TT_MAP
            jr tt_rws
; row B of the map at HL to the map copy's row B
tt_row:     ld e, b
            ld d, 0
            push hl
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, de
            add hl, hl
            add hl, hl                      ; 20 B
            pop de
            add hl, de
            ld a, b
; the 20 bytes at HL to the map copy's row A
tt_r20:     push hl
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, smap
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld bc, 20
            jp memcpy
; the menu as two words: New Game, Continue (greyed when there is nothing to continue)
tt_two:     ld b, TT_MN0
            ld c, TT_MN1
            call tt_rows
            ld a, [tt_ok]
            and a
            ret nz
            ld hl, TT_CGREY
            ld a, TT_CROW
            jr tt_r20
; the menu as Extras alone
tt_one:     ld hl, TT_ZERO
            ld a, TT_MN0
            call tt_r20
            ld hl, TT_ZERO
            ld a, TT_CROW
            call tt_r20
            ld hl, TT_EXT
            ld a, TT_EROW
            jr tt_r20
; "Bestiary Complete" at the top once all 128 are met
tt_best:    ld a, [tt_bc]
            and a
            ret z
            ld hl, TT_BEST
            ld a, TT_BROW
            jr tt_r20
TT_ZERO:    ds 20

; the slide's frame A: FINAL's sprites at its x, the scroll, WX for the window (-> tt_t)
tt_frame:   ld e, a
            ld d, 0
            push de
            ld hl, TT_SLX
            add hl, de
            ld c, [hl]                      ; FINAL's x
            ld hl, oam_buf + 32
            ld b, 0
.s:         ld a, b
            and $F8
            add a, a
            add a, TT_SPY + 16
            ld [hl+], a
            ld a, b
            and 7
            add a, a
            add a, a
            add a, a
            add a, c
            add a, 8
            jr nc, .x
            xor a                           ; (past the right edge: x 0, off screen)
.x:         ld [hl+], a
            ld a, b
            add a, a
            add a, 4
            ld [hl+], a
            ld a, $14                       ; (OBJ palette 4 / OBP1)
            ld [hl+], a
            inc b
            ld a, b
            cp 24
            jr nz, .s
            pop de
            ld hl, TT_SLD
            add hl, de
            ld a, [hl]
            ldh [scx], a
            ld b, a                         ; the wrapped copy shows from x = FANX + 256 - d
            ld a, TT_FANX + 96
            cp b
            ld a, 167
            jr nc, .w
            ld a, low(TT_FANX + 263)
            sub b
.w:         ld [tt_t], a
            ret
; right after the frame's wait (V-Blank): WX, the window on only while it hides the wrap (WX 167
; does not hide an enabled window: docs/gb-lessons.md)
tt_lcdc:    ld a, TT_WY
            ldh [rWY], a
            ld a, [tt_t]
            ldh [rWX], a
            cp 167
            ld a, $C7                       ; (LCD, window map $9C00 but off, 8 x 16 sprites, BG)
            jr z, .w
            ld a, $E7
.w:         ldh [rLCDC], a
            ret
; the hand beside the chosen word (FF1's rule, cur_txt: 17 pixels left of the word, its top)
tt_hand:    ld a, [tt_k]
            ld bc, (TT_NX - 17) * 256 + TT_NY
            and a
            jr z, .h
            ld bc, (TT_CX - 17) * 256 + TT_CY
            dec a
            jr z, .h
            ld bc, (TT_NX - 17) * 256 + TT_EY
.h:         jp scr_cursor
