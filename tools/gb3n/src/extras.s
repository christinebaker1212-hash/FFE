; ---- Extras (owner, 2026-11-28: FF1's Sound Test and Bestiary in FF3), code bank CODE10, from the
; Select menu: full-screen windows as the field menus (WRAM bank 2 canvas, menu_on). The Sound
; Test plays every one of FF3's 63 songs through the game's own sound driver; the names are ours,
; by where the game plays each song (soundtest.py, from the user's ROM at build time).

ST_N       = 63                 ; FF3's songs (soundtest.py N_SONGS)

; [TEST] the test hooks (main.s: tst_choc set by the test harness), here to keep bank 0 free
tst_run:    ld a, [tst_choc]
            ld b, a
            xor a
            ld [tst_choc], a
            ld a, b
            cp $D0                          ; ($D0-$EF: that event command, $F0-$FF: special
            jr c, .n1                       ;   animation n)
            ld [ev_cmd], a
            cp $F0
            jp c, ev_misc
            and $0F
            ld [ev_par], a
            jp ev_spec
.n1:        cp $B0                          ; ($B0: the battle tst_btl)
            jr nz, .n3
            ld a, [tst_btl]
            ld [act_id], a
            jp battle_go
.n3:        cp $A5                          ; ($A5: the fat chocobo)
            ret nz
            ld a, CODE13
            ld hl, choc13
            jp far_call
; [/TEST]
ex_open:    call oam_hide
            call menu_pals
            call hand_ld
            call font_menu
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [ex_cur], a
.draw:      call ex_clear
            ld bc, $0000
            ld de, $1403
            call ex_box
            ld hl, ex_t_ex
            ld bc, $0101
            call ex_str
            ld bc, $0003
            ld de, $140F
            call ex_box
            ld hl, ex_t_st
            ld bc, $0405
            call ex_str
            call ex_show
.l:         ld a, [ex_cur]                  ; the hand at row 5 + 2 n
            add a, a
            add a, 5
            ld c, a
            ld b, 4
            call ex_hand
            call ex_keys
            bit 1, a
            jr nz, .x
            bit 0, a
            jr z, .l
            call st_main
            jr .draw
.x:         call ex_hoff
            call font_back
            xor a
            ld [menu_on], a
            jp wait_vbl

; ---- the Sound Test (as FF1's): left / right a song, A plays it, B back (the map's song again)
st_main:    call ex_clear
            ld bc, $0000
            ld de, $1403
            call ex_box
            ld hl, ex_t_st
            ld bc, $0101
            call ex_str
            ld bc, $0003
            ld de, $140F
            call ex_box
            ld hl, ex_song
            ld bc, $0405
            call ex_str
            ld hl, ex_h0
            ld bc, $020B
            call ex_str
            ld hl, ex_h1
            ld bc, $020D
            call ex_str
            ld hl, ex_h2
            ld bc, $020F
            call ex_str
            call .num
            call ex_show
.l:         ld bc, $0405
            call ex_hand
            call ex_keys
            bit 1, a
            jr nz, .x
            bit 0, a
            jr nz, .play
            ld b, 1
            bit 4, a
            jr nz, .ch
            ld b, ST_N - 1
            bit 5, a
            jr z, .l
.ch:        ld a, [st_i]                    ; (wraps)
            add a, b
            cp ST_N
            jr c, .s
            sub ST_N
.s:         ld [st_i], a
            call .num
            call ex_show
            jr .l
.play:      ld a, [st_i]
            call snd_song
            ld hl, ex_now                   ; ("Now playing" under its name)
            ld bc, $0408
            call ex_str
            call ex_show
            jr .l
.x:         jp map_song_r                   ; (the map's song again)
.num:       ld a, [st_i]                    ; the song's number, its count, its name
            inc a
            ld b, 0
.t:         sub 10
            jr c, .t1
            inc b
            jr .t
.t1:        add a, 10 + $80
            ld e, a
            ld a, b
            add a, $80
            ld bc, $0A05
            call m_put
            ld a, e
            inc b
            call m_put
            ld hl, ex_of
            ld bc, $0C05
            call ex_str
            ld hl, ex_blank
            ld bc, $0407
            call ex_str
            ld hl, ex_blank
            ld bc, $0408
            call ex_str
            ld a, [st_i]
            add a, a
            ld l, a
            ld h, 0
            ld de, st_names
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, $0407
            jp ex_str

; ---- helpers (the field menus' are in CODE1)
; the canvas blank (the window colour)
ex_clear:   ld hl, MC_MAP
            ld de, MC_ATTR
            ld bc, 32 * 18
.l:         ld a, $FF
            ld [hl+], a
            ld a, PAL_TXT
            ld [de], a
            inc de
            dec bc
            ld a, b
            or c
            jr nz, .l
            ld a, PAL_TXT
            ld [m_tattr], a
            ret
; a window: B, C = left, top; D, E = width, height
ex_box:     push bc
            ld a, $F7
            call m_put
            ld h, d
            dec h
            dec h
.t:         inc b
            ld a, $F8
            call m_put
            dec h
            jr nz, .t
            inc b
            ld a, $F9
            call m_put
            pop bc
            push bc
            ld l, e
            dec l
            dec l
.m:         inc c
            push bc
            ld a, $FA
            call m_put
            ld a, b
            add a, d
            dec a
            ld b, a
            ld a, $FB
            call m_put
            pop bc
            dec l
            jr nz, .m
            inc c
            ld a, $FC
            call m_put
            ld h, d
            dec h
            dec h
.b:         inc b
            ld a, $FD
            call m_put
            dec h
            jr nz, .b
            inc b
            ld a, $FE
            call m_put
            pop bc
            ret
; the string at HL (0-ended) from column B, row C
ex_str:     ld a, [hl+]
            and a
            ret z
            call m_put
            inc b
            jr ex_str
; the canvas to the screen in the next V-Blank, the window over the whole screen
ex_show:    ld a, 1
            ld [m_dirty], a
            ld [menu_on], a
            jp wait_vbl
; the hand with its fingertip before the text at column B, row C (FF1's rule)
ex_hand:    ld a, b
            add a, a
            add a, a
            add a, a
            sub 16 - 8
            ld b, a
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, 16
            ld c, a
            ld hl, oam_buf + 4 * 36
            ld de, EX_HAND
            call .one                       ; TL
            ld a, c
            add a, 8
            ld c, a
            call .one                       ; BL
            ld a, b
            add a, 8
            ld b, a
            ld a, c
            sub 8
            ld c, a
            call .one                       ; TR
            ld a, c
            add a, 8
            ld c, a
.one:       ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ret
ex_hoff:    ld hl, oam_buf + 4 * 36
            ld b, 4
            jp oam_hide.l0
; a frame; A = the new presses (the directions again after 16 frames, then every 4)
ex_keys:    call wait_vbl
            call read_pad
            ldh a, [pad]
            ld b, a
            ld a, [ex_old]
            cpl
            and b
            ld c, a
            ld a, b
            ld [ex_old], a
            and $F0
            jr z, .nr
            ld hl, ex_rep
            inc [hl]
            ld a, [hl]
            cp 16
            jr c, .o
            ld [hl], 12
            ld a, b
            and $F0
            or c
            ld c, a
            jr .o
.nr:        xor a
            ld [ex_rep], a
.o:         ld a, c
            ret

; START with no name (owner, 2026-11-28; FF1's name entry): one of member nm_ch's preset names
; (title.py TL_PN: FF1's lists, Luneth / Arc / Refia / Ingus), at random, not the last one again
nm_preset:  ld a, [nm_ch]
            add a, a
            ld e, a
            ld d, 0
            ld hl, TL_PN
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]                     ; B = how many
            ld b, a
            ldh a, [rDIV]
.m:         cp b
            jr c, .k
            sub b
            jr .m
.k:         ld c, a
            ld a, [np_last]
            cp c
            jr nz, .ok
            inc c
            ld a, c
            cp b
            jr c, .ok
            ld c, 0
.ok:        ld a, c
            ld [np_last], a
            add a, a                        ; HL = the name (6 codes)
            add a, c
            add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [nm_ch]                   ; DE = the member's name ($6106 + $40 n)
            rrca
            rrca
            add a, 6
            ld e, a
            ld d, high(GS + $100)
            ld bc, $0600                    ; B = 6 codes, C = the length
.c:         ld a, [hl+]
            ld [de], a
            inc de
            cp $FF
            jr z, .s
            inc c
.s:         dec b
            jr nz, .c
            ld a, c
            ld [nm_pos], a
            ret


; ---- the dialogue box's colour and gradient (ui.s dg_init sets it up; CODE10 for room): V-Blank / STAT, C = 0 / 1
DG_LN:      db 6, 9, 11, 14, 17, 19, 22, 24, 27, 30, 32, 35, 38, 40, 43
dg_x:       dec c
            jr z, dg_stat
            ; (fall through)
; V-Blank (interrupts off): the box gone: wp_on 0, the map's colour; else level 0, the first line's
; interrupt, the window on (the handler leaves LCDC to wp_on's owner) and the box's rows (win_vbl)
dg_vbl:     ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            ld a, [win_on]
            and a
            jr nz, .on
            xor a
            ld [wp_on], a
            call .rest
            call .restq
            ld a, WIN_LINE - 1
            ldh [rLYC], a
            jr .x
.on:        ldh a, [pal_dirty]              ; (a palette change first: then the box's colour)
            and a
            call nz, pal_up
            ld a, [dg_bcps]                 ; the frame's colour 2: level 0
            ldh [rBCPS], a
            ld a, [DG_COL]
            ldh [rBCPD], a
            ld a, [DG_COL + 1]
            ldh [rBCPD], a
            ld a, [dg_bcps]                 ; the letters' palette DG_Q: the frame's colours 0 and
            and $3F                         ;   3, the shadow, level 0
            sub 4
            add a, low(pal_sh)
            ld l, a
            ld a, high(pal_sh)
            adc a, 0
            ld h, a
            ld a, $80 | (DG_Q * 8)
            ldh [rBCPS], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [dg_sh]
            ldh [rBCPD], a
            ld a, [dg_sh + 1]
            ldh [rBCPD], a
            ld a, [DG_COL]
            ldh [rBCPD], a
            ld a, [DG_COL + 1]
            ldh [rBCPD], a
            inc hl
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl]
            ldh [rBCPD], a
            ld a, [dg_flat]
            and a
            jr nz, .fl
            xor a
            ld [dg_i], a
            ld a, [DG_LN]
            dec a
            jr .ly
.fl:        ld a, 15
            ld [dg_i], a
            ld a, WIN_LINE - 1
.ly:        ldh [rLYC], a
            ldh a, [rLCDC]
            set 5, a
            ldh [rLCDC], a
            xor a
            ld [wp_on], a
            call win_vbl
            ld a, 3
            ld [wp_on], a
.x:         pop af
            ldh [rSVBK], a
            ret
.rest:      ld a, [dg_bcps]                 ; the map's own colour 2 (pal_sh)
            ldh [rBCPS], a
            and $3F
            add a, low(pal_sh)
            ld l, a
            ld a, high(pal_sh)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ldh [rBCPD], a
            ld a, [hl]
            ldh [rBCPD], a
            ret
.restq:     ld a, $80 | (DG_Q * 8)          ; the box gone: DG_Q's own colours (only the box shows
            ldh [rBCPS], a                  ;   it on the field: kept to line 48's end while open)
            ld hl, pal_sh + DG_Q * 8
            ld b, 8
.rq:        ld a, [hl+]
            ldh [rBCPD], a
            dec b
            jr nz, .rq
            ret
; STAT (A, B, C, H, L only): the next level in its line's H-Blank; at line 47 the window off and the
; map's colour (C = 1: the frame's sound after it)
dg_stat:    ldh a, [rSVBK]
            ld b, a
            ld a, 1
            ldh [rSVBK], a
            ld a, [dg_i]
            cp 15
            jr nc, .last
            inc a
            ld [dg_i], a
            add a, a
            add a, low(DG_COL)
            ld l, a
            ld h, high(DG_COL)
            ld a, [hl+]
            ld c, a
            ld h, [hl]
            ld a, [dg_bcps]
            ld l, a
.w:         ldh a, [rSTAT]
            and 3
            jr nz, .w
            ld a, l
            ldh [rBCPS], a
            ld a, c
            ldh [rBCPD], a
            ld a, h
            ldh [rBCPD], a
            ld a, $80 | (DG_Q * 8 + 4)      ; (and the letters' palette)
            ldh [rBCPS], a
            ld a, c
            ldh [rBCPD], a
            ld a, h
            ldh [rBCPD], a
            ld a, [dg_i]
            cp 15
            ld a, WIN_LINE - 1
            jr nc, .ly
            ld a, [dg_i]
            add a, low(DG_LN)
            ld l, a
            ld a, high(DG_LN)
            adc a, 0
            ld h, a
            ld a, [hl]
            dec a
.ly:        ldh [rLYC], a
            ld a, b
            ldh [rSVBK], a
            ld c, 0
            ret
.last:
.w2:        ldh a, [rSTAT]
            and 3
            jr nz, .w2
            ldh a, [rLCDC]
            res 5, a
            ldh [rLCDC], a
            call dg_vbl.rest
            ld a, b
            ldh [rSVBK], a
            ld c, 1
            ret


section wram, $C377
ex_cur:     ds 1
st_i:       ds 1
ex_old:     ds 1
ex_rep:     ds 1
