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

section bank BTL5_BANK, $4000
; ---- the top window: HL = the text (FF2 letter codes, 0 at the end; WRAM). Already shown: kept
bb_open:    ld a, [bb_dn]                   ; (closed for this action already: not again for its
            and a                           ;   next targets)
            ret nz
            ld a, [bb_on]
            cp 1
            ret z
            push hl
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
.wd:        ld a, 8 * BB_MAXT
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
            ld b, 18
            ld a, T_FRAME + 1
.t:         ld [hl+], a
            dec b
            jr nz, .t
            ld a, T_FRAME + 2
            ld [hl+], a
            ld a, T_FRAME + 3
            ld [hl+], a
            xor a                           ; each inked cell takes a free screen tile
            ld [bb_ids], a
            ld c, 0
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
            ld a, c
            cp BB_MAXT
            jr nz, .m
            ld a, T_FRAME + 4
            ld [hl+], a
            ld a, T_FRAME + 5
            ld [hl+], a
            ld b, 18
            ld a, T_FRAME + 6
.b:         ld [hl+], a
            dec b
            jr nz, .b
            ld a, T_FRAME + 7
            ld [hl], a
            ld hl, rowbuf + 160             ; to BG rows 24-26 (not shown yet)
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
