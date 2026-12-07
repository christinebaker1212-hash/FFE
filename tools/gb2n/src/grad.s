; FF2 native engine: the windows' gradient on the Color (bank 1). Our own code, FF1's look (Config:
; Gradient): each window's inside colour from the window colour at its top to a third of it at its
; bottom, starting 3 lines into its top row. Windows go into two groups (a window whose lines meet
; a group A window's goes to B), each group with a base palette (0 / 6: white text, grey labels)
; and an accent palette (2 / 7: gold, bars); the portraits' palettes (1, 3, 4, 5) follow the window
; they sit in, on their own lines. gr_build (from scr_show; the Color only) gives every window cell
; its group's palette, then (the gradient on) makes the line list core.s's STAT handler plays: line
; 0's colours, then per line that changes (LYC line, count, (BCPS, low, high) x count), $FF at the
; end. At most GR_WMAX writes a line (the H-Blank's room): more wait for the next line.

GR_BUF_A   = $D9            ; two lists (pages): the shown screen's and the next
GR_BUF_B   = $DB
GR_END     = $1F0           ; (a list's room)
GR_WMAX    = 3
GR_RMAX    = 16             ; records: windows and portraits
GR_RSZ     = 9

section wram, $D7A0
gr_ramp:    ds 64           ; 32 colours (RGB555), the window colour down to a third
gp_cur:     ds 8            ; each palette's colour (ramp index) at the current line (one page)
gr_ln:      ds 1            ; the line being worked out
gr_cnt:     ds 2            ; where the entry's count goes
gr_nw:      ds 1            ; writes in the entry
gr_wk:      ds 1            ; records left to look at
gr_tmp:     ds 3
gr_p:       ds 1
gr_pg:      ds 1            ; the list being made (its page)
gr_rn:      ds 1            ; records
gr_de:      ds 2            ; the list's end
section wram, $C5C0
gr_grp:     ds WL_MAX       ; each window's group (0 A, 1 B)
gr_rrgb:    ds 4            ; the ramp's colour (byte 3: $A5 when made)
section wram, $D900
gr_lista:   ds $1F0         ; the two line lists (pages GR_BUF_A, GR_BUF_B)
section wram, $DB00
gr_listb:   ds $1F0
section wram, $CFF9         ; (free: before the battle's $D000)
gr_gen:     ds 1            ; records built (each gr_recs: 1 more)
section wram, $DD00
gw_s:       ds 9 * 16       ; records: first line, end line, lines, ramp index, step error,
                            ;   palette, second palette ($FF none), shown from line, to line

section bank 1, $7400
; the same windows as the list shown (gr_cur): the cells' palettes only, the list kept
gr_keep:    ldh a, [is_cgb]
            and a
            ret z
            ld a, [wl_n]
            and a
            ret z
            call gr_groups
            call gr_cells
            ld a, [gr_cur]
            ld [gr_next], a
            ret
gr_build:   xor a
            ld [gr_next], a
            ldh a, [is_cgb]
            and a
            ret z
            ld a, [wl_n]
            and a
            ret z
            call gr_groups
            call gr_cells
            ld a, [CF_FLAGS]
            bit 1, a
            ret nz
            call gr_mkramp
            call gr_recs
            call fcall                      ; (the same records and ramp as a list kept: taken
            db OL_BANK                      ;   back, ol.s)
            dw gq_look
            ret c
            ld a, [gr_cur]                  ; the list not shown
            cp GR_BUF_A
            ld a, GR_BUF_A
            jr nz, .b
            ld a, GR_BUF_B
.b:         ld [gr_pg], a
            ld d, a                         ; DE: the list
            ld e, 0
            ld a, 8                         ; line 0: every BG palette at ramp[0]
            ld [de], a
            inc de
            ld b, 0
            ld c, 0
.l0:        ld a, c
            call gr_wr
            inc c
            ld a, c
            cp 8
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
            call .sde
            xor a
            ld [gr_nw], a
            ld a, [gr_rn]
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
            ld de, 7                        ; shown on this line?
            add hl, de
            ld a, [gr_ln]
            cp [hl]
            jr c, .nx0
            inc hl
            cp [hl]
            jr nc, .nx0
            pop hl
            push hl
            inc hl
            inc hl
            inc hl
            ld b, [hl]                      ; B = index
            inc hl
            inc hl
            ld a, [hl+]                     ; palette
            ld c, [hl]                      ; second palette
            ld [gr_p], a
            call .pc                        ; (HL = its colour now)
            ld a, [hl]
            cp b
            jr z, .nx0                      ; (no change)
            call gr_same                    ; the same colour at the new index (a dark or plain
            jr nz, .diff                    ;   colour has fewer shades than the ramp's 32 steps):
            ld [hl], b                      ;   the index moves on, nothing written (the list's
            bit 7, c                        ;   room kept for the windows further down)
            jr nz, .nx0
            ld a, c
            ld [gr_p], a
            call .pc
            ld [hl], b
            jr .nx0
.diff:      ld a, [gr_nw]                   ; room in the H-Blank for both
            inc a
            bit 7, c
            jr nz, .one
            inc a
.one:       cp GR_WMAX + 1
            jr nc, .nx0
            ld [hl], b
            call .de
            ld a, [gr_p]
            call gr_wr
            call .cnt
            bit 7, c
            jr nz, .w1
            ld a, c
            ld [gr_p], a
            call .pc
            ld [hl], b
            ld a, c
            call gr_wr
            call .cnt
.w1:        call .sde
.nx0:       pop hl
            jr .nx
.nx1:       dec hl
.nx:        ld de, GR_RSZ
            add hl, de
            ld a, [gr_wk]
            dec a
            ld [gr_wk], a
            jr nz, .win
            call .de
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
.nl:        ld a, [gr_pg]                   ; (room left)
            add a, high(GR_END)
            cp d
            jr c, .end
            jr nz, .ok
            ld a, e
            cp low(GR_END)
            jr nc, .end
.ok:        call .sde
            ld a, [gr_ln]
            inc a
            ld [gr_ln], a
            cp 144
            jp nz, .line
.end:       ld a, $FF
            ld [de], a
            ld a, [gr_pg]
            ld [gr_next], a
            call fcall                      ; (kept: ol.s)
            db OL_BANK
            dw gq_store
            ret
.cnt:       ld a, [gr_nw]
            inc a
            ld [gr_nw], a
            ret
.pc:        ld a, [gr_p]                    ; HL = gp_cur + palette
            add a, low(gp_cur)
            ld l, a
            ld h, high(gp_cur)
            ret
.de:        ld a, [gr_de]                   ; DE = the list's end (kept in RAM: HL / DE busy)
            ld e, a
            ld a, [gr_de + 1]
            ld d, a
            ret
.sde:       ld a, e
            ld [gr_de], a
            ld a, d
            ld [gr_de + 1], a
            ret

; Z when ramp[A] and ramp[B] are the same colour (keeps B, C, HL)
gr_same:    push hl
            push de
            add a, a
            add a, low(gr_ramp)
            ld e, a
            ld a, high(gr_ramp)
            adc a, 0
            ld d, a
            ld a, b
            add a, a
            add a, low(gr_ramp)
            ld l, a
            ld a, high(gr_ramp)
            adc a, 0
            ld h, a
            ld a, [de]
            cp [hl]
            jr nz, .x
            inc de
            inc hl
            ld a, [de]
            cp [hl]
.x:         pop de
            pop hl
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
            call fcall                      ; (the LCD colours: the ramp corrected too)
            db OL_BANK
            dw cc_ramp
            ret


; each window's group: B when its lines meet an earlier group-A window's, else A
gr_groups:  ld hl, gr_grp
            ld c, 0
.w:         ld [hl], 0
            ld b, 0                         ; earlier windows j
.j:         ld a, b
            cp c
            jr z, .s
            push hl
            push bc
            ld a, b                         ; group of j
            ld e, a
            ld d, 0
            ld hl, gr_grp
            add hl, de
            ld a, [hl]
            and a
            jr nz, .nj
            call gr_meet                    ; windows B and C share lines?
            jr nc, .nj
            pop bc
            pop hl
            ld [hl], 1
            jr .s
.nj:        pop bc
            pop hl
            inc b
            jr .j
.s:         inc hl
            inc c
            ld a, [wl_n]
            cp c
            jr nz, .w
            ret
; carry when windows B and C have rows in common
gr_meet:    ld a, b
            call gr_wp
            inc hl
            ld d, [hl]                      ; yB
            inc hl
            inc hl
            ld a, [hl]
            add a, d
            ld e, a                         ; yB + hB
            ld a, c
            call gr_wp
            inc hl
            ld a, [hl]                      ; yC < yB + hB
            cp e
            ret nc
            ld b, a
            inc hl
            inc hl
            ld a, [hl]
            add a, b                        ; yC + hC > yB
            dec a
            cp d
            ccf
            ret nc
            scf
            ret
; A = window -> HL = its (x, y, w, h)
gr_wp:      add a, a
            add a, a
            add a, low(wl)
            ld l, a
            ld a, high(wl)
            adc a, 0
            ld h, a
            ret

; each window cell's palette: its group's base or (attribute bit 4) accent; the portraits' (1, 3, 4,
; 5) kept; windows in drawing order
gr_cells:   xor a
            ld [gr_wk], a
.w:         ld a, [gr_wk]
            ld e, a
            ld d, 0
            ld hl, gr_grp
            add hl, de
            ld a, [hl]
            ld [gr_tmp + 2], a
            ld a, e
            call gr_wp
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
            ld bc, SATTR_OFS
            add hl, bc
.c:         ld a, [hl]
            and 7
            cp 1
            jr z, .s
            cp 3
            jr c, .g
            cp 6
            jr c, .s
.g:         ld a, [hl]                      ; group A: 0 / 2, B: 6 / 7
            and $10
            ld b, a
            ld a, [gr_tmp + 2]
            and a
            jr nz, .gb
            ld a, b
            and a
            ld a, 0
            jr z, .p
            ld a, 2
            jr .p
.gb:        ld a, b
            and a
            ld a, 6
            jr z, .p
            ld a, 7
.p:         or b
            ld [hl], a
.s:         inc hl
            dec d
            jr nz, .c
            pop de
            pop bc
            inc c
            dec e
            jr nz, .r
            ld hl, gr_wk
            inc [hl]
            ld a, [wl_n]
            cp [hl]
            jr nz, .w
            ret

; the records: each window (its group's two palettes, all its lines), then each portrait (its
; palette, the ramp of the window it sits in, shown on its 4 rows)
gr_recs:    ld hl, gr_gen                   ; (the records go over the field reflection's kept
            inc [hl]                        ;   base: refl.s rf_bcg)
            ld de, gw_s
            xor a
            ld [gr_rn], a
            ld [gr_wk], a
.w:         ld a, [gr_wk]
            call gr_wp
            inc hl
            ld a, [hl+]                     ; y
            inc hl
            ld b, [hl]                      ; h
            call gr_rec
            ld a, [gr_wk]                   ; palettes: A 0 / 2, B 6 / 7
            ld c, a
            ld b, 0
            ld hl, gr_grp
            add hl, bc
            ld a, [hl]
            and a
            ld a, 0
            ld b, 2
            jr z, .pa
            ld a, 6
            ld b, 7
.pa:        ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            xor a                           ; shown on every line
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            call .cnt
            ld hl, gr_wk
            inc [hl]
            ld a, [wl_n]
            cp [hl]
            jr nz, .w
            ld a, [dl_n]                    ; portraits in the display list
            and a
            ret z
            ld b, a
            ld hl, dl
.p:         ld a, [hl]
            cp 3
            jr nz, .pn
            push bc
            push hl
            inc hl
            ld b, [hl]                      ; cell x
            inc hl
            ld c, [hl]                      ; row
            push bc
            push de
            call gr_inwin                   ; A = the window it sits in
            pop de
            ld [gr_tmp], a
            call gr_wp
            inc hl
            ld a, [hl+]
            inc hl
            ld b, [hl]
            call gr_rec                     ; (its window's ramp)
            pop bc
            push bc
            call cell                       ; its palette (from its first cell)
            ld bc, SATTR_OFS
            add hl, bc
            ld a, [hl]
            and 7
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            pop bc
            ld a, c                         ; shown on rows C .. C + 3
            add a, a
            add a, a
            add a, a
            ld [de], a
            inc de
            add a, 32
            ld [de], a
            inc de
            call .cnt
            pop hl
            pop bc
.pn:        push de
            ld de, 8
            add hl, de
            pop de
            ld a, [gr_rn]
            cp GR_RMAX
            ret nc
            dec b
            jr nz, .p
            ret
.cnt:       ld hl, gr_rn
            inc [hl]
            ret
; DE: a record's first five bytes for a window at row A, B rows high: first line 8 y + 3, end
; 8 (y + h) - 3, lines, index 0, error 0
gr_rec:     add a, a
            add a, a
            add a, a
            ld c, a                         ; 8 y
            add a, 3
            ld [de], a
            inc de
            ld a, b
            add a, a
            add a, a
            add a, a
            ld b, a                         ; 8 h
            add a, c
            sub 3
            ld [de], a
            inc de
            ld a, b
            sub 6
            ld [de], a
            inc de
            xor a
            ld [de], a
            inc de
            ld [de], a
            inc de
            ret
; cell (B, C) -> A = the last window drawn that holds it (0 if none)
gr_inwin:   xor a
            ld [gr_tmp + 1], a
            ld d, 0
.l:         ld a, d
            push de
            call gr_wp
            pop de
            ld a, b                         ; x <= B < x + w
            sub [hl]
            jr c, .n
            inc hl
            inc hl
            cp [hl]
            jr nc, .n
            dec hl
            ld a, c                         ; y <= C < y + h
            sub [hl]
            jr c, .n
            inc hl
            inc hl
            cp [hl]
            jr nc, .n
            ld a, d
            ld [gr_tmp + 1], a
.n:         inc d
            ld a, [wl_n]
            cp d
            jr nz, .l
            ld a, [gr_tmp + 1]
            ret
