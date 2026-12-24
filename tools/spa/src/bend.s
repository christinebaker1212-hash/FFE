section bank OBJ5B, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: Last Utopia's bad ending (boss_last_utopia.c Boss6_AfterRslt,
; Boss6_BadEndMap .. BadDrift, BadEndDbr, SonicDuck), written from what the original does. The platform's end
; breaks away with Sonic ducking on it: on the NGPC a map of its own on scroll plane 1, locked to the screen, over
; plane 2, the earth without the platform, which moves behind. Here the level's second header bank ($4058 of the
; first: build.py) has the changed blocks and the platform's map in a boss's place: drawn by the compositor (bow.s).
BE_SHK2    = $5962                  ; Boss6_Shake2, Shake3 ($3A bank)
BE_SHK3    = $5973
BE_DUCK    = $5953                  ; PAniScr_3A5953
BE_DEBR    = $368C                  ; AniScr_3E368C
BE_EXPL    = $0BCE                  ; AniScr_3A0BCE

; helpers (as silver.s's and angel.s's, for this bank)
be_prg:     ld a, OBJ5B
            jp obj_setprg
be_tim:     ld a, $3D
            jp os8
be_tdn:     ld a, $3D
            call ozf
            dec [hl]
            ret
be_kbb:     ld a, BOSSB
            jp far_call

; ---- (utopia.s k6_arslt: the act's results gone, the player waiting) Boss6_AfterRslt's bad half; BadEndMap a step on
be_load:    ld hl, .map
            jp be_prg
.map:       ld a, [lvl_bank]                ; the second header
            call be_hd
            ld [lvl_bank], a
            ld a, 23                        ; the map's rows of cells drawn again (its five rows)
.r:         push af
            ld [vy], a
            xor a
            ld [vy + 1], a
            ldh a, [rSVBK]
            push af
            ld a, 1
            ldh [rSVBK], a
            ld hl, row_out
            call b0_call
            ld hl, put_rowr
            call b0_call
            pop af
            ldh [rSVBK], a
            pop af
            inc a
            cp 28
            jr nz, .r
            ld hl, bo_init
            call be_kbb
            ld a, 7                         ; (its palettes with the first picture that has it)
            ldh [rSVBK], a
            ld a, 4
            ld [bw_pal], a
            ldh [rSVBK], a
            ld e, $10
            ld a, $3A
            call os8
            call be_cget
            call be_at
            ld hl, .exp
            jp be_prg
; Boss6_BadEndExp, BadExpSnd: 45 steps, the explosions' sound
.exp:       ld e, $2D
            call be_tim
            ld hl, .snd
            call be_prg
.snd:       call be_at
            call be_tdn
            ret nz
            ld hl, $AB
            call snd_play
            ld e, 0
            ld a, $10
            call os8
            ld e, $1E
            call be_tim
            ld hl, .dbr
            call be_prg
; BadDebris: 30 steps of shaking, the debris; BadShkEnd: 17 more, the player gone
.dbr:       call be_at
            call be_tdn
            jp nz, be_shk
            ld hl, bd_init
            call o_new
            ld e, $11
            call be_tim
            ld hl, .she
            call be_prg
.she:       call be_at
            ld a, $3D                       ; (the palettes as they are: read, kept: bgc.s cf_*)
            call og8
            cp 5
            ld hl, cf_snap
            jr z, .cf
            cp 3
            jr nz, .cn
            ld hl, cf_keep
            call .cfc
            xor a
            ldh [fd_f], a
            ld a, $0F
            ld [pal_dirty], a
            jr .cn
.cf:        call .cfc
.cn:        call be_tdn
            jp nz, be_shk
            call be_shk
            ld hl, .fd
            jp be_prg
.cfc:       ld a, 2
            jp far_call
; BadEndFd: Sonic ducking; the camera's place and its way down, the red flicker
.fd:        call be_duck
            ld a, [P_X]                     ; (+4C the player's X, his own from now on: be_hide)
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $4C
            call os16
            ld a, [cam_x]                   ; +4E, 4F: his place on the screen
            ld c, a
            ld a, [P_X]
            sub c
            ld e, a
            ld a, $4E
            call os8
            ld a, [P_Y]
            ld c, a
            ld a, [cam_y]
            add a, c
            cpl
            ld c, a
            ld a, [lv_h]
            add a, c
            ld e, a
            ld a, $4F
            call os8
            ld a, [cam_x]                   ; (the camera following the player: at X - his place on the screen, which
            ld a, [P_X]                     ;   goes to $30 by 2 a step)
            ld c, a
            ld a, [cam_x]
            cpl
            inc a
            add a, c
            ld e, a
            ld a, $44
            call os8
            ld e, 1
            ld a, $10
            call os8
            ld e, 0
            ld a, $39
            call os8
            ld e, $B4
            call be_tim
            ld hl, .flk
            call be_prg
.flk:       call be_tdn
            jr z, .end
            ld a, $39
            call ozf
            ld a, [hl]
            inc a
            and $0F
            ld [hl], a
            or $10
            call be_fade
            jp be_drift
; Boss6_EndAct, BadDrift: the drift goes on, the screen white (EndActClear): from 2 steps on, a level every other
.end:       ld e, $96
            call be_tim
            ld e, 0
            ld a, $39
            call os8
            ld hl, .out
            call be_prg
            jp be_drift
.out:       call be_tdn
            ld a, $39
            call ozf
            inc [hl]
            ld a, [hl]
            cp 38
            jr nc, .go
            srl a
            jr c, .d
            dec a
            cp 16
            jr nc, .d
            or $20
            call be_fade
.d:         jp be_drift
.go:        ld a, 4                         ; (game.s: the fade over at once, on to what follows)
            ld [lvl_state], a
            ld a, $80
            ldh [fd_f], a
            ld a, 15
            ldh [fd_lv], a
            jp be_drift

; the level's header bank A -> its second one
be_hd:      ld hl, $4058
            ld de, pt_buf
            ld bc, 1
            call bo_bcopy
            ld a, [pt_buf]
            ret
; the camera as it is: +40 / +42 its own way (Boss6_BadEndFd: GetCameraPos), +46 / +48 the step before's (X; Y
; bottom-up), +4A its Y at the start
be_cget:    ld a, [cam_x]
            ld e, a
            ld a, [cam_x + 1]
            ld d, a
            ld a, $40
            call os16
            ld a, $46
            call os16
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, [lv_h]
            sub 152
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            ld a, $42
            call os16
            ld a, $48
            call os16
            ld a, $4A
            jp os16
; the platform's place: locked to the screen (scroll plane 1 at the camera's first place): its first row 120 px down
be_at:      ld hl, bo_shtick
            call be_kbb
            ld a, $46
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $48
            call og16
            ld de, 31
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, bo_cam
            jp be_kbb
; sub_3A4A85 (SetCameraPos, then the camera's follow of the player as it was worked out before it: CamFollowPlrX,
; SetCameraMove): the way 1 lower a step, 1 right every fourth; the camera = it + (the player's camera - the camera
; the step before), so it is never quite on either: every other step to the side while the two differ
be_drift:   ld a, $42                       ; the way
            call og16
            dec hl
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld a, $3D
            call og8
            and 3
            jr nz, .x
            ld a, $40
            call og16
            inc hl
            ld d, h
            ld e, l
            ld a, $40
            call os16
.x:         ld a, $44                       ; the player's place on the screen to $30
            call ozf
            ld a, [hl]
            cp $30
            jr z, .t
            dec a
            cp $30
            jr z, .t
            dec a
.t:         ld [hl], a
            ld c, a                         ; the player's camera less the last one, at least 0
            ld a, $4C
            call og16
            ld a, l
            sub c
            ld c, a
            ld a, h
            sbc 0
            ld b, a
            ld a, $46
            call og16
            ld a, c
            sub l
            ld e, a
            ld a, b
            sbc h
            ld d, a
            bit 7, d
            jr z, .p
            ld de, 0
.p:         ld a, $40
            call og16
            add hl, de
            ld a, [lim_x1]                  ; (at most the limit)
            ld e, a
            ld a, [lim_x1 + 1]
            ld d, a
            call cps
            jr c, .s
            ld h, d
            ld l, e
.s:         ld a, l
            ld [cam_x], a
            ld e, a
            ld a, h
            ld [cam_x + 1], a
            ld d, a
            ld a, $46
            call os16
            ld a, $48                       ; Y: the first height less the last one, on the way
            call kg_de
            ld a, $4A
            call og16
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc d
            ld b, a
            ld a, $42
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $48
            call os16
            ld a, [lv_h]
            sub 152
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub e
            ld [cam_y], a
            ld a, h
            sbc d
            ld [cam_y + 1], a
            call be_at
            call be_hide
; Boss6_BadShake: every 16 steps, harder once Angle is set
be_shk:     ld a, $3D
            call og8
            and $0F
            ret nz
            ld a, $10
            call og8
            and a
            ld hl, BE_SHK2
            jr z, .s
            ld hl, BE_SHK3
.s:         ld b, $3A
            ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, b
            ld [bo_shp + 2], a
            ret
; Boss6_SonicDuck: Sonic drawn ducking (PAniScr_3A5953: his frame $78) at one place on the screen: here the player
; himself, in a state that does nothing (sub_39D482 on the NGPC, with an object drawing him), moved with the camera
be_duck:    ld a, low(p_ardone)
            ld [P_STATE], a
            ld a, high(p_ardone)
            ld [P_STATE + 1], a
            ret
be_hide:    ld a, $78
            ld [plr_spr], a
            xor a
            ld [plr_spr + 1], a
            ld a, $4E
            call og8
            ld c, a
            ld hl, cam_x
            ld a, [hl+]
            add a, c
            ld [P_X], a
            ld a, [hl]
            adc 0
            ld [P_X + 1], a
            ld a, $4F                       ; Y = height - 1 - camera - place
            call og8
            cpl
            ld c, a
            ld a, [lv_h]
            add a, c
            ld e, a
            ld a, [lv_h + 1]
            ld d, a
            jr c, .y
            dec d
.y:         ld hl, cam_y
            ld a, e
            sub [hl]
            ld [P_Y], a
            inc hl
            ld a, d
            sbc [hl]
            ld [P_Y + 1], a
            ret
kg_de:      call og16
            ld d, h
            ld e, l
            ret

; ---- SetGlobalFade at A: $10 + n red n of 15 more, $20 + n all components: the palettes kept (bgc.s FD_ORG; the
; object palettes as they are now: cf_tgt) -> FD_BUF, written in the next V-Blank; the compositor's row colours the
; same (boss.s rw_add)
be_fadt:    ld a, b                         ; (from another bank)
be_fade:    push af
            ld hl, cf_tgt
            ld a, 2
            call far_call
            pop af
            ldh [fd_lv], a
            ld c, a
            and $0F
            add a, a
            ld b, a                         ; B = 2 n (of 31)
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld hl, FD_ORG
            ld de, FD_BUF
            bit 5, c
            jr nz, .wh
.r:         ld a, [hl+]                     ; red alone
            ld c, a
            and $1F
            add a, b
            cp 32
            jr c, .r1
            ld a, 31
.r1:        xor c
            and $1F
            xor c
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, e
            cp low(FD_BUF + 128)
            jr nz, .r
            jr .x
.wh:        ld a, [hl+]
            ld c, a
            ld a, [hl+]
            push hl
            ld h, a
            ld a, c
            and $1F
            add a, b
            cp 32
            jr c, .w1
            ld a, 31
.w1:        ld l, a                         ; (L = red)
            ld a, h
            rrca
            rrca
            and $1F
            add a, b
            cp 32
            jr c, .w2
            ld a, 31
.w2:        add a, a
            add a, a
            push af                         ; (blue << 2)
            ld a, h
            and 3
            ld h, a
            ld a, c
            and $E0
            or h
            rlca
            rlca
            rlca
            add a, b
            cp 32
            jr c, .w3
            ld a, 31
.w3:        rrca
            rrca
            rrca
            ld c, a
            and $E0
            or l
            ld [de], a
            inc e
            pop hl                          ; (H = blue << 2)
            ld a, c
            and 3
            or h
            ld [de], a
            inc e
            pop hl
            ld a, e
            cp low(FD_BUF + 128)
            jr nz, .wh
.x:         pop af
            ldh [rSVBK], a
            ld a, $82
            ldh [fd_f], a
            ret

; ---- Boss6_BadEndDbr: every 2 to 5 steps two pieces of debris and an explosion
bd_init:    call rng_next
            ld a, l
            and 3
            add a, 2
            ld e, a
            ld a, $38
            call os8
            ld hl, .t
            call be_prg
.t:         ld a, $38
            call ozf
            dec [hl]
            ret nz
            ld hl, bd_piece
            call o_new
            ld hl, bd_piece
            call o_new
            ld hl, bd_expl
            call o_new
            ld hl, bd_init
            jp be_prg
; Boss6_DebrisLd, ExplodeLd, Throw, DebrisFly
bd_piece:   ld hl, $C3
            xor a
            call o_pal
            ld hl, BE_DEBR
            ld b, $3E
            call o_script
            call rng_next                   ; SetDebrisShape
            ld a, l
            and 7
            ld hl, bd_shape
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld e, [hl]
            ld a, $3D
            call os8
            jr bd_throw
bd_expl:    ld hl, $15C
            xor a
            call o_pal
            ld hl, BE_EXPL
            ld b, $3A
            call o_script
bd_throw:   ld e, $10
            ld a, $14
            call os8
            ld de, $10C8
            ld a, $0E
            call os16
            call rng_next
            ld a, l
            and $7F
            add a, $20
            ld e, a
            ld d, 0
            ld a, $12
            call os16
            ld de, $AA
            ld a, $16
            call os16
            call rng_next
            ld a, l
            and $1F
            add a, $40
            ld de, $A00
            call o_sine                     ; HL = cos, DE = sin
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ld a, $1C
            call os16
            ld hl, .fly
            call be_prg
.fly:       call obj_addspd
            ld hl, do_anim
            call b0_call
            jp c, obj_kill
            ld a, $12
            call og16
            ld de, -$20
            call cps
            jp c, obj_kill
            ld a, $16
            call og16
            ld de, -$1F
            call cps
            ret nc
            jp obj_kill
bd_shape:   incbin_bytes S4_DBT

; ---- with every Emerald (byte_68E2 bit 7) the way to Chaotic Space. Boss6_WallLoad, Wall: at the platform's end
su_wall:    ld de, $3A8
            ld a, $12
            call os16
            call be_cre                     ; (the boss's height, +40)
            ld a, l
            add a, $40
            ld l, a
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, $16
            call os16
            ld de, $494C                    ; (HbBdy_3A494C)
            ld a, $2E
            call os16
            ld e, $3A
            ld a, $30
            call os8
            ld hl, .w
            call be_prg
.w:         ld a, 4
            jp pb_add
be_cre:     ld a, $08                       ; the creator -> HL
            call og16
            ld a, l
            and $80
            ld l, a
            ret
; Boss6_PreSuper, SuperLoad, WaitSuper: 45 steps, the player gone, he turns Super; then the act's end, faded to
; black (SetSpcStageWarp), on to the docking (hud_gone bit 1: game.s .clear)
su_pre:     ld e, $2D
            call be_tim
            ld hl, .w
            call be_prg
.w:         call be_tdn
            jr z, .g
            ld a, [hl]
            cp 8                            ; (his first picture's tiles in time)
            ret nc
            ld hl, su_tl1
            jr su_tile
.g:         call be_duck
            ld hl, .l
            jp be_prg
.l:         ld e, 0
            ld a, $0C
            call os8
            ld hl, su_init
            call o_new
            ld hl, .s
            jp be_prg
.s:         ld a, $0C
            call og8
            and a
            ret z
            ld a, 3
            ld [hud_gone], a
            ld a, 4
            ld [lvl_state], a
            ld hl, .i
            call be_prg
.i:         ret
; SonicTurnSuper (3E7E52)
su_q        = k6_sq                 ; (nothing else of the boss's then)
su_o        = k6_frm
SU_ANI      = $7FDA                 ; AniScr_3E7FDA
SU_ANI2     = $AD42                 ; AniScr_39AD42
su_init:    ld hl, P_SF                     ; (the player not drawn from now on)
            set 1, [hl]
            ld a, [P_X]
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
            ld de, $2000
            ld a, $0E
            call os16
            ld e, $18
            ld a, $14
            call os8
            ld de, $800
            ld a, $1C
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld e, 0
            ld a, $3A
            call os8
            ld hl, SU_ANI
            ld b, $3E
            call o_script
            ld a, [sprq_n]
            ld [su_q], a
            ld a, 1
            call su_pal
            ld hl, $AC
            call snd_play
            ld hl, su_rise
            call be_prg
; Boss6_SupRise: up, slower; his palettes by the pattern (2 bits a step), 3: he hovers
su_rise:    call obj_addspd
            ld a, $1C
            call og16
            ld de, -$180
            add hl, de
            ld de, $C0
            push hl
            call cps
            pop hl
            jr c, .m
            ld d, h
            ld e, l
.m:         ld a, $1C
            call os16
            call su_anim
            ld a, $3A
            call og8
            ld b, a
            srl a
            srl a
            ld hl, su_bits
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld c, [hl]
            ld a, b
            and 3
            jr z, .g
            ld b, a
.f:         srl c
            srl c
            dec b
            jr nz, .f
.g:         ld a, c
            and 3
            cp 3
            jr z, .hov
            call su_pal
            ld a, $3A
            call ozf
            inc [hl]
            ret
.hov:       ld e, 0
            ld a, $18
            call os8
            ld a, $16
            call kg_de
            ld a, $38
            call os16
            ld e, $2D
            ld a, $3A
            call os8
            ld hl, SU_ANI
            ld b, $3E
            call o_script
            ld hl, su_hov
            jp be_prg
; Boss6_SupHover: 45 steps; SupReady: 5 more, flashing; SupDash: off to the right
su_hov:     call su_bob
            call su_anim
            ld a, $3A
            call og8
            cp 8
            ld hl, su_tl2
            call c, su_tile
            ld a, $3A
            call ozf
            dec [hl]
            ret nz
            ld [hl], 5
            ld hl, SU_ANI2
            ld b, $39
            call o_script
            ld hl, su_rdy
            jp be_prg
su_rdy:     call su_bob
            call su_anim
            call su_fl
            ld a, $3A
            call ozf
            dec [hl]
            ret nz
            ld de, $1000
            ld a, $1A
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld hl, $A2
            call snd_play
            ld hl, su_dash
            jp be_prg
su_dash:    call obj_addspd
            call su_anim
            ld a, $3A
            call ozf
            dec [hl]
            call su_fl
            call o_scr
            ld a, [o_sx + 1]
            and a
            ret nz
            ld a, [o_sx]
            cp 160 + $20
            ret c
            call be_cre
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
            jp obj_kill
; Boss6_SupBob
su_bob:     ld a, $18
            call ozf
            ld a, [hl]
            inc a
            and $1F
            ld [hl], a
            add a, a
            add a, a
            ld de, 8
            call o_sine
            ld a, $38
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            jp os16
; Boss6_SupFlash, SupSetPal: a pair of palettes A (SupRisePals: 0 Sonic's own, 1, 2 Super's: SupFlashPals)
su_fl:      ld a, $3A
            call og8
            and 1
            inc a
            jr su_pal
su_anim:    ld a, [sprq_n]                  ; DoSpriteAnimat; its sprites are shown in the palettes set after it
            ld [su_q], a                    ;   (su_pal)
            jp o_anim
su_pal:     push af                         ; (each step: the scripts change slot 0 too)
            ld a, $27                       ; (the palettes the step's sprites were asked for with)
            call og8
            and 7
            ld [su_o], a
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            pop af
            ld hl, su_pals
            add a, a
            add a, a
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            ld h, a
            ld l, e
            xor a
            call o_pal
            pop hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, 1
            call o_pal
            ld a, $27                       ; the step's sprites: the new ones
            call og16
            ld a, l
            and 7
            ld e, a
            ld a, h
            and 7
            ld d, a
            ld a, [su_o]
            ld c, a
            ld a, [sprq_n]
            ld b, a
            ld a, [su_q]
.l:         cp b
            ret nc
            push af
            add a, a
            add a, a
            add a, a
            add a, 7
            ld l, a
            ld h, high(SPRQ)
            ld a, [hl]
            and 7
            cp c
            ld a, e
            jr z, .s
            ld a, d
.s:         xor [hl]
            and 7
            xor [hl]
            ld [hl], a
            pop af
            inc a
            jr .l
; two sprites at HL asked for off the screen: their tiles loaded (A the step)
su_tile:    rrca
            jr nc, .a
            inc hl
            inc hl
.a:         ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, $D0
            ld [o_sx], a
            ld a, $FF
            ld [o_sx + 1], a
            ld a, 80
            ld [o_sy], a
            xor a
            ld [o_sy + 1], a
            ld c, a
            ld a, $18
            jp o_putspr
su_tl1:     dw $6F00, $6ED0
su_tl2:     dw $6E9C, $6E7A
su_bits:    incbin_bytes SU_BITS
su_pals:    incbin_bytes SU_PALS

bend_end:
