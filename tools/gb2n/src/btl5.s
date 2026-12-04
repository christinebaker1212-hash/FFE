; FF2 native engine: the battle's FF1-style touches (bank BTL5_BANK). Our own code (owner, 2026-12-04:
; "make FF2 feel like a true evolution of FF1's system"): FF1's top window naming the spell, ability or
; item being used; FF1's quiet message window (nothing for what the numbers show); the CRITICAL! and
; "n HITS" labels.
;
; The top window: FF2's bottom windows are the window layer, so the top one is drawn in BG map rows
; 24-26 (never shown by the battlefield, rows 6-17 at SCY 48) and shown on lines 0-23 by a scroll split:
; the V-Blank handler sets SCX 0 / SCY 192 and the sprites off (FF1: the window over the party too), the
; STAT handler at line 23's H-Blank the battle's scroll and the sprites back (core.s bb_on). Its letters
; are drawn here (our font's regular glyphs, white on the window colour) into screen tiles the bottom
; windows do not show (vw_cur), marked unknown for the renderer afterwards.

BB_ROW     = 24             ; the BG map rows of the top window
BB_SCY     = 8 * BB_ROW
BB_MAXT    = 18             ; letters' tiles at most (the inside)
BB_HOLD    = 60             ; frames the window stays at least (FF1: an enemy's spell name a second)

section wram, $CF38
bb_on:      ds 1            ; 0 off, 1 shown, 2 going (the V-Blank turns the sprites back on)
bb_t0:      ds 1            ; frames (low) when it opened
pop_lb:     ds 1            ; the action's labels: bit 0 CRITICAL!, bit 1 n HITS (btl4.s b4_pop)
pop_hc:     ds 1            ;   the hits
bb_ids:     ds 1            ; tiles found
bb_gl:      ds 3            ; (scratch)

section wram, $CDFC          ; (free: after vwf.s's $CDE8-$CDFB)
bb_dn:      ds 1            ; the top window closed during this action (bs_show clears it at its end)
bs_flip:    ds 1            ; members drawn mirrored (bit k: member k; the run off)
fl_m:       ds 1            ; a member's flinch: the member (FF1: knocked back 8 px, sliding back)
fl_x:       ds 1            ;   pixels still to slide

section wram, $CFFB          ; (free)
bb_sy:      ds 1            ; the target's name window: SCY from line 72 (120: rows 24-26, 144: 27-29)
bb_w:       ds 1            ; the window's inside in cells (the top one: 18)
bb_mode:    ds 1            ; building the target's name window (narrow, its own rows)
bb_tl:      ds 1            ; the target whose name it shows ($FF none)
bb_set:     ds 1            ; its rows / tiles being built: 0 rows 24-26, tiles from $DF; 1 27-29, $D3

section wram, $CF9E          ; (free)
bb_ty:      ds 1            ; the target's name window's first line: 0 (top) or 72 (bottom)
bb_tyn:     ds 1            ;   the one asked for (bs_tbn)

section wram, $CDE6          ; (free)
bb_hide:    ds 1            ; SELECT turned the target's name window off (kept for the battle)

section bank BTL5_BANK, $4000
; ---- the top window: HL = the text (FF2 letter codes, 0 at the end; WRAM). Already shown: kept
bb_open:    ld a, [bb_dn]                   ; (closed for this action already: not again for its
            and a                           ;   next targets)
            ret nz
            ld a, [bb_on]
            cp 1
            ret z
            cp 3                            ; (a target's name window still up: gone first)
            call z, bb_tclose
            ld a, BB_MAXT
            ld [bb_w], a
            xor a
            ld [bb_mode], a
            ld [bb_ids], a
            call bb_build
            jp bb_topput
; HL = the text -> rowbuf + 160: the window's map, 3 rows of bb_w + 2 cells (the letters in free
; tiles from bb_ids down); bb_mode: bb_w from the text's width
bb_build:   push hl
            ld hl, rowbuf                   ; the letters' 1-bit rows: 18 cells x 8
            ld bc, 8 * BB_MAXT
            xor a
            call memset
            pop hl
            push hl                         ; the text's width (advances), then the pen to centre it
            ld e, 0
.w:         ld a, [hl+]
            and a
            jr z, .wd
            call bb_adv
            add a, e
            ld e, a
            jr .w
.wd:        ld a, [bb_mode]                 ; (the target's name: as wide as the name, 2 px
            and a                           ;   either side at least)
            jr z, .wf
            ld a, e
            add a, 11
            srl a
            srl a
            srl a
            cp 14
            jr c, .wm
            ld a, 14
.wm:        ld [bb_w], a
.wf:        ld a, [bb_w]
            add a, a
            add a, a
            add a, a
            sub e
            jr nc, .wc
            xor a
.wc:        srl a
            ld [bb_gl + 2], a               ; the pen
            pop hl
.c:         ld a, [hl+]
            and a
            jr z, .cd
            push hl
            call bb_glyph
            pop hl
            jr .c
.cd:        ld hl, rowbuf + 160             ; its map: 3 rows x 20 cells
            ld a, T_FRAME
            ld [hl+], a
            ld a, [bb_w]
            ld b, a
            ld a, T_FRAME + 1
.t:         ld [hl+], a
            dec b
            jr nz, .t
            ld a, T_FRAME + 2
            ld [hl+], a
            ld a, T_FRAME + 3
            ld [hl+], a
            ld c, 0                         ; each inked cell takes a free screen tile
.m:         push hl
            ld a, c                         ; any ink in cell c?
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, rowbuf
            add hl, de
            ld b, 8
            xor a
.k:         or [hl]
            inc hl
            dec b
            jr nz, .k
            pop hl
            and a
            ld a, T_BLANK
            jr z, .p
            push hl
            push bc
            call bb_take                    ; A = a tile no bottom window shows; its picture sent
            pop bc
            pop hl
.p:         ld [hl+], a
            inc c
            ld a, [bb_w]
            cp c
            jr nz, .m
            ld a, T_FRAME + 4
            ld [hl+], a
            ld a, T_FRAME + 5
            ld [hl+], a
            ld a, [bb_w]
            ld b, a
            ld a, T_FRAME + 6
.b:         ld [hl+], a
            dec b
            jr nz, .b
            ld a, T_FRAME + 7
            ld [hl], a
            ret
bb_topput:  ld hl, rowbuf + 160             ; to BG rows 24-26 (not shown yet)
            ld de, $9800 + 32 * BB_ROW
            ld c, 3
.r:         push bc
            push hl
            push de
            ld bc, 20
            call vram_copy
            pop de
            pop hl
            ld bc, 20
            add hl, bc
            ld a, e
            add a, 32
            ld e, a
            jr nc, .rn
            inc d
.rn:        pop bc
            dec c
            jr nz, .r
            ldh a, [is_cgb]                 ; (the Color: palette 0, the windows' base; bank 0)
            and a
            jr z, .s
            ld a, 1
            ldh [rVBK], a
            ld hl, $9800 + 32 * BB_ROW
            ld c, 3
.ar:        push bc
            push hl
            ld bc, 20
            xor a
            call vram_set
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec c
            jr nz, .ar
            xor a
            ldh [rVBK], a
.s:         ld a, [frames]
            ld [bb_t0], a
            ld a, 1                         ; shown from the next V-Blank
            ld [bb_on], a
            jp wait_frame

; ---- the top window gone (held BB_HOLD frames at least)
bb_close:   ld a, [bb_on]
            cp 1
            ret nz
.h:         ld a, [bb_t0]
            ld b, a
            ld a, [frames]
            sub b
            cp BB_HOLD
            jr nc, .g
            call wait_frame
            jr .h
.g:         ld a, 2
            ld [bb_on], a
            ld [bb_dn], a
            call wait_frame
            jp wait_frame

; ---- the target's name while it is chosen (FF1: owner, 2026-11-23/24; at the bottom, where the hand is):
; HL = the name. A window as wide as the name on lines 72-95, over a copy of the battlefield's rows
; there (BG rows 15-17 -> 24-26 or 27-29, the other set than the one shown: no frame of garbage between
; targets), shown by the STAT handler's scroll at line 71 (core.s); the sprites stay on (the hand)
bb_tname:   push hl
            ld a, [bb_on]
            cp 1                            ; (an action's top window: not here)
            jr z, .x
            cp 3
            ld a, 0
            jr nz, .s0
            ld a, [bb_set]                  ; (shown: the other set)
            xor 1
.s0:        ld [bb_set], a
            and a
            ld a, $DF
            jr z, .t0
            ld a, $D3                       ; (names: 12 cells at most)
.t0:        ld [bb_ids], a
            ld a, 1
            ld [bb_mode], a
            pop hl
            call bb_build
            xor a
            ld [bb_mode], a
            call bb_tput
            ld a, [bb_set]                  ; SCY: line bb_ty shows row 24 / 27
            and a
            ld a, 192
            jr z, .y
            ld a, 216
.y:         ld hl, bb_tyn
            sub [hl]
            di                              ; (the scroll and its line together)
            ld [bb_sy], a
            ld a, [bb_tyn]
            ld [bb_ty], a
            ld a, 3
            ld [bb_on], a
            ei
            jp wait_frame
.x:         pop hl
            ret
; the target's name window gone (at once)
bb_tclose:  ld a, $FF
            ld [bb_tl], a
            ld a, [bb_on]
            cp 3
            ret nz
            xor a
            ld [bb_on], a
            jp wait_frame
; rowbuf + 160 (bb_w + 2 cells x 3) into BG rows 24 + 3 bb_set.. over a copy of rows 15-17, centred in
; the monsters' columns (screen 0-16; map column = screen + 2: SCX 20)
bb_tput:    ld a, [bb_w]
            add a, 2
            ld [bb_gl + 1], a               ; the width
            ld b, a
            ld a, 17
            sub b
            jr nc, .c
            xor a
.c:         srl a
            add a, 2
            ld [bb_gl], a                   ; its first map column
            ld c, 0
.r:         push bc
            ld a, [bb_tyn]                  ; source row 6 + ty / 8 + c, destination 24 + 3 set + c
            srl a
            srl a
            srl a
            add a, 6
            add a, c
            call .addr
            push hl
            ld de, rowbuf + 256
            ld b, 32
            call bb_vread
            ldh a, [is_cgb]
            and a
            jr z, .na
            pop hl
            push hl
            ld a, 1
            ldh [rVBK], a
            ld de, rowbuf + 288
            ld b, 32
            call bb_vread
            xor a
            ldh [rVBK], a
.na:        pop hl
            pop bc
            push bc
            ld a, [bb_gl + 1]               ; the window's row c over the copy
            ld b, a
            ld hl, rowbuf + 160
            ld a, c
            and a
            jr z, .w0
.wr:        ld a, l
            add a, b
            ld l, a
            jr nc, .wn
            inc h
.wn:        dec c
            jr nz, .wr
.w0:        ld a, [bb_gl]
            ld e, a
            ld d, 0
            push hl
            ld hl, rowbuf + 256
            add hl, de
            ld d, h
            ld e, l
            pop hl
.wc:        ld a, [hl+]
            ld [de], a
            push de                         ; (its attribute: the windows' palette 0)
            ld a, e
            add a, 32
            ld e, a
            jr nc, .wa
            inc d
.wa:        xor a
            ld [de], a
            pop de
            inc de
            dec b
            jr nz, .wc
            pop bc
            push bc
            ld a, [bb_set]                  ; to row 24 + 3 set + c
            ld b, a
            add a, a
            add a, b
            add a, 24
            add a, c
            call .addr
            ld d, h
            ld e, l
            push de
            ld hl, rowbuf + 256
            ld bc, 32
            call vram_copy
            pop de
            ldh a, [is_cgb]
            and a
            jr z, .nb
            ld a, 1
            ldh [rVBK], a
            ld hl, rowbuf + 288
            ld bc, 32
            call vram_copy
            xor a
            ldh [rVBK], a
.nb:        pop bc
            inc c
            ld a, c
            cp 3
            jp nz, .r
            ret
.addr:      ld l, a                         ; A = a row -> HL = $9800 + 32 A
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $98
            ld h, a
            ret
; VRAM HL -> DE, B bytes (even), two per check of STAT mode 0 / 1
bb_vread:   di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ei
            dec b
            dec b
            jr nz, bb_vread
            ret

; A = a letter -> A = its advance (width + 1; an icon 9)
bb_adv:     push hl
            push de
            call bb_gaddr
            ld de, 8
            add hl, de
            ld a, UIGFX_BANK
            call far_byte
            pop de
            pop hl
            bit 7, a
            jr z, .n
            ld a, 8
.n:         inc a
            ret
; A = a letter -> HL = its glyph (UG_GLYPH + 9 A)
bb_gaddr:   ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, UG_GLYPH
            add hl, de
            ret
; A = a letter: drawn at the pen (bb_gl + 2) into rowbuf's 1-bit cells, the pen moved on
bb_glyph:   push af
            call bb_gaddr
            ld de, 8
            add hl, de
            ld a, UIGFX_BANK
            call far_byte
            ld [bb_gl], a                   ; the width
            pop af
            ld a, [bb_gl]
            bit 7, a                        ; (an icon: room only)
            jr nz, .adv
            ld a, l                         ; HL back to the glyph's first row
            sub 8
            ld l, a
            jr nc, .r0
            dec h
.r0:        ld b, 0                         ; rows 0-7
.row:       push bc
            push hl
            ld a, UIGFX_BANK
            call far_byte
            ld [bb_gl + 1], a               ; the row's bits (bit 7 left)
            ld a, [bb_gl + 2]               ; cell = pen / 8, shift = pen & 7
            cp 8 * BB_MAXT
            jr nc, .rx
            ld c, a
            srl a
            srl a
            srl a
            add a, a
            add a, a
            add a, a
            add a, b
            ld e, a
            ld d, 0
            ld hl, rowbuf
            add hl, de                      ; rowbuf + 8 cell + row
            ld a, c
            and 7
            ld c, a
            ld a, [bb_gl + 1]
            ld d, a
            ld e, 0
            inc c
.sh:        dec c
            jr z, .sd
            srl d
            rr e
            jr .sh
.sd:        ld a, [hl]
            or d
            ld [hl], a
            ld a, [bb_gl + 2]               ; (the next cell, inside only)
            cp 8 * (BB_MAXT - 1)
            jr nc, .rx
            ld a, l
            add a, 8
            ld l, a
            jr nc, .s2
            inc h
.s2:        ld a, [hl]
            or e
            ld [hl], a
.rx:        pop hl
            inc hl
            pop bc
            inc b
            ld a, b
            cp 8
            jr nz, .row
.adv:       ld a, [bb_gl]
            bit 7, a
            jr z, .a1
            ld a, 8
.a1:        inc a
            ld b, a
            ld a, [bb_gl + 2]
            add a, b
            ld [bb_gl + 2], a
            ret

; C = the cell: a screen tile in $80-$DF no bottom window shows, after the last taken (bb_ids);
; its picture (ink colour 3 on the window's colour 2) sent, its check made unknown -> A = the tile
bb_take:    ld a, [bb_ids]
            and a
            jr nz, .f
            ld a, $DF                       ; (from the top down: the renderer takes from $80 up)
.f:         ld e, a
.l:         ld a, e
            cp $80
            jr c, .none
            push bc
            ld hl, vw_cur
            call bb_bit
            and [hl]
            pop bc
            jr z, .got
            dec e
            jr .l
.none:      ld a, T_BLANK                   ; (none left: the cell blank)
            ret
.got:       ld a, e
            dec a
            ld [bb_ids], a
            push de
            ld a, e                         ; tsum[tile] = 0: unknown to the renderer
            ld l, a
            ld h, 0
            add hl, hl
            ld de, tsum
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], a
            pop de
            push de
            ld a, c                         ; the picture: rows of cell c -> rowbuf + 224 (16 bytes)
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, 0
            ld de, rowbuf
            add hl, de
            ld de, rowbuf + 224
            ld b, 8
.p:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            dec b
            jr nz, .p
            pop de
            ld a, e                         ; tile $80-$DF: $8800 + 16 (tile - $80)
            sub $80
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, $8800
            add hl, bc
            push de
            ld d, h
            ld e, l
            ld hl, rowbuf + 224
            ld bc, 16
            call vram_copy
            pop de
            ld a, e
            ret

; A = a tile, HL = a bitmap -> A = its bit's mask, HL at its byte (vwf.s vb_bit: that one is in bank 2)
bb_bit:     ld b, a
            srl a
            srl a
            srl a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, b
            and 7
            ld b, a
            ld a, 1
            ret z
.l:         add a, a
            dec b
            jr nz, .l
            ret

; ---- FF1's quiet window: the action's message queue without what the numbers show (critical hits:
; the CRITICAL! label, pop_lb bit 0; a monster or member defeated: its death shows it; "HP recovered!!":
; the green number), and what follows each removed entry on its line (bit 7). None left: $FF.
bq_filt:    xor a
            ld [pop_lb], a
            ld a, [b_msgq]
            cp $FF
            ret z
            ld a, [z_AD]
            and a
            jr nz, .n
            inc a
.n:         ld c, a
            ld hl, b_msgq
            ld de, b_msgq
            ld b, 0
.l:         ld a, [hl+]
            cp $0D                          ; Critical hit!!
            jr nz, .n1
            ld a, [pop_lb]
            or 1
            ld [pop_lb], a
            jr .skip
.n1:        cp $15                          ;  was defeated! /  was slain!
            jr z, .skip
            cp $16
            jr z, .skip
            cp $5D                          ; HP + recovered!! (with the green number)
            jr nz, .keep
            ld a, c
            cp 2
            jr c, .k5
            ld a, [hl]
            cp $EA
            jr nz, .k5
            ld a, [bs_hf]
            and a
            jr nz, .skip
.k5:        ld a, $5D
.keep:      ld [de], a
            inc de
            inc b
            jr .nx
.skip:      ld a, c                         ; (and its continuations)
            dec a
            jr z, .end
            ld a, [hl]
            bit 7, a
            jr z, .nx
            inc hl
            dec c
            jr .skip
.nx:        dec c
            jr nz, .l
.end:       ld a, b
            ld [z_AD], a
            and a
            ret nz
            ld a, $FF
            ld [b_msgq], a
            ret

; ---- a spell's ripple on its target only (FF1's fx.s fxt_*, owner 2026-11-24 for FF1): while a spell's
; animation plays on a monster, its picture moves by pixel row with the spell's element (FF2's p1, record
; + $28): fire a heat ripple, ice a one-pixel shiver, bolt jagged bands, matter a quake, anything else a
; slow wave. Its cells are switched to copies of its tiles (the Color: VRAM bank 1 at the cell's number,
; its attributes' bank bit; the plain Game Boy: tiles no cell shows, as fx_pool) and each pass shifts the
; copies' rows from the cells' own pixels kept in RAM (the Color: WRAM bank 3; the plain Game Boy: the
; field's map RAM, made again after a battle), at most RP_MAXT tiles a frame (fx_wait); the cells back
; at the end, or before the monster dies inside the animation (fx_die). The stack is in $DFxx: while
; WRAM bank 3 is in, no call, push or interrupt.
RP_LIMC    = 72             ; cells at most (the Color)
RP_LIMD    = 48             ; (the plain Game Boy)
RP_SRCC    = $D000          ; the cells' own pixels, 16 a cell (the Color: WRAM bank 3)
RP_SRCD    = $D900          ; (the plain Game Boy: fmap)
RP_T       = $DC00          ; the plain Game Boy: the cells' own tiles, their copies (fmap)
RP_C       = $DC90
RP_A       = rowbuf + 200   ; the Color: the cells' own attributes (the copies are made at rowbuf + 0..)
RP_MAXT    = 12             ; copies made a frame at most
RP_MAXD    = 4              ;   (the plain Game Boy)
RP_PCOPY   = 6              ; rp_prep's step: the copies

section hram, $FFA0         ; (free)
rp_on:      ds 1            ; 1 while the target's cells show the copies, 2 while being prepared
rp_el:      ds 1            ; the element bits
rp_ph:      ds 1            ; passes made
rp_x:       ds 1            ; the box (BG map cells), its cells
rp_y:       ds 1
rp_w:       ds 1
rp_h:       ds 1
rp_n:       ds 1
rp_ty:      ds 1            ; the next tile row
rp_k:       ds 1            ; scratch
rp_r:       ds 1
rp_c:       ds 1
rp_d:       ds 1
rp_e:       ds 1
rp_l:       ds 1
rp_bl:      ds 9            ; the cells with a picture (bit k)
rp_g:       ds 24           ; one pixel row across the box: plane 0 at +0, plane 1 at +12

section bank BTL5_BANK, $6000
; A = the element: the ripple on monster z_27 (if its box is small enough and, on the plain Game Boy,
; there are tiles enough for its copies)
rp_start:   ld [rp_el], a
            xor a
            ld [rp_on], a
            ld [rp_ph], a
            ld [rp_ty], a
            ld a, [z_27]
            sub 4
            ret c
            cp 8
            ret nc
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            ret z
            ld hl, b_x
            add hl, de
            ld a, [hl]
            ld [rp_x], a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            ld [rp_y], a
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [rp_w], a
            and a
            ret z
            cp 13
            ret nc
            ld b, a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [rp_h], a
            and a
            ret z
            cp 10
            ret nc
            ld c, a
            xor a
.m:         add a, b
            dec c
            jr nz, .m
            ld [rp_n], a
            ld b, a
            ldh a, [is_cgb]
            and a
            ld a, RP_LIMC
            jr nz, .lim
            ld a, RP_LIMD
.lim:       cp b
            ret c
            ld hl, rp_bl                    ; the cells: tiles, attributes, which have a picture
            ld bc, 9
            xor a
            call memset
            xor a
            ld [rp_k], a
            ld [rp_r], a
.rr:        xor a
            ld [rp_c], a
.rc:        call rp_cell
            call rp_vrd
            ld b, a
            ld a, [rp_k]                    ; (the plain Game Boy's table: its tile)
            ld l, a
            ld h, high(RP_T)
            ldh a, [is_cgb]
            and a
            jr nz, .t1
            ld [hl], b
.t1:        ld a, b
            cp BS_MBLANK
            jr z, .bl
            ld a, [rp_k]
            call rp_bit
            or [hl]
            ld [hl], a
.bl:        ldh a, [is_cgb]
            and a
            jr z, .nx
.cga:       call rp_cell                    ; (the Color: its attribute)
            ld a, 1
            ldh [rVBK], a
            call rp_vrd
            ld b, a
            xor a
            ldh [rVBK], a
            ld a, [rp_k]
            add a, low(RP_A)
            ld l, a
            ld a, high(RP_A)
            adc a, 0
            ld h, a
            ld [hl], b
.nx:        ld hl, rp_k
            inc [hl]
            ld hl, rp_c
            inc [hl]
            ld a, [rp_w]
            cp [hl]
            jr nz, .rc
            ld hl, rp_r
            inc [hl]
            ld a, [rp_h]
            cp [hl]
            jr nz, .rr
            xor a                           ; the rest over the next frames (rp_prep)
            ld [rp_ty], a
            ld [rp_k], a
            ld [rp_r], a
            ld [rp_c], a
            ldh a, [is_cgb]
            and a
            jr z, .pd
            ld a, RP_PCOPY                  ; (the Color: straight to the copies)
            ld [rp_ty], a
.pd:        ld a, 2
            ld [rp_on], a
            ret
; the cells back to their own tiles
rp_stop:    ld a, [rp_on]
            and a
            ret z
            ld b, a
            xor a
            ld [rp_on], a
            dec b
            ret nz                          ; (still being prepared: nothing switched)
            jp rp_cells
; A = 1: each picture cell to its copy; 0: to its own tile / attribute
rp_cells:   ld [rp_l], a
            xor a
            ld [rp_k], a
            ld [rp_r], a
.r:         xor a
            ld [rp_c], a
.c:         ld a, [rp_k]
            call rp_has
            jr z, .n
            ldh a, [is_cgb]
            and a
            jr nz, .cg
            ld a, [rp_l]
            and a
            ld a, [rp_k]
            jr z, .own
            add a, low(RP_C)
            ld l, a
            ld h, high(RP_C)
            ld b, [hl]
            jr .put
.own:       ld l, a
            ld h, high(RP_T)
            ld b, [hl]
.put:       call rp_cell
            ld a, b
            call rp_vwr
            jr .n
.cg:        ld a, [rp_k]
            add a, low(RP_A)
            ld l, a
            ld a, high(RP_A)
            adc a, 0
            ld h, a
            ld b, [hl]
            ld a, [rp_l]
            and a
            jr z, .ca
            ld a, b
            or $08                          ; (VRAM bank 1)
            ld b, a
.ca:        call rp_cell
            ld a, 1
            ldh [rVBK], a
            ld a, b
            call rp_vwr
            xor a
            ldh [rVBK], a
.n:         ld hl, rp_k
            inc [hl]
            ld hl, rp_c
            inc [hl]
            ld a, [rp_w]
            cp [hl]
            jr nz, .c
            ld hl, rp_r
            inc [hl]
            ld a, [rp_h]
            cp [hl]
            jr nz, .r
            ret
; each frame (fx_wait): the next tile rows' copies, up to RP_MAXT tiles; a new pass from the top
rp_step:    ld a, [rp_on]
            and a
            ret z
            cp 2
            jp z, rp_prep
            xor a
            ld [rp_k], a
.row:       ld a, [rp_ty]
            and a
            jr nz, .go
            ld hl, rp_ph
            inc [hl]
.go:        call rp_row
            ld a, [rp_w]
            ld b, a
            ld a, [rp_k]
            add a, b
            ld [rp_k], a
            ld a, [rp_ty]
            inc a
            ld hl, rp_h
            cp [hl]
            jr c, .n
            xor a
.n:         ld [rp_ty], a
            and a
            ret z                           ; (a pass done: the next one next frame)
            ld a, [rp_w]
            ld b, a
            ld a, [rp_k]
            add a, b
            ld c, a
            ldh a, [is_cgb]                 ; (the plain Game Boy: fewer a frame)
            and a
            ld a, RP_MAXD + 1
            jr z, .m
            ld a, RP_MAXT + 1
.m:         cp c
            ret z
            jr nc, .row
            ret
; tile row rp_ty: its eight pixel rows shifted into rowbuf (16 a cell), then to the copies
rp_row:     xor a
            ld [rp_l], a
.ln:        ld a, [rp_ty]                   ; pixel row 8 ty + line: its shift (D) and lift (E)
            add a, a
            add a, a
            add a, a
            ld hl, rp_l
            add a, [hl]
            ld c, a
            call rp_off
            ld a, d
            ld [rp_d], a
            ld a, c                         ; the source row: + E, inside the box or empty
            add a, e
            ld c, a
            ld hl, rp_g
            ld b, 24
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld a, [rp_h]
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, c
            cp b
            jr nc, .sh                      ; (above the top too: negative)
            ld a, c                         ; HL = src + 16 (row / 8) w + 2 (row % 8)
            srl a
            srl a
            srl a
            ld b, a
            ld a, [rp_w]
            ld e, a
            xor a
            inc b
.mw:        dec b
            jr z, .mz
            add a, e
            jr .mw
.mz:        call rp_src
            ld a, c
            and 7
            add a, a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld de, rp_g
            ld a, [rp_w]
            ld b, a
            ldh a, [is_cgb]
            ld c, a
            and a
            jr z, .gt
            di                              ; (WRAM bank 3: no stack until bank 1 again)
            ld a, 3
            ldh [rSVBK], a
.gt:        ld a, [hl+]                     ; plane 0 -> rp_g + c, plane 1 -> rp_g + 12 + c
            ld [de], a
            ld a, e
            add a, 12
            ld e, a
            ld a, [hl-]
            ld [de], a
            ld a, e
            sub 11
            ld e, a
            ld a, l
            add a, 16
            ld l, a
            jr nc, .g1
            inc h
.g1:        dec b
            jr nz, .gt
            ld a, c
            and a
            jr z, .sh
            ld a, 1
            ldh [rSVBK], a
            ei
.sh:        ld a, [rp_d]                    ; the shift, both planes
            and a
            jr z, .put
            ld hl, rp_g
            call rp_shift
            ld hl, rp_g + 12
            call rp_shift
.put:       ld a, [rp_l]                    ; -> rowbuf + 16 c + 2 line
            add a, a
            add a, low(rowbuf)
            ld e, a
            ld a, high(rowbuf)
            adc a, 0
            ld d, a
            ld hl, rp_g
            ld a, [rp_w]
            ld b, a
.pt:        ld a, [hl]
            ld [de], a
            inc de
            push hl
            ld a, l
            add a, 12
            ld l, a
            ld a, [hl]
            pop hl
            ld [de], a
            inc hl
            ld a, e
            add a, 15
            ld e, a
            jr nc, .p1
            inc d
.p1:        dec b
            jr nz, .pt
            ld hl, rp_l
            inc [hl]
            ld a, [hl]
            cp 8
            jp nz, .ln
            ld a, [rp_w]                    ; the copies: cell ty w + c from rowbuf + 16 c
            ld b, a
            ld a, [rp_ty]
            ld c, a
            xor a
            inc c
.cm:        dec c
            jr z, .cz
            add a, b
            jr .cm
.cz:        ld [rp_r], a
            xor a
            ld [rp_c], a
.cp:        ld a, [rp_r]
            ld hl, rp_c
            add a, [hl]
            call rp_has
            jr z, .cn
            ld a, [rp_c]                    ; (HL = rowbuf + 16 c)
            swap a
            add a, low(rowbuf)
            ld l, a
            ld a, high(rowbuf)
            adc a, 0
            ld h, a
            ld a, [rp_c]
            ld b, a
            ld a, [rp_r]
            add a, b
            call rp_puth
.cn:        ld hl, rp_c
            inc [hl]
            ld a, [rp_w]
            cp [hl]
            jr nz, .cp
            ret
; the w bytes at HL shifted by rp_d pixels (+ right, - left), empty pixels in
rp_shift:   ld a, [rp_d]
            bit 7, a
            jr nz, .left
.rt:        push af
            push hl
            ld a, [rp_w]
            ld b, a
            and a                           ; (C = 0)
.rl:        rr [hl]
            inc hl
            dec b
            jr nz, .rl
            pop hl
            pop af
            dec a
            jr nz, .rt
            ret
.left:      cpl
            inc a
            ld c, a
            ld a, [rp_w]                    ; HL = the last byte
            dec a
            add a, l
            ld l, a
.lt:        push hl
            ld a, [rp_w]
            ld b, a
            and a
.ll:        rl [hl]
            dec hl
            dec b
            jr nz, .ll
            pop hl
            dec c
            jr nz, .lt
            ret
; C = a pixel row of the box -> D = its shift (-3 .. 3), E = its lift (FF1's fx_line by element:
; FF2's bits: matter $01 a quake, bolt $08 tears, fire $02 heat, ice $80 a shiver, else a slow wave)
rp_off:     ld e, 0
            ld a, [rp_el]
            bit 0, a
            jr nz, .earth
            bit 3, a
            jr nz, .bolt
            bit 1, a
            jr nz, .fire
            bit 7, a
            jr nz, .ice
            ld a, [rp_ph]                   ; a slow wave, wide
            add a, a
            add a, a
            add a, c
            call .sin
            ld a, d                         ; (x 1.5)
            sra a
            add a, d
            ld d, a
            ret
.fire:      ld a, [rp_ph]                   ; heat: fast ripples
            ld b, a
            add a, a
            add a, b
            ld b, a
            ld a, c
            add a, a
            add a, b
.sin:       and 31
            add a, low(rp_sin)
            ld l, a
            ld h, high(rp_sin)
            ld d, [hl]
            ret
.ice:       ld a, [rp_ph]                   ; shiver: rows one pixel apart, flipping
            add a, c
            and 1
            ld d, 1
            ret z
            ld d, -1
            ret
.bolt:      ld a, c                         ; tears: 4-row bands jumping each pass
            and $FC
            ld b, a
            ld a, [rp_ph]
            swap a
            xor b
            ld l, a
            ld h, high(rp_rnd)
            ld d, [hl]
            ret
.earth:     ld d, 0                         ; quake: the picture up and down
            ld a, [rp_ph]
            and 1
            ld e, 2
            ret z
            ld e, -2
            ret
; HL = the map cell of the box's row rp_r, column rp_c
rp_cell:    ld a, [rp_y]
            ld hl, rp_r
            add a, [hl]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [rp_x]
            push hl
            ld hl, rp_c
            add a, [hl]
            pop hl
            add a, l
            ld l, a
            ld a, h
            adc a, $98
            ld h, a
            ret
; A = a cell -> NZ if it has a picture (HL = its byte in rp_bl, A its bit for rp_bit)
rp_has:     call rp_bit
            and [hl]
            ret
rp_bit:     ld b, a
            srl a
            srl a
            srl a
            add a, low(rp_bl)
            ld l, a
            ld h, high(rp_bl)
            ld a, b
            and 7
            ld b, a
            ld a, 1
            inc b
.s:         dec b
            ret z
            add a, a
            jr .s
; A = a cell -> HL = its kept pixels
rp_src:     swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ldh a, [is_cgb]
            and a
            ld a, high(RP_SRCC)
            jr nz, .c
            ld a, high(RP_SRCD)
.c:         add a, h
            ld h, a
            ret
; rowbuf -> cell rp_k's copy / HL -> cell A's copy
rp_put:     ld a, [rp_k]
            ld hl, rowbuf
rp_puth:    push hl
            ld b, a
            ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld a, b                         ; (the Color: VRAM bank 1, tile = the cell)
            call rp_tadr
            ld d, h
            ld e, l
            pop hl
            ld a, 1
            ldh [rVBK], a
            ld bc, 16
            call vram_copy
            xor a
            ldh [rVBK], a
            ret
.dmg:       ld a, b
            add a, low(RP_C)
            ld l, a
            ld h, high(RP_C)
            ld a, [hl]
            call rp_tadr
            ld d, h
            ld e, l
            pop hl
            ld bc, 16
            jp vram_copy
; A = a tile -> HL = its pixels ($8800 mode)
rp_tadr:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            bit 7, a
            jr nz, .hi
            ld a, h
            add a, $90
            ld h, a
            ret
.hi:        ld a, h
            add a, $80
            ld h, a
            ret
; VRAM byte at HL -> A / A -> VRAM at HL (outside drawing time)
rp_vrd:     di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, [hl]
            ei
            ret
rp_vwr:     push af
            di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            pop af
            ld [hl], a
            ei
            ret
; the preparation, a slice a frame (fx_wait; no frame runs long): the plain Game Boy counts the tiles on
; screen (rp_ty 0-4) and picks the copies' tiles (5); then each cell's pixels are kept and its copy made
; (RP_PCOPY: 4 picture cells a frame, the Color 8), and the cells go to the copies
rp_prep:    ld a, [rp_ty]
            cp RP_PCOPY
            jr nc, .cp
            cp 5
            jr z, .as
            and a
            jr nz, .t
            ld hl, rowbuf + 16
            ld bc, 256
            xor a
            call memset
            ld a, [rp_ty]
.t:         ld e, a                         ; (the rows of this slice)
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, .tab
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld h, d
            ld l, e
            call rp_tally
            ld hl, rp_ty
            inc [hl]
            ret
.tab:       dw $9800 + 32 * 6
            db 4
            dw $9800 + 32 * 10
            db 4
            dw $9800 + 32 * 14
            db 4
            dw $9800 + 32 * 24
            db 6
            dw $9C00
            db 6
.as:        call rp_assign
            jr nc, .no
            ld a, RP_PCOPY
            ld [rp_ty], a
            xor a
            ld [rp_k], a
            ld [rp_r], a
            ld [rp_c], a
            ret
.no:        xor a
            ld [rp_on], a
            ret
.cp:        ldh a, [is_cgb]
            and a
            ld a, 4
            jr z, .bd
            ld a, 8
.bd:        ld [rp_d], a
.sk:        ld a, [rp_k]                    ; each cell's pixels kept, its copy made as they are
            call rp_has
            jr z, .sz
            ldh a, [is_cgb]
            and a
            jr z, .so
            call rp_cell                    ; (the Color: the cell still shows its own tile)
            call rp_vrd
            jr .st
.so:        ld a, [rp_k]
            ld l, a
            ld h, high(RP_T)
            ld a, [hl]
.st:        call rp_tadr
            ld de, rowbuf
            ld b, 16
.sr:        call rp_vrd
            ld [de], a
            inc hl
            inc de
            dec b
            jr nz, .sr
            jr .sp
.sz:        ld hl, rowbuf
            ld bc, 16
            xor a
            call memset
.sp:        ld a, [rp_k]
            call rp_src
            ld d, h
            ld e, l
            ld hl, rowbuf
            ldh a, [is_cgb]
            ld c, a
            and a
            jr z, .s3
            di                              ; (WRAM bank 3: no stack until bank 1 again)
            ld a, 3
            ldh [rSVBK], a
.s3:        ld b, 16
.sc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .sc
            ld a, c
            and a
            jr z, .s1
            ld a, 1
            ldh [rSVBK], a
            ei
.s1:        ld a, [rp_k]
            call rp_has
            jr z, .nx
            call rp_put
            ld hl, rp_d
            dec [hl]
.nx:        ld hl, rp_k
            inc [hl]
            ld hl, rp_c
            inc [hl]
            ld a, [rp_w]
            cp [hl]
            jr nz, .bg
            xor a
            ld [hl], a
            ld hl, rp_r
            inc [hl]
            ld a, [rp_h]
            cp [hl]
            jr z, .dn
.bg:        ld a, [rp_d]
            and a
            jr nz, .sk
            ret
.dn:        ld a, 1                         ; the cells to the copies
            call rp_cells
            xor a
            ld [rp_ty], a
            ld [rp_ph], a
            ld a, 1
            ld [rp_on], a
            ret
; the plain Game Boy: a tile no cell shows for each picture cell (RP_C); the tiles counted on the
; battlefield (map rows 6-17), the top windows' rows (24-29) and the bottom windows ($9C00 rows 0-5)
; at rowbuf + 16; window tiles lent get their text sums forgotten (vwf.s draws them again). NC: too few
rp_assign:  xor a
            ld [rp_k], a                    ; the next cell
            ld c, a                         ; the next tile
.k:         ld a, [rp_k]
            ld hl, rp_n
            cp [hl]
            jr z, .ok
            call rp_has
            jr nz, .t
            ld a, [rp_k]                    ; (no picture: no copy)
            add a, low(RP_C)
            ld l, a
            ld h, high(RP_C)
            ld [hl], BS_MBLANK
            jr .kn
.t:         ld a, c                         ; the next free tile
            cp $E0
            ret nc
            cp BS_MBLANK
            jr z, .tn
            add a, low(rowbuf + 16)
            ld l, a
            ld a, high(rowbuf + 16)
            adc a, 0
            ld h, a
            ld a, [hl]
            and a
            jr z, .tk
.tn:        inc c
            jr .t
.tk:        ld a, [rp_k]
            add a, low(RP_C)
            ld l, a
            ld h, high(RP_C)
            ld [hl], c
            ld a, c
            cp $80
            jr c, .kc
            ld l, a                         ; (a window tile: its text sum forgotten)
            ld h, 0
            add hl, hl
            ld de, tsum
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], a
.kc:        inc c
.kn:        ld hl, rp_k
            inc [hl]
            jr .k
.ok:        scf
            ret
; B map rows from HL counted at rowbuf + 16
rp_tally:   push bc
            ld b, 32
.c:         call rp_vrd
            push hl
            add a, low(rowbuf + 16)
            ld l, a
            ld a, high(rowbuf + 16)
            adc a, 0
            ld h, a
            inc [hl]
            jr nz, .cx
            dec [hl]
.cx:        pop hl
            inc hl
            dec b
            jr nz, .c
            pop bc
            dec b
            jr nz, rp_tally
            ret

section bank BTL5_BANK, $7D00
rp_sin:     db 0, 0, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 0
            db 0, 0, -1, -1, -1, -2, -2, -2, -2, -2, -2, -2, -1, -1, -1, 0
section bank BTL5_BANK, $7E00
rp_rnd:     db 2, -3, 1, 3, -2, 0, -1, 2, 3, -3, -1, 1, 0, -2, 2, -1
            db -3, 1, 3, -1, 0, 2, -2, 3, 1, -3, -2, 0, 2, -1, 3, -2
            db 1, 0, -3, 2, -1, 3, 0, -2, 2, 1, -3, -1, 3, 0, -2, 1
            db -2, 3, 0, -1, 2, -3, 1, 2, -1, 0, 3, -2, 1, -3, 2, 0
            db 3, -1, -2, 1, 0, 2, -3, -1, 2, 3, 0, -2, 1, -1, 3, -3
            db 0, 2, -1, -3, 1, 3, -2, 0, -1, 2, 1, -3, 3, -2, 0, 1
            db -1, -2, 3, 0, 2, -1, 1, -3, 0, 3, -2, 2, -1, 1, -3, 2
            db 2, 1, -2, 3, -3, 0, -1, 1, 3, -2, 2, 0, -3, 1, -1, 3
            db 1, -3, 2, -2, 0, 3, -1, 2, -3, 1, 0, -1, 2, 3, -2, 0
            db -3, 0, 1, 2, -1, -2, 3, 1, 0, -3, 2, -1, 1, 3, -2, 2
            db 0, 3, -2, -1, 2, 1, -3, 0, 3, -1, -2, 2, 0, 1, -3, -1
            db 2, -1, 0, 3, -3, 2, 1, -2, -1, 3, 0, -3, 2, 1, -2, 0
            db -2, 1, 3, -3, 0, -1, 2, 3, -2, 1, -1, 0, 3, -3, 1, 2
            db 3, 0, -1, 2, -2, 1, -3, 0, 1, -2, 3, 2, -1, 0, -3, 1
            db -1, 2, 0, -3, 3, 1, -2, -1, 0, 2, -3, 3, 1, -1, 2, -2
            db 1, -2, 2, 0, -1, -3, 3, 1, -2, 0, 2, -1, -3, 3, 0, 2
