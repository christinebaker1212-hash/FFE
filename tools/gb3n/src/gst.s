; ---- gst.s (bank CODE15): the Game Style screen at New Game (owner, 2026-12-01: a Classic / Adjusted /
; Modern Game Style screen at New Game, as FF1's): the three MP modes one a row, the hand on one, its
; description below (Config's help texts, ui.py CFG_HELP 13-15), A takes it (the save's MP mode, the
; party's MP filled for it: mpx.s). Config's Game page changes it later. (cf_cur: Config's, idle here.)
gst_open:   xor a
            ld [MP_MODE], a
            ld [cf_cur], a
            call oam_hide
            call u_cls
            ld bc, $0000                    ; the title (0,0,20,3)
            ld de, $1403
            call u_box
            ld bc, $0003                    ; the choices (0,3,20,7)
            ld de, $1407
            call u_box
            ld bc, $000A                    ; the description (0,10,20,8)
            ld de, $1408
            call u_box
            xor a
            ld [u_pool], a
            ld a, UP_YELLOW
            ld [u_pal], a
            ld bc, $0101
            ld hl, U_GSTY
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld bc, $0405
            ld hl, U_MPCL
            call u_text
            ld bc, $0406
            ld hl, U_MPAD
            call u_text
            ld bc, $0407
            ld hl, U_MPMO
            call u_text
            call gs_desc
            call u_flush
            call u_fadein
.l:         ld a, [cf_cur]                  ; the hand: row 5 + n, cell 4
            add a, 5
            ld c, a
            ld b, 4
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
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
            jr z, .l
            cp 2
            jr z, .l
            inc a
.s:         ld [cf_cur], a
            ld a, $98
            ld [S49], a
            ld a, [cf_cur]                  ; (the hand with its description: one step)
            add a, 5
            ld c, a
            ld b, 4
            call u_handf
            call gs_desc
            call u_flush
            jr .l
.a:         ld a, $85
            ld [S49], a
            ld a, [cf_cur]
            ld [MP_MODE], a
            call mpx_fillall
            call u_fadeout
            jp u_hoff
; the description of the mode at the hand (rows 12-16, pool 100-183)
gs_desc:    ld c, 12
.cl:        push bc
            ld b, 1
            ld a, UP_WHITE | 8
            ld [u_at], a
            ld l, 18
            ld a, U_FILL
            call u_rowf
            pop bc
            inc c
            ld a, c
            cp 17
            jr nz, .cl
            ld a, 100
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, CODE10
            ld [u_fbk], a
            ld a, [cf_cur]
            add a, 13
            ld hl, U_CFH
            call u_fstrb
            ld bc, $010C
.ln:        push bc
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            cp 1
            ret nz
            inc c
            jr .ln
