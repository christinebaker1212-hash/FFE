; ---- Sonic Pocket Adventure for Game Boy Color: the Duel Room (link.c, duel.c, rooms.c), bank LINKB: the connection's
; screens, the menu, what the two consoles agree on, a duel's course. Pictures: duel.py. Its variables stay in the
; link's WRAM page through the acts.
DUV        = LKV + 48
du_chr     = DUV + 0               ; this console's player: 0 Sonic, 1 Tails (the lower timer at the connection)
du_last    = DUV + 1               ; DuelLastAct: the lower of both's last acts open
du_mode    = DUV + 2               ; 0 SONIC RUSH, 1 GET THE RINGS
du_act     = DUV + 3
du_st      = DUV + 4               ; back from an act: 0 its end, $FF the cable out
du_fnd     = DUV + 5               ; looking for the other: 1; 2 found
du_po      = DUV + 6               ; Sonic: the pose, the steps left, the next (2), the steps' start (2)
du_sn      = DUV + 7
du_sp      = DUV + 8
du_sl      = DUV + 10
du_t       = DUV + 12              ; (a wait: 2)
du_goal    = DUV + 14              ; the rings to reach
du_res     = DUV + 15              ; the result: 0 won, 1 lost, 2 a draw; how it ended (1 finished, 2 died, 3 no
du_how     = DUV + 16              ;   rings left, 4 time over)
du_ptr     = DUV + 17              ; the poses' table (2)

section bank LINKB, link_end
du_scr:     ld a, SCR_BANK
            call far_call
            push af
            ld a, LKW
            ldh [rSVBK], a
            pop af
            ret
; ---- the Duel Room (scr.s room_sel): the connection, then the menu; never back at Room Select
du_main:    ld hl, tm_get                   ; (the last act open)
            ld a, TROOMB
            call far_call
            ld a, [tm_last]
            push af
            call lk_ini
            pop af
            ld [du_last], a
            call du_conn
            ld b, 0
du_room:    ld a, 1                         ; its menu, first item B: the mode
            ldh [rSVBK], a
            ld hl, hm_duel
            ld a, MOVB
            call far_call
            ld b, a
            ld a, LKW
            ldh [rSVBK], a
            ld a, b
            ld [du_mode], a
; the mode's act select; B: the menu again
du_sel:     ld a, [du_mode]
            ld d, a
            ld a, [du_last]
            ld e, a
            ld a, 1
            ldh [rSVBK], a
            ld hl, tm_dsel
            ld a, TROOMB
            call far_call
            ld c, a
            ld a, LKW
            ldh [rSVBK], a
            ld a, [du_mode]
            ld b, a
            ld a, c
            cp $FE
            jr z, du_room
            ld [du_act], a
; the act du_act (r17_Duel_StartAct; troom.s tm_play)
du_play:    xor a
            ld [du_st], a
            ld a, [du_act]
            ld [cur_level], a
            ld a, [du_mode]
            add a, a
            add a, a
            or 3
            ld [gmode], a
            call dp_new
            call du_gol
            call lk_begin
            ld a, 1
            ldh [rSVBK], a
            ld hl, trm_play
            ld a, SCR_BANK
            jp far_call
; the rings to reach (InitDuel_Rings: each side draws one of Duel_RingList; Sonic's counts)
du_gol:     ld a, [du_mode]
            and a
            ret z
            call lk_begin
            ldh a, [rDIV]
            ld b, a
            ld a, [du_t]
            add a, b
.m:         sub 7
            jr nc, .m
            add a, 7
            ld hl, DU_GOALS
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld b, [hl]
            ld a, b
            ld [du_goal], a
            ld c, 0
            call lk_give
.w:         call du_fr
            call lk_poll
            jp c, du_lost
            bit 1, a
            jr z, .w
            ld a, [du_chr]
            and a
            ret z
            ld a, [lk_his]
            ld [du_goal], a
            ret

; ---- "JUST A MOMENT..", Sonic waiting; found in 900 steps: "LINK READY!", Sonic hopping, 48 steps; else
; "LINK WAS DISCONNECTED", for good
du_conn:    call du_lnk
            ld a, 1
            ld [du_fnd], a
            call du_in
            ld hl, 900
            call du_tm
.w:         call du_step
            ld a, [du_fnd]
            cp 2
            jr z, .f
            call du_tmd
            jr nz, .w
            jr .bad
.f:         call lk_begin                   ; the timers, the last acts (never the same: the clock's side's even)
            ldh a, [rDIV]
            ld b, a
            ldh a, [vbl_cnt]
            and $FE
            ld c, a
            ld a, [lk_on]
            rra
            rra
            and 2
            rra
            or c
            ld c, a
            ld [du_t], a
            ld a, b
            ld [du_t + 1], a
            ld a, [du_last]
            ld d, a
            ld e, 0
            call lk_give
.m:         call du_step
            call lk_poll
            jr c, .bad
            bit 1, a
            jr z, .m
            ld hl, lk_his
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld c, a
            ld d, [hl]
            ld a, [du_t]                    ; ours the lower: Tails
            sub c
            ld a, [du_t + 1]
            sbc a, b
            ld a, 0
            adc a, a
            ld [du_chr], a
            ld a, [du_last]
            cp d
            jr c, .l
            ld a, d
            ld [du_last], a
.l:         ld d, 1
            ld hl, du_shop
            call du_say
            ld b, 48
.h:         push bc
            call du_step
            pop bc
            dec b
            jr nz, .h
            jr du_blk
.bad:       call lk_stop
            ld d, 2
            ld hl, du_sdown
            call du_say
.x:         call du_step
            jr .x
du_blk:     ld hl, scr_black
            jp du_scr
; the cable out in the middle of anything (link.s; LinkDisconError): the same text, no Sonic
du_lost:    ld sp, $C800
            ld a, LKW
            ldh [rSVBK], a
            call lk_stop
            ld a, $FF
            ld [du_st], a
            ld a, 3
            ld [gmode], a
            ld a, 1
            ldh [rSVBK], a
            jp title_far
; from an act or du_lost (scr.s scr_title)
du_back:    ld a, LKW
            ldh [rSVBK], a
            ld a, [du_st]
            and a
            ld a, 0
            ld [gmode], a
            jr nz, .lost
            ld hl, scr_rtk
            call du_scr
            call dp_fin
            ld hl, sav_opt                  ; (the options as set)
            ld a, SAVEB
            call far_call
            ld a, 1                         ; (the rooms' music at once)
            ld [sv_ct2], a
            call du_result
            ld a, 1
            ldh [rSVBK], a
            ld hl, tr_dme
            ld a, SAVEB
            call far_call
            ld a, LKW
            ldh [rSVBK], a
            ld a, c
            dec a
            jp z, du_sel
            inc a
            jp z, du_play
            ld a, [du_mode]
            ld b, a
            ld a, c
            cp 2
            jp z, du_room
            call lk_stop                    ; QUIT (r2C_Disc_*): "QUIT GAME.", for good
            ld a, 3
            jr .quit
.lost:      ld hl, scr_rtk
            call du_scr
            ld a, 2
.quit:      ldh [sv_v0], a
            call du_lnk
            ld a, $FF
            ld [du_po], a
            xor a
            ld [du_sp + 1], a
            ld hl, scr_show
            call du_scr
            jr du_conn.x

; the outcome (r19_Res_*, r19_GetMapIdx): its screen's table and record to RAM, trial.s
du_result:  ld a, [du_res]
            ld b, a
            add a, a
            add a, a
            add a, b                        ; x 5
            ld c, a
            ld a, [du_how]
            dec a
            jr nz, .h
            ld a, b                         ; (all rings: a text of its own but for a draw)
            cp 2
            jr z, .f
            ld a, [du_mode]
            and a
            jr z, .f
            xor a
            jr .g
.f:         ld a, 1
            jr .g
.h:         inc a
.g:         add a, c
            add a, low(du_rix)
            ld l, a
            ld a, high(du_rix)
            adc a, 0
            ld h, a
            ld a, [hl]
            and a
            jr nz, .t
            ld a, b                         ; (time up on one side only: the other is out)
            and a
            ld a, 1
            jr z, .t
            ld a, 5
.t:         ld hl, du_rst - DU_RSL
            ld bc, DU_RSL
.a:         add hl, bc
            dec a
            jr nz, .a
            ld a, 1
            ldh [rSVBK], a
            ld de, DU_RT
            call memcpy
            ld hl, tr_res
            ld a, SAVEB
            jp far_call

; the text D, Sonic's steps HL
du_say:     push hl
            ld hl, scr_qd
            call du_scr
            pop hl
; Sonic's steps from HL
du_seq:     ld a, l
            ld [du_sl], a
            ld [du_sp], a
            ld a, h
            ld [du_sl + 1], a
            ld [du_sp + 1], a
            ld a, 1
            ld [du_sn], a
            ret
; the link's screen behind black (variant sv_v0), Sonic waiting
du_lnk:     ld de, SCRT_LNK
            ld hl, scr_ldde
            call du_scr
            ld a, SCRB_LNK_OX
            ld [sv_bk], a
            ld de, scr_lnk_ox
            ld b, SCRN_LNK_OX
            ld hl, scr_xob
            call du_scr
            ld a, low(du_lrt)
            ld [du_ptr], a
            ld a, high(du_lrt)
            ld [du_ptr + 1], a
            ld hl, du_swait
            jr du_seq
; the steps' timer
du_tm:      ld a, l
            ld [du_t], a
            ld a, h
            ld [du_t + 1], a
            ret
du_tmd:     ld hl, du_t
            ld a, [hl]
            sub 1
            ld [hl+], a
            jr nc, .n
            dec [hl]
.n:         or [hl]
            ret
; the fade from black, a level a step
du_in:      ld b, 15
.l:         push bc
            ld hl, sv_lvl
            inc [hl]
            ld hl, fade_set
            call du_scr
            call du_step
            pop bc
            dec b
            jr nz, .l
            ret
; a step: two frames, the sprites in turns from both ends (more than ten on a line); the keys pressed -> A
du_step:    ld hl, du_sn
            dec [hl]
            jr nz, .s
            ld hl, du_sp
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, h
            and a
            jr z, .s
.g:         ld a, [hl+]
            cp $FF
            jr nz, .p
            ld hl, du_sl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr .g
.p:         ld [du_po], a
            ld a, [hl+]
            ld [du_sn], a
            ld a, l
            ld [du_sp], a
            ld a, h
            ld [du_sp + 1], a
.s:         xor a
            call du_oam
            call du_fr
            ld a, 1
            call du_oam
            call du_fr
            ld hl, scr_tick
            call du_scr
            ld hl, scr_key1
            jp du_scr
du_fr:      ld hl, scr_frame
            call du_scr
            ld a, [du_fnd]
            dec a
            ret nz
            call lk_find
            ret nc
            ld a, 2
            ld [du_fnd], a
            ret
du_oam:     push af
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            pop bc                          ; (B: 1 from the end)
            ld a, [du_po]
            cp $FF
            ret z
            ld hl, du_ptr
            ld e, [hl]
            inc hl
            ld d, [hl]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, [hl+]
            ld c, a
            ld de, OAMBUF
            dec b
            jr z, .r
.f:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .f
            ret
.r:         ld a, c                         ; (from the last place down)
            dec a
            add a, a
            add a, a
            ld e, a
.r2:        ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            ld a, e
            sub 7
            ld e, a
            dec c
            jr nz, .r2
            ret
du_end:
