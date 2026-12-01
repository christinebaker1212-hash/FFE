; FF2 native engine: the menus' renderer (bank 2, with its glyph tables). Our own code. A screen is a
; display list (ui.s: texts, bars, portraits on tile rows) drawn row by row into a 20-tile row
; buffer: proportional letters from our Latin font (gfx.py), FF2's icons, bars; every cell with ink
; gets the next screen tile ($00-$DF). A tile is sent to VRAM only when it differs from what that
; tile holds (a CRC-16 per tile), so redrawing a screen sends only what changed.

UG_GLYPH   = $4000          ; regular glyphs (256 x 9), condensed at + $900
UG_ICON    = $5200          ; FF2's icons $6E-$7B (GB tiles)
UG_SHARED  = $5300          ; shared tiles $E0-$FF
UG_HAND    = $5500          ; FF2's hand (4 sprite tiles)
UG_ACC     = $5540          ; accent colour sets (3 x 3 colours)
UG_PALS    = $5600          ; Color palettes BG 0-7, OBJ 0-7
UG_RNG     = $5700          ; FF2's random number table
UG_PORT    = $5800          ; portraits (12 x 12 tiles, palette slots applied)
UG_PPAL    = $6100          ; each portrait's palette (0-3)
UG_CRCH    = $7E00          ; CRC-16 tables (high bytes, low bytes): a tile's check (tsum)
UG_CRCL    = $7F00
DL_MAX     = 64
T_PRIV     = $E0            ; screen tiles: $00-$DF

section wram, $C600
dl:         ds 8 * DL_MAX   ; type (1 text, 2 bar, 3 portrait), x, row, style, ptr, ptr / id, width, fill
heap:       ds 512          ; the texts
tsum:       ds 2 * T_PRIV   ; what each screen tile holds (its CRC-16; 0: unknown)
rowbuf:     ds 16 * 20      ; the tile row being drawn
ink:        ds 20           ; cells with something drawn
cls:        ds 20           ; their attribute (bit 4: accent palette)
vw_row:     ds 1            ; the row being drawn
vw_id:      ds 1            ; the next screen tile
vw_x:       ds 1            ; pen (pixels)
vw_col:     ds 1            ; ink colour (0-3)
vw_cls:     ds 1            ; ink attribute
vw_fnt:     ds 2            ; glyph table
vw_cnt:     ds 1
vw_item:    ds 2
vw_tmp:     ds 5
vw_base:    ds 1            ; the first screen tile (0; the field's dialogue: $80)
vw_cap:     ds 1            ; the tile after the last one usable (0: T_PRIV)
vw_clip:    ds 1            ; the text's pen limit (a window over it; 0: none)

section wram, $CDE8
vw_r0:      ds 1            ; rows drawn: 0 every row; else rows vw_r0 .. vw_r1 - 1 from the
vw_r1:      ds 1            ;   tiles the last whole drawing gave them (their cells' count unchanged)
vw_rid:     ds 18           ; each row's first screen tile in the last drawing

section wram, $C5D0
vw_prev:    ds 28           ; the screen tiles the last drawing used (one bit per id $00-$DF)
section wram, $D4D4
vw_cur:     ds 28           ;   and this drawing's
vw_lo:      ds 1            ; the tiles this drawing may take: vw_lo .. vw_hi - 1
vw_hi:      ds 1
vw_p1:      ds 1            ; where vw_take looks for a free tile next (not on screen), and for any
vw_p2:      ds 1            ;   tile this drawing has not used
vw_tid:     ds 1
vw_old:     ds 1            ; the cell's tile in the last drawing (scr_new keeps it: vw_old_at)

section bank 2, $6200
; ---- every row of the display list into screen tiles and smap / sattr (smap cells already hold the
; windows); changed tiles to VRAM (vram_copy: the LCD on)
vw_render:  ld hl, vw_cur                   ; (the tiles on screen now: kept from new pictures)
            ld de, vw_prev
            ld b, 28
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            ld a, [vw_base]
            ld [vw_lo], a
            ld [vw_p1], a
            ld [vw_p2], a
            ld a, [vw_cap]
            and a
            jr nz, .hi
            ld a, T_PRIV
.hi:        ld [vw_hi], a
            ld a, [vw_r0]
            and a
            jr nz, .pt
            ld hl, vw_cur                   ; (the whole screen: this drawing's set from nothing)
            ld b, 28
            xor a
.cc:        ld [hl+], a
            dec b
            jr nz, .cc
            ld a, 18
            ld [vw_r1], a
            xor a
            ld [vw_row], a
            ld a, [vw_base]
            jr .st
.pt:        ld [vw_row], a
            ld e, a
            ld d, 0
            ld hl, vw_rid
            add hl, de
            ld a, [hl]
.st:        ld [vw_id], a
.row:       ld a, [vw_row]                  ; (the row's first tile kept)
            ld e, a
            ld d, 0
            ld hl, vw_rid
            add hl, de
            ld a, [vw_id]
            ld [hl], a
            ld hl, rowbuf                   ; the row buffer blank (colour 2: low 0, high $FF)
            ld b, 20 * 8
.cl:        xor a
            ld [hl+], a
            dec a
            ld [hl+], a
            dec b
            jr nz, .cl
            ld hl, ink
            ld b, 40
            xor a
.ci:        ld [hl+], a
            dec b
            jr nz, .ci
            ld hl, dl                       ; the items on this row
            ld a, [dl_n]
            and a
            jr z, .done
            ld [vw_cnt], a
.it:        ld a, l
            ld [vw_item], a
            ld a, h
            ld [vw_item + 1], a
            inc hl
            inc hl
            ld a, [vw_row]
            cp [hl]
            jr nz, .nx
            dec hl
            dec hl
            ld a, [hl]
            and a
            jr z, .nx                       ; (dropped: under a later window)
            cp 1
            jr nz, .nt
            call vw_text
            jr .nx
.nt:        cp 2
            jr nz, .np
            call vw_bar
            jr .nx
.np:        call vw_port
.nx:        ld hl, vw_cnt
            dec [hl]
            jr z, .done
            ld a, [vw_item]
            add a, 8
            ld l, a
            ld a, [vw_item + 1]
            adc a, 0
            ld h, a
            jr .it
.done:      call vw_cells                   ; the inked cells: tiles, map
            ld a, [vw_row]
            inc a
            ld [vw_row], a
            ld hl, vw_r1
            cp [hl]
            jr nz, .row
            xor a
            ld [vw_r0], a
            ret

; the row's inked cells: the next screen tile each, sent if changed; smap / sattr
vw_cells:   ld c, 0
.c:         ld hl, ink
            ld b, 0
            add hl, bc
            ld a, [hl]
            and a
            jr z, .n
            ld b, 0
            push bc
            ld a, [vw_row]                  ; (a window's frame is never drawn over)
            ld b, c
            ld c, a
            call cell
            pop bc
            ld a, [hl]
            cp T_FRAME
            jr c, .ok
            cp T_BLANK
            jr c, .n
.ok:        push bc
            ld l, c                         ; source: rowbuf + 16 c
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, rowbuf
            add hl, de
            push hl
            ld a, [vw_row]
            ld b, c
            ld c, a
            call vw_old_at
            pop hl
            call vw_take                    ; (no tile left: the cell left blank)
            pop bc
            jr c, .n
            push bc
            ld a, [vw_row]                  ; smap / sattr
            ld b, c
            ld c, a
            call cell
.w:         ld a, [vw_tid]
            ld [hl], a
            ld de, SATTR_OFS
            add hl, de
            pop bc
            push bc
            push hl
            ld hl, cls
            ld b, 0
            add hl, bc
            ld a, [hl]
            pop hl
            ld [hl], a
            ld hl, vw_id
            inc [hl]
            pop bc
.n:         inc c
            ld a, c
            cp 20
            jr nz, .c
            ret

; ---- a screen tile for the picture at HL (16 bytes; HL kept) -> vw_tid (and A), carry: none left.
; The cell's tile in the last drawing (vw_old) is used again when it still holds the picture;
; a new picture goes into a tile no cell on screen shows (vw_prev) and this drawing has not used, so
; a screen drawn again in place never shows a tile changing under an old cell; only when none is
; left, any tile this drawing has not used
vw_take:    push hl
            call vw_crc                     ; DE = the picture's check
            ld a, [vw_old]                  ; the tile this cell had, if it holds the picture
            call .match
            jr z, .use
            ld a, [vw_p1]                   ; a tile off screen and unused
.f1:        ld c, a
            ld a, [vw_hi]
            cp c
            jr z, .f2s
            jr c, .f2s
            ld a, c
            ld hl, vw_cur
            call vb_bit
            and [hl]
            jr nz, .n1
            ld a, c
            ld hl, vw_prev
            call vb_bit
            and [hl]
            jr z, .got1
.n1:        ld a, c
            inc a
            jr .f1
.got1:      ld a, c
            inc a
            ld [vw_p1], a
            jr .new
.f2s:       ld a, [vw_hi]                   ; (none: one this drawing has not used)
            ld [vw_p1], a
            ld a, [vw_p2]
.f2:        ld c, a
            ld a, [vw_hi]
            cp c
            jr z, .none
            jr c, .none
            ld a, c
            ld hl, vw_cur
            call vb_bit
            and [hl]
            jr z, .got2
            ld a, c
            inc a
            jr .f2
.got2:      ld a, c
            inc a
            ld [vw_p2], a
.new:       ld a, c
            ld [vw_tid], a
            pop hl
            push hl
            push de
            ld a, c
            call vw_tile                    ; (its sum differs: sent)
            pop de
            ld a, [vw_tid]
.use:       ld [vw_tid], a                  ; this drawing uses it
            ld c, a
            ld hl, vw_cur
            call vb_bit
            or [hl]
            ld [hl], a
            ld a, [vw_tid]
            pop hl
            and a
            ret
.none:      pop hl
            scf
            ret
.match:     ld [vw_tid], a                  ; A = a tile id: Z when in range and holding sum DE
            ld c, a
            ld a, [vw_lo]
            dec a
            cp c
            jr nc, .mlo
            ld a, [vw_hi]
            dec a
            cp c
            jr c, .no
            ld l, c
            ld h, 0
            add hl, hl
            ld bc, tsum
            add hl, bc
            ld a, [hl+]
            cp e
            jr nz, .no
            ld a, [hl]
            cp d
            jr nz, .no
            ld a, [vw_tid]
            cp a
            ret
.mlo:       ld a, [vw_lo]                   ; (vw_lo 0: every id is at or above it)
            and a
            jr nz, .no
            ld a, [vw_hi]
            dec a
            cp c
            jr c, .no
            ld l, c
            ld h, 0
            add hl, hl
            ld bc, tsum
            add hl, bc
            ld a, [hl+]
            cp e
            jr nz, .no
            ld a, [hl]
            cp d
            jr nz, .no
            ld a, [vw_tid]
            cp a
            ret
.no:        ld a, 1
            and a
            ret
; A = a tile id, HL = a bitmap -> HL = its byte, A = its bit's mask (C kept)
vb_bit:     ld b, a
            srl a
            srl a
            srl a
            add a, l
            ld l, a
            ld a, b
            and 7
            ld b, a
            ld a, 1
            jr z, .d
.l:         add a, a
            dec b
            jr nz, .l
.d:         ret

; B = column, C = row -> vw_old: the cell's tile in the last drawing (scr_new keeps the old cells:
; columns 0-11 in smap's columns 20-31, 12-19 in sattr's 20-27)
vw_old_at:  call cell
            ld a, b
            cp 12
            ld de, 20
            jr c, .s
            ld de, SATTR_OFS + 8
.s:         add hl, de
            ld a, [hl]
            ld [vw_old], a
            ret

; HL = a tile's 16 bytes -> DE = their CRC-16 (never 0: 0 in tsum means unknown); BC, HL changed
vw_crc:     ld de, $FFFF
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, d
            or e
            ret nz
            inc e
            ret

; tile A from HL (16 bytes): sent to VRAM unless tsum says it holds them already
vw_tile:    push af
            push hl
            call vw_crc                     ; DE = the check (never 0)
            pop hl
            pop af
            push af
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            ld bc, tsum
            add hl, bc
            ld a, [hl]
            cp e
            jr nz, .send
            inc hl
            ld a, [hl]
            dec hl
            cp d
            jr nz, .send
            pop hl
            pop af
            ret
.send:      ld [hl], e
            inc hl
            ld [hl], d
            pop hl
            pop af
            ld e, a                         ; VRAM: $9000 + 16 id (id < $80), $8800 + 16 (id - $80)
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, e
            cp $80
            ld de, $9000
            jr c, .lo
            ld de, $8800 - $800
.lo:        add hl, de
            ld d, h
            ld e, l
            pop hl
            ld bc, 16
            jp vram_copy

; ---- a text item (HL = item): style -> colour, attribute, font; right-aligned: measured first
vw_text:    push hl
            ld de, 6
            add hl, de
            ld a, [hl]
            ld [vw_clip], a
            pop hl
            inc hl
            ld a, [hl+]
            ld [vw_x], a
            inc hl
            ld a, [hl+]                     ; style
            ld b, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = the text
            ld a, b
            and 3                           ; colour: 0 white (c3), 1 grey (c1), 2 gold (accent
            ld c, 3                         ;   c3), 3 accent c1
            ld e, 0
            jr z, .cs
            dec a
            ld c, 1
            jr z, .cs
            dec a
            ld c, 3
            ld e, $10
            jr z, .cs
            ld c, 1
.cs:        ld a, c
            bit 4, b                        ; (S_INK: colour 2, the blank: inks the cells unseen)
            jr z, .ci
            ld a, 2
.ci:        ld [vw_col], a
            ld a, e
            ld [vw_cls], a
            ld de, UG_GLYPH
            bit 2, b
            jr z, .f
            ld de, UG_GLYPH + 256 * 9
.f:         ld a, e
            ld [vw_fnt], a
            ld a, d
            ld [vw_fnt + 1], a
            bit 3, b
            jr z, .go
            push hl                         ; right-aligned: x = right edge - (width - 1)
            call vw_width
            pop hl
            ld b, a
            ld a, [vw_x]
            sub b
            inc a
            ld [vw_x], a
.go:        ld a, [vw_clip]                 ; (cut by a window over it)
            and a
            jr z, .g
            ld b, a
            ld a, [vw_x]
            cp b
            ret nc
.g:         ld a, [hl+]
            and a
            ret z
            push hl
            call vw_glyph
            pop hl
            jr .go

; HL = text -> A = its width in pixels (letters + 1-pixel gaps - 1)
vw_width:   ld b, 0
.l:         ld a, [hl+]
            and a
            jr z, .e
            push hl
            call vw_gptr
            ld de, 8
            add hl, de
            ld a, [hl]
            pop hl
            bit 7, a
            jr z, .w
            ld a, 8
.w:         inc a
            add a, b
            ld b, a
            jr .l
.e:         ld a, b
            and a
            ret z
            dec a
            ret

; A = code -> HL = its glyph (9 bytes)
vw_gptr:    ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de                      ; 9 code
            ld a, [vw_fnt]
            ld e, a
            ld a, [vw_fnt + 1]
            ld d, a
            add hl, de
            ret

; one letter A at the pen, the pen moved on
vw_glyph:   ld b, a
            call vw_gptr
            push hl
            ld de, 8
            add hl, de
            ld a, [hl]
            pop hl
            bit 7, a
            jr nz, vw_icon
            ld [vw_tmp], a                  ; width
            and a
            ret z
            ld c, 0                         ; rows 0-7
.r:         ld a, [hl+]
            and a
            jr z, .nr
            push hl
            push bc
            ld b, a
            call vw_plot                    ; row C, bits B at the pen
            pop bc
            pop hl
.nr:        inc c
            ld a, c
            cp 8
            jr nz, .r
            ld a, [vw_tmp]
            inc a
            ld hl, vw_x
            add a, [hl]
            ld [hl], a
            ret

; an icon (B = code): its 2-bit tile drawn at the pen (colour 1 and 3 pixels; 0 and 2 leave the
; window), the pen + 9
vw_icon:    ld a, b
            sub ICON_LO
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, UG_ICON
            add hl, de
            ld a, [vw_col]
            ld [vw_tmp + 3], a
            ld c, 0
.r:         ld a, [hl+]                     ; low plane
            ld d, a
            ld a, [hl+]                     ; high plane
            ld e, a
            push hl
            push bc
            push de
            ld a, e                         ; colour 1: low, not high
            cpl
            and d
            ld b, a
            ld a, 1
            ld [vw_col], a
            call vw_plot
            pop de
            pop bc
            push bc
            ld a, d                         ; colour 3: both
            and e
            ld b, a
            ld a, 3
            ld [vw_col], a
            call vw_plot
            pop bc
            pop hl
            inc c
            ld a, c
            cp 8
            jr nz, .r
            ld a, [vw_tmp + 3]
            ld [vw_col], a
            ld a, [vw_x]
            add a, 9
            ld [vw_x], a
            ret

; pixel row C of the row buffer: bits B (bit 7 = the pen's pixel) in colour vw_col, attribute
; vw_cls; the cells marked inked
vw_plot:    ld a, b
            and a
            ret z
            ld a, [vw_x]
            ld d, a
            and 7
            ld e, a                         ; E = shift
            ld a, d
            srl a
            srl a
            srl a
            ld d, a                         ; D = cell
            ld a, b                         ; left part: B >> shift
            push bc
            ld b, e
            inc b
.sl:        dec b
            jr z, .sd
            srl a
            jr .sl
.sd:        pop bc
            push bc
            push de
            call vw_set                     ; cell D, row C, mask A
            pop de
            pop bc
            ld a, e
            and a
            ret z
            ld a, 8                         ; right part: B << (8 - shift), the next cell
            sub e
            ld e, a
            ld a, b
.sr:        add a, a
            dec e
            jr nz, .sr
            inc d
            ; fall through
; mask A into cell D, row C, colour vw_col
vw_set:     and a
            ret z
            ld b, a
            ld a, d
            cp 20
            ret nc
            push bc
            ld l, d                         ; ink / attribute
            ld h, 0
            ld bc, ink
            add hl, bc
            ld [hl], 1
            ld bc, 20
            add hl, bc
            ld a, [vw_cls]
            ld [hl], a
            pop bc
            ld l, d                         ; rowbuf + 16 cell + 2 row
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            add a, a
            add a, l
            ld l, a
            ld de, rowbuf
            add hl, de
            ld a, [vw_col]
            ld d, a
            bit 0, d                        ; low plane
            ld a, [hl]
            jr z, .l0
            or b
            jr .l1
.l0:        ld e, a
            ld a, b
            cpl
            and e
.l1:        ld [hl+], a
            bit 1, d                        ; high plane
            ld a, [hl]
            jr z, .h0
            or b
            ld [hl], a
            ret
.h0:        ld e, a
            ld a, b
            cpl
            and e
            ld [hl], a
            ret

; ---- a bar item (HL): x, width, filled pixels; the accent palette's track (colour 0) and fill
; (colour 1): rows 2 and 5 track, rows 3 and 4 fill then track
vw_bar:     inc hl
            ld a, [hl+]
            ld [vw_tmp], a                  ; x
            inc hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ld [vw_tmp + 1], a              ; width
            ld a, [hl]
            ld [vw_tmp + 2], a              ; filled
            ld a, $10
            ld [vw_cls], a
            xor a                           ; track rows
            ld [vw_col], a
            ld c, 2
            call .span
            ld c, 5
            call .span
            ld c, 3
            call .row2
            ld c, 4
.row2:      xor a
            ld [vw_col], a
            call .span
            ld a, [vw_tmp + 2]
            and a
            ret z
            ld b, a
            ld a, 1
            ld [vw_col], a
            ld a, [vw_tmp]
            jp vw_hspan
.span:      ld a, [vw_tmp + 1]
            ld b, a
            ld a, [vw_tmp]
; pixels A .. A + B - 1 of row C in vw_col
vw_hspan:   ld [vw_x], a
.l:         ld a, b
            and a
            ret z
            cp 8
            jr c, .p
            ld a, 8
.p:         ld e, a                         ; E pixels this time: E bits from bit 7
            push bc
            ld d, e
            xor a
.mb:        srl a
            or $80
            dec d
            jr nz, .mb
            ld b, a
.mo:        push de
            call vw_plot
            pop de
            pop bc
            ld a, [vw_x]
            add a, e
            ld [vw_x], a
            ld a, b
            sub e
            ld b, a
            jr .l

; ---- a portrait item (HL): 12 screen tiles (FF2's tiles with its palette's slots), cells x, row
vw_port:    inc hl
            ld a, [hl+]
            ld [vw_tmp], a                  ; cell x
            inc hl
            inc hl
            ld a, [hl]                      ; portrait id
            ld [vw_tmp + 1], a
            ld e, a
            ld d, 0
            ld hl, UG_PPAL
            add hl, de
            ld a, [hl]
            ld e, a
            ld hl, port_slot
            add hl, de
            ld a, [hl]
            ld [vw_tmp + 2], a              ; its Color palette
            ld a, [vw_tmp + 1]              ; source: UG_PORT + 192 id
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, UG_PORT
            add hl, de
            ld c, 0                         ; tile k: cell (x + k % 3, row + k / 3)
.t:         push bc
            push hl
            ld a, c                         ; k / 3, k % 3 -> the cell (vw_tmp + 3, + 4)
            ld b, 0
.d3:        cp 3
            jr c, .d3e
            sub 3
            inc b
            jr .d3
.d3e:       ld e, a
            ld a, [vw_tmp]
            add a, e
            ld [vw_tmp + 3], a              ; column
            ld a, [vw_row]
            add a, b
            ld [vw_tmp + 4], a              ; row
            ld c, a
            ld a, [vw_tmp + 3]
            ld b, a
            call vw_old_at
            pop hl
            push hl
            call vw_take
            pop hl
            jr nc, .tk
            pop bc                          ; (no tile left)
            ret
.tk:        ld de, 16
            add hl, de
            push hl
            ld a, [vw_tmp + 3]
            ld b, a
            ld a, [vw_tmp + 4]
            ld c, a
            call cell
            ld a, [vw_tid]
            ld [hl], a
            ld de, SATTR_OFS
            add hl, de
            ld a, [vw_tmp + 2]
            ld [hl], a
            ld hl, vw_id
            inc [hl]
            pop hl
            pop bc
            inc c
            ld a, c
            cp 12
            jr nz, .t
            ret
port_slot:  db 3, 4, 5, 1
