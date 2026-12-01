; ---- Sonic Pocket Adventure for Game Boy Color: the full-screen pictures (SEGA screen, title, menu).
; The pictures are composed at build time from the owner's ROM (tools/spa/screens.py): one background
; per screen (tiles in both VRAM banks from $8800, a 20 x 18 map and attributes, 8 palettes), with
; variants of the map that the screen's code copies in by rectangles (the title's animation and
; texts), and a few sprites (the menu's cursor). What happens on them follows the game's code (spa.asm
; LoadSegaScreen, FadeToTitle, SwitchToTitle, loc_3E37C0, loc_3E3902; AniScr_3E3B2A). The sound runs
; as in the levels (view.s stat_isr's line interrupt).

SCRV       = $C800                 ; (the level's map mirror: free while a screen shows; one page)
pal_tgt    = SCRV                  ; the palettes faded to: BG 64, OBJ 64 bytes
pal_cur    = SCRV + $80            ; as shown (the same page: + $80)
SCRW       = $C900
sv_lvl     = SCRW + 0              ; fade level 0 (black) .. 16
sv_dirty   = SCRW + 1              ; palettes to upload in the V-Blank
sv_nq      = SCRW + 2              ; rows staged (SCRQ) for the next V-Blank: entries
sv_qe      = SCRW + 3              ; (the staging area's end, 2)
sv_qa      = SCRW + 5              ; (scr_q: the variant, first row, rows, buffer (2), source (2))
sv_qr      = SCRW + 6
sv_qn      = SCRW + 7
sv_qb      = SCRW + 8
sv_src     = SCRW + 10
sv_e       = SCRW + 48             ; the entries: 3 x (rows, destination (2), map source (2),
                                   ;   attribute source (2))
SCRQ       = $CA00                 ; the staging area (16-aligned for the DMA; up to $CFFF)
sv_tab     = SCRW + 12             ; the screen's table (16 bytes, read from its bank)
sv_anim    = SCRW + 28             ; the title: the animation's step, its timer
sv_at      = SCRW + 29
sv_bt      = SCRW + 30             ; the blink timer, PRESS shown
sv_bs      = SCRW + 31
sv_st      = SCRW + 32             ; the title's state: 0 PRESS "A" BUTTON, 1 the menu
sv_t       = SCRW + 33             ; (frames, 2)
sv_fr      = SCRW + 35             ; (the frame's parity: a step every second frame)
sv_tr      = SCRW + 36             ; (fade_set temporaries)
sv_tg      = SCRW + 37
scr_tickf  = SCRW + 40            ; (the screen's per-frame routine while fading, 2)

section bank 0, snd_end0
; title_far: the SEGA screen, the title and its menu (bank SCR_BANK); it ends in game_start
title_far:  call oam_init                   ; (the OAM DMA routine in HRAM; it maps bank 1)
            ld a, SCR_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            jp scr_title
; BC bytes of bank SCR_DBANK at HL -> DE; the caller's bank back (cur_rb)
dcopy:      ldh a, [cur_rb]                 ; (cur_rb follows the mapping: the sound's interrupt
            push af                         ;   maps it back)
            ld a, SCR_DBANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .l
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
scr_end0:

section bank SCR_BANK, $4000
; ---- a frame: the V-Blank's work, the pad
scr_frame:  ldh a, [vbl_cnt]
            ld b, a
.w:         halt
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
            call scr_vbl
            ld hl, sv_fr
            inc [hl]
            jp read_pad
; A frames
scr_wait:   push af
            call scr_frame
            pop af
            dec a
            jr nz, scr_wait
            ret
; the V-Blank's work for a screen: OAM, palettes, the staged map rectangles
scr_vbl:    call hram_dma
            ld a, [sv_dirty]
            and a
            jr z, .r
            xor a
            ld [sv_dirty], a
            ld hl, pal_cur
            ld a, $80
            ldh [rBCPS], a
            ld b, 64
.b:         ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .b
            ld a, $80
            ldh [rOCPS], a
            ld b, 64
.o:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .o
.r:         ld a, [sv_nq]                   ; the staged rows by general DMA: whole rows of 32 (map
            and a                           ;   bytes to VRAM bank 0, attributes to bank 1)
            ret z
            ld b, a
            xor a
            ld [sv_nq], a
            ld hl, sv_e
.e:         ld a, [hl+]                     ; entry: rows, destination, map source, attribute source
            ld c, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            xor a
            ldh [rVBK], a
            call .dma
            ld a, 1
            ldh [rVBK], a
            call .dma
            xor a
            ldh [rVBK], a
            dec b
            jr nz, .e
            ret
.dma:       ld a, [hl+]                     ; source (HL), destination DE, C rows of 32 bytes
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA1], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            ld a, c
            add a, a
            dec a                           ; (16-byte blocks - 1, bit 7 clear: general DMA)
            ldh [rHDMA5], a
            ret
; rows staged for the next V-Blank: A variant, B first row, C rows (all 20 columns of each)
scr_q:      ld [sv_qa], a
            ld a, b
            ld [sv_qr], a
            ld a, c
            ld [sv_qn], a
            ld a, [sv_nq]                   ; the buffer: after the last entry's
            and a
            ld hl, SCRQ
            jr z, .b
            ld a, [sv_qe]
            ld l, a
            ld a, [sv_qe + 1]
            ld h, a
.b:         ld a, l
            ld [sv_qb], a
            ld a, h
            ld [sv_qb + 1], a
            ld a, [sv_nq]                   ; the entry (7 bytes)
            ld e, a
            add a, a
            add a, a
            add a, a
            sub e
            add a, low(sv_e)
            ld l, a
            ld h, high(sv_e)
            ld a, [sv_qn]
            ld [hl+], a
            push hl
            ld a, [sv_qr]                   ; destination $9800 + 32 row
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9800
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld a, [sv_qb]                   ; map source: the buffer
            ld [hl+], a
            ld e, a
            ld a, [sv_qb + 1]
            ld [hl+], a
            ld d, a
            ld a, [sv_qn]                   ; attribute source: + 32 rows
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld b, h
            ld c, l
            pop hl
            ld [hl], c
            inc hl
            ld [hl], b
            ld h, b                         ; the next buffer: + 64 rows
            ld l, c
            ld a, [sv_qn]
            ld c, a
            ld b, 0
            sla c
            rl b
            sla c
            rl b
            sla c
            rl b
            sla c
            rl b
            sla c
            rl b
            add hl, bc
            ld a, l
            ld [sv_qe], a
            ld a, h
            ld [sv_qe + 1], a
            ld hl, sv_tab + 6               ; the source: the variant's row (720 a variant, 20 a row)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [sv_qa]
            inc a
            ld de, 720
.v:         dec a
            jr z, .vd
            add hl, de
            jr .v
.vd:        push hl
            ld a, [sv_qr]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            pop de
            add hl, de
            ld a, l
            ld [sv_src], a
            ld a, h
            ld [sv_src + 1], a
            ld a, [sv_qb]                   ; the map rows into the buffer
            ld e, a
            ld a, [sv_qb + 1]
            ld d, a
            call .rows
            ld a, [sv_src]                  ; the attribute rows after them
            ld l, a
            ld a, [sv_src + 1]
            ld h, a
            ld bc, 360
            add hl, bc
            ld a, l
            ld [sv_src], a
            ld a, h
            ld [sv_src + 1], a
            call .rows
            ld hl, sv_nq
            inc [hl]
            ret
; sv_qn rows of 20 from sv_src (rows of 20) -> DE (rows of 32); DE after them
.rows:      ld a, [sv_src]
            ld l, a
            ld a, [sv_src + 1]
            ld h, a
            ld a, [sv_qn]
.rl:        push af
            push hl
            ld bc, 20
            call dcopy
            pop hl
            ld bc, 20
            add hl, bc
            ld a, e
            add a, 12
            ld e, a
            jr nc, .rn
            inc d
.rn:        pop af
            dec a
            jr nz, .rl
            ret

; ---- a screen loaded with the LCD off; HL = its table in SCR_DBANK (words: tiles, bank 0 bytes,
; bank 1 bytes, maps (720 bytes each: map, attributes), palettes, OBJ tiles, their bytes, OBJ
; palettes); black until faded in
scr_load:   push hl
            xor a                           ; (V-Blank only while loading)
            ldh [rIE], a
            call lcd_off
            pop hl
            ld de, sv_tab
            ld bc, 16
            call dcopy
            xor a
            ldh [rVBK], a
            ld hl, sv_tab                   ; tiles: bank 0 $8800, then bank 1 $8800
            call .w
            push hl
            ld hl, sv_tab + 2
            call .w
            ld b, h
            ld c, l
            pop hl
            push hl
            ld de, $8800
            call .copy
            pop hl
            ld de, $1000
            add hl, de
            push hl
            ld hl, sv_tab + 4
            call .w
            ld b, h
            ld c, l
            pop hl
            ld a, 1
            ldh [rVBK], a
            ld de, $8800
            call .copy
            xor a
            ldh [rVBK], a
            ld hl, sv_tab + 6               ; the map, whole: variant 0
            call .w
            push hl
            ld de, $9800
            call .map
            pop hl
            ld de, 360
            add hl, de
            ld a, 1
            ldh [rVBK], a
            ld de, $9800
            call .map
            xor a
            ldh [rVBK], a
            ld hl, sv_tab + 8               ; BG palettes
            call .w
            ld de, pal_tgt
            ld bc, 64
            call dcopy
            ld hl, sv_tab + 12              ; OBJ tiles (bank 0 $8000)
            call .w
            ld b, h
            ld c, l
            ld hl, sv_tab + 10
            call .w
            ld de, $8000
            call .copy
            ld hl, sv_tab + 14              ; OBJ palettes
            call .w
            ld de, pal_tgt + 64
            ld bc, 64
            call dcopy
            ld hl, OAMBUF                   ; no sprites
            ld bc, 160
            call memclr
            xor a                           ; black
            ld [sv_lvl], a
            ld [sv_nq], a
            call fade_set
            call scr_vbl
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ldh [rIF], a
            ldh [map_fl], a                  ; (no level map copy to show: main.s vbl_isr)
            ld [hd_attr], a
            ld a, HUD_TOP                   ; (the sound's line interrupt, as in the levels)
            ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            ld a, 3
            ldh [rIE], a
            ld a, %10000111                 ; LCD on, BG + 8x16 sprites, tiles $8800 mode, map $9800
            ldh [rLCDC], a
            ret
.w:         ld a, [hl+]                     ; HL = the word at HL
            ld h, [hl]
            ld l, a
            ret
.copy:      ld a, b                         ; BC bytes at HL -> DE (bank SCR_DBANK)
            or c
            ret z
            jp dcopy
.map:       ld a, 18                        ; 18 rows of 20 at HL -> DE (rows of 32), through dcopy
.mr:        push af
            ld bc, 20
            call dcopy
            ld a, e
            add a, 12
            ld e, a
            jr nc, .mn
            inc d
.mn:        pop af
            dec a
            jr nz, .mr
            ret

; ---- fades: pal_cur = pal_tgt with each of R, G, B x sv_lvl / 16; uploaded in the next V-Blank
fade_set:   ld a, [sv_lvl]                  ; DE = fade_tab + 32 level (32-aligned: no carry below)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, fade_tab
            add hl, de
            ld d, h
            ld e, l
            ld hl, pal_tgt
.c:         ld a, [hl+]                     ; %gggrrrrr
            ld c, a
            ld a, [hl]                      ; %0bbbbbgg
            ld b, a
            push hl
            ld h, d
            ld a, c                         ; red
            and $1F
            or e
            ld l, a
            ld a, [hl]
            ld [sv_tr], a
            ld a, b                         ; green
            and 3
            add a, a
            add a, a
            add a, a
            ld l, a
            ld a, c
            swap a
            rrca
            and 7
            or l
            or e
            ld l, a
            ld a, [hl]
            ld [sv_tg], a
            ld a, b                         ; blue
            rrca
            rrca
            and $1F
            or e
            ld l, a
            ld a, [hl]
            add a, a
            add a, a
            ld b, a
            ld a, [sv_tg]
            ld c, a
            rrca
            rrca
            rrca
            and 3
            or b
            ld b, a                         ; the high byte
            ld a, c
            swap a
            add a, a
            and $E0
            ld c, a
            ld a, [sv_tr]
            or c
            ld c, a                         ; the low byte
            pop hl
            ld a, l                         ; -> pal_cur (+ $80)
            xor $80
            ld l, a
            ld [hl], b
            dec l
            ld [hl], c
            ld a, l
            xor $80
            ld l, a
            inc l
            inc l
            ld a, l
            cp low(pal_tgt) + $80
            jr nz, .c
            ld a, 1
            ld [sv_dirty], a
            ret
; fades over 16 frames, in (A = 1) or out (A = -1); scr_tick runs every frame meanwhile
fade_in:    ld a, 1
            jr fade
fade_out:   ld a, -1
fade:       ld [sv_t], a
            ld b, 16
.l:         push bc
            ld a, [sv_t]
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            call fade_set
            call scr_frame
            ld hl, scr_tickf
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call .go
            pop bc
            dec b
            jr nz, .l
            ret
.go:        jp hl
scr_none:   ret

; ---- the SEGA screen (LoadSegaScreen, FadeToTitle): it fades in; 90 frames, or A / B; it fades out
scr_title:  ld sp, $C800
            ld hl, scr_none
            call set_tick
            ld hl, SCRT_SEGA
            call scr_load
            call fade_in
            ld a, 90
.s:         push af
            call scr_frame
            ldh a, [pad_new]
            and $30
            jr nz, .sk
            pop af
            dec a
            jr nz, .s
            push af
.sk:        pop af
            call fade_out
; ---- the title (SwitchToTitle; the title music, group 1, $21): Sonic wags his finger, PRESS "A"
; BUTTON blinks every 10 steps; A or Start: the menu (START; the cursor); A or Start there: the game
            ld a, 1
            call snd_group
            ld hl, $21
            call snd_play
            ld hl, SCRT_TITLE
            call scr_load
            xor a
            ld [sv_st], a
            ld [sv_anim], a
            ld [sv_bs], a
            ld a, 4
            ld [sv_at], a
            ld a, 10
            ld [sv_bt], a
            ld a, 6                         ; PRESS "A" BUTTON
            call txt_var
            ld hl, t_tick
            call set_tick
            call fade_in
.t:         call scr_frame
            call t_tick
            ldh a, [pad_new]
            and $90                         ; (A, Start)
            jr z, .t
            ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, [sv_st]
            and a
            jr nz, .go
            inc a                           ; the menu
            ld [sv_st], a
            ld a, 4
            call txt_var
            jr .t
.go:        call fade_out
            jp game_start

set_tick:   ld a, l
            ld [scr_tickf], a
            ld a, h
            ld [scr_tickf + 1], a
            ret
; the bottom rows (15-17) from text variant A
txt_var:    ld b, 15
            ld c, 3
            jp scr_q
; a title frame: every second frame a step: the finger (frames 0 4, 1 2, 2 2, 3 4, 2 2, 1 2 steps),
; the blink; the cursor in the menu
t_tick:     ld a, [sv_fr]
            rra
            jr c, .spr
            ld hl, sv_at
            dec [hl]
            jr nz, .b
            ld a, [sv_anim]
            inc a
            cp 6
            jr c, .a
            xor a
.a:         ld [sv_anim], a
            ld hl, .seq
            add a, a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl+]                     ; the variant, its steps
            ld b, [hl]
            ld hl, sv_at
            ld [hl], b
            ld b, ANIM_R0
            ld c, ANIM_NR
            call scr_q
.b:         ld a, [sv_st]
            and a
            jr nz, .spr
            ld hl, sv_bt
            dec [hl]
            jr nz, .spr
            ld [hl], 10
            ld a, [sv_bs]
            xor 1
            ld [sv_bs], a
            add a, 5                        ; (5 the copyright alone, 6 with the text)
            call txt_var
.spr:       ld a, [sv_st]                   ; the cursor: at START (x 40, y 133: word_3E36C6)
            and a
            ret z
            ld hl, OAMBUF
            ld a, 133 + CUR_DY + 16
            ld [hl+], a
            ld a, 40 + CUR_DX + 8
            ld [hl+], a
            ld a, CUR_T
            ld [hl+], a
            ld [hl], 0
            ret
.seq:       db 0, 4, 1, 2, 2, 2, 3, 4, 2, 2, 1, 2

section bank SCR_BANK, $7C00
fade_tab:   incbin_bytes S_FADETAB          ; (32-aligned: 17 levels x 32 values)
