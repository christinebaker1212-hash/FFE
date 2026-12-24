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
sv_lvl     = SCRW + 0              ; fade level 0 (black) .. 15
sv_dirty   = SCRW + 1              ; palettes to upload in the V-Blank
sv_nq      = SCRW + 2              ; rows staged (SCRQ) for the next V-Blank: entries
sv_qe      = SCRW + 3              ; (the staging area's end, 2)
sv_qa      = SCRW + 5              ; (scr_q: the variant, first row, rows, buffer (2), source (2))
sv_qr      = SCRW + 6
sv_qn      = SCRW + 7
sv_qb      = SCRW + 8
sv_src     = SCRW + 10
sv_tab     = SCRW + 12             ; the screen's table (18 bytes: screen_data in build.py)
sv_bk      = SCRW + 28             ; (its data's bank: sv_tab + 16)
sv_anim    = SCRW + 30             ; the title: the animation's step, its timer
sv_at      = SCRW + 31
sv_cur     = SCRW + 32             ; a menu's item
sv_ct      = SCRW + 33             ; counters
sv_ct2     = SCRW + 34
sv_t       = SCRW + 35             ; (fade: the direction)
sv_fr      = SCRW + 37             ; (frames)
sv_tr      = SCRW + 38             ; (fade_set temporaries)
sv_tg      = SCRW + 39
scr_tickf  = SCRW + 40             ; (the screen's per-step routine while fading, 2)
sv_pp      = SCRW + 42             ; the pad at the last step
sv_sp      = SCRW + 43             ; the keys pressed since the last step
sv_save    = SCRW + 44             ; the title: a save to continue
sv_it      = SCRW + 45             ; a menu's items (pmenu, 2)
sv_cc      = SCRW + 47             ;   its B code
sv_e       = SCRW + 48             ; the entries: up to 8 x (rows, destination (2), map source (2),
                                   ;   attribute source (2))
sv_gs      = SCRW + 112            ; a screen's groups' states (scr_grp; 8)
                                   ; (sv_e: 8 entries, + 104 at most)
sv_rv      = SCRW + 120            ; its row variants' table (2)
sv_hc      = SCRW + 122            ; the screen's per-line palette program: its address in the data
sv_hcn     = SCRW + 124            ;   bank (0: none), its bytes
sv_hcb     = SCRW + 126            ;   its bank (- 256)
sv_hcon    = SCRW + 104            ; the program runs (hc_sw)
sv_hcw     = SCRW + 105            ;   wanted: the screen shown whole (hc_want)
sv_tm      = SCRW + 106            ; the title's countdown to the demo (2)
sv_mbk     = SCRW + 127            ; the maps' bank (- 256: the screen's table, after sv_hcb)
sv_scy     = SCRW + 108            ; SCY (scr_vbl)
sv_ss      = SCRW + 109            ; the title animation: its scroll stream's place (2)
sv_ta      = SCRW + 111            ;   a counter
sv_fv      = $CFCA                 ; (ta_fade: the frame it began in)
sv_npre    = $CFC3                 ; (no ta_pre this step)
sv_code    = SCRW + $FE            ; (t_code: the title code's keys so far; after hc_stub's copy at HC_RAM,
tc_on      = SCRW + $FF            ;   below SCRQ) $A5: the title code taken (scr_step1)
sv_fst     = $CFC4                 ; (the fade state staged at SCRF: ta_pre)
HC_ST      = $CF80                 ; the V-Blank's start: line 0's palettes, the first write's index, the
                                   ;   first piece (67 bytes; 64-aligned; screens.py HC_ST)
HC_RAM     = SCRW + $80            ; the program's fixed-RAM routines (hc_stub: 128 bytes at most)
HC_ORG     = $D000                 ; the program itself: WRAM bank HC_WB (free until a level loads)
HC_WB      = 5
SCRQ       = $CA00                 ; the staging area (16-aligned for the DMA; up to $CFFF)
SCRF       = $CC00                 ; (a fade state's records: scr.s ta_fade; up to HC_ST)

section bank 0, snd_end0
; title_far: the SEGA screen, the title and its menu (bank SCR_BANK); it ends in game_start
title_far:  ld hl, rLCDC                    ; (no sprites meanwhile: oam_init sets Sonic's palettes at once)
            res 1, [hl]
            call oam_init                   ; (the OAM DMA routine in HRAM; it maps bank 1)
            ld a, SCR_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            jp scr_title
; BC bytes of the screen's data bank (256 + sv_bk) at HL -> DE; the caller's bank back. Interrupts stay
; on (the per-line palettes need every H-Blank): the bank's shadows (cur_rb, cur_rbh) are set first, so
; an interrupt that maps its own banks puts this one back
dcopy:      ldh a, [cur_rb]
            push af
            ld a, 1
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, [sv_bk]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, b                         ; (BC = 0: an H-Blank DMA, HDMA5 = E, its source and
            or c                            ;   destination set; waited for: vhdma)
            jr z, .h
            ld a, c                         ; (counted by C, then B)
            and a
            jr z, .l
            inc b
.l:         ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .l
            dec b
            jr nz, .l
.x:         xor a
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            reti
.h:         ld a, [sv_hcon]                 ; (no interrupts meanwhile, the sound maps its own banks; with a
            and a                           ;   per-line program they go on: puz.s pzl_up after the sound)
            jr nz, .hn
            di
.hn:        ld a, e
            ldh [rHDMA5], a
.w:         ldh a, [rHDMA5]                 ; (done: bit 7 set)
            rla
            jr nc, .w
            jr .x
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
; the V-Blank's work for a screen: OAM, palettes, the staged map rectangles
scr_vbl:    call hram_dma
            call hc_sw
            ld a, [sv_scy]
            ldh [rSCY], a
            ld a, [sv_dirty]
            and a
            jr z, .r
            xor a
            ld [sv_dirty], a
            ld a, $80
            ldh [rOCPS], a
            ld a, [sv_hcon]                 ; (the BG palettes: the per-line program's own)
            and a
            ld hl, pal_cur + 64
            jr nz, .ob
            ld hl, pal_cur                  ; (8 bytes a pass: about a third of the V-Blank less)
            ld a, $80
            ldh [rBCPS], a
            ld c, low(rBCPD)
            ld b, 8
.b:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .b
.ob:        ld c, low(rOCPD)
            ld b, 8
.o:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec b
            jr nz, .o
.r:         ld a, [sv_nq]                   ; the staged rows by general DMA: whole rows of 32 (map
            and a                           ;   bytes to VRAM bank 0, attributes to bank 1); as many
            ret z                           ;   as the V-Blank has time for (rows x 4 blocks up to 96;
            ld b, a                         ;   the first always), the rest left for the next one
            ld hl, sv_e
            xor a
            ld [sv_tr], a                   ; (blocks so far)
.e:         ldh a, [rLY]                    ; (in the V-Blank with room: lines 144-150)
            cp 144
            jr c, .stop
            cp 151
            jr nc, .stop
            ld a, [hl]                      ; (rows x 4 + so far > 96: stop, unless the first)
            add a, a
            add a, a
            ld c, a
            ld a, [sv_tr]
            and a
            jr z, .go
            add a, c
            cp 97
            jr nc, .stop
.go:        ld a, [sv_tr]
            add a, c
            ld [sv_tr], a
            ld a, [hl+]                     ; entry: rows, destination, map source, attribute source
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
            ld [sv_nq], a
            ret
.stop:      ld a, b                         ; (the B entries left moved to the front)
            ld [sv_nq], a
            ld c, a
            add a, a
            add a, a
            add a, a
            sub c
            ld c, a
            ld de, sv_e
.mv:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .mv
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
            call mcopy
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

; ---- a screen loaded with the LCD off; HL = its table (this bank; words: tiles, bank 0 bytes, bank 1
; bytes, maps (720 bytes each: map, attributes), palette states (64 bytes each), OBJ tiles, their
; bytes, OBJ palettes; then the data's bank, the states); variant 0, state 0; black until shown
scr_load:   ldh a, [rLCDC]                  ; (the display on: the program goes off in the V-Blank
            bit 7, a                        ;   that brings black, scr_lon)
            call z, hc_kill
            call .ld
            jp hc_load
.ld:        ld de, sv_tab
            ld bc, 18
            call memcpy
            ld de, sv_hc                    ; (then the per-line palette program: address, bytes, bank;
            ld bc, 6                        ;   the maps' bank)
            call memcpy
            xor a
            ld [sv_scy], a
            ldh a, [rLCDC]                  ; (the display on: loaded behind black, no white frame)
            bit 7, a
            jp nz, scr_lon
            xor a                           ; (V-Blank only while loading)
            ldh [rIE], a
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
.copy:      ld a, b                         ; BC bytes at HL -> DE (the screen's data bank)
            or c
            ret z
            jp dcopy
.map:       ld a, 18                        ; 18 rows of 20 at HL -> DE (rows of 32), through mcopy
.mr:        push af
            ld bc, 20
            call mcopy
            ld a, e
            add a, 12
            ld e, a
            jr nc, .mn
            inc d
.mn:        pop af
            dec a
            jr nz, .mr
            ret

; scr_load with the display on: black palettes and no sprites first, then the tiles by H-Blank DMA
; (vhdma), the map through the staging rows, the palettes (still black)
scr_lon:    xor a
            ldh [in_step], a                ; (a level's uploads and map copies: none now)
            ldh [map_fl], a
            ld [hd_attr], a
            ld [sv_nq], a
            ld [sv_lvl], a
            call fade_set
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            call scr_frame
            ld a, $40
            ldh [rSTAT], a
            ld a, HUD_TOP
            ldh [rLYC], a
            ld a, 3
            ldh [rIE], a
            ld a, %10000111                 ; (BG map $9800)
            ldh [rLCDC], a
            xor a
            ldh [rSCX], a
            ldh [rSCY], a
            ld hl, sv_tab                   ; tiles: bank 0 $8800, then bank 1 $8800
            call .w
            push hl
            ld hl, sv_tab + 2
            call .w
            ld b, h
            ld c, l
            pop hl
            push hl
            push bc
            xor a
            ld de, $8800
            call .job
            pop bc
            pop hl
            add hl, bc
            push hl
            ld hl, sv_tab + 4
            call .w
            ld b, h
            ld c, l
            pop hl
            ld a, 1
            ld de, $8800
            call .job
            ld hl, sv_tab + 12              ; OBJ tiles (bank 0 $8000)
            call .w
            ld b, h
            ld c, l
            ld hl, sv_tab + 10
            call .w
            xor a
            ld de, $8000
            call .job
            ldh a, [sv_v0]                  ; the map (variant 0, or the one asked for: sv_v0)
            ld b, 0
            ld c, 18
            call scr_q
            xor a
            ldh [sv_v0], a
            call scr_frame
            ld hl, sv_tab + 8               ; palettes (black until shown)
            call .w
            ld de, pal_tgt
            ld bc, 64
            call dcopy
            ld hl, sv_tab + 14
            call .w
            ld de, pal_tgt + 64
            ld bc, 64
            call dcopy
            jp fade_set
.w:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; BC bytes (16s) at HL (the data bank) -> DE, VRAM bank A: by H-Blank DMA (vhdma; behind black)
.job:       ldh [rVBK], a
            ld a, b
            or c
            jr z, .jx
            call vhdma
.jx:        xor a
            ldh [rVBK], a
            ret

; BC bytes (16s) of the data bank (sv_bk) at HL (16-aligned) -> DE (VRAM bank as set) by H-Blank DMA,
; 2048 at a time (16 a line: about 2.3 KB a frame); for loads behind black (scr_lon)
vhdma:      ld a, b                         ; n = min(BC, 2048) -> vh_t
            or c
            ret z
            ld a, b
            cp 8
            jr c, .sm
            xor a
            ldh [vh_t], a
            ld a, 8
            jr .go
.sm:        ld a, c
            ldh [vh_t], a
            ld a, b
.go:        ldh [vh_t + 1], a
            ld a, h                         ; the source, the destination
            ldh [rHDMA1], a
            ld a, l
            ldh [rHDMA2], a
            ld a, d
            ldh [rHDMA3], a
            ld a, e
            ldh [rHDMA4], a
            push bc
            push de
            ldh a, [vh_t + 1]               ; n / 16 - 1, bit 7: H-Blank DMA
            swap a
            and $F0
            ld b, a
            ldh a, [vh_t]
            swap a
            and $0F
            or b
            dec a
            or $80
            ld e, a
            ld bc, 0
            call dcopy
            pop de
            ldh a, [vh_t]                   ; HL, DE += n; BC -= n
            ld c, a
            ldh a, [vh_t + 1]
            ld b, a
            add hl, bc
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            pop bc
            push hl
            ld hl, vh_t
            ld a, c
            sub [hl]
            ld c, a
            inc l
            ld a, b
            sbc [hl]
            ld b, a
            pop hl
            jr vhdma
; dcopy from the maps' bank (sv_mbk)
mcopy:      ld a, [sv_bk]
            push af
            ld a, [sv_mbk]
            ld [sv_bk], a
            call dcopy
            pop af
            ld [sv_bk], a
            ret
; ---- fades: pal_cur = pal_tgt with sv_lvl - 15 added to each of R, G, B (4 bits, clamped: the NGPC's
; GlobalFadeLine; fade_tab); uploaded in the next V-Blank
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
; the per-line palettes wanted: the screen has a program and shows whole (level 15)
hc_want:    ld hl, sv_hc
            ld a, [hl+]
            or [hl]
            jr z, .n
            ld a, [sv_lvl]
            cp 15
            ld a, 1
            jr z, .s
.n:         xor a
.s:         ld [sv_hcw], a
            ret

; ---- per-line palettes (screens.py build_hc): a screen's program is a piece of code for each H-Blank
; that writes the BG colours the next line needs, so its cells show more colours than 8 palettes hold
; (the NGPC's two planes and sprites over each other). It runs from WRAM bank HC_WB; the STAT interrupt
; (mode 0, every line) enters through stat_vec (hc_ent), each piece sets the next one's address there and
; leaves through HC_RAM's ends (hc_stub); the V-Blank (vbl_vec) writes line 0's palettes and starts over.
; The frame's sound runs after one of the pieces (interrupts on: the pieces go on over it).
hc_load:    ld hl, sv_hc                    ; the program into its bank, the fixed-RAM routines
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            ret z
            ld bc, 67                       ; (its pieces: after the V-Blank start)
            add hl, bc
            push hl
            ld hl, sv_hcn
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            ld hl, -67
            add hl, bc
            ld b, h
            ld c, l
            pop hl
            ld a, HC_WB
            ldh [rSVBK], a
            ld a, [sv_bk]                   ; (the program's own bank for the copy)
            push af
            ld a, [sv_hcb]
            ld [sv_bk], a
            ld de, HC_ORG
            call dcopy
            ld a, 1
            ldh [rSVBK], a
            ld hl, sv_hc                    ; (its V-Blank start to HC_ST)
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, HC_ST
            ld bc, 67
            call dcopy
            pop af
            ld [sv_bk], a
hc_stl:     ld hl, hc_stub
            ld de, HC_RAM
            ld bc, hc_stub_end - hc_stub
            jp memcpy
; the switch, in the V-Blank (scr_vbl): on when wanted, off when not
hc_sw:      ld a, [sv_hcw]
            ld hl, sv_hcon
            cp [hl]
            ret z
            and a
            jr z, hc_kill
            ld [hl], a
            di
            ld hl, hc_ent
            ld de, stat_vec
            ld b, 12
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, low(HC_RAM + hc_s_vbl - hc_stub)
            ldh [vbl_vec + 1], a
            ld a, high(HC_RAM + hc_s_vbl - hc_stub)
            ldh [vbl_vec + 2], a
            ld a, $08                       ; (STAT: every H-Blank)
            ldh [rSTAT], a
            call HC_RAM + hc_s_vin - hc_stub
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            reti
; off at once: the interrupts' own routines back, the plain palettes up in the next V-Blank
hc_kill:    xor a
            ld [sv_hcon], a
            di
            call vec_init
            ld a, $40
            ldh [rSTAT], a
            ld a, HUD_TOP
            ldh [rLYC], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ld a, 1
            ld [sv_dirty], a
            reti
; the interrupts' routines in RAM (main.s $40, $48): the game's
vec_init:   xor a                           ; (no boss rows: view.s rw_ev)
            ldh [rw_k], a
            ldh [rs_mc], a                  ; (nor an act's card: res.s)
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
            ret
; the STAT interrupt's entry with a program (12 bytes -> stat_vec; its jump: the H-Blank's piece)
hc_ent:     push af
            ldh a, [rSVBK]
            ldh [hc_sv], a
            ld a, HC_WB
            ldh [rSVBK], a
            jp HC_ORG                       ; (set by hc_s_vin before the first H-Blank)
; the routines copied to HC_RAM (screens.py HC_SHP, HC_SHE, HC_EXIT): a piece's ends (HL pushed or not;
; A: the next piece's address, low); once a frame, from line 39 on, the frame's sound (as view.s
; stat_isr; interrupts on: the pieces go on over it)
hc_stub:    pop hl
            ld [stat_vec + 10], a
            ldh a, [hc_sv]
            ldh [rSVBK], a
            ldh a, [rLY]
            cp 39
            jr c, .r
            ldh a, [hc_sf]
            and a
            jr nz, .s
.r:         pop af
            reti
.s:         xor a
            ldh [hc_sf], a
            ld [MBC5_BANKH], a
            ei
            call snd_frame
            ldh a, [cur_rbh]
            ld [MBC5_BANKH], a
            pop af
            ret
hc_s_vbl:   push af                         ; the V-Blank: line 0's palettes, then the game's routine
            push hl
            call HC_RAM + hc_s_vin - hc_stub
            pop hl
            pop af
            jp vbl_isr
hc_s_vin:   ld a, $80                       ; line 0's palettes, the first write's index, the first piece
            ldh [rBCPS], a                  ;   (HC_ST)
            ld hl, HC_ST
.l:         ld a, [hl+]
            ldh [rBCPD], a
            bit 6, l
            jr z, .l
            ld a, [hl+]
            ldh [rBCPS], a
            ld a, [hl+]
            ld [stat_vec + 10], a
            ld a, [hl]
            ld [stat_vec + 11], a
            ld a, 1
            ldh [hc_sf], a
            ret
hc_stub_end:
; fades (FadeInFromBlack / FadeOutToBlack): the global fade -15 .. 0 (levels 0 .. 15), a level a step;
; the screen's tick runs each step meanwhile
fade_in:    ld a, 1
            jr fade
fade_out:   ld a, -1
fade:       ld [sv_t], a
            ld b, 15
.l:         push bc
            ld a, [sv_t]
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            call fade_set
            call scr_tick
            call scr_step
            pop bc
            dec b
            jr nz, .l
            ret

; ---- steps: the game's 30 a second (WaitSomeFrames, FrameWaitCnt 2): two frames; sv_sp: the keys
; pressed since the last step (JoypadPress)
scr_step:   call scr_frame
scr_step1:  call scr_frame
scr_key1:   ldh a, [pad]
            ld hl, sv_pp
            ld b, [hl]
            ld [hl], a
            ld c, a
            ld a, b
            cpl
            and c
            ld [sv_sp], a
            ld a, [tc_on]                   ; (the title code on the SEGA screen, the title and its menu)
            cp $A5
            jr nz, .x
            push bc
            push de
            push hl
            call t_code
            pop hl
            pop de
            pop bc
.x:         ld a, [sv_sp]
            ret
scr_keys:   call read_pad                   ; (the SEGA screen's voice: voice.s)
            jr scr_key1
; A steps, the tick each
scr_steps:  push af
            call scr_tick
            call scr_step
            pop af
            dec a
            jr nz, scr_steps
            ret
scr_tick:   ld hl, scr_tickf
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
scr_none:   ret
set_tick:   push af                         ; (A kept)
            ld a, l
            ld [scr_tickf], a
            ld a, h
            ld [scr_tickf + 1], a
            pop af
            ret
; the palette state A of the screen (screens.py build: states): its BG palettes as the target
scr_pst:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, sv_tab + 8
            ld a, [de]
            add a, l
            ld l, a
            inc de
            ld a, [de]
            adc a, h
            ld h, a
            ld de, pal_tgt
            ld bc, 64
            call dcopy
            jp fade_set
; the screen shown at once (SetDefaultWindow): fade level 15
scr_show:   ld a, 15
            ld [sv_lvl], a
            jp fade_set

; ---- the SEGA screen (LoadSegaScreen, FadeToTitle): palette $30 (black), 30 steps; blended to $7C,
; a step each (FadePalLine: 16 a step, PalBlendLUT); 90 steps (A / B: the title at once, its music
; started: LoadTitleScr); faded out (FadeOutToBlack): the title animation (LoadTitleAnim)
scr_title:  ld sp, $C800
            ld a, SCR_BANK                  ; (far_call comes back to it)
            ldh [hbank], a
            call vec_init
            xor a                           ; (a boss level left: no uploads, no row colours of its map, main.s bo_vblk)
            ldh [bo_v], a
            ld a, [gmode]                   ; (a trial's act over: back into its room)
            and a
            jp nz, tra_go
            ld a, $A5
            ld [tc_on], a                   ; (the title code from here: scr_step1, t_code)
            xor a
            ld [sv_code], a
            ld hl, dm_x                     ; (the demo's end: A / B, the title with its music; else the SEGA
            ld a, [hl]                      ;   screen)
            ld [hl], 0
            dec a
            jr nz, .s
            inc a
            jp sw_title
.s:         ld hl, lives                    ; the game over (game.s .next): with a continue left, the screen for it
            bit 7, [hl]                     ;   (Game_Continue); else the SEGA screen
            jr z, .sg
            ld [hl], 0
            ld hl, sav_pz0                  ; (the act's puzzle parts: dropped)
            ld a, SAVEB
            call far_call
            ld a, [conts]
            and a
            jp nz, cs_scr
.sg:        ld a, $A5
            ld [tc_on], a
            ld hl, scr_none
            call set_tick
            ld hl, SCRT_SEGA
            call scr_load
            ld a, 1
            call scr_pst
            call scr_show
            ld a, 30
            call scr_steps
            ld a, 2
.bl:        push af
            call scr_pst
            call scr_step
            pop af
            inc a
            cp 16
            jr c, .bl
            xor a
            call scr_pst
            call scr_step                   ; (the last colours up)
            and $30
            jr nz, .sk1
            ld hl, vo_play                  ; SegaScr_PlaySnd: the voice (voice.s), the steps' first part
            ld a, VOICEB
            call far_call
            jr c, .sk1
            ld a, 89
            sub b
.w:         push af
            call scr_step
            ld a, [sv_sp]
            and $30                         ; (A, B)
            jr nz, .sk
            pop af
            dec a
            jr nz, .w
            call fade_out
            jp t_anim
.sk:        pop af
.sk1:
            ld a, 1
            jp sw_title

; ---- the title animation (LoadTitleAnim: 690 steps from here to the demo; ShowTitleAnim). A: the
; ring comes down from above (the cameras at -80, a line a step), three sparkles with it, twinkling
; (loc_3E7AD5; sound $83 at step 11); B: the SONIC logo rises under it (6 pictures, a step each);
; C: Sonic bursts out (16 steps); D: a blank step, then the title, its sky / ground lines faded in from
; black (word_3E78FA: 16 a step, screens.py states) while Sonic's sprites end; then PRESS "A" BUTTON
; (loc_3E375B). A at any time before it: the title at once with its music (LoadTitleScr)
TA_W0      = 10                     ; (steps from the load to the ring's first line)
TA_W1      = 32                     ; (steps with the ring at rest before the logo)
t_anim:     ld a, 1
            call snd_group
            ld a, low(690)
            ld [sv_tm], a
            ld a, high(690)
            ld [sv_tm + 1], a
            xor a
            ld [sv_ct2], a                  ; (steps since the load: the sound at 11)
            ld hl, ta_tick
            call set_tick
            ld hl, SCRT_TANIM
            call scr_load
            call ta_blank                   ; (the BG rows below the picture: the backdrop)
            ld hl, scr_tanim_hcs            ; the scroll stream -> SCRQ, its start -> HC_ST
            ld de, SCRQ
            ld bc, SCRN_TANIM_HCS
            ld a, [sv_bk]
            push af
            ld a, SCRB_TANIM_HCS
            ld [sv_bk], a
            call dcopy
            pop af
            ld [sv_bk], a
            ld hl, SCRQ
            ld de, HC_ST
            ld bc, 67
            call memcpy
            ld a, low(SCRQ + 67)
            ld [sv_ss], a
            ld a, high(SCRQ + 67)
            ld [sv_ss + 1], a
            ld a, TA_SCROLL
            ld [sv_scy], a
            ld a, TA_SCROLL
            ld [sv_ta], a                   ; (the sparkles: lines above where they end)
            xor a
            ld [sv_anim], a                 ; (their frame, its steps)
            ld a, 2
            ld [sv_at], a
            call ta_spk
            call scr_show
            ld a, TA_W0
            call ta_steps
            ld b, TA_SCROLL                 ; A: a line a step
.sc:        push bc
            call ta_scroll
            ld hl, sv_scy
            dec [hl]
            ld hl, sv_ta
            dec [hl]
            call ta_step
            pop bc
            dec b
            jr nz, .sc
            ld a, TA_W1
            call ta_steps
            ld hl, scr_none                 ; B, C: the sparkles gone; a picture a step
            call set_tick
            ld hl, OAMBUF
            ld bc, 24
            call memclr
            ld hl, ta_seq
            ld b, 22
.pc:        push bc
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld c, a
            push hl
            ld a, d
            call scr_q
            call ta_step
            pop hl
            pop bc
            dec b
            jr nz, .pc
            call tm_dec                     ; D: blank (SetEmptyWindow: the load's own), the title with
            ld a, 8                         ;   Sonic's sprites at step 17 (variant 8)
            ldh [sv_v0], a
            ld hl, SCRT_TITLE
            call scr_load
            call ta_frames
            ld a, $FF
            ld [sv_fst], a
            xor a
            ld [sv_npre], a
            call ta_fade
            call scr_show                   ; (state 0 a step: the program on from the next V-Blank)
            ld a, 1
            call ta_pre
            call ta_step
            ld hl, ta_ends
.d:         ld a, [hl+]                     ; (each step: the fade's next state; Sonic's frame)
            cp $FF
            jr z, .dx
            push hl
            call ta_act
            pop hl
            ld a, [hl+]
            push hl
            push af
            call ta_fade
            call z, scr_frame               ; (the step's first frame)
            pop af
            inc a                           ; (the next state staged in the second)
            cp SCRS_TITLE
            call c, ta_pre
            call scr_tick
            call scr_step1
            call ta_st2
            pop hl
            jr .d
.dx:        jp t_press
; Sonic's frames on the title (variants 8 .. 10: steps 17, 24, 28) and the fade's states (16 .. 224 a
; step, then the colours themselves: 14) for the steps 18 .. 31
ta_ends:    db 0, 1,  0, 2,  0, 3,  0, 4,  0, 5,  0, 6,  0, 7,  9, 8,  0, 9,  0, 10,  0, 11,  10, 12
            db $80, 13,  1, 14,  $FF
; a fade step's other change (shown with its state): 8 .. 10 Sonic's frames, 1 the title's first (pointing),
; $80 the PRESS state's start (loc_3E375B, while the fade still runs: the copyright line, the title music)
ta_act:     and a
            ret z
            cp $80
            jr z, .p
            cp 1
            jr nz, end_var
            xor a
            jr end_var
.p:
            ld a, 1                         ; (the music: queued after the next state's staging, ta_pre)
            ld [sv_npre], a
            ld a, 4
            jp txt_var
ta_seq:     incbin_bytes TA_SEQ         ; (each step of B, C: the picture, its first row, rows: build.py)
ta_spk_t:   incbin_bytes TA_SPK         ; (the sparkles' frames: cells, (dy, dx, tile) x 2)
ta_spx:     incbin_bytes TA_SPX         ; (their x, the line where they end)
; the rows of Sonic's last frames from variant A
end_var:    ld b, END_R0
            ld c, END_NR
            jp scr_q
; the staged rows up before the screen shows
ta_frames:  call scr_frame
            ld a, [sv_nq]
            and a
            jr nz, ta_frames
            ret
; A steps of the animation
ta_steps:   push af
            call ta_step
            pop af
            dec a
            jr nz, ta_steps
            ret
; a step of the animation: its tick, the sound at step 11, the countdown; A: the title
ta_step:    call scr_tick
            call scr_step
ta_st2:     call tm_dec
            ld hl, sv_ct2
            inc [hl]
            ld a, [hl]
            cp 11
            jr nz, .a
            ld hl, $83
            call snd_play
.a:         ld a, [sv_sp]
            bit 4, a
            ret z
            ld sp, $C800                    ; (LoadTitleScr: the title at once, its music)
            ld a, 1
            jp sw_title
; the sparkles' step: their frame (2 steps each, 6 frames), their sprites
ta_tick:    ld hl, sv_at
            dec [hl]
            jr nz, ta_spk
            ld [hl], 2
            ld a, [sv_anim]
            inc a
            cp 6
            jr c, .f
            xor a
.f:         ld [sv_anim], a
; the three sparkles (OAM 0-5): frame sv_anim, sv_ta lines above where they end
ta_spk:     ld a, [sv_anim]                 ; DE = the frame's cells (7 bytes a frame)
            ld e, a
            add a, a
            add a, a
            add a, a
            sub e
            add a, low(ta_spk_t)
            ld e, a
            ld a, high(ta_spk_t)
            adc a, 0
            ld d, a
            ld hl, OAMBUF
            ld bc, ta_spx
            ld a, 3
.s:         push af
            push de
            ld a, [de]                      ; (cells)
            inc de
            push af
            call .c
            pop af
            dec a
            jr z, .h
            call .c
            jr .n
.h:         xor a                           ; (the second: hidden)
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
.n:         inc bc
            inc bc
            pop de
            pop af
            dec a
            jr nz, .s
            ret
.c:         ld a, [bc]                      ; a cell (DE): y = the end's + dy - sv_ta + 16; x + dx + 8
            ld [sv_tr], a                   ;   (BC: x, the end's y)
            inc bc
            ld a, [bc]
            dec bc
            ld [sv_tg], a
            push bc
            ld a, [de]
            inc de
            ld b, a
            ld a, [sv_tg]
            add a, b
            ld b, a
            ld a, [sv_ta]
            ld c, a
            ld a, b
            sub c
            add a, 16
            ld [hl+], a
            ld a, [de]
            inc de
            ld b, a
            ld a, [sv_tr]
            add a, b
            add a, 8
            ld [hl+], a
            pop bc
            ld a, [de]
            inc de
            ld [hl+], a
            xor a
            ld [hl+], a
            ret
; the BG map's rows 18 - 27 the backdrop cell (the ring's start: the lines below the picture)
ta_blank:   call ta_frames
            ld hl, SCRQ
            ld bc, 320
            ld e, TA_BLKT
            call .f
            ld bc, 320
            ld e, TA_BLKA
            call .f
            ld hl, sv_e
            ld a, 10
            ld [hl+], a
            ld a, low($9800 + 18 * 32)
            ld [hl+], a
            ld a, high($9800 + 18 * 32)
            ld [hl+], a
            ld a, low(SCRQ)
            ld [hl+], a
            ld a, high(SCRQ)
            ld [hl+], a
            ld a, low(SCRQ + 320)
            ld [hl+], a
            ld a, high(SCRQ + 320)
            ld [hl], a
            ld a, 1
            ld [sv_nq], a
            jp ta_frames
.f:         ld a, e
            ld [hl+], a
            dec bc
            ld a, b
            or c
            jr nz, .f
            ret
; the scroll a line up (screens.py build_hc: scroll): the next line's index and first piece, the
; palette entries the H-Blank before the line had loaded, back (HC_ST)
ta_scroll:  ld hl, sv_ss
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, HC_ST + 64
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            ld a, [hl+]                     ; (entries)
            and a
            jr z, .x
            ld b, a
.e:         ld a, [hl+]
            add a, low(HC_ST)
            ld e, a
            ld d, high(HC_ST)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .e
.x:         ld a, l
            ld [sv_ss], a
            ld a, h
            ld [sv_ss + 1], a
            ret
; the fade's state A (0 .. 14) into the program (screens.py hcp / hcv; build.py: records of an address
; and the colour's two bytes; the V-Blank start's in HC_ST, the pieces' in WRAM bank HC_WB, the high
; byte two after the low)
ta_fade:    ld b, a
            jr ta_fade0
; fade state A's records -> SCRF (ta_fade's, staged in a step's idle frame)
ta_pre:     ld b, a
            call ta_stg
            ld hl, sv_npre                  ; (the title music, PRESS "A" BUTTON, loc_3E375B: asked
            ld a, [hl]                      ;   for here, its first sound frame (about 60 lines) falls
            ld [hl], 0                      ;   in the next step's patch, which waits for the beam)
            and a
            ret z
            ld hl, $21
            jp snd_play
ta_stg:     ld a, b
            ld [sv_fst], a
            ld hl, scr_title_hcr
            ld de, SCRL_TITLE
            and a
            jr z, .s
.m:         add hl, de
            dec a
            jr nz, .m
.s:         ld de, SCRF
            ld bc, SCRL_TITLE
            ld a, [sv_bk]
            push af
            ld a, SCRB_TITLE_HCR
            ld [sv_bk], a
            call dcopy
            pop af
            ld [sv_bk], a
            ret
; the title's fade state A: the colours in the program, behind the beam; NZ: done after the frame's end,
; its V-Blank work done here (a frame of the step used)
ta_fade0:   ld a, [sv_fst]                  ; (staged already: ta_pre)
            cp b
            call nz, ta_stg
            ldh a, [vbl_cnt]                ; (the frame it starts in)
            push af
            ld [sv_fv], a
            ld hl, SCRF                     ; the start's colours (for the next V-Blank)
            ld b, [hl]
            inc hl
            ld d, high(HC_ST)
.h:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .h
            ld a, HC_WB                     ; the pieces', each once its H-Blank is past: the frame
            ldh [rSVBK], a                  ;   shows the old state whole, the next the new one
.v0:        ldh a, [rLY]                    ; (from the frame's first line: not in the V-Blank before)
            cp 144
            jr nc, .v0
.g:         ld a, [hl+]
            cp $FF
            jr z, .x
            ld c, a
.w:         ldh a, [rLY]                    ; (no wait once the frame is over: held up by an
            cp c                            ;   interrupt, the rest at once)
            jr nc, .d
            ld a, [sv_fv]
            ld b, a
            ldh a, [vbl_cnt]
            cp b
            jr z, .w
.d:         ld a, [hl+]
            ld d, a
            ld b, [hl]
            inc hl
.p:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld [de], a
            inc de
            inc de
            ld a, [hl+]
            ld [de], a
            dec b
            jr nz, .p
            jr .g
.x:         ld a, 1
            ldh [rSVBK], a
            pop af                          ; (past the frame's end, still in the V-Blank: its work
            ld b, a                         ;   now; NZ: a frame of the step used)
            ldh a, [vbl_cnt]
            cp b
            ret z
            ldh a, [rLY]
            cp 144
            jr nc, .v
            xor a
            ret
.v:         call scr_vbl
            ld hl, sv_fr
            inc [hl]
            call read_pad
            or 1
            ret

; ---- PRESS "A" BUTTON (loc_3E375B): the title music, the copyright line, Sonic's first frame held 10
; steps more (AniScr_3E3B22), the words 10 steps on, 10 off (loc_3E37C0); A: Menu Select, the menu
; (sub_23B1DC: SwitchToTitle, no new music); the countdown's end: the demo
t_press:    xor a                           ; (the music, the copyright line, Sonic's first frame:
            ld [sv_anim], a                 ;   the fade's last steps, ta_ends)
            ld a, 13
            ld [sv_at], a
            ld a, 5                         ; (variant 5: the copyright line and the words)
            call txt_var
            ld a, 9
            ld [sv_ct], a
            ld a, 1
            ld [sv_ct2], a
            ld hl, t_fing
            call set_tick
.l:         call scr_step
            call t_fing
            ld hl, sv_ct
            dec [hl]
            jr nz, .nb
            ld [hl], 10
            ld a, [sv_ct2]
            xor 1
            ld [sv_ct2], a
            add a, 4                        ; (variant 4: the copyright line alone)
            call txt_var
.nb:        ld a, [sv_sp]
            bit 4, a                        ; A
            jr nz, .a
            call tm_dec
            jr nz, .l
            jp t_demo
.a:         ld hl, $80                      ; (Menu Select)
            call snd_play
            call scr_black
            xor a
            jp sw_title
; the title code (owner's): Up x 3, Down x 3, Left x 3, Right x 3 on the SEGA screen, the title animation, PRESS "A"
; BUTTON or the menu (each step's new keys, scr_step1 while tc_on): all six Chaos Emeralds for the games started until
; the power is off (ss_emr bit 7: not saved; plr.s sup_chk: Super Sonic) and 50 rings at each
; start (ring.s ring_init), with the ring sound; a wrong key starts it again (Up: as its first)
t_code:     ld a, [sv_sp]
            and a
            ret z
            ld b, a
            ld hl, sv_code
            ld a, [hl]
            cp 12
            jr c, .i
            xor a
            ld [hl], a
.i:         ld c, -1
.d:         inc c
            sub 3
            jr nc, .d
            ld a, c
            add a, low(.keys)
            ld e, a
            ld a, high(.keys)
            adc 0
            ld d, a
            ld a, [de]
            cp b
            jr nz, .no
            inc [hl]
            ld a, [hl]
            cp 12
            ret nz
            ld [hl], 0
            ld a, $BF
            ld [ss_emr], a
            ld hl, $49A                     ; (Ring: +$400, outside the title's sound group)
            jp snd_play
.no:        ld a, b
            cp $04
            ld a, 1
            jr z, .s
            xor a
.s:         ld [hl], a
            ret
.keys:      db $04, $08, $02, $01
; the countdown (sv_tm) a step on; Z at its end
tm_dec:     ld hl, sv_tm
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl-], a
            or [hl]
            ret
; the demo (StartDemoPlay, LoadDemoPlay: bgc.s dm_*; after it the SEGA screen, or the title on A / B)
t_demo:     xor a
            ld [tc_on], a
            call scr_black
            ld a, 1
            ld [dm_on], a
            jp game_start

; ---- the title (SwitchToTitle; A = 1: the title music started, group 1 $21): shown at once (no
; fade); Sonic wags his finger (AniScr_3E3B2A); the menu: START / GO TO ROOM (CONTINUE between them
; with a save: word_3E36C0 / C6), the cursor (sub_3E3982), up / down (Cursor Move when it moves), A
; (Menu Select; GO TO ROOM: the music faded out): the game or the Room Select
sw_title:   and a
            jr z, .nm
            ld a, 1
            call snd_group
            ld hl, $21
            call snd_play
.nm:        ld hl, SCRT_TITLE
            call scr_load
            xor a
            ld [sv_anim], a
            ld a, 4
            ld [sv_at], a
            call has_save
            ld [sv_save], a
            add a, 6                        ; (the menu: variant 6, 7 with a save)
            call txt_var
            call has_save                   ; (the cursor: START)
            ld a, 0
            ld [sv_cur], a
            ld hl, t_tick
            call set_tick
            call t_tick
            call scr_show
            call .tm
.t:         call scr_step
            call t_tick
            ld a, [sv_sp]                   ; (a key: the demo's 900 steps start again, loc_23B203)
            and $1F
            call nz, .tm
            call tm_dec
            jp z, t_demo
            ld a, [sv_sp]
            ld b, a
            bit 2, b                        ; up
            jr z, .nu
            ld a, [sv_cur]
            and a
            jr z, .nu
            dec a
            call .lim
            ld [sv_cur], a
            call .mv
.nu:        bit 3, b                        ; down
            jr z, .nd
            ld a, [sv_cur]
            cp 2
            jr z, .nd
            inc a
            call .lim
            ld [sv_cur], a
            call .mv
.nd:        bit 4, b                        ; A
            jr z, .t
            xor a
            ld [tc_on], a                   ; (the title code: no more)
            ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, [sv_cur]
            cp 2
            jr z, .room
            call scr_black                  ; (SetEmptyWindow; KillObjectTree)
            ld a, [sv_cur]
            and a
            jp nz, zone_sel                 ; (CONTINUE: Zone Select, cont.s)
            ld a, START_LEVEL
            ld [cur_level], a
            jp game_start
.room:      ld hl, 0                        ; (Fade Out)
            call snd_play
            call scr_black
            xor a
            jp go_room
.lim:       ld c, a                         ; (no save: START and GO TO ROOM only)
            ld a, [sv_save]
            and a
            ld a, c
            ret nz
            cp 1
            ret nz
            ld a, b
            and 4
            ld a, 0
            ret nz
            ld a, 2
            ret
.mv:        push bc
            ld hl, $82                      ; (Cursor Move)
            call snd_play
            pop bc
            ret
.tm:        ld a, low(900)
            ld [sv_tm], a
            ld a, high(900)
            ld [sv_tm + 1], a
            ret
; the screen blank at once (SetEmptyWindow)
scr_black:  xor a
            ld [sv_lvl], a
            call fade_set
            call scr_step
            ld hl, OAMBUF
            ld bc, 160
            jp memclr
; A = 1: a saved game to CONTINUE (ChkCanContinue: Get_byte_6A63 >= 0)
has_save:   ld e, SV_NXT
            ld hl, sav_rd
            ld a, SAVEB
            call far_call
            rlca
            cpl
            and 1
            ret
; the text rows (TXT_R0 ..) from variant A
txt_var:    ld b, TXT_R0
            ld c, TXT_NR
            jp scr_q
; a title step: the finger (frames 0 4, 1 2, 2 2, 3 4, 2 2, 1 2 steps); the cursor
t_tick:     call t_fing
            jr t_cur
t_fing:     ld hl, sv_at
            dec [hl]
            ret nz
            ld a, [sv_anim]
            inc a
            cp 6
            jr c, .a
            xor a
.a:         ld [sv_anim], a
            ld hl, t_seq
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
            jp scr_q
t_cur:      ld a, [sv_save]                 ; the cursor (x $28, y: its item's)
            and a
            ld hl, t_ys
            jr z, .y
            ld hl, t_ys + 3
.y:         ld a, [sv_cur]
            add a, l
            ld l, a
            jr nc, .y2
            inc h
.y2:        ld a, [hl]
            ld hl, OAMBUF
            add a, CUR_DY + 16
            ld [hl+], a
            ld a, $28 + CUR_DX + 8
            ld [hl+], a
            ld a, CUR_T
            ld [hl+], a
            ld [hl], 0
            ret
t_seq:      db 0, 4, 1, 2, 2, 2, 3, 4, 2, 2, 1, 2
t_ys:       db MENU_Y1, MENU_Y1, MENU_Y2, MENU_Y0, MENU_Y1, MENU_Y2

; ---- the palette-highlight menus (loc_3E5062 with DoRoomSelection): HL = a descriptor (screen,
; items: code, up, right, down, left ($FF none); the code for B), A = the item first selected. Faded
; in; the item's highlight (palette state item + 1) blinks, 5 steps on, 5 off; the pad moves by the
; item's row (KeyMask2Dir: up, right, down, left), Cursor Move; A: Menu Select, the item flashes 30
; steps (on at (count & 3) = 2, off at 0), faded out: A = its code; B: Menu Cancel, faded out: A =
; the B code. The screen's tick (scr_tickf) runs each step
pmenu:      ld [sv_cur], a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld [sv_it], a
            ld a, [hl+]
            ld [sv_it + 1], a
            ld a, [hl]
            ld [sv_cc], a
            ld h, d
            ld l, e
            call scr_load
            xor a
            ld [sv_ct], a
            call fade_in
.m:         call scr_step
            call scr_tick
            ld a, [sv_sp]
            and $0F
            jr z, .k
            call pm_dir
            jr .m
.k:         ld a, [sv_sp]
            bit 4, a
            jr nz, .a
            bit 5, a
            jr z, .bl
            ld hl, $81                      ; (Menu Cancel)
            call snd_play
            call fade_out
            ld a, [sv_cc]
            scf                             ; (carry: B, which the fade's steps took out of sv_sp)
            ret
.bl:        ld hl, sv_ct                    ; the blink
            inc [hl]
            ld a, [hl]
            cp 10
            jr c, .b5
            ld [hl], 0
            xor a
            call scr_pst
            jr .m
.b5:        cp 5
            jr nz, .m
            ld a, [sv_cur]
            inc a
            call scr_pst
            jr .m
.a:         ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, 30
            ld [sv_ct], a
.f:         call scr_step
            call scr_tick
            ld hl, sv_ct
            dec [hl]
            ld a, [hl]
            and 3
            cp 2
            jr nz, .f0
            ld a, [sv_cur]
            inc a
            call scr_pst
            jr .fc
.f0:        and a
            jr nz, .fc
            xor a
            call scr_pst
.fc:        ld a, [sv_ct]
            and a
            jr nz, .f
            call fade_out
            call pm_item
            ld a, [hl]
            and a
            ret
; HL = the item's row of the table (5 bytes)
pm_item:    ld a, [sv_cur]
            ld c, a
            add a, a
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld hl, sv_it
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, bc
            ret
; a move: the item's row (KeyMask2Dir: up 1, right 2, down 3, left 4); the old item plain, the new
; one's blink restarted (on at the next step)
pm_dir:     ld b, 1
            bit 2, a
            jr nz, .d
            inc b
            bit 0, a
            jr nz, .d
            inc b
            bit 3, a
            jr nz, .d
            inc b
.d:         push bc
            call pm_item
            pop bc
            ld c, b
            ld b, 0
            add hl, bc
            ld a, [hl]
            cp $FF
            ret z
            ld [sv_cur], a
            xor a
            call scr_pst
            ld hl, $82                      ; (Cursor Move)
            call snd_play
            ld a, 4
            ld [sv_ct], a
            ret

; ---- GO TO ROOM (ShowGoToRoom: the Options music after 15 steps, group $0F $31, DoDelayedBGM) and its
; rooms (RoomJumpTbl): Room Select (loc_3CCBF4: B to the title), Game Option (r1B), Puzzle Room (r1D);
; A = Room Select's item first selected
go_room:    push af
            ld a, 15
            ld [sv_ct2], a                  ; (the music's delay)
            pop af
room_sel:   ld hl, room_tick
            call set_tick
            ld hl, pm_room
            call pmenu
            jr c, .t                        ; (B: the title)
            cp $FF                          ; (EXIT: the title, DoRoomJump's $FF)
            jr z, .t
            cp $1B
            jp z, opt_room
            cp $1D
            jr nz, .r
            xor a
            jr puz_room
.t:         ld a, 1
            jp sw_title
.r:         cp $02
            jr nz, .du
.tr:        ld hl, trm_go                   ; (the Trial Room: troom.s)
.t1:        ld a, TROOMB
            call far_call
            xor a
            jr room_sel
.du:        ld a, [sv_cur]                  ; (Duel Room: not yet)
            jr room_sel
; from a trial's act (gmode: scr_title): the options as set, the time kept, the Trial Room
tra_go:     ld hl, sav_opt
            ld a, SAVEB
            call far_call
            ld a, [lvl_state]               ; cleared: its time kept (ADVANCED: with 50 rings)
            cp 4
            ld a, 5
            jr nz, .n
            ld a, [gmode]
            and 3
            dec a
            ld b, a
            jr z, .s
            ld hl, rings
            ld a, [hl+]
            sub 50
            ld a, [hl]
            sbc 0
            ld a, 5
            jr c, .n
.s:         ld a, [cur_level]
            add a, LVL_BASE
            ld e, a
            ld hl, sav_trt
            ld a, SAVEB
            call far_call
.n:         ld [gm_top], a
            ld a, 15                        ; (the rooms' music's delay)
            ld [sv_ct2], a
            ld hl, tra_main
            jr room_sel.t1
; (troom.s tm_play) the act cur_level of gmode: Normal, with Time Over
trm_play:   ld sp, $C800
            ld a, SCR_BANK
            ldh [hbank], a
            ld a, 1
            ld [opt_diff], a
            ld [opt_tmo], a
            call scr_black
            jp game_start
; (troom.s: its menu D (0 the room's, 1 RANKING), first item B -> A the item's code; carry: B Button)
trm_pm:     ld hl, room_tick
            call set_tick
            ld hl, pm_trl
            ld a, d
            and a
            ld a, b
            jp z, pmenu
            ld hl, pm_rnk
            jp pmenu
pm_trl:     dw SCRT_TRL, trl_tab
            db 0
pm_rnk:     dw SCRT_RNK, rnk_tab
            db 0
trl_tab:    incbin_bytes TRL_TAB
rnk_tab:    incbin_bytes RNK_TAB
puz_room:   ld hl, room_tick
            call set_tick
            ld hl, pm_puz
            call pmenu
            ld b, a
            ld a, 2                         ; (B: Room Select, PUZZLE ROOM)
            jr c, room_sel
            ld hl, puz_far                  ; (Build / View / Initialize: puz.s)
            ld a, SAVEB
            call far_call
            jr puz_room
; (puz.s: a screen by its table at DE)
scr_ldde:   ld h, d
            ld l, e
            jp scr_load
pm_room:    dw SCRT_ROOM, room_tab
            db $FF
pm_puz:     dw SCRT_PUZ, puz_tab
            db 1
; a GO TO ROOM step: the Options music, its delay (DoDelayedBGM)
room_tick:  ld hl, sv_ct2
            ld a, [hl]
            and a
            ret z
            dec [hl]
            ret nz
            ld a, $0F
            call snd_group
            ld hl, $31
            jp snd_play
puz_tab:    incbin_bytes PUZ_TAB
room_tab:   incbin_bytes ROOM_TAB

; ---- a row for the next V-Blank: HL = its 20 map bytes, then 20 attribute bytes (the data bank),
; B = the BG row (staged as scr_q's entries)
scr_qrde:   ld h, d                         ; (trial.s: the row's bytes at DE)
            ld l, e
scr_qrow:   ld a, [sv_nq]                   ; (8 entries staged: the V-Blanks take some first)
            cp 8
            jr c, .ok
            push bc
            push hl
            call scr_frame
            pop hl
            pop bc
            jr scr_qrow
.ok:        push hl
            ld a, [sv_nq]                   ; the buffer: after the last entry's
            and a
            ld hl, SCRQ
            jr z, .b
            ld a, [sv_qe]
            ld l, a
            ld a, [sv_qe + 1]
            ld h, a
.b:         ld d, h
            ld e, l
            ld a, [sv_nq]                   ; the entry (7 bytes): 1 row, $9800 + 32 B, DE, DE + 32
            ld c, a
            add a, a
            add a, a
            add a, a
            sub c
            add a, low(sv_e)
            ld l, a
            ld h, high(sv_e)
            ld [hl], 1
            inc hl
            push hl
            ld l, b
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld bc, $9800
            add hl, bc
            ld b, h
            ld c, l
            pop hl
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld a, e
            add a, 32
            ld [hl+], a
            ld a, d
            adc a, 0
            ld [hl], a
            ld a, e                         ; (the buffer's end: + 64)
            add a, 64
            ld [sv_qe], a
            ld a, d
            adc a, 0
            ld [sv_qe + 1], a
            ld hl, sv_nq
            inc [hl]
            pop hl
            push de
            ld bc, 20
            call dcopy
            pop de
            ld a, e
            add a, 32
            ld e, a
            jr nc, .c
            inc d
.c:         ld bc, 20
            jp dcopy
; the rows of group A ($FF: all) staged as its state (and the other groups' on them) is now
; (build.py: SCRR_ tables: row, groups, 3 x (group, multiplier), variants' data)
scr_grpb:   ld a, b                         ; (by far_call: the group in B)
scr_grp:    ld [sv_t + 1], a
            ld hl, sv_rv
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.r:         ld a, [hl]
            cp $FF
            ret z
            push hl
            ld a, [sv_t + 1]                ; (this group's?)
            cp $FF
            jr z, .y
            ld b, a
            inc hl
            ld c, [hl]                      ; (groups)
            inc hl
.f:         ld a, [hl+]
            cp b
            jr z, .y
            inc hl
            dec c
            jr nz, .f
            jr .n
.y:         pop hl
            push hl
            ld b, [hl]                      ; the row
            inc hl
            ld c, [hl]                      ; idx = sum of state x multiplier -> DE
            inc hl
            ld de, 0
.i:         push bc
            ld a, [hl+]                     ; group
            add a, low(sv_gs)
            ld c, a
            ld b, high(sv_gs)
            ld a, [bc]
            ld b, [hl]                      ; multiplier
            inc hl
.m:         and a
            jr z, .md
            push af
            ld a, e
            add a, b
            ld e, a
            jr nc, .mc
            inc d
.mc:        pop af
            dec a
            jr .m
.md:        pop bc
            dec c
            jr nz, .i
            pop hl                          ; data: ptr + 40 idx
            push hl
            push bc
            ld bc, 8
            add hl, bc
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld b, d
            ld c, e
            sla c
            rl b
            sla c
            rl b
            sla c
            rl b                            ; (8 idx)
            add hl, bc
            add hl, bc
            add hl, bc
            add hl, bc
            add hl, bc                      ; (+ 40 idx)
            pop bc
            call scr_qrow
.n:         pop hl
            ld bc, 10
            add hl, bc
            jr .r

; ---- Game Option (loc_3CC51E): shown at once; the lines' values (ShowVal_*, OptScr_ShowLife) and
; the selection bar (OptScr_ShowSel) as row variants; up / down (Cursor Move; EXIT wraps; SOUND TEST
; and SPECIAL STAGE only when unlocked), left / right / A change a value (Cursor Move), A on EXIT
; (Menu Select) or B (Menu Cancel): back to Room Select (its cursor on GAME OPTION)
opt_room:   ld hl, scr_none
            call set_tick
            ld hl, SCRT_OPT
            call scr_load
            ld hl, SCRR_OPT
            ld a, l
            ld [sv_rv], a
            ld a, h
            ld [sv_rv + 1], a
            xor a
            ld [sv_cur], a
            ld hl, opt_unl                  ; the extra lines unlocked (sv_ct), new ones flashing (sv_t2: opt.s)
            ld a, SAVEB
            call far_call
            call opt_states
            ld a, $FF
            call scr_grp
            call scr_frame
            call scr_show
.l:         call opt_fl
            call scr_step
            ld a, [sv_sp]
            ld b, a
            and $0C                         ; up / down: Cursor Move
            jr z, .nud
            push bc
            ld hl, $82
            call snd_play
            pop bc
            ld a, [sv_cur]
            bit 2, b
            jr z, .dn
            and a                           ; up
            jr nz, .u1
            ld a, 6
            jr .set
.u1:        cp 6
            jr nz, .u2
            ld a, [sv_ct]
            add a, 3
            jr .set
.u2:        dec a
            jr .set
.dn:        cp 6                            ; down
            jr nz, .d1
            xor a
            jr .set
.d1:        ld c, a
            ld a, [sv_ct]
            add a, 3
            cp c
            ld a, c
            jr nz, .d2
            ld a, 6
            jr .set
.d2:        inc a
.set:       ld [sv_cur], a
            call opt_upd
            jr .l
.nud:       ld a, [sv_cur]                  ; left / right / A on a value
            cp 4
            jr nc, .ex
            ld a, b
            and $13
            jr z, .ex
            push bc
            ld hl, $82
            call snd_play
            pop bc
            ld a, [sv_cur]
            and a
            jr nz, .v1
            ld hl, opt_diff                 ; (difficulty, time out, auto power off: toggled)
            jr .tog
.v1:        cp 1
            jr nz, .v2
            ld hl, opt_tmo
            jr .tog
.v2:        cp 3
            jr nz, .v3
            ld hl, opt_apo
.tog:       ld a, [hl]
            xor 1
            ld [hl], a
            jr .vd
.v3:        ld a, [opt_lives]               ; player: 1 3 5 (left: down)
            bit 1, b
            jr nz, .vl
            add a, 2
            cp 7
            jr c, .vs
            ld a, 1
            jr .vs
.vl:        sub 2
            jr nc, .vs
            ld a, 5
.vs:        ld [opt_lives], a
.vd:        call opt_upd
            jr .l
.ex:        bit 4, b                        ; A on SOUND TEST / SPECIAL STAGE / EXIT
            jr z, .nb
            ld a, [sv_cur]
            cp 4
            jr c, .l
            ld hl, $80                      ; (Menu Select)
            call snd_play
            ld a, [sv_cur]
            cp 6
            jr z, .out
            push af                         ; the sound test, the special stages (from white), then this screen again
            cp 5                            ;   (opt.s)
            call nz, scr_black
            pop af
            ld b, a
            ld hl, opt_far
            ld a, SAVEB
            call far_call
            ld a, $0F                       ; (OptScr_Return: the options' music)
            call snd_group
            ld hl, $31
            call snd_play
            jp opt_room
.nb:        bit 5, b
            jp z, .l
            ld hl, $81                      ; (Menu Cancel)
            call snd_play
.out:       call scr_black                  ; (KillObjectTree; the options kept: SaveConfigData)
            ld hl, sav_cfg
            ld a, SAVEB
            call far_call
            ld a, 3
            jp room_sel
; the new lines' flash (MenuFlash_SnRun, _SpRun): two steps each colour
opt_fl:     ld a, [sv_ct2]
            and a
            ret z
            ld hl, sv_at
            inc [hl]
            ld a, [hl]
            and 1
            ret nz
            call opt_states
            ld a, 4
            call scr_grp
            ld a, 5
            jp scr_grp
; the groups' states from the options and the cursor; their rows staged
opt_upd:    call opt_states
            ld a, $FF
            jp scr_grp
opt_states: ld hl, sv_gs
            ld a, [opt_diff]                ; group 0: normal 0, easy 1
            xor 1
            ld [hl+], a
            ld a, [opt_tmo]                 ; 1: on 0, off 1
            xor 1
            ld [hl+], a
            ld a, [opt_lives]               ; 2: 3 0, 1 1, 5 2
            ld c, 0
            cp 3
            jr z, .p
            inc c
            cp 1
            jr z, .p
            inc c
.p:         ld [hl], c
            inc hl
            ld a, [opt_apo]                 ; 3: on 0, off 1
            xor 1
            ld [hl+], a
            ld a, [sv_ct]                   ; 4, 5: the unlocked lines
            and a
            ld a, 0
            jr z, .s4
            inc a
            ld c, 1
            call .new
.s4:        ld [hl+], a
            ld a, [sv_ct]
            cp 2
            ld a, 0
            jr c, .s5
            inc a
            ld c, 2
            call .new
.s5:        ld [hl+], a
            xor a                           ; 6: exit
            ld [hl], a
            ld a, [sv_cur]                  ; the selected line: + its values (opt_nv)
            ld e, a
            ld d, 0
            ld hl, sv_gs
            add hl, de
            ld a, e
            ld de, .nv
            add a, e
            ld e, a
            jr nc, .k
            inc d
.k:         ld a, [de]
            add a, [hl]
            ld [hl], a
            ret
.new:       ld b, a                         ; (a line just unlocked, bit C of sv_ct2: its other colour)
            ld a, [sv_ct2]
            and c
            ld a, b
            ret z
            ld a, [sv_at]
            and 2
            ld a, b
            ret nz
            inc a
            ret
.nv:        incbin_bytes OPT_NV
scr_code_end:

section bank SCR_BANK, $7C00
fade_tab:   incbin_bytes S_FADETAB          ; (32-aligned: 16 levels x 32 values)
