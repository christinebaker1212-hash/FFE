; FF2 native engine: screens (bank 1). Our own code.
; A screen is built in WRAM (smap / sattr: tile ids and Color attributes; pool: its own tiles, ids
; 0-127) and sent to the hidden half of VRAM while the shown screen stays on: page 0 = map $9800 with
; tiles $8000 (LCDC bit 4 set), page 1 = map $9C00 with tiles $9000 (bit 4 clear, bit 3 set). Ids
; 128-255 ($8800-$8FFF) are shared: font, frame, hand. One LCDC write at a V-Blank's start shows the
; new screen whole: no drawing is ever seen, nothing waits on the NES's row-by-row drawing.

A_WIN      = $00            ; Color attributes: window palette 0
A_OUT      = $01            ;   outside the windows: palette 1 (black)
A_PORT     = $00            ;   portraits: the window's palette (the same colours; the gradient
                            ;   then covers them with their window)
UIG_SHARED = $4000          ; bank UIGFX_BANK: FF2's font page, codes $80-$FF (128 x 16)
UIG_PALS   = $4900          ;   Color palettes (BG 0-7, OBJ 0-7)
UIG_PORT   = $5000          ;   the 12 portraits (12 tiles each)
UIG_RNG    = $4C00          ;   FF2's random number table (fix $F900, 256)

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

section bank 1, $4000
; ---- boot (LCD off): shared tiles, palettes, then the first screen
ui_boot:    ld a, UIGFX_BANK                ; FF2's font page -> ids $80-$FF
            ld hl, UIG_SHARED
            ld de, $8800
            ld bc, 128 * 16
            call far_copy
            ld a, UIGFX_BANK                ; icons, brackets, slash, hand -> ids $6E-$7F of both
            ld hl, UIG_SHARED + $800        ;   halves
            ld de, $8000 + 16 * $6E
            ld bc, 18 * 16
            call far_copy
            ld a, UIGFX_BANK
            ld hl, UIG_SHARED + $800
            ld de, $9000 + 16 * $6E
            ld bc, 18 * 16
            call far_copy
            ld a, UIGFX_BANK
            ld hl, UIG_PALS
            ld de, pal_buf
            ld bc, 128
            call far_copy
            call cf_apply                   ; (the window colour from Config)
            call pal_send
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
            ld a, 1
            ld [scr_page], a                ; (the first screen goes to page 0)
            ld a, $FF
            ld [cur_x], a
            call snd_init                   ; (sound on, the music clock)
            ei
            jp menu_main

; ---- a new screen: everything outside a window, no pool tiles, no hand
scr_new:    ld b, $FF
            call hand2_at
            ld hl, smap
            ld bc, 32 * 18
            ld a, T_OUT
            call memset
            ld hl, sattr
            ld bc, 32 * 18
            ld a, A_OUT
            call memset
            xor a
            ld [pool_n], a
            ld [wl_n], a
            ret

; HL = smap + 32 C + B (B = x, C = y); keeps B, C, DE
cell:       push de
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld e, b
            ld d, 0
            add hl, de
            ld de, smap
            add hl, de
            pop de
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

; ---- a window: B = x, C = y, D = w, E = h (frame on the outer cells)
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
.nr:        ld a, A_WIN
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
            ld a, d
            sub 2
            ld b, a
.mi:        ld a, T_BLANK
            call put_cell
            inc hl
            dec b
            jr nz, .mi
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

; ---- portrait A at (B, C): 3 x 4 pool tiles
portrait:   push bc
            ld l, a                         ; source: UIG_PORT + 192 A
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl                      ; 64 A
            ld d, h
            ld e, l
            add hl, hl                      ; 128 A
            add hl, de                      ; 192 A
            ld de, UIG_PORT
            add hl, de
            push hl
            ld a, [pool_n]
            ld [tmp + 2], a                 ; first tile id
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, pool
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld bc, 192
            ld a, UIGFX_BANK
            call far_copy
            ld a, [pool_n]
            add a, 12
            ld [pool_n], a
            pop bc
            ld a, A_PORT
            ld [tmp + 1], a
            ld e, 4                         ; rows
.r:         push bc
            call cell
            ld d, 3
.c:         ld a, [tmp + 2]
            call put_cell
            ld a, [tmp + 2]
            inc a
            ld [tmp + 2], a
            inc hl
            dec d
            jr nz, .c
            pop bc
            inc c
            dec e
            jr nz, .r
            ret

; ---- the hand cursor at pixel (B, C) ($FF: hidden): OAM entries 0-3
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
            ld d, T_HAND
            ld e, 0                         ; (rows 0, 1 x columns 0, 1)
.e:         ld a, c
            bit 1, e
            jr z, .y
            add a, 8
.y:         add a, 16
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
.hide:      xor a
            ld b, 16
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ret

; ---- a second hand (choosing a pair: Magic, Items, Order) at pixel (B, C), B = $FF: hidden; OAM 4-7
hand2_at:   ld hl, oam_buf + 16
            ld a, b
            cp $FF
            jr z, .hide
            ld d, T_HAND
            ld e, 0
.e:         ld a, c
            bit 1, e
            jr z, .y
            add a, 8
.y:         add a, 16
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

; ---- show the built screen: pool, map rows and attributes to the hidden page, then one LCDC write
; (the Color: the gradient's line list built, then everything by DMA in V-Blanks)
scr_show:   call gr_build
            ld a, [scr_page]
            xor 1
            ld [tmp + 2], a                 ; the page to fill and show
            ldh a, [rLCDC]
            bit 7, a
            jr z, .slow
            ldh a, [is_cgb]
            and a
            jr z, .slow
            ld a, [pool_n]                  ; pool tiles -> $8000 / $9000
            and a
            jr z, .np2
            ld b, a
            ld hl, pool
            ld de, $8000
            ld a, [tmp + 2]
            and a
            jr z, .q0
            ld de, $9000
.q0:        call gdma_vbl
.np2:       ld de, $9800
            ld a, [tmp + 2]
            and a
            jr z, .q1
            ld de, $9C00
.q1:        push de
            ld hl, smap
            ld b, 36
            call gdma_vbl
            pop de
            ld a, 1
            ldh [rVBK], a
            ld hl, sattr
            ld b, 36
            call gdma_vbl
            xor a
            ldh [rVBK], a
            ld a, [tmp + 2]                 ; (still in this V-Blank: shown at once)
            ld [scr_page], a
            and a
            ld a, LCDC_BASE | $10
            jr z, .fc
            ld a, LCDC_BASE | $08
.fc:        call flip_now
            ret c
            ld [vb_lcdc], a
            jp wait_vbl
.slow:      ld a, [pool_n]                  ; pool tiles -> $8000 (page 0) / $9000 (page 1)
            and a
            jr z, .np
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld b, h
            ld c, l
            ld hl, pool
            ld de, $8000
            ld a, [tmp + 2]
            and a
            jr z, .p0
            ld de, $9000
.p0:        call vram_copy
.np:        ld de, $9800                    ; map rows -> $9800 / $9C00
            ld a, [tmp + 2]
            and a
            jr z, .m0
            ld de, $9C00
.m0:        push de
            ld hl, smap
            call .rows
            pop de
            ldh a, [is_cgb]
            and a
            jr z, .flip
            ld a, 1                         ; Color: the attributes in VRAM bank 1
            ldh [rVBK], a
            ld hl, sattr
            call .rows
            xor a
            ldh [rVBK], a
.flip:      ld a, [tmp + 2]
            ld [scr_page], a
            and a
            ld a, LCDC_BASE | $10           ; page 0: tiles $8000, map $9800
            jr z, .lc
            ld a, LCDC_BASE | $08           ; page 1: tiles $8800 mode, map $9C00
.lc:        ld b, a
            ldh a, [rLCDC]
            bit 7, a
            jr nz, .on
            ld a, b                         ; (LCD off: on at once)
            ldh [rLCDC], a
            ld a, [gr_next]                 ; (and the gradient's list with it)
            ld [gr_cur], a
            ret
.on:        ld a, b
            ld [vb_lcdc], a
            jp wait_vbl
.rows:      ld c, 18                        ; 18 rows of 20 cells: smap / sattr (HL) -> DE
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
