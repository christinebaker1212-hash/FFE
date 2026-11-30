; ---- the menus' text lines (bank CODE14, beside ul.s): ui.s u_text0 lists a line's glyphs (UT_L),
; ut_emit ORs them into U_LINE from the pre-shifted table (ui.py ps_data, UT_PS at $5000: glyph g, pen
; offset s -> 16 bytes, the rows' left bytes then their right bytes) and turns the line's cells into
; pool tiles (ink 3; the shadow down-right 0; else the fill 2) and canvas cells. U_LINE is left clear
; for the next line (the cells used are cleared as they are sent), so u_text0 has nothing to clear.
; (Owner: menu loads too slow; the old way shifted every glyph row bit by bit and cleared the whole
; 160-byte line each time: about 8 frames of a Config page change.)

; the glyphs listed (ut_n) -> U_LINE (WRAM 2 selected); ut_n = 0
ut_blit:    ld a, [ut_n]
            and a
            ret z
            ld b, a
            xor a
            ld [ut_n], a
            ld hl, UT_L
.g:         ld a, [hl+]                     ; C = the glyph
            ld c, a
            ld a, [hl+]                     ; A = its pen
            push hl
            push bc
            ld b, a
            and $F8                         ; DE = U_LINE + its cell
            ld e, a
            ld d, high(U_LINE)
            ld a, c                         ; HL = UT_PS + 128 g + 16 (pen & 7)
            rrca
            and $80
            ld l, a
            ld a, b
            and 7
            swap a
            or l
            ld l, a
            ld a, c
            srl a
            add a, high(UT_PS)
            ld h, a
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            ld a, [de]
            or [hl]
            ld [de], a
            inc l
            inc e
            pop bc
            pop hl
            dec b
            jr nz, .g
            ret

; the line's glyphs drawn, then its u_nc cells -> pool tiles and the canvas (icon cells: their icon)
ut_emit:    call ut_blit
            xor a
            ld [u_ce], a
.c:         ld a, [u_ce]                    ; an icon cell?
            ld b, a
            ld a, [u_nic]
            and a
            jr z, .tx
            ld c, a
            ld hl, u_ics
.ic:        ld a, [hl+]
            cp b
            jp z, .icon
            inc hl
            dec c
            jr nz, .ic
.tx:        ld a, [u_pool]                  ; a pool tile
            cp U_NPOOL
            jp nc, .nx
            ld [u_t], a
            inc a
            ld [u_pool], a
            ld a, [u_ce]                    ; HL = the cell's rows (U_LINE + 8 k), DE = u_tb
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(U_LINE)
            ld de, u_tb
            ld a, [hl]                      ; row 0: no shadow
            ld [de], a
            inc e
            ld a, $FF
            ld [de], a
            inc e
            ld a, l
            and a
            jr z, .k0
            sub 8                           ; BC = the left cell's rows: its right column's ink
            ld c, a                         ;   shades this cell's first column
            ld b, h
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            ld a, [bc]                      ; (carry: the left cell's last pixel, the row above)
            rra
            inc c
            ld a, [hl+]                     ; the shadow: the row above one pixel right
            rra
            cpl
            or [hl]                         ; plane 1: ink, or not shadow
            inc e
            ld [de], a
            dec e
            ld a, [hl]                      ; plane 0: ink
            ld [de], a
            inc e
            inc e
            jr .cp
.k0:
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
            ld a, [hl+]
            srl a
            cpl
            or [hl]
            inc e
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
            inc e
.cp:        ld a, [u_t]                     ; -> WRAM 7: U_BUF + 16 t
            swap a
            ld e, a
            and $0F
            add a, high(U_BUF)
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ld hl, u_tb
            ld a, 7
            ldh [rSVBK], a
            push de                         ; (the same pixels as the slot holds: nothing to send -
            ld b, 16                        ;   a screen drawing its words again costs no upload)
.cq:        ld a, [de]
            cp [hl]
            jr nz, .df
            inc e
            inc l
            dec b
            jr nz, .cq
            pop de
            jr .same
.df:        pop de
            ld hl, u_tb
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            call ut_dirty                   ; (marked once its pixels are in)
.same:
            ld a, 2
            ldh [rSVBK], a
            ld a, [u_pal]
            or 8
            ld b, a
            ld a, [u_t]
            add a, U_T0
            jr .put
.icon:      ld a, [hl]                      ; the icon's tile, palette UP_WHITE (FF3's colours)
            ld b, UP_WHITE | 8
.put:       ld c, a                         ; the canvas cell (u_bx + k, u_by): tile C, attribute B
            ld a, [u_by]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [u_bx]
            ld e, a
            ld a, [u_ce]
            add a, e
            add a, l
            ld l, a
            ld a, h
            adc a, high(MC_MAP)
            ld h, a
            ld [hl], c
            ld a, h
            add a, high(MC_ATTR - MC_MAP)
            ld h, a
            ld [hl], b
.nx:        ld a, [u_ce]                    ; the cell's rows cleared (U_LINE clear for the next line)
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(U_LINE)
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld hl, u_ce
            inc [hl]
            ld a, [u_nc]
            cp [hl]
            jp nz, .c
            ret

; pool tile u_t into the dirty range and its bit (as ui.s u_dirty)
ut_dirty:   ld a, [u_t]
            call ul_dbm
            ld a, [u_dlo]
            ld b, a
            ld a, [u_dhi]
            cp b
            jr nz, .x
            ld a, [u_t]                     ; (empty: starts here)
            ld [u_dlo], a
            inc a
            ld [u_dhi], a
            ret
.x:         ld a, [u_t]
            cp b
            jr nc, .h
            ld [u_dlo], a
.h:         ld a, [u_t]
            inc a
            ld b, a
            ld a, [u_dhi]
            cp b
            ret nc
            ld a, b
            ld [u_dhi], a
            ret

section wram, $C637                         ; (free: after uflush.s's, before EV_TRIG $C640)
ut_n:       ds 1
