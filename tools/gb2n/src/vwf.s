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
UG_GOLDC   = $5560          ; the Gold windows' frame (gfx.py gold_frames): the Color's, the plain Game Boy's
UG_GOLDD   = $6110
UG_PALS    = $5600          ; Color palettes BG 0-7, OBJ 0-7
UG_RNG     = $5700          ; FF2's random number table
UG_PORT    = $5800          ; portraits (12 x 12 tiles, palette slots applied)
UG_PPAL    = $6100          ; each portrait's palette (0-3)
UG_ROR     = $7600          ; rotation tables: page s = each byte rotated right by s (s 0-7)
UG_CRCH    = $7E00          ; CRC-16 tables (high bytes, low bytes): a tile's check (tsum)
UG_CRCL    = $7F00
DL_MAX     = 64
T_PRIV     = $E0            ; screen tiles: $00-$DF

section wram, $C600
dl:         ds 8 * DL_MAX   ; type (1 text, 2 bar, 3 portrait), x, row, style, ptr, ptr / id, width, fill
heap:       ds 512 - T_PRIV ; the texts
tsum3:      ds T_PRIV       ; each screen tile's second check (vw_ck: a second, independent sum; two
                            ;   different tiles once had the same CRC-16 and one was never sent)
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

section wram, $C5EC          ; (typing, clipping, the shadow: free bytes before dl)
vw_clip:    ds 1            ; the text's pen limit (a window over it; 0: none)
vw_lim:     ds 1            ; letters drawn at most (typewriter text; 0: all)
vw_left:    ds 1            ;   still allowed in this drawing (letters left over: the text is whole)
vw_from:    ds 1            ; a whole drawing's first row (the field's dialogue: its window's)
vw_lrow:    ds 1            ; the last row given an inked cell
ty_rate:    ds 1            ; typing: letters a second (60ths of a letter a frame)
ty_acc:     ds 1
vw_shd:     ds 1            ; the text has a shadow (the Color: 1 px down-right in colour 0)
ty_last:    ds 1            ;   the frame count at the last step
ty_on:      ds 1            ;   typing: a cell's replaced tile freed at once (partial drawings)
ty_tot:     ds 1            ;   the page's letters
ty_row:     ds 1            ;   the row the last step reached
ty_r1:      ds 1            ;   the last row of this step
ty_lim:     ds 1            ;   the letters typed
cc_rgb:     ds 3            ; the LCD correction's channels
vw_ck:      ds 1            ; vw_crc's second check (bytes rotated and added)
vw_yo:      ds 1            ; the item's pixel rows moved by this (S_HALF texts: +4 on their row, -4 on
                            ;   the next; others 0)
vw_mx:      ds 1            ; the Color with the party's accents (acc_a 1: accent colour 1 white): white and
                            ;   accent ink in one cell, both shown (vw_set)
section wram, $CDCC          ; (vw_sgall: rows by bit)
vw_sgm:     ds 3            ; rows whose signature is the stored one
vw_sgp:     ds 3            ; rows with a portrait's item on them
vw_sgw:     ds 1            ; 1: windows not all recorded (no row kept)
vw_sgr:     ds 1            ; the row being signed
vw_sgn:     ds 1            ; rows left
section wram, $CDE8
vw_r0:      ds 1            ; rows drawn: 0 every row; else rows vw_r0 .. vw_r1 - 1 from the
vw_r1:      ds 1            ;   tiles the last whole drawing gave them (their cells' count unchanged)
vw_rid:     ds 18           ; each row's first screen tile in the last drawing

section wram, $CD39         ; vw_gfast (a letter's rows at once)
vw_gn:      ds 1            ; rows to draw
vw_gc:      ds 1            ; the pen's cell
vw_gsh:     ds 1            ;   and its shift
vw_gp:      ds 2            ; rowbuf: the cell's current pixel row
vw_gal:     ds 1            ; bits drawn in the cell

section wram, $CDD8         ; the row skip (vw_skip)
vw_sgu:     ds 1            ; scr_show: an in-place drawing (rows unchanged since the last: not drawn)
vw_kept:    ds 1            ;   scr_new kept the last drawing's cells (smap_keep)
vw_sgv:     ds 2            ; the row's signature (stored in sattr columns 28-29, 30 = vw_gen: valid)
vw_sgf:     ds 1            ; 1: a portrait on the row (always drawn)
vw_gen:     ds 1            ; the menus' signatures' generation: any other drawing moves it on (theirs
                            ;   may cover menu rows; and the field's variables share sattr's rows)
vw_dt0:     ds 1            ; rows vw_dt0 .. vw_dt1 - 1 always drawn: a window drawn over the last
vw_dt1:     ds 1            ;   drawing's cells without scr_new (they no longer hold their tiles; 0: none)

section wram, $D561         ; (free: before title.s)
vw_dcap:    ds 1            ; the default end of the tiles a drawing may take (0: T_PRIV)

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

section wram, $CD3F
vw_kc:      ds 1            ; columns vw_kc .. 19 kept from the last drawing (0: none; the battle's
section wram, $CDE7         ;   party window while its commands / names window changes: vw_kpre)
vw_kr:      ds 1            ;   on rows vw_kr .. 17
section wram, $C5BE
vw_krow:    ds 1            ; the row being drawn is a kept one
section hram, $FF91
vw_rmask:   ds 3            ; the rows with an item drawn on them (bit per row: vw_rany)
vw_lkey:    ds 2            ; the other side's check (vw_lget), for vw_lput
vw_lslot:   ds 1            ; the cache slot used last
vw_lok:     ds 1            ;   vw_lkey made: the drawing is stored after (vw_lput)
vw_kdn:     ds 1            ; the kept cells given back already (vw_kpre: one pass)

section bank 2, $6200
; ---- every row of the display list into screen tiles and smap / sattr (smap cells already hold the
; windows); changed tiles to VRAM (vram_copy: the LCD on)
vw_render:  ldh a, [ms_on]                  ; (another drawing: the screen no longer the main
            and a                           ;   menu's snapshot, ol.s)
            jr nz, .mo
            ldh [ms_ok], a
.mo:        ld a, [vw_sgu]                  ; (not a menu drawing: the menus' row signatures void)
            bit 7, a
            jr nz, .gk
            ld hl, vw_gen
            inc [hl]
            jr nz, .gk
            inc [hl]
.gk:        ld hl, vw_cur                   ; (the tiles on screen now: kept from new pictures)
            ld de, vw_prev
            ld b, 28
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            call vw_rmk                     ; (the rows with items)
            ld a, [vw_lim]                  ; (typewriter text: the letters allowed)
            ld [vw_left], a
            ld a, [vw_r0]                   ; (the last inked row: from the first drawn)
            and a
            jr nz, .lr
            ld a, [vw_from]
.lr:        ld [vw_lrow], a
            ld a, [vw_base]
            ld [vw_lo], a
            ld [vw_p1], a
            ld [vw_p2], a
            ld a, [vw_cap]
            and a
            jr nz, .hi
            ld a, [vw_dcap]                 ; (the field's choice window in $D0-$DF: dlg.s ov_show)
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
            call vw_kpre                    ; (kept cells: their tiles taken first)
            call vw_lget                    ; (the other side as drawn before: from the cache)
            jp c, .fin
            ld a, 18
            ld [vw_r1], a
            ld a, [vw_from]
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
            ld a, [vw_sgu]                  ; (an in-place drawing: every row's signature first)
            bit 7, a
            call nz, vw_sgall
            ldh a, [ms_in]                  ; (the main menu put back, every row as stored: all its
            and a                           ;   cells' last tiles back at once, ol.s ms_fast)
            jr z, .row
            call fcall
            db OL_BANK
            dw ms_fast
            jp c, .lp
.row:       call sgb_pump                   ; (a Super Game Boy: the screen's packets meanwhile)
            ld a, [vw_row]                  ; (the row's first tile kept)
            ld e, a
            ld d, 0
            ld hl, vw_rid
            add hl, de
            ld a, [vw_id]
            ld [hl], a
            ld a, [vw_sgu]                  ; (an in-place drawing: a row as in the last drawing
            bit 7, a                        ;   keeps its tiles, not drawn again)
            jr z, .dr
            call vw_sgld
            ld a, [vw_sgu]
            and 3
            jr z, .dr
            ld a, [vw_r0]
            and a
            jr nz, .dr
            call vw_sgok
            jr nz, .dr
            xor a                           ; (a portrait on the row: the 3 rows below it still
            call vw_pdo                     ;   on their last tiles, none taken again yet)
            jr nz, .dr
            call vw_skip
            jr nc, .dr
            ld a, 1                         ; (and given them back: vw_pdo)
            call vw_pdo
            jr .sk
.dr:        call vw_rany                    ; (nothing on the row: not drawn)
            jp nc, .sk
            xor a                           ; (a kept row: its cells from vw_kc keep their tiles,
            ld [vw_krow], a                 ;   its items there are not drawn)
            ld a, [vw_kc]
            and a
            jr z, .dr1
            ld a, [vw_row]
            ld hl, vw_kr
            cp [hl]
            jr c, .dr1
            ld a, 1
            ld [vw_krow], a
.dr1:       ld hl, rowbuf                   ; the row buffer blank (colour 2: low 0, high $FF)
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
            ldh a, [is_cgb]                 ; (white and accent ink sharing cells: vw_set)
            and a
            jr z, .mx
            ld a, [acc_a]
            cp 1
            ld a, 0
            jr nz, .mx
            inc a
.mx:        ld [vw_mx], a
            ld hl, dl                       ; the items on this row
            ld a, [dl_n]
            and a
            jr z, .done
            ld [vw_cnt], a
.it:        ld a, l
            ld [vw_item], a
            ld a, h
            ld [vw_item + 1], a
            ld a, [vw_krow]                 ; (in the kept columns: not drawn)
            and a
            jr z, .ik
            ld a, [vw_kc]
            add a, a
            add a, a
            add a, a
            ld b, a
            inc hl
            ld a, [hl-]
            cp b
            jr nc, .nx
.ik:        inc hl
            inc hl
            xor a
            ld [vw_yo], a
            ld a, [vw_row]
            cp [hl]
            jr z, .on
            dec a                           ; (S_HALF text from the row above: its lower half)
            cp [hl]
            jr nz, .nx
            inc hl
            bit 5, [hl]
            dec hl
            jr z, .nx
            dec hl
            dec hl
            ld a, [hl]
            cp 1
            jr nz, .nx
            ld a, -4
            ld [vw_yo], a
            jr .nt0
.on:        inc hl
            bit 5, [hl]
            dec hl
            jr z, .on0
            ld a, 4
            ld [vw_yo], a
.on0:       dec hl
            dec hl
.nt0:       ld a, [hl]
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
.sk:        ld a, [vw_row]
            inc a
            ld [vw_row], a
            ld hl, vw_r1
            cp [hl]
            jr nz, .row
.lp:        call vw_lput
.fin:       xor a
            ldh [vw_kdn], a
            ld [vw_r0], a
            ld [vw_kept], a
            ld [vw_dt0], a
            ld [vw_dt1], a
            ret

; ---- the row skip. A row's signature: CRC-16 over the drawing's tile range, the row's smap cells
; (its windows, the cells pictures above already took) and every display-list item drawn on it (an
; S_HALF text from the row above too), texts with their letters. In an in-place drawing (vw_sgu),
; after scr_new kept the last drawing's cells, a row whose signature is the one stored in its sattr
; columns 28-29 (30 = $5A) is not drawn again: its cells take their last tiles back (vw_skip). A
; portrait fills its row and the 3 below, which hold its item in their signatures (kept only under
; the same portrait); its own row is kept with them (vw_pdo). The Equip screen's list took 25 frames
; to draw over the slots and back; owner, 2026-12-03: instant
vw_sgall:   ld de, $FFFF                    ; (rowbuf: each row's CRC, free until a row is drawn)
            ld a, [vw_lo]
            call vw_crc1
            ld a, [vw_hi]
            call vw_crc1
            ld hl, rowbuf
            ld b, 18
.i:         ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            dec b
            jr nz, .i
            ld hl, vw_sgm                   ; (the bits: matches, portraits, windows unrecorded)
            ld b, 7
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld a, [wl_n]                    ; the windows over each row (their frames are never
            cp WL_MAX                       ;   inked; win records them, WL_MAX at most): x, y, w, h
            jr c, .wk
            ld a, 1
            ld [vw_sgw], a
            jr .we
.wk:        and a
            jr z, .we
            ld hl, wl
.w:         push af
            inc hl
            ld a, [hl+]
            ld [vw_sgr], a                  ; (rows y .. y + h - 1)
            inc hl
            ld a, [hl-]
            dec hl
            dec hl
            and a
            jr z, .wn
            ld [vw_sgn], a
.wr:        ld a, [vw_sgr]
            cp 18
            jr nc, .wn
            call vw_sgget
            push hl
            ld a, 4
.w4:        push af
            ld a, [hl+]
            call vw_crc1
            pop af
            dec a
            jr nz, .w4
            pop hl
            call vw_sgput
            ld a, [vw_sgr]
            inc a
            ld [vw_sgr], a
            ld a, [vw_sgn]
            dec a
            ld [vw_sgn], a
            jr nz, .wr
.wn:        ld bc, 4
            add hl, bc
            pop af
            dec a
            jr nz, .w
.we:        ld a, [dl_n]                    ; the items, in their order (a portrait in its row and the
            and a                           ;   3 below, marked on its own; a text from the row above,
            jr z, .ie                       ;   bit 5, in this one's after $A5)
            ld hl, dl
.it:        push af
            inc hl
            inc hl
            ld a, [hl-]
            dec hl
            cp 18
            jr nc, .in
            ld [vw_sgr], a
            call .fi
            ld a, [hl]
            cp 3
            jr nz, .i1
            push hl
            ld a, [vw_sgr]
            ld hl, vw_sgp
            call vw_sgbs
            pop hl
            ld a, 3
.ip:        push af
            ld a, [vw_sgr]
            inc a
            cp 18
            jr nc, .ipx
            ld [vw_sgr], a
            call .fi
            pop af
            dec a
            jr nz, .ip
            jr .in
.ipx:       pop af
            jr .in
.i1:        cp 1
            jr nz, .in
            inc hl
            inc hl
            inc hl
            bit 5, [hl]
            dec hl
            dec hl
            dec hl
            jr z, .in
            ld a, [vw_sgr]
            inc a
            cp 18
            jr nc, .in
            ld [vw_sgr], a
            call vw_sgget
            ld a, $A5
            call vw_crc1
            call .f8
            call vw_sgput
.in:        ld bc, 8
            add hl, bc
            pop af
            dec a
            jr nz, .it
.ie:        ld a, [vw_row]                  ; rows vw_row .. vw_r1 - 1: compared with the stored
            ld [vw_sgr], a                  ;   (sattr columns 28-29, 30 = vw_gen: valid), then stored
.cs:        call vw_sgget                   ;   (not valid for typewriter text: its letters come a
            ld a, [vw_sgr]                  ;   few at a time)
            ld c, a
            ld b, 28
            call cell
            ld bc, SATTR_OFS
            add hl, bc
            ld a, [hl+]
            cp e
            jr nz, .cn
            ld a, [hl+]
            cp d
            jr nz, .cn
            ld a, [vw_gen]
            cp [hl]
            jr nz, .cn
            push hl
            ld a, [vw_sgr]
            ld hl, vw_sgm
            call vw_sgbs
            pop hl
.cn:        ld a, l
            and $E0
            add a, 28
            ld l, a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, [vw_lim]
            ld b, a
            ld a, [ty_on]
            or b
            ld a, [vw_gen]
            jr z, .v
            xor a
.v:         ld [hl], a
            ld a, [vw_sgr]
            inc a
            ld [vw_sgr], a
            ld hl, vw_r1
            cp [hl]
            jr nz, .cs
            ret
.fi:        call vw_sgget                   ; HL = an item: into row vw_sgr's CRC (HL kept)
            call .f8
            jp vw_sgput
.f8:        push hl                         ; (its 8 bytes; a text: its letters, the 0 too)
.l8:        ld a, [hl+]
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            ld a, l
            and 7
            jr nz, .l8
            pop hl
            ld a, [hl]
            cp 1
            ret nz
            push hl
            ld bc, 4
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.tl:        ld a, [hl+]
            push af
            xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
            pop af
            and a
            jr nz, .tl
            pop hl
            ret
; DE = row vw_sgr's CRC (rowbuf), stored back; HL kept
vw_sgget:   push hl
            call vw_sgrp
            ld e, [hl]
            inc hl
            ld d, [hl]
            pop hl
            ret
vw_sgput:   push hl
            call vw_sgrp
            ld [hl], e
            inc hl
            ld [hl], d
            pop hl
            ret
vw_sgrp:    ld a, [vw_sgr]
            add a, a
            add a, low(rowbuf)
            ld l, a
            ld a, high(rowbuf)
            adc a, 0
            ld h, a
            ret
; A = a row, HL = 3 bytes of row bits: its bit set (vw_sgbs), or NZ when set (vw_sgbt); BC kept
vw_sgbs:    call vw_sgbp
            or [hl]
            ld [hl], a
            ret
vw_sgbt:    call vw_sgbp
            and [hl]
            ret
vw_sgbp:    push bc
            ld b, a
            srl a
            srl a
            srl a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, b
            and 7
            inc a
            ld b, a
            xor a
            scf
.r:         rla
            dec b
            jr nz, .r
            pop bc
            ret
; the row's bits for vw_sgok / vw_pdo (vw_sgall's)
vw_sgld:    ld a, [vw_sgw]
            ld [vw_tmp + 4], a
            ld a, [vw_row]
            ld hl, vw_sgp
            call vw_sgbt
            jr z, .n
            ld a, 1
.n:         ld [vw_sgf], a
            ret
; Z when the row's signature is its stored one and valid (vw_sgall), and no portrait is on it
vw_sgok:    ld a, [vw_tmp + 4]
            and a
            jr nz, .no
            ld a, [vw_row]                  ; (under a window drawn since: drawn)
            ld hl, vw_dt0
            cp [hl]
            jr c, .dk
            inc hl
            cp [hl]
            jr c, .no
.dk:        ld a, [vw_row]
            ld hl, vw_sgm
            call vw_sgbt
            jr z, .no
            xor a
            ret
.no:        or 1
            ret

; the row as in the last drawing: each cell whose last tile was one of the drawing's own gets it
; back (smap; sattr from WRAM bank 2 on the Color, smap_keep), marked used. Carry: done; NC: one of
; those tiles is taken by this drawing already (the row is drawn)
vw_skip:    ld a, [vw_row]                  ; HL = the row in smap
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
            ld c, 0
            ld a, [vw_kept]                 ; (no scr_new: the cells hold their tiles: marked only)
            and a
            jr nz, .kp
            ld b, 20
            call .cp
            jr .end
.kp:        push hl                         ; last tiles: columns 0-11 at smap + 20, 12-19 at
            ld bc, 20                       ;   sattr + 20
            add hl, bc
            ld b, 12
            call .ck
            jr nz, .no
            ld bc, SATTR_OFS - 12
            add hl, bc
            ld b, 8
            call .ck
            jr nz, .no
            pop hl
            ld d, h
            ld e, l
            ld bc, 20
            add hl, bc
            ld c, b                         ; (C: a cell given back)
            ld b, 12
            call .cp
            push de
            ld de, SATTR_OFS - 12
            add hl, de
            pop de
            ld b, 8
            call .cp
.end:       ld a, c
            and a
            jr z, .e1
            ld a, [vw_row]
            ld [vw_lrow], a
.e1:        scf
            ret
.no:        pop hl
            xor a
            ret
.ck:        ld a, [hl+]                     ; B cells from DE, last tiles from HL: NZ when one
            ld c, a                         ;   differs, is the drawing's and taken already
            ld a, [de]
            inc de
            cp c
            jr z, .kn
            push hl
            call .bit
            jr nc, .kx
            and [hl]
            jr nz, .kf
.kx:        pop hl
.kn:        dec b
            jr nz, .ck
            xor a
            ret
.kf:        pop hl
            ret
.cp:        ld a, [hl+]                     ; B cells to DE from HL, those of the drawing's tiles
            push hl                         ;   marked; C = 1 when one was
            push bc
            ld c, a
            call .bit
            jr nc, .cx
            or [hl]
            ld [hl], a
            ld a, c
            ld [de], a
            ld a, [vw_kept]                 ; (the Color after scr_new: the attribute from WRAM
            and a                           ;   bank 2, smap_keep's copy)
            jr z, .cy
            ldh a, [is_cgb]
            and a
            jr z, .cy
            ld a, d
            add a, high($1000)
            ld h, a
            ld l, e
            di
            ld a, 2
            ldh [rSVBK], a
            ld c, [hl]
            ld a, 1
            ldh [rSVBK], a
            ei
            ld a, d
            add a, high(SATTR_OFS)
            ld h, a
            ld [hl], c
.cy:        pop bc
            ld c, 1
            jr .cz
.cx:        pop bc
.cz:        pop hl
            inc de
            dec b
            jr nz, .cp
            ret
.bit:       ld a, c                         ; C = a tile -> carry when vw_lo <= C < vw_hi, HL its
            ld hl, vw_hi                    ;   byte in vw_cur, A its bit
            cp [hl]
            ret nc
            dec hl
            cp [hl]
            ccf
            ret nc
            rrca
            rrca
            rrca
            and $1F
            add a, low(vw_cur)
            ld l, a
            ld h, high(vw_cur)
            ld a, c
            cpl
            inc a
            and 7
            add a, high(UG_ROR)
            push hl
            ld h, a
            ld l, 1
            ld a, [hl]
            pop hl
            scf
            ret

; the row's inked cells: the next screen tile each, sent if changed; smap / sattr
vw_cells:   ld c, 0
.c:         ld a, [vw_krow]                 ; (a kept cell: its last tile back)
            and a
            jr z, .c0
            ld a, [vw_kc]
            dec a
            cp c
            jr nc, .c0
            ldh a, [vw_kdn]
            and a
            jp z, .kp
            jp .n
.c0:        ld hl, ink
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
            ld [vw_lrow], a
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
.kp:        push bc
            call vw_kcell
            pop bc
            jr .n

; ---- a kept cell (column C, row vw_row) given its last tile back, when one of the drawing's own
; (smap; the Color's attribute from smap_keep's copy)
vw_kcell:   ld b, c
            ld a, [vw_row]
            ld c, a
            call vw_old_at
            ld a, [vw_old]
            call vw_kin
            ret nc
            call cell
            ld [hl], e
            ldh a, [is_cgb]
            and a
            jr z, .ka
            ld de, SATTR_OFS
            add hl, de
            push hl
            ld a, h
            add a, $0D
            ld h, a
            di
            ld a, 2
            ldh [rSVBK], a
            ld e, [hl]
            ld a, 1
            ldh [rSVBK], a
            ei
            pop hl
            ld [hl], e
.ka:        ld a, [vw_row]
            ld [vw_lrow], a
            ld hl, vw_id
            inc [hl]
            ret

; ---- a portrait's own row kept (vw_skip): the 3 rows under it, which it fills, are not drawn by it
; this time. A = 0: Z when their cells' last tiles are all free still (none taken by this drawing),
; NZ otherwise; A = 1: those cells given their last tiles back (as vw_kcell, marked in use). The rows
; below then keep or draw as usual (their signatures hold the portrait's item: the same picture)
vw_pdo:     ld [vw_tmp + 3], a
            ld a, [vw_sgf]
            and a
            ret z
            ld a, [vw_row]
            ld [vw_tmp + 4], a              ; (vw_sgok's: read before this)
            ld hl, dl
            ld a, [dl_n]
.p:         push af
            ld a, [hl]
            cp 3
            jr nz, .n
            inc hl
            ld c, [hl]                      ; C = its first column
            inc hl
            ld a, [vw_tmp + 4]
            cp [hl]
            dec hl
            dec hl
            jr nz, .n
            push hl
            ld d, 3
.r:         ld a, [vw_row]
            inc a
            ld [vw_row], a
            ld b, 3
.c:         push bc
            push de
            ld a, [vw_kept]                 ; (an in-place drawing, no scr_new: the cells hold their
            and a                           ;   tiles still; smap_keep's copy is an older screen's:
            jr nz, .kp                      ;   Maria's portrait on Firion's main-menu tiles)
            ld b, c
            ld a, [vw_row]
            ld c, a
            call cell
            ld a, [hl]
            ld [vw_old], a
            ld a, [vw_tmp + 3]
            and a
            jr z, .ck2
            ld a, [vw_old]
            call vw_kin
            jr nc, .cn
            ld a, [vw_row]
            ld [vw_lrow], a
            ld hl, vw_id
            inc [hl]
            ld a, e
            jr .mk
.kp:        ld a, [vw_tmp + 3]
            and a
            jr z, .ck
            call vw_kcell                   ; (C = the column, the row vw_row)
            ld a, [vw_old]
            call vw_kin
            jr nc, .cn
.mk:        ld hl, vw_cur
            call vb_bit
            or [hl]
            ld [hl], a
            jr .cn
.ck:        ld b, c
            ld a, [vw_row]
            ld c, a
            call vw_old_at
.ck2:       ld a, [vw_old]
            call vw_kin
            jr nc, .cn
            ld hl, vw_cur
            call vb_bit
            and [hl]
            jr z, .cn
            pop de                          ; (taken: the row is drawn)
            pop bc
            pop hl
            pop af
            ld a, [vw_tmp + 4]
            ld [vw_row], a
            or 1
            ret
.cn:        pop de
            pop bc
            inc c
            dec b
            jr nz, .c
            dec c
            dec c
            dec c
            dec d
            jr nz, .r
            ld a, [vw_tmp + 4]
            ld [vw_row], a
            pop hl
.n:         ld bc, 8
            add hl, bc
            pop af
            dec a
            jr nz, .p
            xor a
            ret

; A = a tile id -> E = A, carry when vw_lo <= A < vw_hi (BC kept)
vw_kin:     ld e, a
            ld a, [vw_hi]
            ld d, a
            ld a, e
            cp d
            ret nc
            ld a, [vw_lo]
            ld d, a
            ld a, e
            cp d
            ccf
            ret

; NC when no item is drawn on row vw_row (vw_rmask); vw_rbit: row A
vw_rany:    ld a, [vw_row]
vw_rbit:    ld c, a
            srl a
            srl a
            srl a
            add a, low(vw_rmask)
            ld l, a
            ld h, $FF
            ld a, c
            and 7
            ld b, a
            ld a, [hl]
            inc b
.s:         rrca
            dec b
            jr nz, .s
            ret
; vw_rmask: each item's row, an S_HALF text's row below too
vw_rmk:     ld hl, vw_rmask
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, [dl_n]
            and a
            ret z
            ld b, a
            ld hl, dl
.i:         ld a, [hl+]                     ; type
            ld e, a
            inc hl
            ld a, [hl+]                     ; row
            ld c, a
            call .set
            ld a, e
            cp 1
            jr nz, .n
            bit 5, [hl]                     ; (style)
            jr z, .n
            inc c
            call .set
.n:         ld a, l
            add a, 5
            ld l, a
            jr nc, .h
            inc h
.h:         dec b
            jr nz, .i
            ret
.set:       ld a, c                         ; row C's bit (HL kept)
            cp 24
            ret nc
            push hl
            srl a
            srl a
            srl a
            add a, low(vw_rmask)
            ld l, a
            ld h, $FF
            ld a, c
            and 7
            ld d, a
            ld a, 1
            jr z, .d
.sl:        add a, a
            dec d
            jr nz, .sl
.d:         or [hl]
            ld [hl], a
            pop hl
            ret

; ---- the other side's cache (cartridge RAM bank 1, on only around each access). A drawing that
; keeps columns vw_kc.. on rows vw_kr..17 (the battle's party window) remembers its other side's cells
; (two drawings of it: the commands, the monsters' names); drawn again with the same items, and its
; tiles still holding their pictures (tsum) and none on screen in the kept part, its cells are put back
; and nothing is drawn (owner, 2026-12-07: the Fight / B windows at once)
LC_BASE    = $AE00          ; (bank 2, after the menu snapshot's tiles; needs ram_nb 3) slot k at + $80 k: $A5, check (2), tiles' check (2), tiles (60), attributes
vw_lon:     ld a, $0A
            ld [$0000], a
            ld a, 2
            ld [$4000], a
            ret
vw_loff:    xor a
            ld [$4000], a
            ld [$0000], a
            ret
; the slots void (a new battle)
vw_linv:    ld a, [ram_nb]                  ; (bank 2 missing: no slots at all)
            cp 3
            ret c
            call vw_lon
            xor a
            ld [LC_BASE], a
            ld [LC_BASE + $80], a
            jr vw_loff
; -> A = the other side's cells (Z, NC: none or too many), vw_tmp + 2 = A
vw_ln:      ld a, [ram_nb]                  ; (bank 2 missing: none, drawn as usual)
            cp 3
            jr nc, .ram
            xor a
            ret
.ram:       ld a, [vw_kr]
            ld b, a
            ld a, 18
            sub b
            jr c, .no
            jr z, .no
            ld b, a
            ld a, [vw_kc]
            and a
            jr z, .no
            ld c, a
            xor a
.m:         add a, c
            cp 61
            jr nc, .no
            dec b
            jr nz, .m
            ld [vw_tmp + 2], a
            and a
            ret
.no:        xor a
            ret
; carry: the other side put back from the cache (vw_cur marked)
vw_lget:    xor a
            ldh [vw_lok], a
            ld a, [vw_kc]
            and a
            ret z
            ld a, [vw_kr]                   ; (an item on a row above: drawn)
            and a
            jr z, .r0
            ld b, a
.ra:        ld a, b
            dec a
            push bc
            call vw_rbit
            pop bc
            jr c, .nc
            dec b
            jr nz, .ra
.r0:        call vw_ln
            ret z
            ld a, 1
            ld [vw_tmp + 3], a
            ld a, 3                         ; the other side's check
            call vw_ksig
            ld a, e
            ldh [vw_lkey], a
            ld a, d
            ldh [vw_lkey + 1], a
            ld a, 1
            ldh [vw_lok], a
            call vw_lon
            ld hl, LC_BASE
            call .slot
            jr c, .hit
            ld hl, LC_BASE + $80
            call .slot
            jr c, .hit
            call vw_loff
.nc:        and a
            ret
.hit:       ld a, l                         ; (the slot used last)
            rlca
            and 1
            ldh [vw_lslot], a
            xor a
            ldh [vw_lok], a
            call vw_loff
            scf
            ret
.slot:      ld a, l
            ld [vw_tmp], a
            ld a, h
            ld [vw_tmp + 1], a
            ld a, [hl+]
            cp $A5
            jr nz, .sn
            ldh a, [vw_lkey]
            cp [hl]
            jr nz, .sn
            inc hl
            ldh a, [vw_lkey + 1]
            cp [hl]
            jr nz, .sn
            inc hl
            push hl
            call vw_lsum                    ; DE: the tiles' check now (carry: one taken or out of range)
            pop hl
            jr c, .sn
            ld a, [hl+]
            cp e
            jr nz, .sn
            ld a, [hl]
            cp d
            jr nz, .sn
            call vw_lmark                   ; the cells back
            call vw_lcells
            ld a, [vw_tmp]
            ld l, a
            ld a, [vw_tmp + 1]
            ld h, a
            scf
            ret
.sn:        ld a, [vw_tmp]
            ld l, a
            ld a, [vw_tmp + 1]
            ld h, a
            and a
            ret
; the slot at vw_tmp: its tiles' check -> DE; carry when a tile is out of the drawing's range or taken
vw_lsum:    ld de, $FFFF
            ld a, [vw_tmp + 2]
            ld b, a
            ld a, [vw_tmp]
            add a, 5
            ld l, a
            ld a, [vw_tmp + 1]
            adc a, 0
            ld h, a
.l:         ld a, [hl+]
            push hl
            push bc
            call .one
            pop bc
            pop hl
            ret c
            dec b
            jr nz, .l
            and a
            ret
.one:       cp T_PRIV
            jr nc, .x
            ld c, a
            ld hl, vw_hi
            cp [hl]
            ccf
            ret c
            ld hl, vw_lo
            cp [hl]
            ret c
            ld a, [vw_tmp + 3]              ; (vw_lget: none taken by the kept cells)
            and a
            jr z, .nt
            ld a, c
            push de
            ld hl, vw_cur
            call vb_bit
            pop de
            and [hl]
            scf
            ret nz
.nt:        ld a, c
            call .mix
            ld l, c
            ld h, 0
            add hl, hl
            ld bc, tsum
            add hl, bc
            ld a, [hl+]
            call .mix
            ld a, [hl]
.mix:       xor e
            ld e, a
            ld a, d
            rla
            rl e
            rl d
.x:         and a
            ret
; the slot's tiles marked used
vw_lmark:   ld a, [vw_tmp + 2]
            ld b, a
            ld a, [vw_tmp]
            add a, 5
            ld l, a
            ld a, [vw_tmp + 1]
            adc a, 0
            ld h, a
.l:         ld a, [hl+]
            cp T_PRIV
            jr nc, .n
            push hl
            push bc
            ld hl, vw_cur
            call vb_bit
            or [hl]
            ld [hl], a
            pop bc
            pop hl
.n:         dec b
            jr nz, .l
            ret
; the other side's cells from the slot at vw_tmp (columns 0 .. vw_kc - 1, rows vw_kr..17), then the
; kept cells their last tiles
vw_lcells:  ld a, [vw_tmp]
            add a, 5
            ld e, a
            ld a, [vw_tmp + 1]
            adc a, 0
            ld d, a                         ; DE: the tiles, DE + $3C the attributes
            ld a, [vw_kr]
            ld c, a
.r:         push bc
            ld b, 0
            call cell
            ld a, [vw_kc]
            ld b, a
.c:         ld a, [de]
            ld [hl], a
            push hl
            push de
            ld a, e
            add a, $3C
            ld e, a
            jr nc, .h
            inc d
.h:         ld a, h
            add a, high(SATTR_OFS)
            ld h, a
            ld a, [de]
            ld [hl], a
            pop de
            pop hl
            inc de
            inc hl
            dec b
            jr nz, .c
            pop bc
            inc c
            ld a, c
            cp 18
            jr nz, .r
            ret
; after a whole drawing with vw_lkey made: its other side into the slot not used last
vw_lput:    ldh a, [vw_lok]
            and a
            ret z
            ld a, [ram_nb]
            cp 3
            ret c
            xor a
            ldh [vw_lok], a
            ld a, [vw_kc]
            and a
            ret z
            call vw_ln
            ret z
            xor a
            ld [vw_tmp + 3], a
            ldh a, [vw_lslot]
            xor 1
            ldh [vw_lslot], a
            rrca
            and $80
            ld [vw_tmp], a
            ld e, a
            ld a, high(LC_BASE)
            ld [vw_tmp + 1], a
            ld d, a
            call vw_lon
            xor a
            ld [de], a                      ; (void while written)
            ld a, e
            add a, 5
            ld e, a
            ld a, [vw_kr]
            ld c, a
.r:         push bc
            ld b, 0
            call cell
            ld a, [vw_kc]
            ld b, a
.c:         ld a, [hl]
            ld [de], a
            push hl
            push de
            ld a, e
            add a, $3C
            ld e, a
            ld a, h
            add a, high(SATTR_OFS)
            ld h, a
            ld a, [hl]
            ld [de], a
            pop de
            pop hl
            inc de
            inc hl
            dec b
            jr nz, .c
            pop bc
            inc c
            ld a, c
            cp 18
            jr nz, .r
            call vw_lsum                    ; (a tile out of range: not kept)
            jr c, .x
            ld a, [vw_tmp]
            ld l, a
            ld a, [vw_tmp + 1]
            ld h, a
            ld a, $A5
            ld [hl+], a
            ldh a, [vw_lkey]
            ld [hl+], a
            ldh a, [vw_lkey + 1]
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld [hl], d
.x:         jp vw_loff

; ---- the kept cells (vw_kc, vw_kr: a whole drawing): each one's last tile, when one of the
; drawing's own, marked used before anything is drawn (no new picture goes into it). A last tile
; past the drawing's range (vw_hi: the battle's top window took that end): nothing kept
vw_kpre:    ld a, [vw_kc]
            and a
            ret z
            ld a, [vw_kr]                   ; (first: every kept tile in range, else none kept)
            ld c, a
.r:         call .row
.c:         call .old
            cp T_PRIV
            jr nc, .n
            ld e, a
            ld a, [vw_hi]
            dec a
            cp e
            jr c, .no
.n:         inc hl
            inc b
            ld a, b
            cp 20
            jr nz, .c
            inc c
            ld a, c
            cp 18
            jr nz, .r
            ld a, [vw_kr]                   ; (then each one's tile back in smap / sattr, marked used)
            ld c, a
.r2:        call .row
.c2:        call .old
            ld e, a
            ld a, [vw_hi]
            dec a
            cp e
            jr c, .n2
            ld a, [vw_lo]
            ld d, a
            ld a, e
            cp d
            jr c, .n2
            ld [hl], e
            push hl
            push bc
            ld a, e
            ld hl, vw_cur
            call vb_bit
            or [hl]
            ld [hl], a
            pop bc
            pop hl
            ld a, c
            ld [vw_lrow], a
            push hl
            ld a, [vw_id]
            inc a
            ld [vw_id], a
            ldh a, [is_cgb]
            and a
            jr z, .a2
            ld de, SATTR_OFS
            add hl, de
            ld d, h
            ld e, l
            ld a, h
            add a, $0D
            ld h, a
            di
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl]
            ld [de], a
            ld a, 1
            ldh [rSVBK], a
            ei
.a2:        pop hl
.n2:        inc hl
            inc b
            ld a, b
            cp 20
            jr nz, .c2
            inc c
            ld a, c
            cp 18
            jr nz, .r2
            ld a, 1
            ldh [vw_kdn], a
            ret
.row:       ld a, [vw_kc]                   ; B = vw_kc, HL = its cell on row C
            ld b, a
            jp cell
.old:       push hl                         ; A = the cell's last tile (smap_keep's copy)
            ld a, b
            cp 12
            ld de, 20
            jr c, .s
            ld de, SATTR_OFS + 8
.s:         add hl, de
            ld a, [hl]
            pop hl
            ret
.no:        xor a
            ld [vw_kc], a
            ld hl, vw_cur
            ld b, 28
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ret

macro VCRC                                  ; A into the CRC DE (BC changed)
            call vw_crc1
endm
vw_crc1:    xor d
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            inc b
            ld a, [bc]
            ld e, a
            ret

; ---- a check of what the kept region shows (vw_kc, vw_kr) -> DE. A = 0: the drawing's part there
; (the accents, the windows from column vw_kc, the items from its pixel, texts by their letters);
; 3: the same for the other side (columns, pixels before vw_kc); 1: the kept cells as smap_keep kept
; them (the last drawing's), 2: as smap holds them; each cell's tile with what the tile holds (tsum)
vw_ksd:     xor a
            jr vw_ksig
vw_ksk:     ld a, 1
            jr vw_ksig
vw_ksn:     ld a, 2
vw_ksig:    ld de, $FFFF
            cp 1
            jp z, .cl
            cp 2
            jp z, .cl
            ld [vw_tmp + 4], a              ; (0 the kept side, 3 the other)
            xor a                           ; (a window across the line: set by .wside)
            ld [vw_tmp + 3], a
            ld a, [vw_kc]
            VCRC
            ld a, [vw_tmp + 4]
            VCRC
            ld a, [acc_a]
            VCRC
            ld a, [acc_b]
            VCRC
            ld a, [vw_shd]
            VCRC
            ld a, [wl_n]
            and a
            jr z, .we
            ld hl, wl
.w:         push af
            ld a, [vw_kc]
            ld b, a
            call .wside
            jr nc, .wn
            ld a, [hl+]
            VCRC
            ld a, [hl+]
            VCRC
            ld a, [hl+]
            VCRC
            ld a, [hl-]
            VCRC
            dec hl
            dec hl
.wn:        inc hl
            inc hl
            inc hl
            inc hl
            pop af
            dec a
            jr nz, .w
.we:        ld a, [dl_n]
            and a
            ret z
            ld hl, dl
.it:        push af
            push hl
            ld a, [vw_kc]
            add a, a
            add a, a
            add a, a
            ld b, a
            inc hl
            ld a, [hl-]
            call .dside
            jr nc, .nx
            ld a, [hl]
            cp 1
            jr z, .tx
            ld a, 8                         ; (bars, portraits: their 8 bytes)
.f8:        push af
            ld a, [hl+]
            VCRC
            pop af
            dec a
            jr nz, .f8
            jr .nx
.tx:        ld a, [hl+]                     ; (texts: type, x, row, style, width, fill, letters)
            VCRC
            ld a, [hl+]
            VCRC
            ld a, [hl+]
            VCRC
            ld a, [hl+]
            VCRC
            inc hl
            inc hl
            ld a, [hl+]
            VCRC
            ld a, [hl-]
            VCRC
            dec hl
            ld a, [hl-]
            ld l, [hl]
            ld h, a
.tl:        ld a, [hl+]
            and a
            jr z, .nx
            VCRC
            jr .tl
.nx:        pop hl
            ld bc, 8
            add hl, bc
            pop af
            dec a
            jr nz, .it
            ret
; HL = a window (x, y, w, h): carry when on the side asked. The kept side also has every window that
; runs across the line (the message window: cells of the kept side drawn by it), and then all texts
; (a text from the left can run over the line: "The monsters strike first!" left on the kept cells)
.wside:     ld a, [vw_tmp + 4]
            cp 3
            ld a, [hl]
            jr z, .side
            cp b
            jr nc, .wy
            inc hl
            inc hl
            add a, [hl]
            dec hl
            dec hl
            cp b
            jr z, .wno
            jr c, .wno
            ld a, 1
            ld [vw_tmp + 3], a
.wy:        scf
            ret
.wno:       and a
            ret
.dside:     ld c, a
            ld a, [vw_tmp + 3]
            and a
            ld a, c
            jr z, .side
            scf
            ret
.side:      cp b                            ; A = x against B: carry when on the side asked
            jr c, .lo
            ld a, [vw_tmp + 4]              ; (x >= B: mode 0)
            cp 1
            ret
.lo:        ld a, [vw_tmp + 4]              ; (x < B: mode 3)
            cp 3
            ccf
            ret
.cl:        ld [vw_tmp + 4], a              ; (each byte: E xor it, DE rotated left)
            ld a, [vw_kr]
            ld c, a
.r:         push bc
            ld b, 0                         ; HL = smap + 32 row
            ld l, c
            ld h, b
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, smap
            add hl, bc
            ld a, [vw_kc]
            ld b, a
.c:         push hl
            ld a, [vw_tmp + 4]
            cp 2
            ld a, b
            jr z, .cu
            cp 12
            jr nc, .ch
            add a, 20
            jr .cu
.ch:        push de
            ld de, SATTR_OFS + 8
            add hl, de
            pop de
.cu:        add a, l
            ld l, a
            jr nc, .cg
            inc h
.cg:        ld a, [hl]
            ld c, a
            xor e
            ld e, a
            ld a, d
            rla
            rl e
            rl d
            ld a, c
            cp T_PRIV
            jr nc, .cn
            ld l, c
            ld h, 0
            add hl, hl
            push bc
            ld bc, tsum
            add hl, bc
            ld a, [hl+]
            xor e
            ld e, a
            ld a, d
            rla
            rl e
            rl d
            ld a, [hl]
            xor e
            ld e, a
            ld a, d
            rla
            rl e
            rl d
            pop bc
.cn:        pop hl
            inc b
            ld a, b
            cp 20
            jr nz, .c
            pop bc
            inc c
            ld a, c
            cp 18
            jr nz, .r
            ret
.b:         xor d                           ; (A into the CRC DE; BC changed)
            ld c, a
            ld b, high(UG_CRCH)
            ld a, [bc]
            xor e
            ld d, a
            ld b, high(UG_CRCL)
            ld a, [bc]
            ld e, a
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
            ld a, [ty_on]                   ; (typing: the cell's old tile free again; its map
            and a                           ;   row is sent right after this drawing)
            jr z, .nf
            push de
            ld a, [vw_old]
            ld e, a
            ld a, [vw_lo]
            dec a
            cp e
            jr nc, .nf0
            ld a, [vw_hi]
            dec a
            cp e
            jr c, .nf0
            ld hl, vw_cur
            ld a, e
            call vb_bit
            cpl
            and [hl]
            ld [hl], a
.nf0:       pop de
            ld a, [vw_tid]
            ld c, a
.nf:        pop hl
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
            pop hl
            ldh a, [ms_on]                  ; (the main menu: the tile kept in its snapshot)
            and a
            call nz, ms_tee
            ld a, [vw_tid]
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
            ld c, a
            call vw_ck3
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
            ld c, a
            call vw_ck3
            jr nz, .no
            ld a, [vw_tid]
            cp a
            ret
.no:        ld a, 1
            and a
            ret
; C = a tile id -> Z when its second check is vw_ck (DE kept)
vw_ck3:     ld hl, tsum3
            ld a, l
            add a, c
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [vw_ck]
            cp [hl]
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

; B = column, C = row -> vw_old: the cell's tile in the last drawing; without scr_new (vw_kept 0) the
; cell still holds it
vw_oldk:    ld a, [vw_kept]
            and a
            jr nz, vw_old_at
            call cell
            ld a, [hl]
            ld [vw_old], a
            ret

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
vw_crc:     push hl                         ; (the second check: each byte added to the sum rotated)
            xor a
            ld b, 16
.ck:        rlca
            add a, [hl]
            inc hl
            dec b
            jr nz, .ck
            ld [vw_ck], a
            pop hl
            ld de, $FFFF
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

; tile A from HL (16 bytes), DE = their check and vw_ck the second (vw_take's vw_crc: it was
; worked out a second time here, a third of a menu's drawing): sent to VRAM unless tsum says the
; tile holds them already
vw_tile:    push af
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
            push af
            push hl
            ld c, a
            call vw_ck3
            pop hl
            jr nz, .s3
            pop af
            ret
.s3:        pop af
            push af
            push hl
            jr .st3
.send:      ld [hl], e
            inc hl
            ld [hl], d
.st3:       pop hl
            pop af
            push af
            push hl
            ld c, a
            call vw_ck3
            ld a, [vw_ck]
            ld [hl], a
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
            cp 2                            ; (the Color's letter shadow: not for unseen ink)
            ld a, 0
            jr z, .sh
            ldh a, [is_cgb]
.sh:        ld [vw_shd], a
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
            bit 6, b                        ; centred (S_CTR): x = the middle - width / 2
            jr z, .nc
            push hl
            push bc
            call vw_width
            srl a
            ld b, a
            ld a, [vw_x]
            sub b
            ld [vw_x], a
            pop bc
            pop hl
.nc:        bit 3, b
            jr z, .go
            push hl                         ; right-aligned: x = right edge - (width - 1)
            call vw_width
            pop hl
            ld b, a
            ld a, [vw_x]
            sub b
            inc a
            ld [vw_x], a
.go:        ld a, [vw_lim]                  ; (typewriter text: the letters allowed so far)
            and a
            jr z, .gc
            ld a, [vw_left]
            and a
            ret z
            dec a
            ld [vw_left], a
.gc:        ld a, [vw_clip]                 ; (cut by a window over it)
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
            ld a, [vw_shd]                  ; (the Color: the shadow first, 1 px right and down
            and a                           ;   in colour 0, FF1's letter shadow; the ink over it)
            jr z, .ink
            push hl
            ld a, [vw_col]
            push af
            xor a
            ld [vw_col], a
            ld a, [vw_x]
            inc a
            ld [vw_x], a
            ld c, 1
            ld b, 7                         ; (rows 0-6 at pixel rows 1-7)
            call vw_gfast
            ld a, [vw_x]
            dec a
            ld [vw_x], a
            pop af
            ld [vw_col], a
            pop hl
.ink:       ld c, 0                         ; rows 0-7
            ld b, 8
            call vw_gfast
            ld a, [vw_tmp]
            inc a
            ld hl, vw_x
            add a, [hl]
            ld [hl], a
            ret

; vw_mx: Z when the cells the pen's letter touches (its cell, the next when shifted) hold no ink or
; ink of this text's kind (vw_cls): vw_mix would change nothing there. HL, DE, BC kept
vw_gsafe:   push hl
            push de
            ld a, [vw_x]
            ld d, a
            srl a
            srl a
            srl a
            cp 20
            jr nc, .ok
            ld e, a
            call .cell
            jr nz, .x
            ld a, d
            and 7
            jr z, .ok
            ld a, e
            inc a
            cp 20
            jr nc, .ok
            ld e, a
            call .cell
            jr .x
.ok:        xor a
.x:         pop de
            pop hl
            ret
.cell:      ld a, e
            add a, low(ink)
            ld l, a
            ld a, high(ink)
            adc a, 0
            ld h, a
            ld a, [hl]
            and a
            ret z
            ld a, l
            add a, 20
            ld l, a
            jr nc, .c1
            inc h
.c1:        ld a, [vw_cls]
            cp [hl]
            ret

; vw_gfast row by row (vw_plot: each row through vw_set)
vw_gslow:   ld a, [hl+]
            push hl
            push bc
            ld b, a
            call vw_plot
            pop bc
            pop hl
            inc c
            dec b
            jr nz, vw_gslow
            ret

; ---- B rows of a letter from HL drawn at the pen from pixel row C (+ vw_yo), colour vw_col: as
; vw_plot row by row, the cell, shift and buffer place worked out once (the menus' drawing took 32
; frames for a full Equip screen, two thirds of it in vw_plot / vw_set; owner: instant)
vw_gfast:   ld a, [vw_mx]                   ; (white and accent ink sharing cells: row by row
            and a                           ;   through vw_set, only where a cell the letter
            jr z, .fast                     ;   touches holds ink of the other kind; a battle's
            call vw_gsafe                   ;   window texts took 9 frames when every letter
            jr nz, vw_gslow                 ;   went row by row)
.fast:
            ld a, [vw_yo]
            add a, c
            cp 8
            jr c, .in
            bit 7, a                        ; (above the tile row: the first rows skipped)
            ret z
            cpl
            inc a                           ; A = rows above
            ld e, a
            ld a, b
            sub e
            ret c
            ret z
            ld b, a
            ld d, 0
            add hl, de
            xor a
.in:        ld c, a                         ; C = first pixel row
            ld a, 8
            sub c
            cp b
            jr nc, .n
            ld b, a
.n:         ld a, b
            ld [vw_gn], a
            ld d, h                         ; DE = the letter's rows
            ld e, l
            ld a, [vw_x]
            ld l, a
            and 7
            push af
            add a, high(UG_ROR)
            ld [vw_gsh], a                  ; (the rotation table's page)
            pop af
            ld b, $FF                       ; B = the left cell's bits: $FF >> shift
            jr z, .m0
.m:         srl b
            dec a
            jr nz, .m
.m0:        ld a, l
            srl a
            srl a
            srl a
            cp 20
            ret nc
            ld [vw_gc], a
            ld l, a                         ; rowbuf + 16 cell + 2 row
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, c
            add a, a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, low(rowbuf)
            add a, l
            ld [vw_gp], a
            ld a, high(rowbuf)
            adc a, h
            ld [vw_gp + 1], a
            xor a
            ld [vw_gal], a
.r:         ld a, [de]                      ; each row: rotated by the shift (one table look),
            inc de                          ;   its left part (B) to the cell, the rest to the next
            and a
            jr z, .nx
            ld l, a
            ld a, [vw_gsh]
            ld h, a
            ld c, [hl]
            ld a, [vw_gal]
            or c
            ld [vw_gal], a
            ld hl, vw_gp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, c
            and b
            call nz, .ap
            ld a, b
            cpl
            and c
            jr z, .nx
            ld c, a
            ld a, [vw_gc]
            cp 19
            jr nc, .nx
            ld a, l
            add a, 16
            ld l, a
            jr nc, .h2
            inc h
.h2:        ld a, c
            call .ap
.nx:        ld hl, vw_gp                    ; (the next pixel row)
            ld a, [hl]
            add a, 2
            ld [hl+], a
            jr nc, .nc
            inc [hl]
.nc:        ld hl, vw_gn
            dec [hl]
            jr nz, .r
            ld a, [vw_gc]                   ; the cells inked
            ld e, a
            ld d, 0
            ld hl, ink
            add hl, de
            ld a, [vw_cls]
            ld d, a
            ld a, [vw_gal]
            and b
            jr z, .k1
            ld [hl], 1
            push hl
            ld a, l
            add a, 20
            ld l, a
            jr nc, .h3
            inc h
.h3:        ld [hl], d
            pop hl
.k1:        ld a, b
            cpl
            ld e, a
            ld a, [vw_gal]
            and e
            ret z
            ld a, [vw_gc]
            cp 19
            ret nc
            inc hl
            ld [hl], 1
            ld a, l
            add a, 20
            ld l, a
            jr nc, .h4
            inc h
.h4:        ld [hl], d
            ret
; mask A into the pixel row at HL (low, high plane) in colour vw_col; HL kept
.ap:        push de
            ld e, a
            ld a, [vw_col]
            ld d, a
            ld a, e
            bit 0, d
            jr z, .l0
            or [hl]
            jr .l1
.l0:        cpl
            and [hl]
.l1:        ld [hl+], a
            ld a, e
            bit 1, d
            jr z, .h0
            or [hl]
            jr .h1
.h0:        cpl
            and [hl]
.h1:        ld [hl-], a
            pop de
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
            ld a, [vw_yo]                   ; (S_HALF: the pixel row moved; rows off this tile row
            add a, c                        ;   drawn on the other)
            cp 8
            ret nc
            ld c, a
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
            ld a, [vw_mx]
            and a
            jr nz, vw_mix
            ld [hl], 1
            ld bc, 20
            add hl, bc
            ld a, [vw_cls]
            ld [hl], a
            pop bc
vw_put:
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

; the Color, the party's accents (vw_mx): a cell holding white and accent ink (the main menu's lines are
; half a row down: a low HP's digits share cells with the name above and the MP below; owner,
; 2026-12-04, the colour covered part of the numbers) keeps the accent palette, its white (and grey) as
; the accent's colour 1, white (gfx.py ACC_SETS 'pink'). HL = ink[cell], D = cell, C = row, B = mask,
; BC pushed
vw_mix:     ld a, [hl]
            ld [hl], 1
            ld bc, 20
            add hl, bc
            and a
            ld a, [vw_cls]
            jr z, .new                      ; (the cell's first ink)
            cp [hl]
            jr z, .new
            and a
            jr z, .keep                     ; white ink into an accent cell
            ld [hl], a                      ; accent ink into a white cell: its pixels made accent
            ld l, d                         ;   colour 1 (colour 3 and 1 -> 1: the high plane
            ld h, 0                         ;   cleared where the low is set)
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, rowbuf
            add hl, bc
            ld b, 8
.cv:        ld a, [hl+]
            cpl
            and [hl]
            ld [hl+], a
            dec b
            jr nz, .cv
            pop bc
            jp vw_put
.new:       ld [hl], a
            pop bc
            jp vw_put
.keep:      ld a, [vw_col]                  ; (colours 1 and 3 as 1; 0 and 2 kept)
            and 1
            jr z, .kp
            ld a, [vw_col]
            push af
            ld a, 1
            ld [vw_col], a
            pop af
            pop bc
            push af
            call vw_put
            pop af
            ld [vw_col], a
            ret
.kp:        pop bc
            jp vw_put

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
            ld a, [hl]                      ; portrait id (bit 7: dead, bit 6: stone; status.s)
            ld [vw_tmp + 1], a
            and $C0
            ld a, 1                         ; (dead / stone: FF2's grey portrait palette, slot 1)
            jr nz, .pg
            ld a, [vw_tmp + 1]
            ld e, a
            ld d, 0
            ld hl, UG_PPAL
            add hl, de
            ld a, [hl]
            ld e, a
            ld hl, port_slot
            add hl, de
            ld a, [hl]
.pg:        ld [vw_tmp + 2], a              ; its Color palette
            ld a, [vw_tmp + 1]              ; source: UG_PORT + 192 id
            and $0F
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
            call vw_ptake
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
; vw_take for a portrait's tile at HL: a dead member's darkened (slots: brightest -> middle, middle ->
; darkest; the window's kept), a stone one's washed on the plain Game Boy (darkest -> middle; the Color
; shows it in grey), made in 16 bytes on the stack (no RAM free here)
vw_ptake:   ld a, [vw_tmp + 1]
            and $C0
            jp z, vw_take
            ld d, h
            ld e, l
            add sp, -16
            ld hl, sp + 0
            ld a, 8
            ldh [tmp], a
.r:         ld a, [de]
            ld b, a                         ; plane 0
            inc de
            ld a, [de]
            ld c, a                         ; plane 1
            inc de
            ld a, [vw_tmp + 1]
            bit 7, a
            jr z, .st
            ld a, c
            and b
            ld [hl+], a
            ld a, b
            cpl
            and c
            ld [hl+], a
            jr .nx
.st:        ldh a, [is_cgb]
            and a
            jr nz, .sc
            ld a, c
            cpl
            or b
            ld b, a
.sc:        ld a, b
            ld [hl+], a
            ld a, c
            ld [hl+], a
.nx:        ldh a, [tmp]
            dec a
            ldh [tmp], a
            jr nz, .r
            ld hl, sp + 0
            call vw_take
            ld b, a
            sbc a, a                        ; (its carry kept across the stack's release)
            ld c, a
            add sp, 16
            ld a, c
            rlca
            ld a, b
            ret

; ---- typewriter text (FF1's rule): the field's dialogue page built with vw_lim = 1 and shown; its
; letters drawn a few at a time at ty_rate letters a second (A held: twice as fast), the window's
; rows drawn again each step and the rows that gained letters sent; a soft click every 2nd letter
vw_typing:  xor a
            ld [ty_acc], a
            inc a
            ld [ty_on], a
            ld [ty_lim], a                  ; (the first letter: drawn with the page)
            ld a, 18                        ; the page's letters
            call ty_cnt
            ld [ty_tot], a
            ld a, 11                        ; (the window's first row, DLG_ROW)
            ld [ty_row], a
            ld a, [frames]
            ld [ty_last], a
.l:         call wait_frame
            ld a, [frames]                  ; (the frames since the last step: a step can take
            ld hl, ty_last                  ;   more than one on the plain Game Boy)
            ld c, [hl]
            ld [hl], a
            sub c
            jr z, .l                        ; (no frame gone by)
            cp 4
            jr c, .fr
            ld a, 4
.fr:        ld e, a
            ld a, [ty_rate]
            ld b, a
            ld a, [pad]
            rrca
            jr nc, .n2
            sla b
.n2:        ld c, 0                         ; (C letters: 60ths added frame by frame)
            ld a, [ty_acc]
.m:         add a, b
.cn:        cp 60
            jr c, .cd
            sub 60
            inc c
            jr .cn
.cd:        dec e
            jr nz, .m
            ld [ty_acc], a
            ld a, c
            and a
            jr z, .l
            ld a, [ty_lim]                  ; the letters typed so far
            ld b, a
            add a, c
            jr c, .all
            ld [ty_lim], a
            xor b                           ; (every 2nd letter: a click)
            and $FE
            call nz, ty_click
            ld a, [ty_tot]
            ld b, a
            ld a, [ty_lim]
            cp b
            jr nc, .all
            ld a, [ty_row]                  ; the rows from the last step's to the one it reaches
            ld [vw_r0], a
            ld [ty_r1], a
.rr:        ld a, [ty_r1]
            inc a
            call ty_cnt
            ld b, a
            ld a, [ty_lim]
            cp b
            jr c, .re
            jr z, .re
            ld a, [ty_r1]
            cp 17
            jr nc, .re
            inc a
            ld [ty_r1], a
            jr .rr
.re:        ld a, [vw_r0]                   ; letters on those rows: typed - the rows above
            call ty_cnt
            ld b, a
            ld a, [ty_lim]
            sub b
            jr nz, .lm
            inc a
.lm:        ld [vw_lim], a
            ld a, [ty_r1]
            ld [ty_row], a
            inc a
            ld [vw_r1], a
            call .draw
            jr .l
.all:       ld a, [ty_row]                  ; the rest at once
            ld [vw_r0], a
            ld a, 18
            ld [vw_r1], a
            ld a, 17
            ld [ty_r1], a
            xor a
            ld [vw_lim], a
            call .draw
            xor a
            ld [ty_on], a
            ld [vw_r0], a
            ret
.draw:      call ty_snap                    ; (the cells as they are: the tiles kept where unchanged)
            ld a, [vw_r0]                   ; (the first row kept: vw_render clears vw_r0)
            push af
            call vw_render
            pop af
            ld b, a
.r:         push bc
            ld a, b
            call ty_mrow
            pop bc
            ld a, [ty_r1]
            cp b
            ret z
            ret c
            inc b
            jr .r

; A = a row -> A = the letters of the display list's texts on the rows above it (at most 255)
ty_cnt:     ld c, a
            ld e, 0
            ld a, [dl_n]
            and a
            jr z, .x
            ld b, a
            ld hl, dl
.i:         ld a, [hl]
            dec a
            jr nz, .n
            push hl
            inc hl
            inc hl
            ld a, [hl+]                     ; row
            cp c
            jr nc, .p
            inc hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.s:         ld a, [hl+]
            and a
            jr z, .p
            inc e
            jr nz, .s
            dec e
.p:         pop hl
.n:         ld a, l
            add a, 8
            ld l, a
            jr nc, .c
            inc h
.c:         dec b
            jr nz, .i
.x:         ld a, e
            ret

; screen row A (11-17) of smap / sattr to the window layer's map ($9C00 + 32 (A - 11)); the Color:
; palette 4, or 5 for the accent
ty_mrow:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            ld de, smap
            add hl, de
            push hl
            pop bc
            pop hl
            ld de, $9C00 - 32 * 11
            add hl, de
            ld d, h
            ld e, l
            ld h, b
            ld l, c
            push hl
            push de
            ld bc, 20
            call vram_copy
            pop de
            pop hl
            ldh a, [is_cgb]
            and a
            ret z
            ld bc, sattr - smap
            add hl, bc
            ld b, 20
            ld c, 0
.a:         ld a, [hl+]
            bit 4, a
            ld a, 4
            jr z, .a4
            inc a
.a4:        push af
            ld a, 1
            ldh [rVBK], a
            di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            pop af
            ld [de], a
            ei
            xor a
            ldh [rVBK], a
            inc de
            dec b
            jr nz, .a
            ret

; the window's cells kept as the last drawing's (as smap_keep keeps them, without clearing): columns
; 0-11 into smap's columns 20-31, 12-19 into sattr's 20-27
ty_snap:    ld hl, smap + 32 * 11
            ld c, 7
            jp smap_snap

; a soft click on the noise channel (free in the field: FF2's songs leave it alone)
ty_click:   ld a, $3C
            ldh [$FF20], a                  ; NR41: a short length
            ld a, $21
            ldh [$FF21], a                  ; NR42: soft, fading
            ld a, $01
            ldh [$FF22], a                  ; NR43: a high hiss
            ld a, $C0
            ldh [$FF23], a                  ; NR44: start, stopped by the length
            ret



