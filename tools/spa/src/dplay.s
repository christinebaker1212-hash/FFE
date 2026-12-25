; ---- Sonic Pocket Adventure for Game Boy Color: a duel in play (duel.c DoDuelLink, hud.c ShowPlr2Shadow, ShowHUD_RingsL),
; bank LINKB. An object of the level's own (objs.s hud_load) trades the live values each step (the place, or the rings),
; sees this console's end, agrees with the other on the result; in the Sonic Rush it draws the rival.
; An end is given for good (link.s) as B: 9 finished (D, E the time), 10 died, 11 not enough rings left, 12 time over,
; 15 "yours it is" (the other's end came first)
du_own     = DUV + 19              ; our end as given (0: still playing)
du_dn      = DUV + 20              ; the result is there (du_res, du_how)
du_rem     = DUV + 21              ; RemRingInLvl (2)
du_lr      = DUV + 23              ; the rings a step ago (2)
du_px      = DUV + 25              ; the other's live values (4)
du_bk      = DUV + 29              ; (the act is left already: only the agreement still)
ARR_R      = $6126                 ; Spr_03C0, 03C1, 03BE, 03BF: the arrows at the screen's edges
ARR_L      = $612C
ARR_U      = $611A
ARR_D      = $6120
WALKS      = $39D97E               ; PlrSpr_WalkS, PlrSpr_WalkT: the rival in one colour, walking
WALKT      = $39D98E
BIGNUM     = $3C9DBD               ; BigRingNumOfs
SLASH      = $2C96                 ; Spr_01CE

section bank LINKB, du_end
dp_lkw:     ld a, LKW
            ldh [rSVBK], a
            ret
dp_w4:      push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            ret
; the variables at an act's start (duel.s du_play)
dp_new:     ld hl, du_own
            ld b, 11
            xor a
.c:         ld [hl+], a
            dec b
            jr nz, .c
            ld a, [cur_level]
            add a, a
            add a, low(DU_RINGS)
            ld l, a
            ld a, high(DU_RINGS)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld [du_rem], a
            ld a, [hl]
            ld [du_rem + 1], a
            ret
; (objs.s hud_load) the object
dp_init:    ld a, [gmode]
            cp 3
            jr z, .r
            xor a                           ; (no time over in the ring duel)
            ld [opt_tmo], a
            jr .n
.r:
            call dp_lkw                     ; the rival's colours: Tails's ($1B9) on Sonic's console, else Sonic's
            ld a, [du_chr]
            call dp_w4
            and a
            ld hl, $1B9
            jr z, .p
            ld hl, 0
.p:         xor a
            call o_pal
.n:         ld hl, dp_run
            ld a, LINKB
            call obj_setprg
dp_run:     call dp_tick
            ld a, 4
            ldh [rSVBK], a
            ld a, [gmode]
            cp 3
            ret nz
            ld a, [b6714]
            and a
            ret z
            ld a, [hud_gone]
            and a
            ret nz
; ShowPlr2Shadow
            ld a, [P_X]                     ; (its record's place: ours, so its palette stays)
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $12
            call os16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, $16
            call os16
            call dp_lkw
            ld hl, du_px
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld b, a
            and $7F
            ld d, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [du_chr]
            ld c, a
            call dp_w4
            push bc                         ; (B bit 7 facing left, C the player)
            push hl
            ld hl, scam_x                   ; the screen's x, y
            ld a, e
            sub [hl]
            ld [o_sx], a
            inc hl
            ld a, d
            sbc a, [hl]
            ld [o_sx + 1], a
            pop de
            ld a, [scam_y]
            add a, 151
            ld l, a
            ld a, [scam_y + 1]
            adc a, 0
            ld h, a
            ld a, l
            sub e
            ld [o_sy], a
            ld a, h
            sbc a, d
            ld [o_sy + 1], a
            ld hl, o_sx                     ; GetOffScrDist
            ld e, 160
            call dp_off
            push bc
            ld hl, o_sy
            ld e, 144
            call dp_off
            pop de                          ; DE across, BC up or down
            ld a, b
            or c
            or d
            or e
            jr nz, .arr
            pop bc
            ld a, [g_timer]
            and $1C
            rrca
            rrca
            ld hl, WALKT & $FFFF
            dec c
            jr nz, .t
            ld hl, WALKS & $FFFF
.t:         push bc
            ld b, WALKT >> 16
            call o_word2
            pop bc
            ld d, h
            ld e, l
            ld a, b
            and $80
            or $18
            jr .put
.arr:       pop hl
            ld a, c                         ; up or down less than across?
            sub e
            ld a, b
            sbc a, d
            jr nc, .ud
            ld hl, o_sx
            ld c, $50
            call dp_gt
            ld a, 159
            ld de, ARR_R
            jr c, .lr
            xor a
            ld de, ARR_L
.lr:        ld [hl+], a
            ld [hl], 0
            ld hl, o_sy
            ld bc, $1080
            jr .cl
.ud:        ld hl, o_sy
            ld c, $47
            call dp_gt
            ld a, 143
            ld de, ARR_D
            jr c, .v
            xor a
            ld de, ARR_U
.v:         ld [hl+], a
            ld [hl], 0
            ld hl, o_sx
            ld bc, $1090
.cl:        call dp_cl
            ld a, $18
.put:       push af
            ld a, $27
            call og8
            ld c, a
            pop af
            jp o_putspr
; [HL] (signed, 16 bits) past the screen (0 to E) and 8 more on either side: BC by how much (HL kept)
dp_off:     push hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, 8
            add hl, bc
            bit 7, h
            jr nz, .n
            ld a, e
            add a, 16
            ld e, a
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc a, 0
            ld b, a
            jr nc, .x
            ld bc, 0
            jr .x
.n:         xor a
            sub l
            ld c, a
            ld a, 0
            sbc a, h
            ld b, a
.x:         pop hl
            ret
; carry: [HL] > C (HL kept)
dp_gt:      inc hl
            ld a, [hl]
            dec hl
            and a
            bit 7, a
            ret nz                          ; (carry clear)
            and a
            scf
            ret nz
            ld a, c
            cp [hl]
            ret
; [HL] kept from B to C
dp_cl:      push de
            ld d, b
            ld e, c
            inc hl
            ld a, [hl]
            dec hl
            bit 7, a
            jr nz, .b
            and a
            jr nz, .t
            ld a, [hl]
            cp d
            jr c, .b
            cp e
            jr c, .x
.t:         ld d, e
.b:         ld a, d
            ld [hl+], a
            ld [hl], 0
.x:         pop de
            ret

; ---- a step (DoDuelLink)
dp_tick:    call dp_lkw
            ld a, [du_dn]
            and a
            ret nz
            ld a, [du_own]
            and a
            jr nz, dp_pol
            call dp_cnt
            ld a, [cd_on]                   ; (the card: nothing yet)
            and a
            jr nz, .pl
            ld a, [death]
            and a
            jr z, .nd
            cp 2
            ld b, 12
            jr z, .g
            ld b, 10
            jr .g
.nd:        ld a, [lvl_state]
            cp 2
            jr c, .pl
            ld a, [lvl_time]
            ld d, a
            ld a, [lvl_time + 1]
            ld e, a
            ld b, 9
.g:         ld c, 0
            ld a, b
            ld [du_own], a
            call lk_give
            jr dp_pol
.pl:        ld a, [gmode]
            cp 7
            jr z, .r
            ld a, [P_X]
            ld b, a
            ld a, [P_X + 1]
            ld c, a
            bit 7, a
            jr z, .x
            ld bc, 0
.x:         ld a, [P_SF]
            and $80
            or c
            ld c, a
            ld a, [P_Y]
            ld d, a
            ld a, [P_Y + 1]
            ld e, a
            jr .sh
.r:         ld a, [cd_on]
            and a
            jr nz, .z
            call dp_rgo                     ; ChkDuelRings
            jr c, .g
.z:
            ld a, [rings]
            ld b, a
            ld a, [rings + 1]
            ld c, a
            ld de, 0
.sh:        call lk_show
dp_pol:     call lk_poll
            jp c, du_lost
            bit 0, a
            jr nz, .e
            ld hl, lk_his
            ld de, du_px
            ld b, 4
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ret
.e:         ld c, a
            ld a, [du_own]
            and a
            jr nz, .o
            ld b, 15
            ld a, b
            ld [du_own], a
            jp lk_give
.o:         bit 1, c
            ret z
; both ends known: the result
            ld b, a                         ; B ours, C the other's
            ld a, [lk_his]
            ld c, a
            ld a, b
            cp 15
            jr nz, .a
            ld a, c                         ; the other's end: finished: lost; else won
            sub 8
            ld d, a
            ld e, 1
            dec a
            jr z, .d
            dec e
            jr .d
.a:         ld a, b
            sub 8
            ld d, a
            dec a
            jr z, .f
            ld e, 1                         ; ours a bad one: lost, but a draw when both are
            ld a, c
            cp 15
            jr z, .d
            cp 9
            jr z, .d
            ld e, 2
            jr .d
.f:         ld e, 0                         ; finished: won; both: the shorter time
            ld a, c
            cp 9
            jr nz, .d
            ld e, 2
            ld a, [gmode]
            cp 7
            jr z, .d
            ld hl, lk_his + 2
            ld a, [lvl_time]
            sub [hl]
            ld c, a
            inc hl
            ld a, [lvl_time + 1]
            sbc a, [hl]
            jr c, .w
            or c
            jr z, .d
            dec e
            jr .d
.w:         ld e, 0
.d:         ld a, e
            ld [du_res], a
            ld a, d
            ld [du_how], a
            ld a, 1
            ld [du_dn], a
            ld a, [du_bk]
            and a
            ret nz
            ld a, b                         ; and out: the race's loser at once, no rings left likewise, the ring duel
            cp 11                           ;   with the picture standing; else the act ends its own way
            jr z, dp_out
            cp 15
            jr z, .y
            cp 9
            ret nz
            ld a, [gmode]
            cp 7
            ret nz
            jr dp_frz
.y:         ld a, [gmode]
            cp 7
            jr nz, dp_out
; SetPauseFadeOut: all stands still 50 steps, darker from the 10th on
dp_frz:     ld b, 50
.l:         push bc
            ld a, b
            cp 43
            jr nc, .n
            ld hl, fd_step
            ld a, 2
            call far_call
.n:         call dp_frf
            call dp_frf
            pop bc
            dec b
            jr nz, .l
; the act left: duel.s du_back
dp_out:     call dp_lkw
            xor a
            ld [du_st], a
            inc a
            ldh [rSVBK], a
            ld sp, $C800
            jp title_far
dp_frf:     call wait_one
            ld hl, fd_vbl
            ld a, 2
            jp far_call
; RemRingInLvl: less the rings taken since the last step
dp_cnt:     ld a, [rings]
            ld e, a
            ld a, [rings + 1]
            ld d, a
            ld hl, du_lr
            ld a, e
            sub [hl]
            ld c, a
            inc hl
            ld a, d
            sbc a, [hl]
            ld b, a
            ld a, d
            ld [hl-], a
            ld [hl], e
            ret c
            ld hl, du_rem
            ld a, [hl]
            sub c
            ld c, a
            inc hl
            ld a, [hl]
            sbc a, b
            jr nc, .s
            xor a
            ld c, a
.s:         ld [hl-], a
            ld [hl], c
            ret
; ChkDuelRings: carry with B: 9 as many as asked for, 11 no longer that many to be had (not in Cosmic Casino)
dp_rgo:     ld hl, rings
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [du_goal]
            ld c, a
            ld b, 9
            call .ge
            ret c
            ld a, [cur_level]
            add a, LVL_BASE
            and $FE
            cp 4
            ret z                           ; (carry clear)
            ld a, [du_rem]
            ld e, a
            ld a, [du_rem + 1]
            ld d, a
            add hl, de
            call .ge
            ccf
            ret nc
            push bc                         ; + the lost ones still bouncing (objcc.s lr_main)
            push hl
            ld a, 4
            ldh [rSVBK], a
            ld hl, OBJS
            ld de, $80 - 2
            ld bc, NOBJ << 8
.o:         ld a, [hl+]
            cp low(lr_main)
            jr nz, .no
            ld a, [hl+]
            cp high(lr_main)
            jr nz, .n1
            ld a, [hl]
            cp OBJ2B
            jr nz, .n1
            inc c
.n1:        dec hl
.no:        inc hl
            add hl, de
            dec b
            jr nz, .o
            call dp_lkw
            pop hl
            ld e, c
            ld d, 0
            add hl, de
            pop bc
            call .ge
            ccf
            ld b, 11
            ret
.ge:        ld a, h                         ; carry: HL >= C
            and a
            scf
            ret nz
            ld a, l
            cp c
            ccf
            ret
; (duel.s du_back) out of the act before the two had agreed: until then
dp_fin:     ld a, 1
            ld [du_bk], a
.l:         ld a, [du_dn]
            and a
            ret nz
            call du_fr
            call dp_pol
            jr .l

; ---- the act cleared (objs.s results; ActClr_DuelWait): no card; 100 steps, then the fade
dp_clr:     ld e, 100
            ld a, $38
            call os8
            ld hl, .r
            ld a, LINKB
            call obj_setprg
.r:         ld a, $38
            call og8
            dec [hl]
            ret nz
            ld a, 4                         ; EndActClear
            ld [lvl_state], a
            jp obj_kill

; ---- the ring duel's HUD (objs.s hud_run; WRAM 4): the ring, the rings held in big digits, "/", the rings to reach; at
; the right the other's
dp_hudr:    xor a
            ld [hud_qn], a
            ld [o_sy + 1], a
            call dp_lkw
            ld a, [du_goal]
            ld b, a
            ld hl, du_px
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call dp_99
            ld c, a
            call dp_w4
            push bc
            ld c, 15
            ld a, 19
            call dp_ico
            ld a, [hud_kp]
            ld [hud_pal], a
            ld hl, rings
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call dp_99
            call dp_bcd
            push af
            and $F0                         ; (no leading 0: out of sight)
            ld a, 24
            jr nz, .t
            ld a, 200
.t:         ld [o_sy], a
            pop af
            push af
            swap a
            call .big
            ld c, 22
            call dp_hq
            ld a, 24
            ld [o_sy], a
            pop af
            call .big
            ld c, 30
            call dp_hq
            ld a, 23
            ld [o_sy], a
            ld de, SLASH
            ld c, 39
            call dp_hq
            pop bc
            push bc
            ld a, b
            ld c, 47
            call dp_two
            ld a, 23
            ld c, 135
            call dp_ico
            ld a, [hud_kp]
            ld [hud_pal], a
            pop bc
            ld a, c
            ld c, 143
            jr dp_two
.big:       and $0F
            ld hl, BIGNUM & $FFFF
            ld b, BIGNUM >> 16
dp_dig:     call o_ptr4
            ld d, h
            ld e, l
            ret
; HL at most 99 -> A
dp_99:      ld a, h
            and a
            ld a, 99
            ret nz
            cp l
            ret c
            ld a, l
            ret
dp_bcd:     ld b, $FF
.t:         inc b
            sub 10
            jr nc, .t
            add a, 10
            swap b
            or b
            ret
; the two digits of A at x C
dp_two:     call dp_bcd
            push af
            push bc
            swap a
            call .d
            pop bc
            push bc
            call dp_hq
            pop bc
            ld a, c
            add a, 8
            ld c, a
            pop af
            push bc
            call .d
            pop bc
            jr dp_hq
.d:         and $0F
            ld hl, HEXNUM & $FFFF
            ld b, HEXNUM >> 16
            jr dp_dig
; the turning ring at (C, A) (objs.s hud_run's .ri)
dp_ico:     ld [o_sy], a
            ld a, [hud_kf]
            rrca
            rrca
            ld b, a
            ld a, [hud_kp]
            ld [hud_pal], a
            rlca
            jr nc, .o
            ld a, 3
            ld [hud_pal], a
            ld a, b
            add a, a
            add a, low(SPR_HUDR)
            ld e, a
            ld a, high(SPR_HUDR)
            adc a, 0
            ld d, a
            jr dp_hq
.o:         ld a, b
            add a, a
            add a, b
            add a, a
            ld e, a
            ld d, 0
            ld hl, HUDRING
            add hl, de
            ld d, h
            ld e, l
; (objs.s hq_put) the request: sprite DE at (C, o_sy), palette hud_pal, marked when it changed
dp_hq:      ld a, [hud_qn]
            ld b, a
            inc a
            ld [hud_qn], a
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, low(HUDQ)
            ld l, a
            ld h, high(HUDQ)
            push bc
            ld b, 0
            ld a, e
            call .p
            ld a, d
            call .p
            ld a, c
            call .p
            xor a
            call .p
            ld a, [o_sy]
            call .p
            xor a
            call .p
            ld a, $18
            call .p
            ld a, [hud_pal]
            or $F0
            call .p
            ld a, b
            pop bc
            and a
            ret z
            ld a, b
            add a, low(hud_pd)
            ld l, a
            ld h, high(hud_pd)
            ld [hl], 1
            ret
.p:         cp [hl]
            jr z, .s
            ld [hl], a
            ld b, 1
.s:         inc l
            ret
dp_end:
