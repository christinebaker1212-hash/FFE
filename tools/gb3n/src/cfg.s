; ---- cfg.s (bank CODE11): Config (FF1's Options, owner 2026-11-28: reference FF1 for the specific
; menus and its implementation of them). Pages as FF1's: Config (Battle Speed, Text Speed, Volume,
; Controls >, Window >, Return to Default), Controls (B Dash, Cursor), Window (Red, Green, Blue,
; Gradient: the windows' colour live, as FF1). Left / right change a value; A or Right opens a
; page; B: back (from Config: saved and closed). Kept in cart RAM bank 0 $AD00 with a check (the
; RAM on only around the copy), loaded at boot (cfg_load; defaults if none or damaged).
; (CF_AT, CF_N: cfgs.s, assembled before this bank)
CF_ROWS    = 7
ARROW_CODE = $C9                ; (ui.py: >, and Config's gauges $D0-$D4)
PIP_ON_CODE = $D0
PIP_OFF_CODE = $D1
BAR_ON_CODE = $D2
BAR_OFF_CODE = $D3
LARROW_CODE = $D4

cfg_open:   xor a
            ld [cf_pg], a
            ld [cf_cur], a
.re:        call cf_scr
            call u_flush
            call u_fadein
.l:         ld a, [cf_cur]                  ; the hand: row 5 + n, cell 3
            add a, 5
            ld c, a
            ld b, 3
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [cf_cur]
            bit 6, b
            jr z, .d
            and a
            jr z, .l
            dec a
            jr .s
.d:         bit 7, b
            jr z, .lr
            inc a
            ld c, a
            call cf_count
            cp c
            jr z, .l
            ld a, c
.s:         ld [cf_cur], a                  ; (only the help below changes: the rows stay as they
            ld a, $98                       ;   are, no arrows moving their values about - owner)
            ld [S49], a
            ld a, [cf_cur]                  ; (the hand with the help: one step)
            add a, 5
            ld c, a
            ld b, 3
            call u_handf
            call cf_help
            ld bc, $030E                    ; (its rows 14-16 with their letters, in one V-Blank)
            call u_flushr
            jp .l
.lr:        ld a, b
            and $30
            jr z, .l
            call cf_id
            cp 5                            ; (Return to Default: nothing)
            jr z, .l
            call cf_ispg                    ; (a page: Right opens it)
            jr z, .ch
            bit 4, b
            jr nz, .page
            jr .l
.ch:        call cf_id
            call cf_change
            jr .l
.a:         call cf_id
            cp 5
            jr z, .def
            call cf_ispg
            jr z, .l
.page:      ld [cf_pg], a                   ; (A = the page: Controls 1, Window 2, Game 3)
            xor a
            ld [cf_cur], a
            ld a, $85
            ld [S49], a
            call cf_draw
            call cf_hand
            call u_flush
            jr .l
.def:       ld a, $85                       ; Return to Default
            ld [S49], a
            call cf_defs
            call cf_apply
            call cf_draw
            call cf_hand
            call u_flush
            jr .l
.b:         ld a, $85
            ld [S49], a
            ld a, [cf_pg]
            and a
            jr z, .x
            add a, 2                        ; (back to Config, the hand on the page's line: 3, 4, 5)
            ld [cf_cur], a
            xor a
            ld [cf_pg], a
            call cf_draw
            call cf_hand
            call u_flush
            jp .l
.x:         ld a, CODE10                    ; (cfgs.s)
            ld hl, cfg_save
            call far_call
            call u_fadeoutb                 ; (the main menu drawn while this fades: ui.s)
            jp u_hoff

; the hand at the setting cf_cur, shown with the next u_flush
cf_hand:    ld a, [cf_cur]
            add a, 5
            ld c, a
            ld b, 3
            jp u_handf
; the settings on the page: cf_count -> A; cf_id -> A = the setting's id (0 Battle Speed, 1 Text
; Speed, 2 Volume, 3 Controls, 4 Window, 5 Return to Default, 6 B Dash, 7 Cursor, 8 Red, 9 Green,
; 10 Blue, 11 Gradient, 12 Game, 13 MP - the save's MP mode, mpx.s; the hidden codes' (kn.s): 14 EXP,
; 15 Gil, 16 Capacity - the Konami Code, 17 No Encounters - the Sound Test code)
cf_count:   ld a, [cf_pg]
            cp 3
            jr z, .g
            ld e, a
            ld d, 0
            ld hl, CF_PGN
            add hl, de
            ld a, [hl]
            ret
.g:         ld a, [KN_MARK]                 ; Game: MP; the multipliers with the Konami Code, No
            cp $A5                          ;   Encounters with the Sound Test code (kn.s)
            ld a, 1
            ret nz
            ld a, [SC_MARK]
            cp $5A
            ld a, 4
            ret nz
            inc a
            ret
cf_id:      ld a, [cf_cur]
cf_ida:     ld c, a                         ; (CF_PGS: the page's ids, 7 a page)
            ld a, [cf_pg]                   ; (B kept: the keys)
            ld e, a
            add a, a
            add a, a
            add a, a
            sub e
            add a, c
            ld e, a
            ld d, 0
            ld hl, CF_PGS
            add hl, de
            ld a, [hl]
            ret
; A = a setting's id: Z if not a page, else A = its page (3 -> 1, 4 -> 2, 12 -> 3)
cf_ispg:    cp 3
            jr z, .c
            cp 4
            jr z, .w
            cp 12
            jr z, .g
            xor a
            ret
.c:         ld a, 1
            and a
            ret
.w:         ld a, 2
            and a
            ret
.g:         ld a, 3
            and a
            ret
CF_PGN:     db 7, 2, 4, 1
CF_PGS:     db 0, 1, 2, 3, 4, 12, 5         ; Config
            db 6, 7, 0, 0, 0, 0, 0          ; Controls
            db 8, 9, 10, 11, 0, 0, 0        ; Window
            db 13, 14, 15, 16, 17, 0, 0     ; Game
; left / right (B = the keys) on setting A
cf_change:  ld e, a
            ld d, 0
            ld hl, CF_VAR
            add hl, de
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = its byte
            push hl
            ld hl, CF_MAX
            add hl, de
            ld c, [hl]                      ; C = its count
            ld a, e                         ; (the multipliers: to 128X with the Sound Test code)
            sub 14
            cp 3
            jr nc, .cn
            ld a, [SC_MARK]
            cp $5A
            jr nz, .cn
            ld c, 9
.cn:        pop hl
            ld a, c                         ; (two choices: they turn over; a gauge stops at its
            cp 2                            ;   ends, as Nintendo's sliders)
            ld a, [hl]
            jr z, .flip
            bit 4, b
            jr z, .dn
            inc a
            cp c
            jr c, .s
            ret
.dn:        and a
            ret z
            dec a
            jr .s
.flip:      xor 1
.s:         ld c, a
            ld a, e
            cp 13
            ld a, c
            jr nz, .st
            call mpx_mode                   ; (the MP mode: the party's MP converted, mpx.s)
            jr .sd
.st:        ld [hl], a
.sd:        ld a, $98                       ; (the sound only when it changed)
            ld [S49], a
            call cf_apply
            ld a, [cf_cur]
            call cf_row
            ld a, [cf_i]                    ; (the MP mode: its description too)
            cp 13
            jr z, .hp
            ld a, [cf_cur]                  ; (the row with its letters in one V-Blank)
            add a, 5
            ld c, a
            ld b, 1
            jp u_flushr
.hp:        call cf_help
            jp u_flush
CF_VAR:     dw opt_spd, opt_txt, opt_bgm, 0, 0, 0, opt_dash, opt_curm, win_r, win_g, win_b, opt_grad
            dw 0, MP_MODE, KN_EXP, KN_GIL, KN_CP, SC_NOENC
CF_MAX:     db 8, 5, 8, 1, 1, 1, 2, 2, 32, 32, 32, 2, 1, 3, 5, 5, 5, 2

; the settings take effect: the battle speed into the save block, the volume (NR50), the windows'
; colour and the gradient (shown at once)
cf_apply:   ld a, [opt_spd]
            ld [msg_speed], a
            ld [GS + $10], a
            ld a, [opt_bgm]
            ld b, a
            swap a
            or b
            ldh [rNR50], a
            call u_wcol
            call u_gron
            call u_sv2                      ; (the colours shown now: BG 1-6, the ramp)
            ld hl, u_palt + 8
            ld de, pal_sh + 8
            ld bc, 48
            call memcpy
            ld a, 4
            ld [u_k], a
            call u_grramp
            call u_svr
            ld a, 1
            ldh [pal_dirty], a
            ret
; the defaults (FF1's: Text Speed 3, Volume 7, B Dash on, Cursor Remember, FF3's window colour,
; the gradient on); Battle Speed as it is (FF3 keeps it in the save)
cf_defs:    ld a, 2
            ld [opt_txt], a
            ld a, 7
            ld [opt_bgm], a
            xor a
            ld [opt_dash], a
            ld [opt_curm], a
            ld [opt_grad], a
            ld hl, CF_WIN
            ld a, [hl+]
            ld [win_r], a
            ld a, [hl+]
            ld [win_g], a
            ld a, [hl]
            ld [win_b], a
            ret

; the title (boot, soft reset, game over) and so a new game: the default window colour and gradient,
; not the last file's (FF1's rule, owner 2026-11-29; a file brings its own when loaded: save.s)
cfg_defwin: xor a
            ld [opt_grad], a
            ld hl, CF_WIN
            ld a, [hl+]
            ld [win_r], a
            ld a, [hl+]
            ld [win_g], a
            ld a, [hl]
            ld [win_b], a
            ret

; ---- the screen (owner, 2026-11-28: a beautiful Config): the title with where you are (Config, or
; Config > the page), the settings one a row with their values as gauges (pips for the speeds and the
; volume, a bar in its own colour for red / green / blue), the values fixed in place (owner: no
; arrows shifting them at the hand), and a help window under the list for the row at the hand
CF_BUF     = $DB80              ; (WRAM 2: a value's string)
cf_scr:     call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1403
            call u_box
            ld bc, $0003
            ld de, $140A
            call u_box
            ld bc, $000D
            ld de, $1405
            call u_box
cf_draw:    ld c, 1                         ; the title (pool 0-9)
            call cf_clr
            xor a
            ld [u_pool], a
            ld a, [cf_pg]
            and a
            ld a, UP_YELLOW
            jr z, .t0
            ld a, UP_GREY
.t0:        ld [u_pal], a
            ld bc, $0101
            ld hl, U_CONFIG
            call u_text
            ld a, [cf_pg]
            and a
            jr z, .rows
            ld hl, U_ARROW                  ; Config > the page (the arrow between the words)
            ld a, 2
            call u_text0
            ld a, UP_YELLOW
            ld [u_pal], a
            ld a, [cf_pg]
            dec a
            ld hl, U_CTRL
            jr z, .t1
            dec a
            ld hl, U_WIN
            jr z, .t1
            ld hl, U_GAMEP
.t1:        call u_text
.rows:      xor a
.r:         push af
            call cf_row
            pop af
            inc a
            cp CF_ROWS
            jr nz, .r
            call cf_help
            ld a, 1
            ld [uf_req], a
            ret
; row C's cells 1-18 cleared
cf_clr:     push hl
            ld b, 1
            ld a, UP_WHITE | 8
            ld [u_at], a
            ld l, 18
            ld a, U_FILL
            call u_rowf
            pop hl
            ret
; line A of the page (row 5 + A; pool 10 + 17 A, 17 cells from cell 3 - seven lines end before the
; help's pool at 130): the setting's name, its value
cf_row:     ld [cf_t], a
            add a, 5
            ld c, a
            call cf_clr
            ld a, [cf_t]
            ld b, a
            swap a                          ; 16 A + A
            add a, b
            add a, 10
            ld [u_pool], a
            call cf_count
            ld b, a
            ld a, [cf_t]
            cp b
            ret nc
            call cf_ida
            ld [cf_i], a
            add a, a
            ld e, a
            ld d, 0
            ld hl, CF_NAME
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [cf_t]
            add a, 5
            ld c, a
            ld b, 3
            call u_text
            ld a, [cf_i]                    ; the value's colour: red / green / blue their own
            ld b, UP_RED
            cp 8
            jr z, .p
            ld b, UP_GREEN
            cp 9
            jr z, .p
            ld b, UP_LABEL
            cp 10
            jr z, .p
            ld b, UP_YELLOW
.p:         ld a, b
            ld [u_pal], a
            ld de, CF_BUF
            ld a, [cf_i]
            cp 5                            ; (Return to Default: nothing)
            ret z
            call cf_ispg
            jr z, .adj
            ld a, ARROW_CODE                ; a page: >
            ld [de], a
            inc de
            jr .end
.adj:       ld a, [cf_i]
            cp 3
            jr c, .pips
            cp 8
            jr c, .word
            cp 11
            jr c, .bar
.word:      call cf_word                    ; On / Off, Remember / Reset
.cw:        ld a, [hl+]
            and a
            jr z, .rar
            ld [de], a
            inc de
            jr .cw
.pips:      ld hl, CF_PIPS                  ; Battle Speed 8, Text Speed 5, Volume 7 pips
            ld c, a
            ld b, 0
            add hl, bc
            ld c, [hl]                      ; C = the pips
            call cf_var
            ld a, [cf_i]
            cp 2
            ld a, [hl]
            jr z, .pv
            inc a
.pv:        ld b, a                         ; B = those on
            ld h, PIP_ON_CODE
            ld l, PIP_OFF_CODE
            jr .run
.bar:       ld c, 31                        ; a bar of 31: those on = the value
            call cf_var
            ld b, [hl]
            ld h, BAR_ON_CODE
            ld l, BAR_OFF_CODE
.run:       ld a, b                         ; B of H, then C - B of L
            and a
            jr z, .r2
.r1:        ld a, h
            ld [de], a
            inc de
            dec c
            dec b
            jr nz, .r1
.r2:        ld a, c
            and a
            jr z, .rar
.r3:        ld a, l
            ld [de], a
            inc de
            dec c
            jr nz, .r3
.rar:
.end:       xor a
            ld [de], a
            ld a, [cf_t]
            add a, 5
            ld c, a
            ld b, 19
            ld a, [cf_i]                    ; (a bar ends at cell 16: its number after)
            cp 8
            jr c, .w
            cp 11
            jr nc, .w
            ld b, 16
.w:         ld hl, CF_BUF
            push bc
            call u_textr
            pop bc
            ld a, b
            cp 16
            jr nz, .x
            call cf_var                     ; red / green / blue: the number
            ld e, [hl]
            ld d, 0
            push bc
            call u_ntoa
            pop bc
            ld b, 19
            call u_textr
.x:         ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
; HL = the byte of setting cf_i (DE kept)
cf_var:     push de
            ld a, [cf_i]
            ld e, a
            ld d, 0
            ld hl, CF_VAR
            add hl, de
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop de
            ret
; HL = the word of setting cf_i (6 B Dash, 7 Cursor, 11 Gradient, 13 MP, 14-16 the multipliers, 17 No
; Encounters)
cf_word:    ld a, [cf_i]
            cp 14
            jr c, .w0
            cp 17
            jr z, .ne
            call cf_var
            ld a, [hl]
            add a, a
            push de
            ld e, a
            ld d, 0
            ld hl, CF_XN
            add hl, de
            pop de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
.ne:        ld a, [SC_NOENC]                ; (Off 0, On 1)
            ld hl, U_OFFW
            and a
            ret z
            ld hl, U_ON
            ret
.w0:        cp 13
            jr z, .mp
            cp 7
            jr z, .cur
            cp 6
            ld a, [opt_dash]
            jr z, .oo
            ld a, [opt_grad]
.oo:        ld hl, U_ON
            and a
            ret z
            ld hl, U_OFFW
            ret
.cur:       ld a, [opt_curm]
            ld hl, U_REMEM
            and a
            ret z
            ld hl, U_RESET
            ret
.mp:        ld a, [MP_MODE]                 ; Classic / Adjusted / Modern
            ld hl, U_MPCL
            and a
            ret z
            ld hl, U_MPAD
            dec a
            ret z
            ld hl, U_MPMO
            ret
CF_PIPS:    db 8, 5, 7
CF_XN:      dw U_KN0, U_KN1, U_KN2, U_KN3, U_KN4, U_KN5, U_KN6, U_KN7, U_KN8
; the help for the row at the hand (rows 14-16, pool 130-183)
cf_help:    ld c, 14
.cl:        push bc
            call cf_clr
            pop bc
            inc c
            ld a, c
            cp 17
            jr nz, .cl
            ld a, 130
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, CODE10                    ; (the texts: ui.py CFG_HELP in bank CODE10)
            ld [u_fbk], a
            call cf_id
            cp 14                           ; (the hidden codes' rows: after MP's three)
            jr c, .h0
            add a, 2
            jr .h
.h0:        cp 13                           ; (MP: the mode's own description)
            jr nz, .h
            ld a, [MP_MODE]
            add a, 13
.h:         ld hl, U_CFH
            call u_fstrb
            ld bc, $010E
.ln:        push bc
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            cp 1
            ret nz
            inc c
            jr .ln
CF_NAME:    dw U_SPD, U_TSPD, U_VOL, U_CTRL, U_WIN, U_DEF0, U_BDASH, U_CURS, U_RED, U_GRN, U_BLU, U_GRAD
            dw U_GAMEP, U_MPMD, U_KEXP, U_KGIL, U_KCP, U_NOENC

section wram, $DFDC                         ; (WRAM 2: after svm.s's)
cf_pg:      ds 1
cf_cur:     ds 1
cf_t:       ds 1
cf_i:       ds 1
