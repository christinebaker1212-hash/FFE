; ---- Sonic Pocket Adventure for Game Boy Color: the Trial Room (time_trial.c, best_times.c, rooms.c), bank TROOMB.
; The boards: words over the moving checkerboard, as the NGPC's second plane under its first. Every cell with a word
; on it, and each kind of plain one, is a tile whose one plane holds the squares, cut out where the word is, for the
; 16 phases of their way (trialroom.py Boards); the other plane stays. A phase is put together in WRAM (bdr_cmp), sent
; by general DMA over a few V-Blanks to the tile set not shown (LCDC bit 4: $9000 or $8000, both VRAM banks) and shown
; when the squares have moved on. The palettes: group A (the words), group B (the title, whose colour changes line by
; line; under it a second colour of words), in 3 or 2 shades of the squares' red along their diagonal; the details'
; picture has the last four, two of them given new colours before each of its rows.

BD_ENT     = $CA00                 ; the tiles: bank, source (its low byte: the phase's to be mixed in), destination's low
BD_RAM     = $CDD0                 ;   byte (4 each; 244 at most); the RAM code (304 bytes)
BD_BND     = $CD00                 ; the picture's bands: 16 bytes a row (13; a board with one has fewer tiles)
BD_INK     = $CF00                 ; the title's colour on each line (40 x 2)
BDV        = $CF50
bd_k       = BDV + 0               ; the board: 0 the act select, 1 the best times, 2 a top five, 3 the details
bd_ng      = BDV + 1               ;   its shades (3, 2)
bd_nl      = BDV + 2               ;   the title's lines
bd_hr      = BDV + 3               ;   its cell rows
bd_n       = BDV + 4               ; the tiles
bd_ev      = BDV + 5               ; the line interrupt's next event
bd_vc      = BDV + 6               ; the V-Blank last seen to
bd_p       = BDV + 7               ; the squares: their step (0-95), the fraction
bd_f       = BDV + 8
bd_sh      = BDV + 9               ; the phase shown, the hidden set's, the one in WRAM
bd_hp      = BDV + 10
bd_wp      = BDV + 11
bd_hid     = BDV + 12              ; the hidden set whole
bd_w       = BDV + 13              ; the WRAM's whole
bd_ui      = BDV + 14              ; tiles sent, put together (0, 128)
bd_ci      = BDV + 15
bd_new     = BDV + 16              ; a board being made: 1, 3 its map up, 2 its attributes too: shown next
bd_t0      = BDV + 17              ; the step's first frame
bd_g       = BDV + 18              ; (bd_txt: the group: 0, FLG_B)
bd_gx      = BDV + 19              ; (bd_build's cell)
bd_gy      = BDV + 20
bd_rq      = BDV + 21              ; rows whose attributes changed (2: row + 1, 0 none)
bd_rb      = BDV + 24              ; (the reds: 16 bytes)
bd_tk      = BDV + 40              ; the screen's sprites (2: a routine)
TMV        = $CF80                 ; the rooms' (64)
tm_mode    = TMV + 0               ; 0 TIME TRIAL, 1 ADVANCED
tm_act     = TMV + 1
tm_last    = TMV + 2               ; the last act open (GetLastTrialAct)
tm_pic     = TMV + 3               ; the picture (0 FINAL, 1-6 the zones)
tm_fr      = TMV + 4               ; the marks' frame, its steps left
tm_ft      = TMV + 5
tm_os      = TMV + 6               ; the next sprite (OAMBUF's low byte)
tm_ch      = TMV + 7               ; chosen: steps left (0: not)
tm_cb      = TMV + 8               ; the cursor's blink: shown, steps left
tm_cs      = TMV + 9
tm_yo      = TMV + 10              ; the list's place (8 lower without FINAL)
tm_t       = TMV + 12              ; a time (3), the next goal (3)
tm_gl      = TMV + 15
tm_rk      = TMV + 18              ; the acts' ranks (13; 5: closed)
tm_s       = TMV + 32              ; (a text: 16)
tm_pg      = TMV + 48              ; the best times' page (0 the player's, 1 all)
tm_new     = TMV + 49              ; a top five: the new time's place; $FF: looked through
tm_bl      = TMV + 50              ; its blink: steps left, on
tm_bo      = TMV + 51
tm_dm      = TMV + 52              ; the duel's act select: 1 SONIC RUSH, 2 GET THE RINGS; 0 a trial's
tm_dp      = TMV + 53              ; the rings': the line (0-5)

WB_CMP     = 3                     ; WRAM banks: the phase put together; the tiles by block, place and shade; the cells, the
WB_HSH     = 4                     ;   maps; the save's copy
WB_CEL     = 6
WB_SAV     = 2
CELLS      = $D000                 ; 20 x 19 words: a block, bit 14 plain, bit 15 group B
BMAP       = $D300                 ; the map in rows of 32, its attributes
BATT       = $D580
FLG_B      = $80
FLG_P      = $40

section bank TROOMB, $4000
trm_still:  incbin_bytes TRM_STILL          ; (the blocks' still planes: 8 bytes each)

; ---- frames
bd_scr:     ld a, SCR_BANK
            jp far_call
; a frame: the V-Blank's work once, a part of the next phase put together if the frame has time
bd_fr:      ld a, [bd_vc]
            ld b, a
            call wait_chg
.v:         ld [bd_vc], a
            ldh a, [rLY]                    ; (late: this one's work in the next)
            cp 144
            jr c, bd_fr
            cp 148
            jr nc, bd_fr
            call bd_up1
            ld hl, scr_vbl
            call bd_scr
            call bd_up2
            call read_pad
            ld a, [bd_w]
            and a
            ret nz
            ldh a, [rLY]
            cp 98
            jr c, bd_comp
            cp 144
            ret c
; half of the next phase
bd_comp:    ld a, [bd_ci]
            ld b, a
            and a
            jr nz, .s
            ld a, [bd_hid]                  ; (the next one: after the hidden set's)
            and a
            ld a, [bd_hp]
            jr nz, .h
            ld a, [bd_new]                  ; (a new board: the squares' own)
            and a
            ld a, [bd_p]
            jr nz, .f1
            ld a, [bd_sh]
.h:         inc a
.f1:        and 15
            ld [bd_wp], a
.s:         ld a, [bd_wp]
            add a, a
            add a, a
            add a, a
            ld [BD_RAM + bdr_cmp.x - bd_ram + 1], a
            ld a, [bd_n]                    ; the end: the tiles' or 128
            bit 7, b
            jr nz, .e
            cp 129
            jr c, .e
            ld a, 128
            ld c, a
            xor a                           ; (not whole yet)
            jr .e1
.e:         ld c, a
            ld a, 1
.e1:        push af
            ld l, c
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, l
            ld [BD_RAM + bdr_cmp.e - bd_ram + 1], a
            ld a, h
            add a, high(BD_ENT)
            ld [BD_RAM + bdr_cmp.f - bd_ram + 1], a
            ld de, BD_ENT
            ld a, $D0
            bit 7, b
            jr z, .g
            ld d, high(BD_ENT) + 2
            ld a, $D8
.g:         ld b, a
            ld c, 0
            ldh a, [rSVBK]
            push af
            ld a, WB_CMP
            ldh [rSVBK], a
            call BD_RAM + bdr_cmp - bd_ram
            pop af
            ldh [rSVBK], a
            pop af
            and a
            jr nz, .d
            ld a, 128
            ld [bd_ci], a
            ret
.d:         ld [bd_w], a
            xor a
            ld [bd_ci], a
            ret
; the V-Blank's start: the next phase, or the new board, shown
bd_up1:     ld a, [bd_new]
            and a
            jr z, .o
            cp 2
            ret nz
            xor a                           ; (its map too)
            ld [bd_new], a
            ld b, $18
            jr .f
.o:         ld a, [bd_hid]
            and a
            ret z
            ld a, [bd_p]
            and 15
            ld b, a
            ld a, [bd_sh]
            cp b
            ret z
            ld b, $10
.f:         ldh a, [rLCDC]
            xor b
            ldh [rLCDC], a
            ld a, [bd_hp]
            ld [bd_sh], a
            xor a
            ld [bd_hid], a
            ld [bd_ui], a
            ret
; its rest: rows' attributes, then the tiles to the hidden set, as many as it has time for; a new board's map
bd_up2:     ldh a, [rSVBK]
            push af
            ld hl, bd_rq
            call .row
            inc l
            call .row
            ld a, [bd_hid]
            and a
            jr nz, .m
            ld a, [bd_w]
            and a
            jr z, .x
            ld a, WB_CMP
            ldh [rSVBK], a
.t:         ldh a, [rLY]                    ; (13 blocks a line)
            cp 144
            jr c, .x
            ld b, a
            ld a, 152
            sub b
            jr c, .x
            jr z, .x
            ld b, a
            add a, a
            add a, b
            add a, a
            add a, a
            add a, b
            ld b, a
            ld a, [bd_ui]                   ; the tiles left, in this VRAM bank
            ld c, a
            ld a, [bd_n]
            bit 7, c
            jr nz, .l
            cp 129
            jr c, .l
            ld a, 128
.l:         sub c
            jr z, .end
            cp b
            jr nc, .n
            ld b, a
.n:         ld a, c                         ; the source, the destination
            swap a
            ld d, a
            and $F0
            ldh [rHDMA2], a
            ld a, d
            and $0F
            or $D0
            ldh [rHDMA1], a
            ld a, c
            rlca
            and 1
            ldh [rVBK], a
            ld a, d
            and 7
            ld d, a
            ldh a, [rLCDC]                  ; (bit 4: $8000 shown: $9000 the hidden)
            and $10
            or $80
            or d
            ldh [rHDMA3], a
            ld a, c
            swap a
            and $F0
            ldh [rHDMA4], a
            ld a, c
            add a, b
            ld [bd_ui], a
            ld a, b
            dec a
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld a, [bd_ui]
            ld hl, bd_n
            cp [hl]
            jr nz, .t
.end:       ld a, [bd_wp]
            ld [bd_hp], a
            ld a, 1
            ld [bd_hid], a
            xor a
            ld [bd_w], a
.x:         pop af
            ldh [rSVBK], a
            ret
.m:         ldh a, [rLY]                    ; a new board's tiles are up: its map, the attributes (a V-Blank
            cp 144                          ;   each)
            jr c, .x
            cp 148
            jr nc, .x
            ld a, [bd_new]
            cp 1
            jr z, .m1
            cp 3
            jr nz, .x
            ld hl, BATT
            ld bc, $0102
            jr .m2
.m1:        ld hl, BMAP
            ld bc, $0003
.m2:        ld a, WB_CEL
            ldh [rSVBK], a
            ld a, b
            ldh [rVBK], a
            call .mp
            xor a
            ldh [rVBK], a
            ld a, c
            ld [bd_new], a
            jr .x
.mp:        ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ldh a, [rLCDC]
            cpl
            rrca
            and 4
            or $98
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, 37
            ldh [rHDMA5], a
            ret
; the row [HL] - 1's attributes
.row:       ld a, [hl]
            and a
            ret z
            ld [hl], 0
            dec a
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld bc, BATT
            add hl, bc
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ldh a, [rLCDC]
            rrca
            and 4
            or $98
            or d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, WB_CEL
            ldh [rSVBK], a
            ld a, 1
            ldh [rVBK], a
            ldh [rHDMA5], a                 ; (2 blocks)
            xor a
            ldh [rVBK], a
            pop hl
            ret

; a step: two frames from the last one's end; the squares on, the music's delay, the keys pressed -> A, sv_sp
bd_step:    call .oam
.w:         call bd_fr
            ld a, [bd_t0]
            ld b, a
            ldh a, [vbl_cnt]
            sub b
            cp 2
            jr c, .w
            ldh a, [vbl_cnt]
            ld [bd_t0], a
            ld hl, scr_tick
            call bd_scr
            call bd_move
            ld hl, scr_key1
            jp bd_scr
.oam:       ld hl, bd_tk
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
bd_wait:    push bc
            call bd_step
            pop bc
            dec b
            jr nz, bd_wait
            ret
; the squares a step on ($A0 / $100 pixels; back after 96), their reds
bd_move:    ld hl, bd_f
            ld a, [hl]
            add a, $A0
            ld [hl], a
            ret nc
            ld hl, bd_p
            ld a, [hl]
            inc a
            cp 96
            jr c, .k
            xor a
.k:         ld [hl], a
            call bd_reds
bd_lit:     ld hl, fade_set
            jp bd_scr
bd_reds:    ld a, TRMB_D
            ld [sv_bk], a
            ld a, [bd_p]
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld de, trm_reds
            add hl, de
            ld de, bd_rb
            ld bc, 16
            call dcopy
            ld a, [bd_ng]
            cp 3
            jr nz, .two
            ld hl, bd_rb                    ; A: both its reds; B: the first (the title), the second for under it
            ld de, pal_tgt + 2
            ld b, 3
.a:         push hl
            call .cp
            call .cp
            ld a, e
            add a, 4
            ld e, a
            pop hl
            push de
            ld a, e
            add a, 16
            ld e, a
            call .cp
            ld a, b                         ; (OBJ palette 7: colours 0-2)
            cpl
            add a, 4
            add a, a
            add a, low(pal_tgt) + 120
            ld e, a
            call .cp
            pop de
            dec b
            jr nz, .a
            ret
.two:       ld hl, bd_rb + 12
            ld de, pal_tgt + 2
            call .tw
            ld de, pal_tgt + 10
.tw:        push hl
            call .cp
            pop hl
            ld a, e
            add a, 14
            ld e, a
.cp:        ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ret

; ---- fades
bd_in:      ld a, 1
            jr bd_fade
bd_out:     ld a, -1
bd_fade:    ld b, 15
.l:         push bc
            push af
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            call bd_lit
            call bd_lnc
            call bd_step
            pop af
            pop bc
            dec b
            jr nz, .l
            ret
; the title's colours, the picture's bands at the fade's level
bd_lnc:     ld a, [bd_k]                    ; (n x 2 bytes a level)
            add a, a
            add a, a
            ld hl, trm_bt + 2
            call bd_ix
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [bd_nl]
            add a, a
            ld c, a
            ld b, 0
            ld a, [sv_lvl]
            and a
            jr z, .g
.l:         add hl, bc
            dec a
            jr nz, .l
.g:         ld a, TRMB_D
            ld [sv_bk], a
            ld de, BD_INK
            call dcopy
            ld a, [bd_k]
            cp 3
            ret nz
            ld a, [tm_pic]
            call bd_pic
            ld a, [hl+]                     ; (its bands: + 208 a level)
            ld [sv_bk], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, 208
            ld a, [sv_lvl]
            and a
            jr z, .h
.m:         add hl, bc
            dec a
            jr nz, .m
.h:         ld de, BD_BND
            jp dcopy
; HL = the picture A's record: the bands' bank, place; the rest's bank, place, tiles
bd_pic:     ld c, a
            add a, a
            add a, a
            add a, a
            sub c
            ld hl, trm_pic
bd_ix:      add a, l
            ld l, a
            ret nc
            inc h
            ret

; ---- a board opened: the kind A. Black, the interrupts' routines, the palettes, the sprites' tiles; the caller then
; makes its cells (bd_tpl, bd_txt ..) and shows it (bd_build, bd_in)
bd_open:    ld [bd_k], a
            add a, a
            add a, a
            ld hl, trm_bt
            call bd_ix
            ld a, [hl+]                     ; the title's lines, the shades << 4 | its rows
            ld [bd_nl], a
            ld a, [hl]
            ld b, a
            and $0F
            ld [bd_hr], a
            ld a, b
            swap a
            and $0F
            ld [bd_ng], a
            call bd_blk
            di
            ld hl, bd_ram
            ld de, BD_RAM
            ld bc, bd_ram_end - bd_ram
            call memcpy
            ld a, [bd_ng]                   ; (B's first colour 3: palette NG)
            ld [BD_RAM + bdr_stat.c - bd_ram + 1], a
            add a, a
            add a, a
            add a, a
            add a, $86
            ld [BD_RAM + bdr_stat.i - bd_ram + 1], a
            sub 2
            ld [BD_RAM + bdr_stat.j - bd_ram + 1], a
            ld a, [bd_nl]
            dec a
            ld [BD_RAM + bdr_stat.n - bd_ram + 1], a
            ld a, [bd_k]                    ; (the details: 152 lines, shown from the fifth on)
            cp 3
            ld a, 35
            ld b, 4
            jr z, .p
            ld a, 200
            ld b, 0
.p:         ld [BD_RAM + bdr_stat.p - bd_ram + 1], a
            ld a, $C3
            ld [stat_vec], a
            ldh [vbl_vec], a
            ld a, low(BD_RAM + bdr_stat - bd_ram)
            ld [stat_vec + 1], a
            ld a, high(BD_RAM + bdr_stat - bd_ram)
            ld [stat_vec + 2], a
            ld a, low(BD_RAM + bdr_vbl - bd_ram)
            ldh [vbl_vec + 1], a
            ld a, high(BD_RAM + bdr_vbl - bd_ram)
            ldh [vbl_vec + 2], a
            ld a, 200
            ldh [rLYC], a
            ld a, 1                         ; (no title yet: the first V-Blank sets it)
            ld [bd_ev], a
            xor a
            ld [sv_hc], a                   ; (no per-line program: scr.s)
            ld [sv_hc + 1], a
            ld [sv_hcw], a
            ld [sv_hcon], a                 ; (after an act: the level's data there; hc_sw would take the vectors back)
            ld [sv_nq], a
            ldh [rSCX], a
            ld [bd_p], a
            ld [bd_f], a
            ld [bd_sh], a
            ld [bd_hid], a
            ld [bd_w], a
            ld [bd_ci], a
            ld [bd_ui], a
            ld [bd_new], a
            ld [bd_rq], a
            ld [bd_rq + 1], a
            ldh a, [vbl_cnt]
            ld [bd_vc], a
            ld [bd_t0], a
            ld a, b
            ldh [rSCY], a
            ld [sv_scy], a
            ldh a, [rLCDC]                  ; (main.s vbl_isr takes bit 0 away, the act results the sprites)
            and %11011111
            or 3
            ldh [rLCDC], a
            ei
            ld a, TRMB_D                    ; the palettes (still black): the board's 64 bytes, its second B's
            ld [sv_bk], a
            ld a, [bd_k]
            ld hl, trm_pals
            ld de, 72
            and a
            jr z, .g
.m:         add hl, de
            dec a
            jr nz, .m
.g:         ld de, pal_tgt
            ld bc, 64
            call dcopy
            ld de, pal_tgt + 120
            ld bc, 8
            call dcopy
            ld hl, trm_opal
            ld de, pal_tgt + 64
            ld bc, 56
            call dcopy
            call bd_reds
            call bd_lnc
            ld a, TRMB_D                    ; the sprites' tiles
            ld [sv_bk], a
            ld hl, trm_ot
            ld de, $8800
            ld bc, TRM_OTN
            xor a
            jp bd_vcp
; BC bytes (16s) of bank sv_bk at HL -> DE of VRAM bank A, 1 KB a V-Blank
bd_vcp:     ldh [rVBK], a
.l:         ldh a, [rLY]
            cp 144
            jr c, .l
            cp 148
            jr nc, .l
            ld a, h
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            push bc
            push hl
            push de
            ld a, b
            cp 4
            ld a, 63
            jr nc, .n
            ld a, c                         ; (BC / 16 - 1)
            swap a
            and $0F
            ld e, a
            ld a, b
            swap a
            or e
            dec a
.n:         ld e, a
            ld bc, 0
            call dcopy
            pop de
            pop hl
            pop bc
            ld a, h
            add a, 4
            ld h, a
            ld a, d
            add a, 4
            ld d, a
            ld a, b
            sub 4
            jr c, .x
            ld b, a
            or c
            jr nz, .l
.x:         xor a
            ldh [rVBK], a
            ret

; black at once, no sprites (SetEmptyWindow); the sprites' routine none
bd_blk:     ld a, low(bd_none)
            ld [bd_tk], a
            ld a, high(bd_none)
            ld [bd_tk + 1], a
            xor a
            ld [sv_lvl], a
            ld hl, fade_set
            call bd_scr
            call bd_none
            ld hl, scr_frame
            jp bd_scr
bd_none:    ld hl, OAMBUF
            ld bc, 160
            jp memclr
; the levels' and screens' interrupts back (behind black), the BG map and tiles as scr_load has them
bd_close:   call bd_blk
            di
            ld a, $C3
            ld [stat_vec], a
            ldh [vbl_vec], a
            ld a, low(stat_isr)
            ld [stat_vec + 1], a
            ld a, high(stat_isr)
            ld [stat_vec + 2], a
            ld a, low(vbl_isr)
            ldh [vbl_vec + 1], a
            ld a, high(vbl_isr)
            ldh [vbl_vec + 2], a
            ld a, HUD_TOP
            ldh [rLYC], a
            reti

; ---- a board's cells
; the template A into CELLS
bd_tpl:     ld hl, trm_cells
            ld de, 760
            and a
            jr z, .g
.m:         add hl, de
            dec a
            jr nz, .m
.g:         ld a, TRMB_C
            ld [sv_bk], a
            ldh a, [rSVBK]
            push af
            ld a, WB_CEL
            ldh [rSVBK], a
            ld de, CELLS
            ld bc, 760
            call dcopy
            pop af
            ldh [rSVBK], a
            ret
; HL = the cell (C, B)'s place
bd_at:      ld a, b                         ; (20 B + C) x 2
            add a, a
            add a, a
            add a, b
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, c
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         add hl, hl
            ld a, h
            add a, high(CELLS)
            ld h, a
            ret
; the letter A at (C, B), group bd_g; C on
bd_ch:      push hl
            push de
            push bc
            sub $20
            ld hl, trm_ci
            ld de, TRM_FONT
            ld b, a
            ld a, [bd_g]                    ; (bit 0: the details' blue-edged ones)
            rra
            ld a, b
            jr nc, .b
            ld hl, trm_cb
            ld de, TRM_FONTB
.b:         pop bc
            push bc
            call bd_ix
            ld a, [hl]
            ld h, d
            ld l, e
            cp $FF                          ; (none: the plain checkerboard)
            ld e, a
            ld d, 0
            jr nz, .f
            ld hl, FLG_P << 8
            ld e, 0
.f:         add hl, de                      ; font + 4 code + ((C - B) & 3)
            add hl, de
            add hl, de
            add hl, de
            ld a, c
            sub b
            and 3
            or l
            ld l, a
            pop bc
            ld a, [bd_g]
            and FLG_B
            bit 6, h
            jr nz, .p
            or h
            ld h, a
.p:         ld d, h
            ld e, l
            call bd_at
            call bd_put
            inc c
            pop de
            pop hl
            ret
; DE into the cell at HL, HL on
bd_put:     ldh a, [rSVBK]
            push af
            ld a, WB_CEL
            ldh [rSVBK], a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            pop af
            ldh [rSVBK], a
            ret
; the text at HL (0: its end) at (C, B)
bd_txt:     ld a, [hl+]
            and a
            ret z
            call bd_ch
            jr bd_txt
; the cells (C, B) .. E of them: group A (FLG_B or 0; the plain ones stay)
bd_grp:     ld d, a
            call bd_at
            ldh a, [rSVBK]
            push af
            ld a, WB_CEL
            ldh [rSVBK], a
.l:         inc hl
            bit 6, [hl]
            jr nz, .n
            ld a, [hl]
            and $7F
            or d
            ld [hl], a
.n:         inc hl
            dec e
            jr nz, .l
            pop af
            ldh [rSVBK], a
            ret

; ---- the board shown: its cells' tiles, the first phase and the map to the hidden set and map, then shown
bd_build:   xor a                           ; (the phases going on: stopped)
            ld [bd_rq], a
            ld [bd_rq + 1], a
            ld [bd_w], a
            ld [bd_ci], a
            ld [bd_ui], a
            ld [bd_hid], a
            inc a
            ld [bd_w], a                    ; (none put together under this)
            ld [bd_new], a
            ldh a, [rSVBK]
            push af
            ld a, WB_HSH
            ldh [rSVBK], a
            ld hl, $D000
            ld bc, $1000
            call memclr
            xor a
            ld [bd_n], a
            ld [bd_gy], a
            ld de, CELLS
            ld hl, BMAP
.r:         xor a
            ld [bd_gx], a
.c:         ld a, WB_CEL
            ldh [rSVBK], a
            ld a, [de]
            inc de
            ld c, a
            ld a, [de]
            inc de
            ld b, a
            push de
            push hl
            ld a, [bd_gy]                   ; E: its palette << 1 | the red (trm_grp, by the diagonal)
            ld hl, bd_gx
            add a, [hl]
            ld e, a
            ld d, 0
            ld a, [bd_ng]
            cp 3
            ld hl, trm_grp
            jr z, .g3
            ld hl, trm_grp + 40
.g3:        add hl, de
            ld e, [hl]
            bit 7, b
            jr z, .a
            ld a, [bd_ng]                   ; (group B)
            add a, a
            add a, e
            ld e, a
            ld a, [bd_gy]                   ; (the title's: the first red)
            ld hl, bd_hr
            cp [hl]
            jr nc, .a
            res 0, e
.a:         ld l, c                         ; its place in the table: the block << 2 | cx & 1 << 1 | the red
            ld a, b
            and 3
            ld h, a
            add hl, hl
            add hl, hl
            ld a, [bd_gx]
            and 1
            add a, a
            or l
            ld l, a
            ld a, e
            and 1
            or l
            ld l, a
            ld a, h
            or $D0
            ld h, a
            ld a, WB_HSH
            ldh [rSVBK], a
            ld a, [hl]
            and a
            call z, .new
            dec a
            ld c, a                         ; the map's byte, the attribute
            and $7F
            ld b, a
            ld a, c
            rlca
            and 1
            rlca
            rlca
            rlca
            srl e
            or e
            ld c, a
            ld a, WB_CEL
            ldh [rSVBK], a
            pop hl
            ld a, b
            ld [hl], a
            push hl
            ld de, BATT - BMAP
            add hl, de
            ld [hl], c
            pop hl
            inc hl
            pop de
            ld a, [bd_gx]
            inc a
            ld [bd_gx], a
            cp 20
            jr nz, .c
            ld bc, 12
            add hl, bc
            ld a, [bd_gy]
            inc a
            ld [bd_gy], a
            cp 19
            jr nz, .r
            ld a, [bd_k]                    ; (the details: the picture over it)
            cp 3
            call z, bd_pmap
            pop af
            ldh [rSVBK], a
            xor a
            ld [bd_w], a
.w:         call bd_fr
            ld a, [bd_new]
            and a
            jr nz, .w
            ret
; a new tile: the block BC (cx, its shade E & 1), its number + 1 at [HL] and in A
.new:       ld a, [bd_n]
            inc a
            ld [bd_n], a
            ld [hl], a
            push af
            push de
            dec a
            ld d, a
            ld l, a                         ; the entry: 4 a tile
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, h
            add a, high(BD_ENT)
            ld h, a
            ld a, b                         ; its bank
            and 3
            add a, a
            bit 7, c
            jr z, .nb
            inc a
.nb:        add a, TRMB_M
            ld [hl+], a
            ld a, c                         ; the source's low byte: the block's low bit, cx's (the phase's half)
            rrca
            and $80
            ld b, a
            ld a, [bd_gx]
            and 1
            rrca
            rrca
            or b
            ld [hl+], a
            ld a, c
            and $7F
            rrca
            and $3F
            or $40
            ld [hl+], a
            ld a, d                         ; the destination's
            swap a
            and $F0
            ld b, a
            ld a, e
            and 1
            or b
            ld [hl], a
            ld a, d                         ; the still plane: the other one
            swap a
            and $0F
            or $D0
            ld d, a
            ld a, b
            or 1
            bit 0, e
            jr z, .st
            dec a
.st:        ld e, a
            pop hl                          ; (DE as it was: the block's high bits are in the entry's bank)
            push hl
            push de
            ld a, [bd_n]
            dec a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, h
            add a, high(BD_ENT)
            ld h, a
            ld a, [hl]                      ; block = bank x 128 + low 7 bits
            sub TRMB_M
            ld h, a
            ld l, 0
            srl h
            rr l
            ld a, c
            and $7F
            or l
            ld l, a
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, trm_still
            add hl, de
            pop de
            ld a, WB_CMP
            ldh [rSVBK], a
            ld b, 8
.s:         ld a, [hl+]
            ld [de], a
            inc e
            inc e
            dec b
            jr nz, .s
            pop de
            pop af
            ret
; the picture's cells (9 x 14 at (1, 4)): tiles 128 on, bank 1
bd_pmap:    ld a, [tm_pic]
            call bd_pic
            ld de, 3
            add hl, de
            ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, BMAP + 4 * 32 + 1
            call .p
            ld de, BATT + 4 * 32 + 1
.p:         ld a, 14
.l:         push af
            ld bc, 9
            call dcopy
            ld a, e
            add a, 32 - 9
            ld e, a
            jr nc, .n
            inc d
.n:         pop af
            dec a
            jr nz, .l
            ret

; the row B's letters in group A from now on (a line moved to): its attributes in the next V-Blank
bd_line:    push bc
            ld d, a
            ldh a, [rSVBK]
            push af
            ld a, WB_CEL
            ldh [rSVBK], a
            ld c, 0
            call bd_at
            push hl
            ld l, b                         ; its attributes
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, BATT
            add hl, bc
            ld b, h
            ld c, l
            pop hl
            ld e, 20
.l:         inc hl
            bit 6, [hl]
            jr nz, .n
            ld a, [hl]
            and $80
            cp d
            jr z, .n
            ld a, [hl]
            xor $80
            ld [hl], a
            push hl
            ld hl, bd_ng
            rlca
            ld a, [bc]
            jr c, .up
            sub [hl]
            jr .s
.up:        add a, [hl]
.s:         ld [bc], a
            pop hl
.n:         inc hl
            inc bc
            dec e
            jr nz, .l
            pop af
            ldh [rSVBK], a
            pop bc
            ld hl, bd_rq
            ld a, [hl]
            and a
            jr z, .q
            inc l
.q:         ld a, b
            inc a
            ld [hl], a
            ret

; ---- the RAM code (copied to BD_RAM; its own bank is not mapped when it runs)
bd_ram:
; the tiles at DE (BD_ENT ..) of the phase into the WRAM bank mapped, from BC on
bdr_cmp:    ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [cur_rb]
            push af
.l:         ld a, [de]
            inc e
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [de]
            inc e
.x:         xor 0                           ; (the phase x 8)
            ld l, a
            ld a, [de]
            inc e
            ld h, a
            ld a, [de]
            inc de
            ld c, a
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl+]
            ld [bc], a
            inc c
            inc c
            ld a, [hl]
            ld [bc], a
            ld a, e                         ; (16 tiles a page)
            and $3F
            jr nz, .d
            inc b
.d:         ld a, e
.e:         cp 0                            ; (the end)
            jr nz, .l
            ld a, d
.f:         cp 0
            jr nz, .l
            xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; a line's interrupt: 0 the title: B's colour 3 on each of its lines, then B's own colours; the music's frame. Then the
; picture's rows: two of its palettes before each
bdr_stat:   push af
            push bc
            push de
            push hl
            ld a, [bd_ev]
            and a
            jr nz, .bnd
            ld hl, BD_INK + 2
.n:         ld b, 0
.l:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            call BD_RAM + .hb - bd_ram
.c:         ld c, 3
.i:         ld a, 0
.p1:        ldh [rBCPS], a
            ld a, e
            ldh [rBCPD], a
            ld a, d
            ldh [rBCPD], a
            ldh a, [rBCPS]
            add a, 6
            dec c
            jr nz, .p1
            dec b
            jr nz, .l
            ld hl, pal_cur + 126
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld l, low(pal_cur) + 120
            call BD_RAM + .hb - bd_ram
            ld a, [bd_ng]
            ld c, a
.j:         ld a, 0
.p2:        ldh [rBCPS], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, e
            ldh [rBCPD], a
            ld a, d
            ldh [rBCPD], a
            ldh a, [rBCPS]
            add a, 4
            dec c
            jr nz, .p2
.p:         ld a, 0
            ldh [rLYC], a
            ld a, 1
            ld [bd_ev], a
            pop hl
            pop de
            pop bc
            xor a
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            ret
.bnd:       ld l, a                         ; row A: 16 bytes at BD_BND + 16 (A - 1)
            swap a
            sub 16
            ld h, high(BD_BND)
            bit 0, l
            ld l, a
            ld a, $80 + 48                  ; (odd rows: palettes 6, 7)
            jr nz, .o
            ld a, $80 + 32
.o:         ldh [rBCPS], a
            ld c, low(rBCPD)
            ld b, 8
            call BD_RAM + .hb - bd_ram
.b:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .b
            ld hl, bd_ev
            inc [hl]
            ldh a, [rLYC]
            add a, 8
            ldh [rLYC], a
            pop hl
            pop de
            pop bc
            pop af
            reti
.hb:        ldh a, [rSTAT]                  ; the line's drawing over
            and 3
            cp 3
            jr nz, .hb
.h2:        ldh a, [rSTAT]
            and 3
            jr nz, .h2
            ret
; the V-Blank: the first line's palettes, B's and the picture's
bdr_vbl:    push af
            push bc
            push hl
            ld hl, vbl_cnt
            inc [hl]
            xor a
            ld [bd_ev], a
            ldh [rLYC], a
            ld a, [bd_ng]
            add a, a
            add a, a
            add a, a
            ld l, a
            or $80
            ldh [rBCPS], a
            ld a, l
            sub 64
            cpl
            inc a
            ld b, a
            ld a, l
            add a, low(pal_cur)
            ld l, a
            ld h, high(pal_cur)
.l:         ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .l
            pop hl
            pop bc
            pop af
            reti
bd_ram_end:

; ==== the rooms
; the Trial Room (scr.s room_sel), back at Room Select with B
; back from a trial's act (scr.s tra_go): cleared (its time kept: sav_trt) or not
tra_main:   ld a, [cur_level]
            add a, LVL_BASE
            ld [tm_act], a
            ld a, [gmode]
            and 3
            dec a
            ld [tm_mode], a
            xor a
            ld [gmode], a
            call tm_get
            ld a, [gm_top]                  ; r1F: among the five best: those, the new one blinking; then the act's
            cp 5                            ;   menu
            jr nc, .mn
            ld [tm_new], a
            call tm_top
.mn:        ld hl, tr_men                   ; r12: TRY AGAIN, CHANGE ACT (back where the trial began), QUIT
            call tm_far
            ld a, c
            and a
            jp z, tm_play
            dec a
            jr nz, .q
            ld a, [gm_from]
            and a
            jr z, trm_go.sel
            dec a
            jr z, trm_go.bst
            call tm_t5l
            jr trm_go.rkm
.q:         ld a, [tm_mode]
            ld b, a
            jr trm_go.m
trm_go:     ld e, SV_NAME                   ; (no name yet: r11 first; B there: back)
            ld hl, sav_rd
            call tm_far
            and a
            call z, ne_main
            ret c
            call tm_get
            ld b, 0
.m:         ld d, 0
            call .pm
            ret c
            cp 3
            jr nc, .rk
            dec a
            ld [tm_mode], a
            xor a
            ld [tm_act], a
.sel:       call tm_sel
            ld a, [tm_mode]
            ld b, a
            jr .m
.rk:        ld b, 0
.r:         ld d, 1
            call .pm
            ld b, 2
            jr c, .m
            dec a
            cp 2
            jr nc, .r2
            ld [tm_mode], a
.bst:       call tm_list                    ; the best times
.rkm:       ld a, [tm_mode]
.rb:        ld b, a
            jr .r
.r2:        cp 3
            jr nz, .rb                      ; (TOP 5 UPDATE: the link cable's)
            ld hl, tr_trl                   ; the trials' data gone: Room Select; else back
            call tm_far
            dec c
            ret z
            ld a, 3
            jr .rb
.pm:        push bc                         ; (its line 0's palettes stand where the rooms' variables do: HC_ST)
            push de
            call .sv
            call memcpy
            ld a, 1
            ldh [rSVBK], a
            pop de
            pop bc
            ld hl, trm_pm
            call bd_scr
            push af
            call .sv
            ld h, d
            ld l, e
            ld de, TMV
            call memcpy
            ld a, 1
            ldh [rSVBK], a
            pop af
            ret
.sv:        ld a, WB_SAV
            ldh [rSVBK], a
            ld hl, TMV
            ld de, $DFC0
            ld bc, 64
            ret

; a screen of trial.s (HL)
tm_far:     ld a, SAVEB
            jp far_call
; the save's copy, the last act open
tm_get:     ldh a, [rSVBK]
            push af
            ld a, WB_SAV
            ldh [rSVBK], a
            ld hl, sav_get
            ld a, SAVEB
            call far_call
            ld a, [$D000 + SV_CLR]
            cp 13
            ld b, 12
            jr nc, .s
            cp 12
            jr c, .l
            ld a, [$D000 + SV_SEEN]
            and 1
            jr nz, .s
            ld a, 12
.l:         and a
            jr z, .z
            dec a
.z:         ld b, a
.s:         ld a, b
            ld [tm_last], a
            pop af
            ldh [rSVBK], a
            ret
; the act A's time (tm_mode) -> tm_t, its rank -> A (CompareRankTime: 0 platinum .. 4 none), the next goal -> tm_gl
tm_rank:    ld c, a
            ld hl, $D000 + SV_TT
            ld de, trm_goal
            ld a, [tm_mode]
            and a
            jr z, .t
            ld l, SV_ADV
            ld de, trm_goal + 14 * 12
.t:         ld b, 0
            add hl, bc
            add hl, bc
            add hl, bc
            add hl, bc
            ldh a, [rSVBK]
            push af
            ld a, WB_SAV
            ldh [rSVBK], a
            ld a, [hl+]
            ld [tm_t], a
            ld a, [hl+]
            ld [tm_t + 1], a
            ld a, [hl]
            ld [tm_t + 2], a
            pop af
            ldh [rSVBK], a
tm_rk2:     ld a, c                         ; (12 bytes an act; the time tm_t, act C, DE the mode's goals)
            add a, a
            add a, c
            add a, a
            add a, a
            ld l, a
            ld h, 0
            add hl, de
            ld b, 0
.k:         push hl                         ; the goal < the time?
            ld de, tm_t
            ld a, [de]
            ld c, a
            ld a, [hl+]
            sub c
            inc de
            ld a, [de]
            ld c, a
            ld a, [hl+]
            sbc a, c
            inc de
            ld a, [de]
            ld c, a
            ld a, [hl]
            sbc a, c
            pop hl
            ld a, b
            ret nc
            ld de, tm_gl
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc b
            ld a, b
            cp 4
            jr nz, .k
            ret
; every act's rank (tm_rk)
tm_rnks:    ld c, 0
.l:         push bc
            ld a, [tm_last]
            cp c
            ld a, 5
            jr c, .s
            ld a, c
            call tm_rank
.s:         pop bc
            ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld [hl], a
            inc c
            ld a, c
            cp 13
            jr nz, .l
            ret
; the marks' frames: 1-7, four steps each (first 0)
tm_anim:    ld hl, tm_ft
            ld a, [hl]
            and a
            jr z, .n
            dec [hl]
            ret nz
            dec l
            ld a, [hl]
            cp 7
            jr nz, .i
            xor a
.i:         inc a
            ld [hl], a
            ret
.n:         ld [hl], 3
            ret
; ---- sprites: begun, one more (B y, C x (NGPC places), D tile, E attributes), the rest hidden
tm_ob:      xor a
            ld [tm_os], a
            ret
tm_o:       ld a, [tm_os]
            ld l, a
            add a, 4
            ld [tm_os], a
            ld h, high(OAMBUF)
            ld a, b
            inc a
            ld [hl+], a
            ld a, c
            add a, 8
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld [hl], e
            ret
tm_oe:      ld a, [tm_os]
            ld l, a
            ld h, high(OAMBUF)
.l:         ld a, l
            cp 160
            ret nc
            ld [hl], 0
            add a, 4
            ld l, a
            jr .l
; the mark of rank A at (C, B)
tm_mark:    cp 4
            jr nc, .no
            ld e, a
            push bc
            ld c, a
            ld b, 0
            ld hl, .pl
            add hl, bc
            ld a, [hl]
            push af
            ld a, e                         ; (its frame: 16 bytes a rank)
            swap a
            ld c, a
            ld a, [tm_fr]
            add a, a
            add a, c
            ld c, a
            ld hl, trm_fr
            add hl, bc
            pop af
            pop bc
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            push af
            call tm_o
            pop af
            and a
            ret z
            ld d, a
            ld a, c
            add a, 8
            ld c, a
            jr tm_o
.no:        ld d, TRM_TNO
            sub 1
            ld e, a                         ; (4: palette 3; closed: 4)
            jr tm_o
.pl:        db 1, 0, 1, 2

; ---- the act select (ActSel_*): the acts, their ranks; A: the details, B: back
tm_sel:     call tm_rnks
            xor a
            ld [tm_ch], a
            ld [tm_fr], a
            inc a
            ld [tm_cb], a
            ld a, 3
            ld [tm_ft], a
            xor a
            call bd_open
            call tm_fin                     ; (FINAL: a row higher)
            ld a, 0
            ld c, 0
            jr c, .f
            inc a
            ld c, 8
.f:         push af
            ld a, c
            ld [tm_yo], a
            pop af
            call bd_tpl
            call tm_shut
            call bd_build
            ld a, low(tm_selo)
            ld [bd_tk], a
            ld a, high(tm_selo)
            ld [bd_tk + 1], a
            call bd_in
.l:         call bd_step
            call tm_anim
            ld hl, tm_ch
            ld a, [hl]
            and a
            jr nz, .ch
            ld a, [sv_sp]
            ld b, a
            and $0F
            call nz, tm_mv
            bit 5, b
            jr nz, .bk
            bit 4, b
            jr z, .l
            ld a, [tm_last]
            ld hl, tm_act
            cp [hl]
            jr c, .l
            ld a, 20
            ld [tm_ch], a
            ld a, 2
            ld [tm_cs], a
            ld hl, $80
            call snd_play
            jr .l
.ch:        dec [hl]                        ; chosen: the cursor flashes
            jr z, .go
            ld hl, tm_cs
            dec [hl]
            jr nz, .l
            ld [hl], 2
            ld hl, tm_cb
            ld a, [hl]
            xor 1
            ld [hl], a
            jr .l
.go:        call bd_out
            call tm_dtl
            jr tm_sel
.bk:        ld hl, $81
            call snd_play
            call bd_out
            jp bd_close
; the closed acts' words in their colour
tm_shut: ld a, [tm_last]                 
.d:         inc a
            cp 8
            jr z, .d
            cp 12
            ret nc
            push af
            ld c, 1
            cp 9
            jr nz, .c1
            ld c, 6
            jr .c3
.c1:        rra
            jr nc, .c3
            ld c, 11
.c3:        pop af
            push af
            and $FE
            add a, 5
            ld b, a
            ld e, 7
            ld a, FLG_B
            call bd_grp
            pop af
            jr .d

; ---- the duel's (duel.s; ActSel_Duel*, ActSel_Rngs*): D 0 SONIC RUSH, 1 GET THE RINGS, E the last act open for both
; -> A the act both agreed on (the first chosen), $FE: back (either's B)
tm_dsel:    ld a, e
            ld [tm_last], a
            inc d
            ld a, d
            ld [tm_dm], a
            xor a
            ld [tm_mode], a
            ld [tm_act], a
            ld [tm_dp], a
            ld [tm_ch], a
            inc a
            ld [tm_cb], a
            xor a
            call bd_open
            ld a, [tm_dm]
            dec a
            jr nz, .r
            call tm_fin
            ld a, 12
            ld c, 0
            jr c, .f
            inc a
            ld c, 8
.f:         ld b, a
            ld a, c
            ld [tm_yo], a
            ld a, b
            call bd_tpl
            call tm_shut
            jr .b
.r:         ld a, 14
            call bd_tpl
            ld a, 5                         ; (the closed ones)
.d:         push af
            ld e, a
            ld d, 0
            ld hl, trm_da
            add hl, de
            ld a, [tm_last]
            cp [hl]
            jr nc, .o
            ld a, e
            add a, a
            add a, 5
            ld b, a
            ld c, 5
            ld e, 10
            ld a, FLG_B
            call bd_grp
.o:         pop af
            dec a
            jr nz, .d
.b:         call bd_build
            ld a, low(tm_dselo)
            ld [bd_tk], a
            ld a, high(tm_dselo)
            ld [bd_tk + 1], a
            ld hl, lkm_new
            ld a, LINKB
            call far_call
            call bd_in
.l:         call bd_step
            ld hl, tm_ch
            ld a, [hl]
            and a
            jr nz, .ch
            ld a, [sv_sp]
            ld b, a
            and $0F
            call nz, .mv
            bit 5, b
            ld b, $FE
            jr nz, .g
            ld b, $FF
            ld a, [sv_sp]
            bit 4, a
            jr z, .g
            ld a, [tm_last]
            ld hl, tm_act
            cp [hl]
            jr c, .g
            ld b, [hl]
.g:         ld hl, lkm_step
            ld a, LINKB
            call far_call
            cp $FF
            jr z, .l
            cp $FE
            jr z, .bk
            ld [tm_act], a
            ld b, a                         ; (the rings' line: the other's cursor's)
            ld hl, trm_da
            ld c, 0
.p:         ld a, [hl+]
            cp b
            jr z, .p1
            inc c
            ld a, c
            cp 6
            jr nz, .p
            ld c, 0
.p1:        ld a, c
            ld [tm_dp], a
            ld a, 20
            ld [tm_ch], a
            ld a, 2
            ld [tm_cs], a
            ld hl, $80
            call snd_play
            jr .l
.ch:        dec [hl]
            jr z, .go
            ld hl, tm_cs
            dec [hl]
            jr nz, .l
            ld [hl], 2
            ld hl, tm_cb
            ld a, [hl]
            xor 1
            ld [hl], a
            jr .l
.go:        call bd_out
            ld a, [tm_act]
            jr .x
.bk:        ld hl, $81
            call snd_play
            call bd_out
            ld a, $FE
.x:         push af
            xor a
            ld [tm_dm], a
            call bd_close
            pop af
            ret
; the cursor (A: the ways; B kept)
.mv:        ld c, a
            ld a, [tm_dm]
            dec a
            ld a, c
            jp z, tm_mv
            and $0C
            ret z
            ld hl, tm_dp
            ld a, [hl]
            bit 2, c
            jr z, .mu
            sub 1
            jr nc, .ms
            ld a, 5
            jr .ms
.mu:        inc a
            cp 6
            jr c, .ms
            xor a
.ms:        ld [hl], a
            ld e, a
            ld d, 0
            ld hl, trm_da
            add hl, de
            ld a, [hl]
            ld [tm_act], a
            ld hl, $82
            call snd_play
            ret
tm_dselo:   call tm_ob
            ld a, [tm_cb]
            and a
            jr z, .e
            ld a, [tm_dm]
            dec a
            jr nz, .r
            ld a, [tm_act]
            ld c, 48
            cp 9
            jr z, .c
            cp 12
            jr z, .c
            ld c, 8
            rra
            jr nc, .c
            ld c, 84
.c:         ld a, [tm_act]
            call tm_selo.y
            jr .p
.r:         ld a, [tm_dp]
            ld e, a
            ld d, 0
            ld hl, trm_dy
            add hl, de
            ld b, [hl]
            ld c, $20
.p:         ld de, TRM_TCUR << 8
            call tm_o
.e:         jp tm_oe
trm_da:     incbin_bytes TRM_DA
trm_dy:     incbin_bytes TRM_DY
; FINAL in the list? carry (TIME TRIAL, act 13 open)
tm_fin:     ld a, [tm_mode]
            and a
            ret nz
            ld a, [tm_last]
            cp 12
            ccf
            ret
; the cursor moved (A: the ways; B kept)
tm_mv:      push bc
            ld c, a
            and $03
            jr z, .ud
            ld a, [tm_act]                  ; left, right: the other of the row's two
            cp 9
            jr z, .x
            cp 12
            jr z, .x
            xor 1
            jr .s
.ud:        ld a, [tm_act]
            add a, a
            add a, a
            ld e, a
            bit 2, c
            jr nz, .u
            inc e
.u:         call tm_fin
            jr nc, .n
            inc e
            inc e
.n:         ld d, 0
            ld hl, trm_mv
            add hl, de
            ld a, [hl]
.s:         ld [tm_act], a
            ld hl, $82
            call snd_play
.x:         pop bc
            ret
; its sprites
tm_selo:    call tm_ob
            ld a, [tm_cb]
            and a
            jr z, .m
            ld a, [tm_act]
            ld c, 4
            cp 9
            jr z, .c9
            cp 12
            jr z, .c9
            rra
            jr nc, .c
            ld c, 80
            jr .c
.c9:        ld c, 44
.c:         ld a, [tm_act]
            call .y
            ld de, TRM_TCUR << 8
            call tm_o
.m:         xor a
.l:         cp 8
            jr z, .n
            push af
            ld c, a
            ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld e, [hl]
            ld c, 104
            cp 9
            jr z, .g
            cp 12
            jr z, .g
            ld c, 64
            rra
            jr nc, .g
            ld c, 140
.g:         pop af
            push af
            call .y
            ld a, e
            call tm_mark
            pop af
.n:         inc a
            cp 12
            jr c, .l
            jr nz, .e
            call tm_fin
            ld a, 12
            jr c, .l
.e:         jp tm_oe
.y:         and $FE                         ; B = the act A's line
            add a, a
            add a, a
            add a, a
            ld hl, tm_yo
            add a, [hl]
            add a, 39
            ld b, a
            ret

; ---- the best times (r0C_Best_*): the player's own, or the best of each act with its name; up / down the act, left /
; right the other page, A: the act played, or its five best, B: back
tm_list:    xor a
            ld [tm_pg], a
.pg:        xor a
            ld [tm_act], a
.pa:        call tm_lrk
            call tm_mk0
            ld a, 1
            call bd_open
            ld a, [tm_mode]
            add a, a
            ld hl, tm_pg
            add a, [hl]
            add a, 2
            call bd_tpl
            xor a
            ld [bd_g], a
.r:         push af
            ld e, a                         ; the act's: its label, the time, the name
            add a, a
            add a, e
            add a, a
            ld hl, tm_lab
            call bd_ix
            ld a, e
            call tm_lrow
            ld a, [tm_pg]
            and a
            ld c, 3
            jr z, .lb
            ld c, 1
.lb:        call bd_txt
            pop af
            push af
            call tm_lgt
            ld hl, tm_s
            push hl
            ld de, tm_t
            call tm_ts
            ld [hl], 0
            pop hl
            pop af
            push af
            call tm_lrow
            ld a, [tm_pg]
            and a
            ld c, 7
            jr z, .ti
            ld c, 11
.ti:        call bd_txt
            pop af
            push af
            ld e, a
            ld a, [tm_pg]
            and a
            ld a, e
            jr z, .nn
            call tm_t5
            call tm_nam
            pop af
            push af
            call tm_lrow
            ld c, 5
            call bd_txt
.nn:        pop af
            inc a
            cp 8
            jr nz, .n8
            inc a
.n8:        ld b, a
            call tm_llst
            cp b
            ld a, b
            jr nc, .r
            ld a, [tm_act]                  ; the act's row: the second colour
            call tm_lrow
            ld c, 0
            ld e, 20
            ld a, FLG_B
            call bd_grp
            call bd_build
            ld a, low(tm_lsto)
            ld [bd_tk], a
            ld a, high(tm_lsto)
            ld [bd_tk + 1], a
            call bd_in
.l:         call bd_step
            ld a, [sv_sp]
            ld b, a
            and $0C
            call nz, tm_lmv
            ld a, b
            and $03
            jr nz, .tu
            bit 4, b
            jr nz, .a
.b:         bit 5, b
            jr z, .l
            ld hl, $81
            call snd_play
            call bd_out
            jp bd_close
.tu:        ld a, [tm_pg]                   ; (the other page at once, its first act)
            xor 1
            ld [tm_pg], a
            jp .pg
.a:         ld a, [tm_pg]
            and a
            jr nz, .t5
            ld a, [tm_last]
            ld hl, tm_act
            cp [hl]
            jr c, .l
            ld hl, $80
            call snd_play
            call bd_out                     ; the act's shortcut
            ld a, 1
            call tm_cut
            jp .pa
.t5:        ld hl, $80
            call snd_play
tm_t5l:     ld a, $FF
            ld [tm_new], a
            call tm_top
            ld a, 1                         ; (back: this page, the act looked at last)
            ld [tm_pg], a
            jp tm_list.pa
; the act A's row -> B
tm_lrow:    ld b, a
            cp 9
            jr c, .n
            dec b
.n:         ld a, b
            add a, 6
            ld b, a
            ret
; the list's last act -> A
tm_llst:    call tm_fin
            ld a, 12
            ret c
            dec a
            ret
; up / down (A; B kept)
tm_lmv:     push bc
            ld c, a
            ld a, [tm_act]
            push af
            call tm_lrow
            xor a
            call bd_line
            pop af
            ld b, a
            bit 2, c
            jr nz, .u
            call tm_llst
            cp b
            ld a, 0
            jr z, .s
            ld a, b
            inc a
            cp 8
            jr nz, .s
            inc a
            jr .s
.u:         ld a, b
            and a
            jr nz, .u1
            call tm_llst
            jr .s
.u1:        dec a
            cp 8
            jr nz, .s
            dec a
.s:         ld [tm_act], a
            call tm_lrow
            ld a, FLG_B
            call bd_line
            pop bc
            ret
; the act A's time on the page -> tm_t, its rank -> A
tm_lgt:     ld c, a
            ld a, [tm_pg]
            and a
            ld a, c
            jp z, tm_rank
            push bc
            call tm_t5
            ld bc, 16
            add hl, bc
            call tm_tg
            pop bc
; the rank of tm_t in the act C (the mode's goals) -> A
tm_rkt:     ld de, trm_goal
            ld a, [tm_mode]
            and a
            jp z, tm_rk2
            ld de, trm_goal + 14 * 12
            jp tm_rk2
; the page's ranks (tm_rk; 5: a closed act's; on the second page those with one show all the same)
tm_lrk:     xor a
.l:         push af
            call tm_lgt
            ld e, a
            pop af
            push af
            ld hl, tm_last
            ld c, a
            ld a, [hl]
            cp c
            jr nc, .o
            ld a, [tm_pg]
            and a
            jr z, .c
            ld a, e
            cp 4
            jr nz, .o
.c:         ld e, 5
.o:         ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld [hl], e
            pop af
            inc a
            cp 13
            jr nz, .l
            ret
; the marks begin
tm_mk0:     xor a
            ld [tm_fr], a
            ld a, 3
            ld [tm_ft], a
            ret
; the name at HL (the save's copy) -> HL = tm_s, a text (5 letters)
tm_nam:     ldh a, [rSVBK]
            push af
            ld a, WB_SAV
            ldh [rSVBK], a
            ld de, tm_s
            ld b, 5
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .l
            xor a
            ld [de], a
            pop af
            ldh [rSVBK], a
            ld hl, tm_s
            ret
; its marks
tm_lsto:    call tm_anim
            call tm_ob
            xor a
.l:         push af
            ld c, a
            ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld e, [hl]
            call tm_lrow                    ; (BestTime_MarkY: 8 rows, a line up)
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, 7
            ld b, a
            ld a, [tm_pg]
            and a
            ld c, $78
            jr z, .c
            ld c, $90
.c:         ld a, e
            call tm_mark
            pop af
            inc a
            cp 8
            jr nz, .n
            inc a
.n:         ld b, a
            call tm_llst
            cp b
            ld a, b
            jr nc, .l
            jp tm_oe
tm_lab:     db "1-1", 0, 0, 0, "1-2", 0, 0, 0, "2-1", 0, 0, 0, "2-2", 0, 0, 0, "3-1", 0, 0, 0, "3-2", 0, 0, 0
            db "4-1", 0, 0, 0, "4-2", 0, 0, 0, "5-1", 0, 0, 0, "5-2", 0, 0, 0, "6-1", 0, 0, 0, "6-2", 0, 0, 0
            db "FIN", 0, 0, 0

; ---- an act's five best (r0F_Top5_*): after an act (tm_new: the new one's place, blinking) A goes on; else left /
; right another act, A: the act played, B: back
tm_top:     call tm_mk0
            ld a, 8
            ld [tm_bl], a
            ld a, 1
            ld [tm_bo], a
            ld a, 2
            call bd_open
            ld a, [tm_act]
            cp 12
            ld b, 0
            jr nz, .t
            inc b
.t:         ld a, [tm_mode]
            add a, a
            add a, b
            add a, 6
            call bd_tpl
            ld a, [tm_act]
            cp 12
            jr z, .nd
            srl a                           ; the digits: the zone's, the act's (2 cells each)
            ld bc, $0207
            call .dg
            ld a, [tm_act]
            and 1
            add a, 6
            ld bc, $020C
            call .dg
.nd:        xor a
            ld [bd_g], a
.r:         push af                         ; a place: its number, the name; the time, its rank
            call .rw
            add a, $31
            ld hl, tm_s
            ld [hl+], a
            ld [hl], 0
            ld c, 1
            ld hl, tm_s
            call bd_txt
            pop af
            push af
            call .en
            push hl
            call tm_nam
            pop de
            pop af
            push af
            push de
            call .rw
            ld c, 3
            call bd_txt
            pop hl
            ld bc, 16
            add hl, bc
            call tm_tg
            ld a, [tm_act]
            ld c, a
            call tm_rkt
            ld e, a
            pop af
            push af
            ld c, a
            ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld [hl], e
            push de
            ld hl, tm_s
            ld de, tm_t
            call tm_ts
            ld a, $2F
            ld [hl+], a
            ld [hl], 0
            pop de
            pop af
            push af
            push de
            call .rw
            inc b
            ld c, 3
            ld hl, tm_s
            call bd_txt
            pop de                          ; (BC goes on)
            ld a, e
            add a, a
            add a, a
            add a, a
            add a, e
            ld hl, tm_rnm
            call bd_ix
            call bd_txt
            pop af
            inc a
            cp 5
            jr nz, .r
            ld a, [tm_new]
            inc a
            jr z, .nb
            call .nr                        ; the new one yellow, no arrows beside the title
            ld c, 0
            ld e, 20
            ld a, FLG_B
            call bd_grp
            ld bc, $0200
            call .bl
            ld bc, $0212
            call .bl
.nb:        call bd_build
            ld a, low(tm_topo)
            ld [bd_tk], a
            ld a, high(tm_topo)
            ld [bd_tk + 1], a
            call bd_in
.l:         call bd_step
            ld a, [tm_new]
            inc a
            jr z, .br
            ld hl, tm_bl                    ; the blink: 8 steps each
            dec [hl]
            jr nz, .k
            ld [hl], 8
            inc l
            ld a, [hl]
            xor 1
            ld [hl], a
            call .nr
            ld a, [tm_bo]
            rrca
            call bd_line
.k:         ld a, [sv_sp]
            bit 4, a
            jr z, .l
            ld hl, $80
            call snd_play
            call bd_out
            jp bd_close
.br:        ld a, [sv_sp]
            ld b, a
            and $03
            jr nz, .mv
            bit 4, b
            jr z, .b
            ld a, [tm_last]
            ld hl, tm_act
            cp [hl]
            jr c, .b
            ld hl, $80
            call snd_play
            call bd_out
            ld a, 2
            call tm_cut
            jp tm_top
.b:         bit 5, b
            jr z, .l
            ld hl, $81
            jp snd_play
.mv:        ld a, [tm_act]                  ; another act: at once
            bit 1, b
            ld b, a
            jr nz, .lf
            call tm_llst
            cp b
            ld a, 0
            jr z, .s
            ld a, b
            inc a
            cp 8
            jr nz, .s
            inc a
            jr .s
.lf:        ld a, b
            and a
            jr nz, .l1
            call tm_llst
            jr .s
.l1:        dec a
            cp 8
            jr nz, .s
            dec a
.s:         ld [tm_act], a
            jp tm_top
; B: the place A's row (A kept); the new one's lower row
.rw:        ld b, a
            add a, a
            add a, b
            add a, 4
            push af
            ld a, b
            pop bc
            ret
.nr:        ld a, [tm_new]
            call .rw
            inc b
            ret
; HL: the place A's entry
.en:        push af
            ld a, [tm_act]
            call tm_t5
            pop af
            ld bc, 20
            jr .e1
.e0:        add hl, bc
            dec a
.e1:        and a
            jr nz, .e0
            ret
; the title's digit A: two cells at (C, B)
.dg:        add a, a
            add a, a
            ld hl, trm_topd
            call bd_ix
            call tm_dig.c
            dec c
            inc b
            jp tm_dig.c
; 2 x 2 cells at (C, B) plain
.bl:        call .b2
            inc b
.b2:        push bc
            ld a, $20
            call bd_ch
            ld a, $20
            call bd_ch
            pop bc
            ret
; the marks
tm_topo:    call tm_anim
            call tm_ob
            xor a
.l:         push af
            ld c, a
            ld b, 0
            ld hl, tm_rk
            add hl, bc
            ld e, [hl]
            add a, a                        ; (Top5_MarkY: 24 lines each from $28, a line up)
            add a, c
            add a, a
            add a, a
            add a, a
            add a, $27
            ld b, a
            ld c, $70
            ld a, e
            call tm_mark
            pop af
            inc a
            cp 5
            jr nz, .l
            jp tm_oe
tm_rnm:     db "PLATINUM", 0, "GOLD", 0, 0, 0, 0, 0, "SILVER", 0, 0, 0, "BRONZE", 0, 0, 0, "NO RANK", 0, 0
; the act's shortcut (r0D, r2A: A how the trial begins): YES: the act played
tm_cut:     ld [gm_from], a
            call bd_close
            ld a, [tm_act]
            ld b, a
            ld hl, tr_cut
            call tm_far
            ld a, c
            and a
            ret nz
            jp tm_play

; ---- an act's details (r07_Dtl_*): left / right another act, A: played, B: back
tm_dtl:     xor a
            ld [tm_ch], a
            ld [tm_fr], a
            ld a, [tm_act]                  ; (its picture: the zone's)
            cp 12
            jr z, .p0
            srl a
            inc a
            jr .p1
.p0:        xor a
.p1:        ld [tm_pic], a
            ld a, 3
            call bd_open
            call tm_dpal
            ld a, [tm_act]
            cp 12
            ld a, 11
            jr z, .t
            dec a
.t:         push af
            call bd_tpl
            pop af
            cp 11
            jr z, .nd
            ld a, [tm_act]                  ; the digits: the zone's, the act's
            srl a
            ld de, trm_dtld
            ld bc, $0009
            call tm_dig
            ld a, [tm_act]
            and 1
            ld de, trm_dtld + 72
            ld bc, $0011
            call tm_dig
.nd:        ld a, [tm_act]
            call tm_rank
            ld [tm_rk], a
            ld hl, tm_t
            ld bc, $060C
            call tm_n16
            ld a, [tm_rk]                   ; how far the next rank is
            and a
            jr z, .nl
            call tm_diff
            ld a, 1                         ; (the blue-edged letters)
            ld [bd_g], a
            ld hl, tm_s
            ld a, $28
            ld [hl+], a
            ld de, tm_gl
            call tm_ts
            ld a, $29
            ld [hl+], a
            ld [hl], 0
            ld hl, tm_s
            ld bc, $080B
            call bd_txt
.nl:        ld a, [tm_act]                  ; the best of all: the first of the act's five
            call tm_t5
            ld bc, 16
            add hl, bc
            call tm_tg
            ld hl, tm_t
            ld bc, $0C0C
            call tm_n16
            call bd_build
            ld a, low(tm_dtlo)
            ld [bd_tk], a
            ld a, high(tm_dtlo)
            ld [bd_tk + 1], a
            call bd_in
.l:         call bd_step
            ld hl, tm_ch
            ld a, [hl]
            and a
            jr nz, .ch
            ld a, [sv_sp]
            ld b, a
            and $03
            jr nz, .mv
            bit 5, b
            jr nz, .bk
            bit 4, b
            jr z, .l
            ld a, 20
            ld [tm_ch], a
            ld hl, $80
            call snd_play
            jr .l
.ch:        dec [hl]
            jr nz, .l
            call bd_out                     ; the act (r08: SetGameMode, AddObject LoadLevel)
            call bd_close
            xor a
            ld [gm_from], a
            jp tm_play
.bk:        ld hl, $81
            call snd_play
            jp bd_out
.mv:        ld hl, tm_act                   ; another act (r09, r0A)
            bit 0, b
            ld b, [hl]
            jr z, .lf
            ld a, [tm_last]
            cp b
            jr z, .z
            ld a, [tm_mode]
            and a
            ld a, b
            jr z, .r1
            cp 11
            jr z, .z
.r1:        cp 12
            jr z, .z
            inc b
            cp 7
            jr nz, .mo
            inc b
            ld a, [tm_last]                 ; (past Sky Chase: open?)
            cp 9
            jr nc, .mo
.z:         ld b, 0
            jr .mo
.lf:        ld a, b
            dec b
            cp 9
            jr nz, .l1
            dec b
            jr .mo
.l1:        and a
            jr nz, .mo
            ld a, [tm_last]
            ld b, a
            cp 8
            jr nz, .l2
            dec b
.l2:        cp 12
            jr nz, .mo
            ld a, [tm_mode]
            and a
            jr z, .mo
            dec b
.mo:        ld [hl], b
            ld hl, $82
            call snd_play
            jp tm_dtl
; the picture's first palettes, its tiles (behind black)
tm_dpal:    ld a, [tm_pic]
            call bd_pic
            ld de, 3
            add hl, de
            ld a, [hl+]
            ld [sv_bk], a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld c, [hl]
            ld hl, 252
            add hl, de
            push bc
            ld de, pal_tgt + 32
            ld bc, 32
            call dcopy
            pop bc                          ; (the tiles before the cells)
            ld b, 0
            ld a, c
            swap a
            ld c, a
            and $0F
            ld b, a
            ld a, c
            and $F0
            ld c, a
            ld de, -284
            add hl, de
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc a, b
            ld h, a
            ld de, $8800
            ld a, 1
            jp bd_vcp
; the digit A (6 cells at DE) of the title at (C, B): 2 x 3
tm_dig:     ld h, 0
            ld l, a
            add a, a
            add a, l
            add a, a
            add a, a
            ld l, a
            add hl, de
            ld a, 3
.r:         push af
            push bc
            call .c
            call .c
            pop bc
            inc b
            pop af
            dec a
            jr nz, .r
            ret
.c:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            call bd_at
            call bd_put
            pop hl
            inc c
            ret
; the time at HL (3 bytes) in the 16-line digits at (C, B)
tm_n16:     inc hl
            inc hl
            ld a, [hl-]
            and $0F
            call .d
            ld a, 10
            call .d
            call .bcd
            ld a, 11
            call .d
.bcd:       ld a, [hl]
            swap a
            and $0F
            call .d
            ld a, [hl-]
            and $0F
.d:         push hl
            add a, a                        ; 8 bytes a digit: its four places on the squares
            add a, a
            ld e, a
            ld a, c
            sub b
            and 3
            add a, e
            call .h
            ld a, c                         ; the lower half
            sub b
            dec a
            and 3
            add a, e
            add a, 48
            inc b
            call .h
            dec b
            inc c
            pop hl
            ret
.h:         push de
            ld l, a
            ld h, 0
            add hl, hl
            ld de, trm_dtlt
            add hl, de
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            call bd_at
            call bd_put
            pop de
            ret
; the text of the time at DE at HL
tm_ts:      inc de
            inc de
            ld a, [de]
            and $0F
            add a, $30
            ld [hl+], a
            ld a, $27
            ld [hl+], a
            dec de
            call .b
            ld a, $22
            ld [hl+], a
            dec de
.b:         ld a, [de]
            swap a
            and $0F
            add a, $30
            ld [hl+], a
            ld a, [de]
            and $0F
            add a, $30
            ld [hl+], a
            ret
; tm_gl = tm_t - tm_gl (BCD; the seconds by 60)
tm_diff:    ld a, [tm_gl]
            ld b, a
            ld a, [tm_t]
            sub b
            daa
            ld [tm_gl], a
            ld a, [tm_gl + 1]
            ld b, a
            ld a, [tm_t + 1]
            sbc a, b
            daa
            ld b, a
            jr nc, .m
            sub $40
            daa
            ld b, a
            scf
.m:         ld a, b
            ld [tm_gl + 1], a
            ld a, [tm_gl + 2]
            ld b, a
            ld a, [tm_t + 2]
            sbc a, b
            daa
            ld [tm_gl + 2], a
            ret
; the act tm_act played in the mode tm_mode (not back here: scr.s tra_go, tra_main)
tm_play:    ld a, [tm_act]
            ld [cur_level], a
            ld a, [tm_mode]
            inc a
            ld [gmode], a
            ld hl, trm_play
            ld a, SCR_BANK
            jp far_call
; HL = the act A's five best (tm_mode), in the save's copy
tm_t5:      ld b, a
            ld a, [tm_mode]
            and a
            ld a, b
            jr z, .t
            add a, 14
.t:         ld hl, $D000 + SV_TOP
            ld bc, 100
            and a
            ret z
.l:         add hl, bc
            dec a
            jr nz, .l
            ret
; the time at HL (the save's copy) -> tm_t
tm_tg:      ldh a, [rSVBK]
            push af
            ld a, WB_SAV
            ldh [rSVBK], a
            ld de, tm_t
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            pop af
            ldh [rSVBK], a
            ret
; its rank's mark
tm_dtlo:    call tm_anim
            call tm_ob
            ld a, [tm_rk]
            ld c, a
            ld b, 0
            ld hl, .x
            add hl, bc
            ld c, [hl]
            ld b, $90 - 1 - 4
            call tm_mark
            jp tm_oe
.x:         db $60, $6C, $78, $84, $90
trm_ci:     incbin_bytes TRM_CI
trm_cb:     incbin_bytes TRM_CB
trm_fr:     incbin_bytes TRM_FR
trm_mv:     incbin_bytes TRM_MV
; (tend.s) the goals of act B (+ 14: ADVANCED's) at DE
tm_gls:     ld a, b
            add a, a
            add a, b
            add a, a
            add a, a
            ld c, a
            ld b, 0
            jr nc, .c
            inc b
.c:         ld hl, trm_goal
            add hl, bc
            ld b, 12
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .l
            ret
trm_goal:   incbin_bytes TRM_GOAL
trm_topd:   incbin_bytes TRM_TOPD
trm_dtld:   incbin_bytes TRM_DTLD
trm_dtlt:   incbin_bytes TRM_DTLT
trm_end:
