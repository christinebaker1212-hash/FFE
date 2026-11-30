; FF2 native engine: the windows' gradient on the Color (bank 1). Our own code, FF1's look (Config:
; Gradient): each window's inside colour from the window colour at its top to a third of it at its
; bottom, starting 3 lines into its top row. Each window gets a palette of its own (0, 3-7: copies of
; the window palette), so windows side by side with other tops each keep their own ramp; the
; portraits' palette 2 follows the first window. gr_build (from scr_show) recolours the windows'
; cells and makes the line list core.s's STAT handler plays: line 0's colours, then per line that
; changes (LYC line, count, (BCPS, low, high) x count), $FF at the end. At most GR_WMAX writes a line
; (the H-Blank's room): more wait for the next line.

GR_BUF_A   = $D9            ; two lists (pages): the shown screen's and the next
GR_BUF_B   = $DC
GR_END     = $2F0           ; (a list's room)
GR_WMAX    = 4

section wram, $D7A0
gr_ramp:    ds 64           ; 32 colours (RGB555), the window colour down to a third
gp_cur:     ds 8            ; each palette's colour (ramp index) at the current line (one page)
gr_ln:      ds 1            ; the line being worked out
gr_cnt:     ds 2            ; where the entry's count goes
gr_nw:      ds 1            ; writes in the entry
gr_wk:      ds 1            ; windows left to look at
gr_tmp:     ds 3
gr_p:       ds 1
gr_pg:      ds 1            ; the list being made (its page)
section wram, $C540
gr_sga:     ds 64           ; the layout each list was made for (windows and colour): list A,
gr_sgb:     ds 64           ;   list B,
section wram, $C5C0
gr_sg:      ds 52           ;   the screen being shown next
gr_rrgb:    ds 4            ; the ramp's colour (byte 3: $A5 when made)
section wram, $D900
gr_lista:   ds $300         ; the two line lists (pages GR_BUF_A, GR_BUF_B)
gr_listb:   ds $300
section wram, $C240
gw_s:       ds 8 * WL_MAX   ; each window: first line, end line, lines, ramp index, step error,
                            ;   palette (8 bytes each, one page)

section bank 1, $7C00
gr_pals:    db 0, 3, 4, 5, 6, 7, 0, 3, 4, 5, 6, 7

gr_build:   xor a
            ld [gr_next], a
            ldh a, [is_cgb]
            and a
            ret z
            ld a, [CF_FLAGS]
            bit 1, a
            ret nz
            ld a, [wl_n]
            and a
            ret z
            call gr_cells
            call gr_mksig                   ; a layout already listed: that list again (the
            ld a, [gr_cur]                  ;   same screen redrawn: a page, a member, a value)
            and a
            jr z, .nc
            call gr_sigp
            call gr_sigeq
            jr nz, .nc
            ld a, [gr_cur]
            ld [gr_next], a
            ret
.nc:        ld a, [gr_cur]                  ; the list not shown
            cp GR_BUF_A
            ld a, GR_BUF_A
            jr nz, .b
            ld a, GR_BUF_B
.b:         ld [gr_pg], a
            call gr_sigp
            call gr_sigeq
            jr nz, .mk
            ld a, [gr_pg]
            ld [gr_next], a
            ret
.mk:        ld a, [gr_pg]                  ; (its layout noted, then made)
            call gr_sigp
            ld d, h
            ld e, l
            ld hl, gr_sg
            ld b, 52
.cp:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cp
            call gr_mkramp
            call gr_wins
            ld a, [gr_pg]
            ld d, a                         ; DE: the list
            ld e, 0
            ld a, 7                         ; line 0: every window palette and 2 at ramp[0]
            ld [de], a
            inc de
            ld hl, gr_pl0
            ld b, 0
            ld c, 7
.l0:        ld a, [hl+]
            call gr_wr
            dec c
            jr nz, .l0
            xor a                           ; (all palettes at index 0)
            ld hl, gp_cur
            ld b, 8
.c0:        ld [hl+], a
            dec b
            jr nz, .c0
            ld a, 1
            ld [gr_ln], a
.line:      ld a, [gr_ln]                   ; entry for line L: LYC = L - 1, count
            dec a
            ld [de], a
            inc de
            ld a, e
            ld [gr_cnt], a
            ld a, d
            ld [gr_cnt + 1], a
            inc de
            xor a
            ld [gr_nw], a
            ld a, [wl_n]
            ld [gr_wk], a
            ld hl, gw_s
.win:       ld a, [gr_ln]
            cp [hl]                         ; L < first line: not yet
            jr c, .nx
            jr z, .at                       ; L = first line: index 0
            inc hl
            cp [hl]                         ; L >= end: done
            jr nc, .nx1
            inc hl
            ld b, [hl]                      ; lines
            inc hl
            inc hl
            ld a, [hl]                      ; error += 32; each lines' worth: index + 1
            add a, 32
.st:        cp b
            jr c, .sd
            sub b
            dec hl
            inc [hl]
            inc hl
            jr .st
.sd:        ld [hl], a
            dec hl
            dec hl
            dec hl
            dec hl
.at:        push hl
            inc hl
            inc hl
            inc hl
            ld b, [hl]                      ; B = index
            inc hl
            inc hl
            ld a, [hl]                      ; palette
            ld [gr_p], a
            add a, low(gp_cur)
            ld l, a
            ld h, high(gp_cur)
            ld a, [hl]
            cp b
            jr z, .nx0                      ; (no change)
            ld a, [gr_nw]
            cp GR_WMAX - 1                  ; (room: the window, and palette 2 with window 0)
            jr nc, .nx0
            ld [hl], b
            ld a, [gr_p]
            call gr_wr
            call .cnt
            ld a, [wl_n]                    ; the first window: the portraits' palette with it
            ld c, a
            ld a, [gr_wk]
            cp c
            jr nz, .nx0
            ld a, 2
            call gr_wr
            call .cnt
.nx0:       pop hl
            jr .nx
.nx1:       dec hl
.nx:        ld a, l
            add a, 8
            ld l, a
            ld a, [gr_wk]
            dec a
            ld [gr_wk], a
            jr nz, .win
            ld a, [gr_nw]                   ; an entry with no writes: taken back
            and a
            jr nz, .keep
            dec de
            dec de
            jr .nl
.keep:      ld hl, gr_cnt
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [gr_nw]
            ld [hl], a
.nl:        ld a, [gr_pg]                  ; (room left)
            add a, high(GR_END)
            cp d
            jr c, .end
            jr nz, .ok
            ld a, e
            cp low(GR_END)
            jr nc, .end
.ok:        ld a, [gr_ln]
            inc a
            ld [gr_ln], a
            cp 144
            jp nz, .line
.end:       ld a, $FF
            ld [de], a
            ld a, [gr_pg]
            ld [gr_next], a
            ret
.cnt:       ld a, [gr_nw]
            inc a
            ld [gr_nw], a
            ret

gr_pl0:     db 0, 2, 3, 4, 5, 6, 7

; gr_sg: the windows (count, x y w h each) and the window colour
gr_mksig:   ld de, gr_sg
            ld hl, wl_n
            ld a, [hl+]
            ld [de], a
            inc de
            add a, a
            add a, a
            ld b, a
.w:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .w
            push de
            call cf_rgb
            pop hl
            ld [hl+], a
            ld [hl], d
            inc hl
            ld [hl], e
            ret
; A = list page -> HL = its layout note
gr_sigp:    cp GR_BUF_A
            ld hl, gr_sga
            ret z
            ld hl, gr_sgb
            ret
; Z when the note at HL equals gr_sg (the length gr_sg says)
gr_sigeq:   ld de, gr_sg
            ld a, [de]
            add a, a
            add a, a
            add a, 4
            ld b, a
.l:         ld a, [de]
            cp [hl]
            ret nz
            inc de
            inc hl
            dec b
            jr nz, .l
            ret

; palette A's colour 2 at ramp index B -> (BCPS, low, high) at DE (keeps B, C, HL)
gr_wr:      push hl
            add a, a
            add a, a
            add a, a
            add a, 4
            or $80                          ; BCPS: palette A, colour 2
            ld [de], a
            inc de
            ld a, b
            add a, a
            add a, low(gr_ramp)
            ld l, a
            ld a, high(gr_ramp)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            pop hl
            ret

; the ramp: (r, g, b) -> (r, g, b) / 3 in 32 steps (each component down by (c - c / 3) / 31 a step)
gr_mkramp:  call cf_rgb
            ld hl, gr_rrgb                  ; (the same colour as last time: kept)
            cp [hl]
            jr nz, .new
            inc hl
            ld a, d
            cp [hl]
            jr nz, .new0
            inc hl
            ld a, e
            cp [hl]
            jr nz, .new0
            inc hl
            ld a, [hl]
            cp $A5
            ret z
.new0:      call cf_rgb
.new:       ld hl, gr_rrgb
            ld [hl+], a
            ld [hl], d
            inc hl
            ld [hl], e
            inc hl
            ld [hl], $A5
            ld [gr_tmp + 2], a
            ld a, d
            ld [gr_tmp], a
            ld a, e
            ld [gr_tmp + 1], a
            ld hl, gr_ramp                  ; (built as three passes: r, g, b)
            ld b, 32
            xor a
.z:         ld [hl+], a
            ld [hl+], a
            dec b
            jr nz, .z
            ld c, 0
.comp:      ld hl, gr_tmp
            ld a, l
            add a, c
            ld l, a
            ld a, [hl]
            ld [gr_wk], a                   ; v
            ld b, a                         ; d = c - c / 3
            ld d, 0
.dv:        sub 3
            jr c, .dd
            inc d
            jr .dv
.dd:        ld a, b
            sub d
            ld [gr_nw], a                   ; (d)
            xor a
            ld [gr_ln], a                   ; err
            ld hl, gr_ramp
            ld b, 32
.k:         ld a, [gr_wk]                   ; v into the colour: r bits 0-4, g 5-9, b 10-14
            ld e, a
            ld d, 0
            ld a, c
            and a
            jr z, .add
            push bc
            ld b, 5
            cp 1
            jr z, .sh
            ld b, 10
.sh:        sla e
            rl d
            dec b
            jr nz, .sh
            pop bc
.add:       ld a, [hl]
            or e
            ld [hl+], a
            ld a, [hl]
            or d
            ld [hl+], a
            ld a, [gr_nw]                   ; err += d; while err >= 31: err -= 31, v -= 1
            ld e, a
            ld a, [gr_ln]
            add a, e
.e:         cp 31
            jr c, .es
            sub 31
            push af
            ld a, [gr_wk]
            dec a
            ld [gr_wk], a
            pop af
            jr .e
.es:        ld [gr_ln], a
            dec b
            jr nz, .k
            inc c
            ld a, c
            cp 3
            jr nz, .comp
            ret

; each window's cells (not the outside, not the portraits) in its own palette, drawing order
gr_cells:   xor a
            ld [gr_wk], a
.w:         ld a, [gr_wk]
            ld e, a
            ld d, 0
            ld hl, gr_pals
            add hl, de
            ld a, [hl]
            ld [gr_tmp + 2], a
            and a                           ; (palette 0: its cells are drawn so)
            jr z, .nw
            ld a, e
            add a, a
            add a, a
            ld e, a
            ld hl, wl
            add hl, de
            ld b, [hl]                      ; x
            inc hl
            ld c, [hl]                      ; y
            inc hl
            ld d, [hl]                      ; w
            inc hl
            ld e, [hl]                      ; h
.r:         push bc
            push de
            call cell
            inc h                           ; (sattr = smap + $300)
            inc h
            inc h
.c:         ld a, [hl]
            and 7
            cp A_OUT
            jr z, .s
            cp A_PORT
            jr z, .s
            ld a, [hl]
            and $F8
            push hl
            ld hl, gr_tmp + 2
            or [hl]
            pop hl
            ld [hl], a
.s:         inc hl
            dec d
            jr nz, .c
            pop de
            pop bc
            inc c
            dec e
            jr nz, .r
.nw:        ld hl, gr_wk
            inc [hl]
            ld a, [wl_n]
            cp [hl]
            jr nz, .w
            ret

; each window's record: first line 8 y + 3, end 8 (y + h) - 3, lines, index 0, error 0, palette
gr_wins:    ld hl, wl + 1
            ld de, gw_s
            ld bc, gr_pals
            ld a, [wl_n]
            ld [gr_wk], a
.w:         ld a, [hl+]                     ; y
            inc hl
            push hl
            ld h, [hl]                      ; h
            add a, a
            add a, a
            add a, a
            ld l, a                         ; 8 y
            add a, 3
            ld [de], a
            inc de
            ld a, h
            add a, a
            add a, a
            add a, a
            ld h, a                         ; 8 h
            add a, l
            sub 3
            ld [de], a
            inc de
            ld a, h
            sub 6
            ld [de], a
            inc de
            xor a
            ld [de], a
            inc de
            ld [de], a
            inc de
            ld a, [bc]
            inc bc
            ld [de], a
            inc de
            inc de
            inc de
            pop hl
            inc hl
            inc hl                          ; (next window's y)
            ld a, [gr_wk]
            dec a
            ld [gr_wk], a
            jr nz, .w
            ret
