section bank MOVB, csend_end
; ---- Sonic Pocket Adventure for Game Boy Color: the Trial Room's card at an act's end (time_trial.c TrClr_Load ..
; TrClr_Blink): SONIC GOT THROUGH and TIME / RANK slide in as the act results do (the pictures of res.s, made for it by
; results.py pack_trial), the act's time, how far the next rank is (or RANK UP) and the rank's name with them, as
; sprites; 109 steps later the act is over, 45 more with the time blinking when it reached the next rank. res.s
; rs_ld2 goes on in te_text while gmode is a trial's; its variables TE_* there. (WRAM 4 mapped, as every object)
; NOT ENOUGH RINGS (title_cards.c Need50_*: ADVANCED with fewer than 50 rings, no card): the message slides in, YOU
; MUST GET 50 RINGS. below it (pictures: results.py pack_n50); 102 steps after the act's clear it is over
te_n5:      ld hl, rs_textp
            ld a, CARDB
            call far_call
            ld e, 102
            ld a, F_TMR
            call os8
            ld hl, .s
            ld a, MOVB
            call obj_setprg
.s:         call .p
            ld a, F_J
            call og8
            inc [hl]
            ld a, F_TMR
            call og8
            dec [hl]
            ret nz
            ld a, 4                         ; EndActClear
            ld [lvl_state], a
            ld hl, .p
            ld a, MOVB
            jp obj_setprg
.p:         ld hl, rs_hd
            ld a, CARDB
            call far_call
            ld hl, rs_pic
            ld a, CARDB
            jp far_call
te_text:    ld hl, rs_textp                 ; (the palettes, the rows under the pictures kept)
            ld a, CARDB
            call far_call
            ld a, 2
            ldh [rSVBK], a
            call te_calc
            xor a
            ld [TE_RT], a
            call te_tile
            ld a, 4
            ldh [rSVBK], a
            ld hl, te_slide
            ld a, MOVB
            call obj_setprg
            ; (fall through)
te_slide:   ld hl, rs_sl1                   ; TrClr_SlideIn
            ld a, CARDB
            call far_call
            jr nc, te_nums
            ld hl, te_send
            ld a, MOVB
            call obj_setprg
            jr te_nums
te_send:    ld e, $6D                       ; TrClr_SetWait
            ld a, F_TMR
            call os8
            ld hl, te_wait
            ld a, MOVB
            call obj_setprg
            ; (fall through)
te_wait:    call te_hp                      ; TrClr_Wait
            ld a, F_TMR
            call og8
            dec [hl]
            jr nz, te_nums
            ld a, 2
            ldh [rSVBK], a
            ld a, [TE_UP]
            ld b, a
            ld a, 4
            ldh [rSVBK], a
            ld a, b
            and a
            jr z, te_end
            ld hl, $B1                      ; (Rank Up)
            call snd_play
            call te_opal                    ; the blink's palette
            ld e, $2D
            ld a, F_TMR
            call os8
            ld hl, te_rup
            ld a, MOVB
            call obj_setprg
            jr te_nums
te_rup:     call te_blink                   ; TrClr_RankUp
            call te_hp
            ld a, F_TMR
            call og8
            dec [hl]
            jr nz, te_nums
te_end:     ld a, 4                         ; EndActClear
            ld [lvl_state], a
            ld a, 2                         ; (the time in its own colours)
            ldh [rSVBK], a
            ld a, 7
            ld [TE_BK], a
            call te_blink
            call te_opx
            ld hl, te_idle
            ld a, MOVB
            call obj_setprg
            jr te_nums
te_idle:    call te_hp
            ; (fall through)
; the letters at their places into the list of sprites res.s rsvbl / rsoam show
te_nums:    ld a, $27                       ; (the palettes: slot 0 ACT's and the rank's, 1 the time's, 2 its blink's)
            call og8
            and 7
            ld [rs_t1 + 2], a
            ld a, $28
            call og8
            and 7
            ld [rs_t1 + 1], a
            ld [rs_t1], a
            ld a, 2
            ldh [rSVBK], a
            ld a, [TE_BK]
            cp 4
            jr c, .nb
            ld a, [TE_BP]
            ld [rs_t1], a
.nb:        xor a                           ; (the list made last step, if not shown yet: not now)
            ld [RS_DGP], a
            ld [rs_t5], a
            ld a, [RS_DGW]
            ld l, a
            ld h, high(RS_DGA)
            push hl
            inc l
            ld de, .t
            ld a, 3
.p:         push af
            push de
            ld a, [de]                      ; (its place in rs_t1 on: the palette)
            inc de
            ld c, a
            ld b, 0
            push hl
            ld hl, rs_t1
            add hl, bc
            ld a, [hl]
            pop hl
            ld [rs_t2], a
            ld a, [de]                      ; Y
            inc de
            ld [rs_t3], a
            ld a, [de]                      ; X, less its band's
            inc de
            ld c, a
            ld a, [de]
            inc de
            push hl
            ld l, a
            ld h, high(RS_BAND)
            ld a, c
            sub [hl]
            ld c, a
            pop hl
            ld a, [de]                      ; letters
            inc de
            ld b, a
            ld a, [de]                      ; from
            ld e, a
            ld a, e
            and a
            jr nz, .r1
            ld a, [TE_RT]                   ; the time: from another letter on each step (its lines have more than 10
            add a, 2                        ;   sprites where Sonic stands: not the same ones left out)
            cp 7
            jr c, .r0
            sub 7
.r0:        ld [TE_RT], a
            ld e, a
            push bc
            add a, a
            add a, a
            add a, a
            add a, c
            ld c, a
            ld a, 7
            sub e
            ld b, a
            call .row
            pop bc
            ld a, [TE_RT]
            and a
            jr z, .r2
            ld b, a
            ld e, 0
.r1:        call .row
.r2:        pop de
            ld a, e
            add a, 6
            ld e, a
            jr nc, .nc
            inc d
.nc:        pop af
            dec a
            jr nz, .p
            pop hl
            ld a, [rs_t5]
            ld [hl], a
            ld a, 1
            ld [RS_DGP], a
            ld a, 4
            ldh [rSVBK], a
            ret
.t:         db 0, 80 + 16, 72, low(RS_BAND) + 3 + 4 * 2, 7, 0      ; (results.py TR_NUMS)
            db 1, 96 + 16, 64, low(RS_BAND) + 3 + 4 * 3, 9, 7
            db 2, 120 + 16, 64, low(RS_BAND) + 3 + 4 * 4, 8, 16
; B letters from E on at X C into the list HL
.row:       ld a, c
            cp 160
            jr c, .v
            cp 249
            jr c, .n
.v:         push hl
            ld h, high(TE_DT)
            ld a, e
            add a, low(TE_DT)
            ld l, a
            ld a, [hl]                      ; (its tile, in bit 0 the VRAM bank)
            and a
            jr z, .sk
            ld d, a
            and $FE
            ld [rs_t4], a
            ld a, d
            and 1
            add a, a
            add a, a
            add a, a
            ld d, a
            ld a, l
            add a, TE_G - TE_DT
            ld l, a
            ld a, [hl]
            cp $29                          ; (the closing bracket: the other's mirror image)
            jr nz, .m
            set 5, d
.m:         pop hl
            ld a, [rs_t3]
            ld [hl+], a
            ld a, c
            add a, 8
            ld [hl+], a
            ld a, [rs_t4]
            ld [hl+], a
            ld a, [rs_t2]
            or d
            ld [hl+], a
            ld a, [rs_t5]
            inc a
            ld [rs_t5], a
            jr .n
.sk:        pop hl
.n:         inc e
            ld a, c
            add a, 8
            ld c, a
            dec b
            jr nz, .row
            ret
; the step's part in res.s: the half move none, the picture, ACT's animation
te_hp:      ld hl, rs_hp
            ld a, CARDB
            jp far_call
; the blink's object palette ($0C): all eight are in use, so the HUD's ring's one (8, above the time) has its colours
; from the lines before the time's on, its own again after them (res.s rsoam: at two of its jobs' ends). TE_BP: the
; palette (without the ring's: the time's own, no blink)
te_opal:    ld a, [rs_t1 + 1]
            ld c, a
            ld hl, pal_ids
            ld b, 4
.f:         ld a, [hl+]
            cp 8
            jr nz, .n
            ld a, [hl]
            and a
            jr z, .g
.n:         inc hl
            inc hl
            dec b
            jr nz, .f
            ld a, 2
            ldh [rSVBK], a
            ld a, c
            ld [TE_BP], a
            jr .x
.g:         ld a, 2
            ldh [rSVBK], a
            ld a, 8
            sub b
            ld [TE_BP], a
            add a, a
            add a, a
            add a, a
            or $82                          ; (its colour 1's index, going on)
            ld c, a
            ld hl, RS_EV                    ; the last job before line 80, the first after 96
            ld de, 0
.l:         ld a, [hl]
            cp 79
            jr nc, .e
            inc hl
            ld a, [hl-]
            cp 3
            jr nz, .k
            ld d, h
            ld e, l
.k:         ld a, l
            add a, 24
            ld l, a
            jr nc, .l
            inc h
            jr .l
.e:         ld a, d
            and a
            jr z, .x
            push hl
            ld hl, te_pb
            call .w
            pop hl
.m:         ld a, [hl+]
            inc a
            jr z, .x                        ; (the records' end)
            cp 97
            jr c, .k2
            ld a, [hl]
            cp 3
            jr z, .r
.k2:        ld a, l
            add a, 23
            ld l, a
            jr nc, .m
            inc h
            jr .m
.r:         dec hl
            ld d, h
            ld e, l
            ld hl, te_pr
            call .w
.x:         ld a, 4
            ldh [rSVBK], a
            ret
.w:         ld a, e                         ; (the colours, then the index: + 4)
            add a, 5
            ld e, a
            jr nc, .w1
            inc d
.w1:        push de
            ld b, 6
.w2:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .w2
            pop de
            dec de
            ld a, c
            ld [de], a
            ret
te_pb:      dw TE_PB1, TE_PB2, TE_PB3
te_pr:      dw TE_PR1, TE_PR2, TE_PR3
te_opx:     ld a, 2                         ; (off again: before the fade)
            ldh [rSVBK], a
            ld hl, RS_EV
.l:         ld a, [hl+]
            inc a
            jr z, .x
            ld a, [hl+]
            cp 3
            jr nz, .k
            inc hl
            inc hl
            ld [hl], 0
            dec hl
            dec hl
.k:         ld a, l
            add a, 22
            ld l, a
            jr nc, .l
            inc h
            jr .l
.x:         xor a
            ld [TE_BK], a
            ld a, 4
            ldh [rSVBK], a
            ret
; TrClr_BlinkTime: 4 steps on, 4 off; TIME's white in the pictures' colour lines too (its places: results.py)
te_blink:   ld a, 2
            ldh [rSVBK], a
            ld a, [TE_BK]
            inc a
            and 7
            ld [TE_BK], a
            and 3
            jr nz, .g0
.w:         ldh a, [rLY]                    ; (a change: below TIME's lines, so that it shows from the next picture on,
            sub 97                          ;   as the digits' new list does)
            cp 144 - 97
            jr nc, .w
.g0:        ld a, [TE_BK]
            cp 4
            ld bc, TE_BLK
            jr nc, .g
            ld bc, $7FFF
.g:         ld hl, RS_HDR + $28
.l:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc a
            jr z, .x
            push hl
            res 7, d
            ld hl, RS_EV
            add hl, de
            rlca                            ; (the lower lines: the other colour)
            ld a, [TE_BK]
            jr nc, .up
            cp 4
            jr c, .up
            ld a, low(TE_BLK2)
            ld [hl+], a
            ld [hl], high(TE_BLK2)
            jr .nx
.up:        ld [hl], c
            inc hl
            ld [hl], b
.nx:        pop hl
            jr .l
.x:         ld a, 4
            ldh [rSVBK], a
            ret

; ---- the card's words (WRAM 2 mapped)
te_calc:    xor a
            ld [TE_BK], a
            ld hl, TE_G
            ld b, TE_N
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld hl, tim_bcd                  ; the act's time
            ld a, SAVEB
            call far_call
            ld hl, TE_T
            call .st
            ld a, [gmode]                   ; the best one, the goals
            and 3
            dec a
            ld b, a
            ld a, [cur_level]
            add a, LVL_BASE
            ld e, a
            push bc
            push de
            ld hl, sav_tt
            ld a, SAVEB
            call far_call
            ld hl, TE_BT
            call .st
            pop de
            pop bc
            ld a, b
            and a
            ld a, e
            jr z, .m
            add a, 14
.m:         ld b, a
            ld de, TE_GO
            ld hl, tm_gls
            ld a, TROOMB
            call far_call
            ld de, TE_T                     ; the time's rank
            call te_rank
            ld [TE_RK], a
            ld de, TE_BT                    ; the best one's, the next goal
            call te_rank
            ld b, a
            and a
            jr z, .up
            ld hl, TE_T
            ld de, TE_UG
            call te_lt
            ld a, 0
            jr nc, .up
            inc a
.up:        ld [TE_UP], a
            push bc
            ld hl, TE_T + 2                 ; (its minutes)
            ld de, TE_G
            ld b, 1
            call te_time
            pop bc
            ld a, b                         ; in brackets how far the next rank is, or RANK UP (none past platinum)
            and a
            jr z, .nm
            ld hl, TE_G + 7
            ld [hl], $28
            ld hl, TE_G + 15
            ld [hl], $29
            ld hl, TE_UG                    ; (the goal reached?)
            ld de, TE_T
            call te_lt
            jr nc, .ru
            call te_sub
            ld hl, TE_UG + 2
            ld de, TE_G + 8
            ld b, $30
            call te_time
            jr .nm
.ru:        ld hl, te_rku
            ld de, TE_G + 8
            ld b, 7
            call .cp
.nm:        ld a, [TE_RK]                   ; the rank's name
            add a, a
            add a, a
            add a, a
            ld c, a
            ld b, 0
            ld hl, te_nam
            add hl, bc
            ld de, TE_G + 16
            ld b, 8
.cp:        ld a, [hl+]
            cp $20
            jr nz, .c
            xor a
.c:         ld [de], a
            inc e
            dec b
            jr nz, .cp
            ret
.st:        ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld [hl], c
            ret
; the time under HL (its minutes) as 7 letters at DE, B the digits' 0
te_time:    ld a, [hl-]
            call .d
            ld a, $27
            ld [de], a
            inc e
            call .b
            ld a, $22
            ld [de], a
            inc e
.b:         ld a, [hl]
            swap a
            call .d
            ld a, [hl-]
.d:         and 15
            add a, b
            ld [de], a
            inc e
            ret
; CompareRankTime: the time at DE against the goals -> A the rank (0-4), TE_UG the last goal it is over (the next
; better rank's)
te_rank:    ld hl, TE_GO
            ld b, 0
.k:         push hl
            call te_lt
            pop hl
            jr nc, .x
            push de
            ld de, TE_UG
            ld c, 3
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .c
            pop de
            inc b
            ld a, b
            cp 4
            jr nz, .k
.x:         ld a, b
            ret
; carry: the time at HL < the one at DE (DE kept)
te_lt:      push de
            ld a, [de]
            ld c, a
            ld a, [hl+]
            sub c
            inc e
            ld a, [de]
            ld c, a
            ld a, [hl+]
            sbc a, c
            inc e
            ld a, [de]
            ld c, a
            ld a, [hl+]
            sbc a, c
            pop de
            ret
; TE_UG = TE_T - TE_UG (packed decimal, 60 seconds a minute)
te_sub:     ld hl, TE_UG
            ld a, [hl]
            ld b, a
            ld a, [TE_T]
            sub b
            daa
            ld [hl+], a
            ld a, [hl]
            ld b, a
            ld a, [TE_T + 1]
            sbc a, b
            daa
            jr nc, .m
            sub $40
            daa
            scf
.m:         ld [hl+], a
            ld a, [hl]
            ld b, a
            ld a, [TE_T + 2]
            sbc a, b
            daa
            ld [hl], a
            ret
; the letters' tiles (8x16: a small one over a blank tile; the same letter twice: one) into the slots rs_digs took, 4
; bytes at a time while the display does not read them (a map copy by H-Blank DMA may be under way: the VRAM bank only
; changed in between). TE_DT, the slots, then the letters' (bit 0 the VRAM bank, 0 none)
te_tile:    ld hl, TE_DA                    ; the slots into TE_DA, so
            ld b, TE_N
.p:         ld a, l
            sub TE_DA - TE_DT
            ld l, a
            ld c, [hl]
            add a, TE_DA - TE_DT
            ld l, a
            ld a, [hl]
            inc a
            jr z, .p0                       ; ($FF: none)
            dec a
            jr z, .p1
            inc c                           ; (VRAM bank 1)
.p1:        ld a, c
.p0:        ld [hl+], a
            dec b
            jr nz, .p
            ld a, low(TE_DA)
            ld [rs_t1], a                   ; (the next slot)
            ld c, 0
.n:         ld h, high(TE_G)
            ld a, c
            add a, low(TE_G)
            ld l, a
            ld a, [hl]
            cp $29
            jr nz, .nb
            dec a
.nb:        ld b, a
            and a
            jr z, .set
            ld a, c                         ; the same letter before?
            and a
            jr z, .new
            ld d, a
            ld l, low(TE_G)
.f:         ld a, [hl+]
            cp b
            jr z, .old
            dec d
            jr nz, .f
            jr .new
.old:       ld a, l
            sub TE_G - TE_DT + 1
            ld l, a
            ld a, [hl]
            jr .set
.new:       ld a, [rs_t1]
            cp low(TE_DA + TE_N)
            ld l, a
            ld a, 0
            jr z, .set
            ld a, [hl+]
            and a
            jr z, .set                      ; (no more slots: not shown)
            ld d, a
            ld a, l
            ld [rs_t1], a
            call .up
            ld a, d
.set:       ld b, a
            ld a, c
            add a, low(TE_DT)
            ld l, a
            ld h, high(TE_DT)
            ld [hl], b
            inc c
            ld a, c
            cp TE_N
            jr nz, .n
            ret
; the letter B into the slot D (C, D kept)
.up:        push bc
            push de
            ld a, d
            and 1
            ld e, a
            ld a, b
            ld b, e
            res 0, d
            ld c, 4                         ; (C: tiles' quarters with something: 4 or 8)
            cp $20
            jr nc, .sm
            ld c, 8                         ; a high digit: 32 bytes
            dec a
            ld l, a
            ld h, 0
            add hl, hl
            ld a, d
            ld de, TE_FONT + 1024
            jr .g
.sm:        sub $20
            ld l, a
            ld h, 0
            ld a, d
            ld de, TE_FONT
.g:         add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld d, h                         ; DE the source, HL its place
            ld e, l
            swap a
            ld l, a
            and $0F
            or $80
            ld h, a
            ld a, l
            and $F0
            ld l, a
.w:         call te_w4
            dec c
            jr nz, .w
            ld a, l                         ; (the blank half)
            bit 4, a
            jr z, .d
            ld c, 4
.b:         ld de, te_zero
            call te_w4
            dec c
            jr nz, .b
.d:         pop de
            pop bc
            ret
; 4 bytes DE -> HL in VRAM bank B
te_w4:      di
            ldh a, [rVBK]
            push af
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, b
            ldh [rVBK], a
            ld a, [de]
            inc de
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            pop af
            ldh [rVBK], a
            reti
te_rku:     db "RANK UP"
te_nam:     incbin_bytes TE_NAMES           ; (RankList2: 8 letters each)
TE_FONT:    incbin_bytes TE_FONTD           ; the small font's $20-$5F, the high digits
te_zero:    db 0, 0, 0, 0
; ---- Obj0F: signpost (Obj0F_Load). Touched: the camera stops at its right end, the time stops; the
; sign drops from the screen's top (5 px a step), spins, waits 30 steps, stops on Sonic's face;
; then the act's results (LoadTitleCard)
SIGNSPIN   = $3CE58F               ; AniScr_3CE58F
SIGNEND    = $3CE5ED               ; AniScr_3CE5ED
ngp_3CE40E: ld e, $10
            ld a, $14
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld e, 0
            ld a, $41
            call os8
            ld a, $42
            call os8
            ld hl, .wait
            ld a, MOVB
            call obj_setprg             ; (and on into it, as the original)
.wait:      call o_touch
            jp nc, .draw
            ld hl, rs_n50                   ; (ADVANCED with fewer than 50 rings: the sign is not seen, silent)
            ld a, CARDB
            call far_call
            jr nc, .ok
            ld e, 1
            ld a, $42
            call os8
            jr .ne
.ok:        ld hl, 4
            xor a
            call o_pal
            ld hl, 5
            ld a, 1
            call o_pal
            ld hl, $AA                      ; (Signpost Falling)
            call snd_play
.ne:        ld hl, sign_end                 ; sub_39E9BF
            ld a, OBJB
            call far_call
            ld hl, SIGNSPIN & $FFFF
            ld b, SIGNSPIN >> 16
            call o_script
            ld a, [ncam_y]                  ; from just above the screen
            add a, $98
            ld e, a
            ld a, [ncam_y + 1]
            adc a, 0
            ld d, a
            ld a, $16
            call os16
            ld hl, .fall
            ld a, MOVB
            call obj_setprg
.fall:      ld a, $16
            call og16
            ld de, -5
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $3E
            call og16
            ld a, e                         ; Y >= its place: on
            sub l
            ld a, d
            sbc h
            jr nc, .draw
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, 30
            ld a, $40
            call os8
            ld hl, .w30
            ld a, MOVB
            call obj_setprg
.w30:       ld a, $40
            call ozf
            dec [hl]
            jr z, .w0
            ld a, [hl]                      ; (the results' copies made ahead: res.s rs_prep)
            cp 20
            jr nz, .draw
            ld hl, rs_prep
            ld a, CARDB
            call far_call
            jr .draw
.w0:
            ld hl, .face
            ld a, MOVB
            call obj_setprg
.face:      ld a, $41
            call og8
            dec a
            jr nz, .draw
            ld hl, $24                      ; (Act Clear)
            call snd_play
            ld hl, SIGNEND & $FFFF
            ld b, SIGNEND >> 16
            call o_script
            ld a, 3
            ld [lvl_state], a
            ld hl, results                  ; StartActClear (sub_3CE4FD): the results (the limits it clears are the front
                                            ;   plane's, not the level camera's)
            ld a, OBJB
            call obj_new
            ld hl, .rest
            ld a, MOVB
            call obj_setprg
.rest:      call obj_offkill                ; (once the results' first picture shows, the sign is in the pictures:
            ld a, 2                         ;   results.py; RS_PIC cleared by rs_prep)
            ldh [rSVBK], a
            ld a, [RS_PIC]
            ld b, a
            ld a, 4
            ldh [rSVBK], a
            ld a, b
            cp 2
            ret nc
            jr .an
.draw:      call obj_offkill
.an:        ld a, $42
            call og8
            and a
            jp z, o_anim
            call .far                       ; (unseen: its animation far off the screen)
            call o_anim
.far:       ld a, $13
            call ozf
            ld a, [hl]
            xor $20
            ld [hl], a
            ret
tend_end:
