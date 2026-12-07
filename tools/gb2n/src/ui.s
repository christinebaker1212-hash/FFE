; FF2 native engine: screens (bank 1). Our own code, the look of the approved mock-ups
; (tools/gb2n/mockup.py): windows with FF2's frame, proportional letters from our Latin font, gold
; headings, grey labels, bars, FF2's portraits in FF2's own colours, FF2's hand. A screen is a map
; (smap / sattr: windows) plus a display list (texts, bars, portraits on tile rows) that vwf.s draws
; into screen tiles; scr_show sends what changed. A new screen fades out and in (a quick fade, both
; systems); scr_quiet set before scr_show: an update in place (values, lists), no fade.

A_WIN      = $00            ; Color attributes: the window's base palette (grad.s sets the group's)
A_ACC      = $10            ;   bit 4: the window's accent palette
S_WHITE    = 0              ; text styles: colour (0 white, 1 grey label, 2 gold / accent, 3 accent
S_DIM      = 1              ;   bar colour), bit 2 condensed letters, bit 3 right-aligned (x = the
S_GOLD     = 2              ;   last pixel)
S_ACC      = 3
S_COND     = 4
S_RIGHT    = 8
S_INK      = $10            ; (unseen ink: the cells it covers always get tiles)
S_HALF     = $20            ; (4 pixels lower: over its row's lower half and the next row's upper)
S_CTR      = $40            ; (centred on x)
UIG_RNG    = UG_RNG
LCDC_UI    = $83            ; LCD on, BG tiles $8800 mode, map $9800, sprites on

section wram, $D500
gl:         ds 16           ; number glyphs being laid out
gl_n:       ds 1
str_buf:    ds 24           ; a name copied from the names bank
n24:        ds 3            ; gl_num24's value
cur_x:      ds 1            ; the hand cursor (pixels; $FF: hidden)
cur_y:      ds 1
ps_st:      ds 2            ; put_str: its row's first cell
wl_n:       ds 1            ; windows drawn on the screen being built (the Color's gradient)
wl:         ds 4 * WL_MAX   ;   x, y, w, h each
section wram, $CFF6
scr_hkb:    ds 1            ; scr_show: a routine (bank, address) run after gr_build, once (0: none)
scr_hk:     ds 2
section wram, $CFE1          ; (not under the battle's random table $D580-$D67F)
dl_n:       ds 1            ; display list items
heap_p:     ds 2            ; the next free heap byte
tx_x:       ds 1
tx_r:       ds 1
tx_st:      ds 1
scr_quiet:  ds 1            ; 1: the next scr_show updates in place (no fade)
acc_a:      ds 1            ; the window groups' accent colours (gfx.py ACC_ORDER: 0 gold, 1 pink,
acc_b:      ds 1            ;   2 cyan)
nb:         ds 12           ; a number being written

section bank 1, $4000
; ---- boot (LCD off): shared tiles, the hand, palettes, then the first screen
ui_boot:    call shared_load                ; shared tiles -> ids $E0-$FF ($8E00)
            ld a, UIGFX_BANK                ; FF2's hand -> sprite tiles 0-3
            ld hl, UG_HAND
            ld de, $8000
            ld bc, 64
            call far_copy
            ld a, UIGFX_BANK
            ld hl, UG_PALS
            ld de, pal_buf
            ld bc, 128
            call far_copy
            call cf_apply                   ; (the window colour from Config)
            call pal_send
            ld a, LCDC_UI & $7F
            ldh [rLCDC], a
            ld a, 1                         ; (until the field: menus as on the world map)
            ld [world_map], a
            ld a, TESTSAVE_BANK             ; (test builds: the save page to start with)
            ld hl, $4000
            ld de, save_page
            ld bc, $300
            call far_copy
            if SNDTEST                      ; (test builds: the sound driver alone: song S, N ticks,
            call snd_init                   ;   then its RAM is compared with FF2's own driver's)
            di
            ld a, TESTSAVE_BANK
            ld hl, $4300
            call far_byte
            or $40
            ld [MZ + $E0], a
            inc hl
            ld a, TESTSAVE_BANK
            call far_byte
            ld c, a
            inc hl
            ld a, TESTSAVE_BANK
            call far_byte
            ld b, a
            call snd_ticks
            ld a, $A5
            ld [eq_done], a
.sns:       halt
            jr .sns
            endif
            if EQTEST                       ; (test builds: every member's equipment values, then stop)
            xor a
.eqt:       push af
            call eq_update
            pop af
            inc a
            cp 4
            jr nz, .eqt
            ld a, $A5
            ld [eq_done], a
.eqs:       halt
            jr .eqs
            endif
            ld a, $FF
            ld [cur_x], a
            ld a, 1                         ; (the first screen: no fade from nothing)
            ld [scr_quiet], a
            call snd_init                   ; (sound on, the music clock)
            ei
            if F_TEST                       ; (test builds: straight into the field)
            ld a, LCDC_UI
            ldh [rLCDC], a
            ld a, 3
            ld [fade_lv], a
            call pal_upd
            ld a, F_MAP
            ld b, F_X
            ld c, F_Y
            jp field_start
            endif
            if WTEST                        ; (test builds: the world map where the test save is)
            ld a, LCDC_UI
            ldh [rLCDC], a
            ld a, 3
            ld [fade_lv], a
            call pal_upd
            ld a, [save_page + $10]
            ld [f_x], a
            ld a, [save_page + $11]
            ld [f_y], a
            ld a, [save_page + $18]
            and a
            jr nz, .wv
            inc a
.wv:        ld [f_veh], a
            jp field_world
            endif
            if ENDTEST                      ; (test builds: the ending)
            ld a, TITLE_BANK
            ld hl, t_ending
            jp bank_call
            endif
            if MENUTEST                     ; (test builds: the menus on the test save)
            jp menu_main
            endif
            ld a, TITLE_BANK                ; the game's start (title.s)
            ld hl, t_boot
            jp bank_call

; ---- a new screen: everything outside a window, no texts, no hands, default accents
scr_new:    ld b, $FF
            call hand2_at
            ld hl, smap
            ld c, 18
            call smap_keep
            ld a, 1                         ; (the last drawing's cells kept: vwf.s may skip rows)
            ld [vw_kept], a
            xor a
            ld [wl_n], a
            ld [dl_n], a
            ld [acc_a], a
            ld [acc_b], a
            ld a, low(heap)
            ld [heap_p], a
            ld a, high(heap)
            ld [heap_p + 1], a
            ret

; one cell: tile A, attribute at sattr (same offset) = [tmp + 1]
put_cell:   ld [hl], a
            push hl
            ld a, high(sattr - smap)
            add a, h
            ld h, a
            ld a, [tmp + 1]
            ld [hl], a
            pop hl
            ret

; ---- a window: B = x, C = y, D = w, E = h (FF2's frame on the outer cells)
win:        ld a, [wl_n]                    ; (recorded for the gradient)
            cp WL_MAX
            jr nc, .nr
            push hl
            add a, a
            add a, a
            add a, low(wl)
            ld l, a
            ld a, high(wl)
            adc a, 0
            ld h, a
            ld [hl], b
            inc hl
            ld [hl], c
            inc hl
            ld [hl], d
            inc hl
            ld [hl], e
            ld hl, wl_n
            inc [hl]
            pop hl
.nr:        ld a, [vw_kept]                 ; (over the last drawing's cells without scr_new:
            and a                           ;   they no longer hold their tiles, so those rows
            jr nz, .nk                      ;   are drawn again, never skipped: vwf.s vw_sgok)
            ld a, [vw_dt1]
            and a
            ld a, c
            jr z, .d0
            ld a, [vw_dt0]
            cp c
            jr c, .d1
            ld a, c
.d0:        ld [vw_dt0], a
.d1:        ld a, c
            add a, e
            push hl
            ld hl, vw_dt1
            cp [hl]
            jr c, .d2
            ld [hl], a
.d2:        pop hl
.nk:        call dl_cover                   ; (texts under it hidden)
            call gw_fa                      ; (the frame's cells: the Gold windows' palette)
            ld [tmp + 1], a
            push bc
            push de
            call cell
            ld a, T_FRAME                   ; top row
            call put_cell
            inc hl
            ld a, d
            sub 2
            ld b, a
.t:         ld a, T_FRAME + 1
            call put_cell
            inc hl
            dec b
            jr nz, .t
            ld a, T_FRAME + 2
            call put_cell
            pop de
            pop bc
            push bc
            push de
            ld a, e                         ; middle rows
            sub 2
            ld e, a
.m:         inc c
            push bc
            push de
            call cell
            ld a, T_FRAME + 3
            call put_cell
            inc hl
            ld a, [tmp + 1]
            push af
            ld a, A_WIN
            ld [tmp + 1], a
            ld a, d
            sub 2
            ld b, a
.mi:        ld a, T_BLANK
            call put_cell
            inc hl
            dec b
            jr nz, .mi
            pop af
            ld [tmp + 1], a
            ld a, T_FRAME + 4
            call put_cell
            pop de
            pop bc
            dec e
            jr nz, .m
            inc c                           ; bottom row
            call cell
            ld a, T_FRAME + 5
            call put_cell
            inc hl
            ld a, d
            sub 2
            ld b, a
.b:         ld a, T_FRAME + 6
            call put_cell
            inc hl
            dec b
            jr nz, .b
            ld a, T_FRAME + 7
            call put_cell
            pop de
            pop bc
            ret

; the display list's items inside window (B, C, D, E) dropped (type 0): a window drawn over a screen
; hides what it covers (an item's x: its first or, right-aligned, its last pixel); a text on its rows
; starting left of it is cut at its left edge (byte 6: the pen's limit)
dl_cover:   push bc
            push de
            ld a, b                         ; pixels 8 x .. 8 (x + w) - 1, rows y .. y + h - 1
            add a, a
            add a, a
            add a, a
            ld [tx_x], a
            ld a, b
            add a, d
            add a, a
            add a, a
            add a, a
            ld [tx_st], a
            ld a, c
            add a, e
            ld d, a                         ; D = row end
            ld a, [dl_n]
            and a
            jr z, .x
            ld e, a
            ld hl, dl
.l:         push hl
            ld a, [hl+]
            and a
            jr z, .n
            cp 3
            ld a, [hl+]                     ; x (portraits: a cell)
            jr nz, .px
            add a, a
            add a, a
            add a, a
.px:        ld b, a
            ld a, [hl]                      ; row
            cp c
            jr c, .n
            cp d
            jr nc, .n
            ld a, [tx_x]
            ld h, a
            ld a, b
            cp h
            jr c, .clip
            ld a, [tx_st]
            ld h, a
            ld a, b
            cp h
            jr nc, .n
            pop hl
            push hl
            ld [hl], 0
            jr .n
.clip:      pop hl                          ; (left of it: a text not right-aligned is cut)
            push hl
            ld a, [hl]
            dec a
            jr nz, .n
            inc hl
            inc hl
            inc hl
            bit 3, [hl]
            jr nz, .n
            inc hl
            inc hl
            inc hl
            ld a, [hl]
            and a
            jr z, .cs
            ld b, a
            ld a, [tx_x]
            cp b
            jr nc, .n
.cs:        ld a, [tx_x]
            ld [hl], a
.n:         pop hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .c
            inc h
.c:         dec e
            jr nz, .l
.x:         pop de
            pop bc
            ret

; ---- display list: texts -------------------------------------------------------------------
; HL = text (FF2 letter codes, ending in 0; $01 starts the next row at the same x), B = x (pixels;
; with S_RIGHT the last pixel), C = tile row, A = style; HL returned past the 0
tx:         ld [tx_st], a
            ld a, b
            ld [tx_x], a
            ld a, c
            ld [tx_r], a
.item:      push hl
            call tx_item                    ; DE = the item, its text at the heap's end
            pop hl
            ld a, [heap_p]
            ld e, a
            ld a, [heap_p + 1]
            ld d, a
.c:         ld a, [hl+]
            cp $01
            jr z, .nl
            ld [de], a
            inc de
            and a
            jr nz, .c
            jr tx_heap
.nl:        xor a
            ld [de], a
            inc de
            call tx_heap
            ld a, [tx_r]
            inc a
            ld [tx_r], a
            jr .item
tx_heap:    ld a, e
            ld [heap_p], a
            ld a, d
            ld [heap_p + 1], a
            ret
; a text item at the heap's end (tx_x, tx_r, tx_st)
tx_item:    ld a, [dl_n]
            cp DL_MAX
            ret nc
            ld l, a
            inc a
            ld [dl_n], a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, dl
            add hl, de
            ld [hl], 1
            inc hl
            ld a, [tx_x]
            ld [hl+], a
            ld a, [tx_r]
            ld [hl+], a
            ld a, [tx_st]
            ld [hl+], a
            ld a, [heap_p]
            ld [hl+], a
            ld a, [heap_p + 1]
            ld [hl+], a
            ld [hl], 0                      ; (no clip: dl_cover sets one)
            ret
; HL = E letters at most (a name in a record: $FF spaces at the end dropped), B, C, A as tx
tx_n:       push af
            push bc
            ld bc, str_buf
            ld d, e
.c:         ld a, [hl+]
            ld [bc], a
            inc bc
            dec d
            jr nz, .c
.t:         dec bc                          ; trailing spaces off
            ld a, [bc]
            cp $FF
            jr nz, .e
            ld a, c
            cp low(str_buf)
            jr nz, .t
            dec bc
.e:         inc bc
            xor a
            ld [bc], a
            pop bc
            pop af
            ld hl, str_buf
            jp tx
; FF2 name A (the names bank: items, spells, keywords), B, C, D = style
tx_name:    push bc
            push de
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $4000
            add hl, de
.ix:        ld a, NAMES_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, NAMES_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, str_buf
            ld bc, 24
            ld a, NAMES_BANK
            call far_copy
            pop de
            pop bc
            ld a, d
            ld hl, str_buf
            jp tx
; FF2 system text A (messages; status words $F0-$FF), B, C, D = style
tx_sys:     push bc
            push de
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $6000
            add hl, de
            jr tx_name.ix
; HL = number (0-65535), B, C, A = style
tx_num:     push af
            push bc
            call gl_clear
            call gl_num
            jr tx_gl
; [HL] = 24-bit number
tx_num24:   push af
            push bc
            call gl_clear
            call gl_num24
            jr tx_gl
; L = a count: 'xN' as tx (A style, B, C place)
tx_xn:      push af
            push bc
            ld h, 0
            push hl
            call gl_clear
            ld a, [s_x]
            call gl_add
            pop hl
            call gl_num
            jr tx_gl
s_x:        db @"x", 0
; [HL] = current, [HL + 2] = maximum (16 bits): 'current/maximum'
tx_cm:      push af
            push bc
            call cm_gl
            jr tx_gl
; the same in the narrow digits (the party's compact lines: main menu, Status; 9999/9999 fits)
tx_cmn:     push af
            push bc
            call cm_gl
            call gl_narrow
            jr tx_gl
; [HL] = current, [HL + 2] = maximum -> gl
cm_gl:      ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            push bc
            ld h, d
            ld l, e
            call gl_clear
            call gl_num
            ld a, $7A                       ; ('/')
            call gl_add
            pop hl
            ld de, -1000                    ; (the maximum padded to four digits: the slash and both
            call .pad                       ;   numbers in the same places on every row)
            ld de, -100
            call .pad
            ld de, -10
            call .pad
            jp gl_num
.pad:       push hl
            add hl, de
            pop hl
            ret c
            ld a, $DB                       ; (a figure space: gfx.FIG_SP)
            jp gl_add
; gl's FF2 digits, slash and figure spaces -> the narrow ones (gfx.N_DIGIT0 / N_SLASH / N_FIGSP)
gl_narrow:  ld a, [gl_n]
            and a
            ret z
            ld c, a
            ld hl, gl
.c:         ld a, [hl]
            cp $7A                          ; ('/')
            jr nz, .f
            ld a, $DA
            jr .w
.f:         cp $DB
            jr nz, .d
            ld a, $DC
            jr .w
.d:         sub $80                         ; (FF2's digits $80-$89)
            cp 10
            jr nc, .n
            add a, $D0
.w:         ld [hl], a
.n:         inc hl
            dec c
            jr nz, .c
            ret
tx_gl:      ld a, [gl_n]                    ; the glyph list as a text
            ld c, a
            ld b, 0
            ld hl, gl
            ld de, nb
            call memcpy
            xor a
            ld [de], a
            pop bc
            pop af
            ld hl, nb
            jp tx
; the glyph list (gl) as a text: A, B, C as tx
tx_glv:     push af
            push bc
            jr tx_gl
; ---- bars and portraits
; B = x, C = row, D = width (pixels), E = filled pixels
bar:        ld a, [dl_n]
            cp DL_MAX
            ret nc
            ld l, a
            inc a
            ld [dl_n], a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            push de
            ld de, dl
            add hl, de
            pop de
            ld [hl], 2
            inc hl
            ld [hl], b
            inc hl
            ld [hl], c
            inc hl
            inc hl
            inc hl
            inc hl
            ld [hl], d
            inc hl
            ld [hl], e
            ret
; portrait A at cell (B, C): 3 x 4 tiles
portrait:   push af
            ld a, [dl_n]
            cp DL_MAX
            jr nc, .x
            ld l, a
            inc a
            ld [dl_n], a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, dl
            add hl, de
            ld [hl], 3
            inc hl
            ld [hl], b
            inc hl
            ld [hl], c
            inc hl
            inc hl
            pop af
            ld [hl], a
            ret
.x:         pop af
            ret

; ---- a tile-id string at HL (ends in 0) to (B, C); returns HL past the 0
put_str:    push hl
            call cell
            ld d, h
            ld e, l
            pop hl
            ld a, e
            ld [ps_st], a
            ld a, d
            ld [ps_st + 1], a
.l:         ld a, [hl+]
            and a
            ret z
            cp $01                          ; ($01: the next row, same column)
            jr z, .nl
            ld [de], a
            inc de
            jr .l
.nl:        ld a, [ps_st]
            add a, 32
            ld [ps_st], a
            ld e, a
            ld a, [ps_st + 1]
            adc a, 0
            ld [ps_st + 1], a
            ld d, a
            jr .l

; ---- FF2 name A (items, spells, keywords: the names bank) to (B, C)
put_name:   push bc
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $4000
            add hl, de
.ix:        ld a, NAMES_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, NAMES_BANK
            call far_byte
            ld h, a
            ld l, e
            ld de, str_buf
            ld bc, 24
            ld a, NAMES_BANK
            call far_copy
            pop bc
            ld hl, str_buf
            jp put_str

; ---- FF2 system word A ($F0-$FF: status words, Right- / Left-handed) to (B, C)
put_sys:    push bc
            ld l, a
            ld h, 0
            add hl, hl
            ld de, $6000
            add hl, de
            jr put_name.ix

; ---- a name in FF2's letter codes at HL (6 bytes, $FF = space) to (B, C): the codes are tile ids
put_ff2:    push hl
            call cell
            ld d, h
            ld e, l
            pop hl
            ld c, 6
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .l
            ret

; ---- numbers: FF2's own digit tiles collected in gl, then written right-aligned into the map
gl_clear:   xor a
            ld [gl_n], a
            ret
gl_add:     push hl                         ; A = tile (a digit code, T_SLASH, ...)
            push af
            ld a, [gl_n]
            ld hl, gl
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         pop af
            ld [hl], a
            ld hl, gl_n
            inc [hl]
            pop hl
            ret
; HL = value (0-65535): its decimal digits to gl (no leading zeros)
gl_num:     push bc
            ld b, 0                         ; (a digit written)
            ld de, -10000
            call .dig
            ld de, -1000
            call .dig
            ld de, -100
            call .dig
            ld de, -10
            call .dig
            ld a, l
            add a, T_DIGIT0
            call gl_add
            pop bc
            ret
.dig:       ld c, 0                         ; how many times DE fits
.s:         push hl
            add hl, de
            jr nc, .x
            inc c
            pop af
            jr .s
.x:         pop hl
            ld a, c
            or b
            ret z                           ; (a leading zero)
            ld a, c
            add a, T_DIGIT0
            ld b, 1
            jp gl_add
; [HL] = 24-bit value (little endian): its decimal digits to gl (up to 8, no leading zeros)
gl_num24:   push bc
            ld a, [hl+]
            ld [n24], a
            ld a, [hl+]
            ld [n24 + 1], a
            ld a, [hl]
            ld [n24 + 2], a
            ld hl, pow10
            ld b, 0                         ; (a digit written)
.p:         ld c, 0
.s:         ld a, [n24]                     ; n24 - [hl] (3 bytes); keep if no borrow
            sub [hl]
            ld e, a
            inc hl
            ld a, [n24 + 1]
            sbc a, [hl]
            ld d, a
            inc hl
            ld a, [n24 + 2]
            sbc a, [hl]
            jr c, .nx
            ld [n24 + 2], a
            ld a, d
            ld [n24 + 1], a
            ld a, e
            ld [n24], a
            inc c
            dec hl
            dec hl
            jr .s
.nx:        inc hl                          ; next power
            ld a, c
            or b
            jr z, .z
            ld a, c
            add a, T_DIGIT0
            call gl_add
            ld b, 1
.z:         ld a, [hl]
            cp $FF
            jr nz, .p
            ld a, [n24]
            add a, T_DIGIT0
            call gl_add
            pop bc
            ret
pow10:      db $80, $96, $98                ; 10000000
            db $40, $42, $0F                ; 1000000
            db $A0, $86, $01                ; 100000
            db $10, $27, $00                ; 10000
            db $E8, $03, $00                ; 1000
            db $64, $00, $00                ; 100
            db $0A, $00, $00                ; 10
            db $FF
; gl right-aligned: its last tile at column B - 1, row C
gl_draw:    ld a, [gl_n]
            and a
            ret z
            ld d, a
            ld a, b
            sub d
            ld b, a
            call cell
            ld de, gl
            ld a, [gl_n]
            ld c, a
.l:         ld a, [de]
            inc de
            ld [hl+], a
            dec c
            jr nz, .l
            ret

; ---- the hand cursor at pixel (B, C) ($FF: hidden): OAM entries 0-3
; (callers give the hand's box centred on the text: y = text row x 8 - 4; FF2's finger is in the
; hand's upper half, so the sprite goes HAND_DY lower to put the finger at the text's middle)
HAND_DY    = 4
hand_at:    ld a, b
            ld [cur_x], a
            ld a, c
            ld [cur_y], a
hand_put:   ld hl, oam_buf
            ld a, [cur_x]
            cp $FF
            jr z, .hide
            ld b, a
            ld a, [cur_y]
            ld c, a
            ldh a, [ol_on]                  ; (portraits' outlines: 8 x 16 sprites)
            and a
            jp nz, hand16
            ld d, 0
            ld e, 0                         ; (rows 0, 1 x columns 0, 1)
.e:         ld a, c
            bit 1, e
            jr z, .y
            add a, 8
.y:         add a, 16 + HAND_DY
            ld [hl+], a
            ld a, b
            bit 0, e
            jr z, .x
            add a, 8
.x:         add a, 8
            ld [hl+], a
            ld a, d
            ld [hl+], a
            inc d
            xor a                           ; (palette 0)
            ld [hl+], a
            inc e
            ld a, e
            cp 4
            jr nz, .e
            ret
.hide:      ldh a, [ol_on]
            and a
            jp nz, hand16h
            xor a
            ld b, 16
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ret
; the hand as two 8 x 16 sprites (ol.s: while outlines show), OAM 4 n -> 2 n (HL: oam_buf + 16 n)
hand16:     srl l
            ld a, c
            add a, 16 + HAND_DY
            ld [hl+], a
            ld a, b
            add a, 8
            ld [hl+], a
            ld a, $7C                       ; (TL / BL)
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, c
            add a, 16 + HAND_DY
            ld [hl+], a
            ld a, b
            add a, 16
            ld [hl+], a
            ld a, $7E                       ; (TR / BR)
            ld [hl+], a
            xor a
            ld [hl], a
            ret
hand16h:    srl l
            xor a
            ld [hl+], a
            inc l
            inc l
            inc l
            ld [hl], a
            ret

; ---- a second hand (choosing a pair: Magic, Items, Order) at pixel (B, C), B = $FF: hidden; OAM 4-7
hand2_at:   ld hl, oam_buf + 16
; a hand at B, C (B = $FF: hidden) in the OAM entries at HL (4 sprites)
handx_at:   ldh a, [ol_on]
            and a
            jr z, .h8
            ld a, b
            cp $FF
            jp z, hand16h
            jp hand16
.h8:        ld a, b
            cp $FF
            jr z, .hide
            ld d, 0
            ld e, 0
.e:         ld a, c
            bit 1, e
            jr z, .y
            add a, 8
.y:         add a, 16 + HAND_DY
            ld [hl+], a
            ld a, b
            bit 0, e
            jr z, .x
            add a, 8
.x:         add a, 8
            ld [hl+], a
            ld a, d
            ld [hl+], a
            inc d
            xor a
            ld [hl+], a
            inc e
            ld a, e
            cp 4
            jr nz, .e
            ret
.hide:      xor a
            ld b, 16
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ret

; ---- show the built screen: a new one faded out first; its tiles drawn and the changed ones sent,
; the map sent, the Color's palettes and gradient, then faded in
scr_show:   ld a, [scr_hold]                ; (built only: a window goes over it before it shows)
            and a
            ret nz
            call bn_off                     ; (the field's place-name banner down)
            call sgb_menu                   ; (a Super Game Boy: the menus' colours)
            ld a, [scr_quiet]
            and a
            call z, fade_out
            ldh a, [ms_on]                  ; (the main menu: its snapshot back, ol.s)
            and a
            jr z, .m0
            ld a, OL_BANK
            ld hl, ms_pre
            call bank_call
.m0:        ldh a, [is_cgb]                 ; (plain Game Boy / SGB, the screen white / masked: built
            and a                           ;   with the LCD off, switched off inside a V-Blank; on
            jr nz, .m1                      ;   again below, built)
            ld a, [fade_lv]
            cp 4
            jr c, .m1
            call fcall
            db OL_BANK
            dw ms_loff
.m1:        ld a, [cur_x]                   ; (the hands hidden while drawing; scr_quiet 2: a
            push af                         ;   redraw in place, the hand stays)
            ld a, [scr_quiet]
            cp 2
            jr z, .kh
            ld b, $FF
            ld a, $FF
            ld [cur_x], a
            call hand_put
.kh:        call ui_accents
            call pal_upd
            ld a, [scr_quiet]               ; (a menu drawing, bit 7; in place, bits 0-1: rows as in
            or $80                          ;   the last drawing not drawn again; the main menu's
            ld b, a                         ;   snapshot put back: in place too)
            ldh a, [ms_in]
            or b
            ld [vw_sgu], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call                  ; texts, bars, portraits -> tiles, smap / sattr
            xor a
            ld [vw_sgu], a
            ldh [ms_in], a
            call gr_build                   ; (the Color: palettes per window group, gradient)
            call fcall            ; (the Color: the portraits' outlines)
            db OL_BANK
            dw ol_show
            ld a, [scr_hkb]                 ; (a screen's own palettes over that: the file screen)
            and a
            jr z, .nh
            ld hl, scr_hk
            ld b, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, b
            call bank_call
            xor a
            ld [scr_hkb], a
.nh:        ld hl, smap                     ; the map, then (the Color) its attributes
            ld de, $9800
            call .rows
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            ld hl, sattr
            ld de, $9800
            call .rows
            xor a
            ldh [rVBK], a
.nc:        ldh a, [rLCDC]                  ; (the LCD off at boot: on now)
            bit 7, a
            jr nz, .on
            ld a, LCDC_UI
            ldh [rLCDC], a
.on:        ld a, [scr_quiet]
            and a
            call z, fade_in
            call wait_vbl
            ld a, [gr_next]                 ; (the gradient once shown in full)
            ld [gr_cur], a
            pop af
            ld [cur_x], a
            call hand_put
            xor a
            ld [scr_quiet], a
            ldh a, [ms_on]                  ; (the main menu: the snapshot taken again, once shown)
            and a
            ret z
            ld a, OL_BANK
            ld hl, ms_save
            jp bank_call
.rows:      ld c, 18                        ; 18 rows of 20 cells: smap / sattr (HL) -> DE
rows_n:                                     ; (C rows)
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

; ---- rows B .. C - 1 of the screen drawn again in place (their texts' cells as many as in the last
; drawing: the other rows' tiles stay), the hands kept
scr_rows:   ld a, b
            ld [vw_r0], a
            ld a, c
            ld [vw_r1], a
            push bc
            ld a, $80                       ; (a menu drawing: its rows' signatures kept)
            ld [vw_sgu], a
            ld a, UIGFX_BANK
            ld hl, vw_render
            call bank_call
            xor a
            ld [vw_sgu], a
            pop bc
            ld a, c
            sub b
            ld c, a                         ; C = rows
            push bc
            call .adr
            call rows_n
            pop bc
            ldh a, [is_cgb]
            and a
            ret z
            call .adr                       ; (the Color: the attributes)
            push de
            ld de, sattr - smap
            add hl, de
            pop de
            ld a, 1
            ldh [rVBK], a
            call rows_n
            xor a
            ldh [rVBK], a
            ret
.adr:       ld l, b                         ; HL = smap + 32 B, DE = $9800 + 32 B
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, $9800
            add hl, de
            ld d, h
            ld e, l
            pop hl
            push de
            ld de, smap
            add hl, de
            pop de
            ret

; the screen's accent colours into the window groups' accent palettes (2: group A, 7: group B)
ui_accents: ld a, [acc_a]
            ld de, pal_buf + 2 * 8
            call .one
            ld a, [acc_b]
            ld de, pal_buf + 7 * 8
.one:       ld l, a                         ; UG_ACC + 6 set: colours 0, 1, 3
            add a, a
            add a, l
            add a, a
            ld l, a
            ld h, 0
            push de
            ld de, UG_ACC
            add hl, de
            pop de
            ld a, UIGFX_BANK
            push de
            ld bc, 4
            call far_copy                   ; colours 0, 1
            pop de
            inc de
            inc de
            inc de
            inc de
            inc de
            inc de
            call gw_on                      ; (the Gold windows: colour 3 gold in every set, the
            jr z, .c3                       ;   frame's band; the party's pink ailments too)
            ld hl, UG_ACC + 4
.c3:        ld bc, 2
            ld a, UIGFX_BANK
            jp far_copy                     ; colour 3

; ---- fades (both systems, the hands hidden): 4 steps of 2 frames, out to black (the Color, the
; Super Game Boy) or white (the plain Game Boy: its switched-off colour), so a screen built behind it
; is never seen
fade_out:   ld a, [sgb_on]                  ; (the Super Game Boy: black at once; pal_upd masks
            and a                           ;   it, as its darkened menu shades are FF2's blue)
            jr z, .d
            xor a
            ld [gr_cur], a
            ld a, 4
            ld [fade_lv], a
            jp pal_upd
.d:         xor a
            ld [gr_p], a                    ; (pages the fade darkens: bit 0 A, bit 1 B)
            ld a, [fade_lv]                 ; (from the level it is at: a screen already dark is
            cp 4                            ;   not shown again on the way down)
            jr nc, .x
            inc a
.l:         push af
            ld [fade_lv], a
            call pal_upd
            ld a, [fade_lv]                 ; (the Color's gradient a level darker with the screen,
            cp 4                            ;   from the list shown into the other page: FF1's rule,
            jr c, .g                        ;   the gradient is the windows' colour; it was switched
            xor a                           ;   off, and the windows faded flat after a frame of
            ld [gr_cur], a                  ;   their full flat colour; black: none)
            jr .k
.g:         ld a, [gr_cur]
            and a
            ld c, 1
            call nz, gr_fsc
.k:         call wait_vbl
            call wait_vbl
            pop af
            inc a
            cp 5
            jr nz, .l
.x:         xor a                           ; (black: no gradient; a next list the fade darkened
            ld [gr_cur], a                  ;   is not shown later)
            ld a, [gr_p]
            ld b, a
            ld a, [gr_next]
            cp $D9                          ; (grad.s GR_BUF_A)
            jr nz, .nb
            bit 0, b
            jr nz, .dn
.nb:        cp $DB                          ; (GR_BUF_B)
            ret nz
            bit 1, b
            ret z
.dn:        xor a
            ld [gr_next], a
            ret
fade_in:    xor a
            ld [gr_cur], a
            ld a, [sgb_on]                  ; (the Super Game Boy: shown at once when the new
            and a                           ;   screen's colours are out)
            jr z, .d
            xor a
            ld [fade_lv], a
            jp pal_upd                      ; (unmasked there once the colours are out)
.d:         ld a, 3
.l:         push af
            ld [fade_lv], a
            call pal_upd
            ld a, [gr_next]                 ; (the Color's gradient brighter with the screen: the
            and a                           ;   new screen's list scaled into the other page; level
            jr z, .k                        ;   0: the list itself)
            ld b, a
            ld a, [fade_lv]
            and a
            jr z, .f
            ld c, a
            ld a, b
            call gr_fsc
            jr .k
.f:         ld a, b
            ld [gr_cur], a
.k:         call wait_vbl
            call wait_vbl
            pop af
            dec a
            cp $FF
            jr nz, .l
            ret

; ---- the Color's gradient faded: the line list at page A (grad.s: line 0's count and colour writes,
; then entries LYC, count, writes, up to an LYC of $FF) copied to the other page with each colour
; >> C, its components masked (as pal_upd), and shown from the next V-Blank (gr_cur). fade_out
; scales the list being shown a level at a time into the page not shown (never one being played);
; fade_in scales the new screen's list (the page then shown is rewritten in double speed, ahead of
; the lines being drawn)
gr_fsc:     ld b, a
            xor $D9 ^ $DB                   ; (the other page: grad.s GR_BUF_A / B)
            ld d, a
            ld e, 0
            push de                         ; (the page: D moves on in a list over 256 bytes)
            cp $D9                          ; (the page darkened: gr_p bit 0 A, bit 1 B, for
            ld a, 1                         ;   fade_out; gr_p is grad.s's, free outside gr_build)
            jr z, .pa
            inc a
.pa:        ld hl, gr_p
            or [hl]
            ld [hl], a
            ld h, b                         ; (B: the source page)
            ld l, 0
            ld a, [gr_cur]                  ; (the page being shown, fade_in: rewritten from the
            cp d                            ;   middle of a frame on, behind the lines drawn, so
            jr nz, .nw                      ;   the rest of it shows the old colours and the next
            ldh a, [rLCDC]                  ;   frame, the copy ahead of its lines, the new ones;
            bit 7, a                        ;   no band where they meet)
            jr z, .nw
.ly:        ldh a, [rLY]
            sub 72
            cp 144 - 72
            jr nc, .ly
.nw:        ld a, c
            ld [gr_tmp], a                  ; (gr_tmp: grad.s, free outside gr_build)
            dec a
            add a, a
            push hl
            ld hl, fmask
            add a, l
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld [gr_tmp + 1], a
            ld a, [hl]
            ld [gr_tmp + 2], a
            pop hl
            ld a, [hl+]                     ; line 0's writes
            ld [de], a
            inc de
            call .wr
.e:         ld a, [hl+]                     ; entries: LYC ($FF: the end), count, writes
            ld [de], a
            inc de
            inc a
            jr z, .x
            ld a, [hl+]
            ld [de], a
            inc de
            call .wr
            jr .e
.x:         pop de
            ld a, d
            ld [gr_cur], a
            ret
.wr:        and a                           ; A writes: BCPS, colour low, high
            ret z
            ld b, a
.w:         ld a, [hl+]
            ld [de], a
            inc de
            push bc
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [gr_tmp]
.s:         srl b
            rr c
            dec a
            jr nz, .s
            ld a, [gr_tmp + 1]
            and c
            ld [de], a
            inc de
            ld a, [gr_tmp + 2]
            and b
            ld [de], a
            inc de
            pop bc
            dec b
            jr nz, .w
            ret

