; ---- Sonic Pocket Adventure for Game Boy Color: boss 5, Gigantic Angel (GA 2), written from what the original's
; Boss5_* do (3A3480-3A3AEB, the bombs to 3A3DE3, Eggman 3E51E8-3E52AA): Eggman at the trigger, the big flier over
; the arena with its bombs and fans of shots, the defeat, Eggman's flight, the act's end. Its tile map goes through
; the compositor (boss.s bo_*); its flames, face, bombs and shots are objects.
; Its fire takes palette $8C (white, yellow, red: loaded for Eggman's face) for the NGPC's $15C, all but the same.
; +38 flags (0 hit, 1 it hurts, 2 the face hurt, 3 beaten, 4 laugh, 5 the face's start, 7 weak), +39 hits, +3B the
; move (3 flying, $0B a dip), +3C the hit's time, +3D timer, +3E its stop X, +40 the floor's Y, +42 steps, +44 the
; bomb's timer, +45 bobs to the next dip, +46 the shots' timer
K5_TBOX    = $3A3480                ; HbBdy_3A3480: the trigger
K5_BDY     = $3A3DF8                ; HbBdy_3A3DF8, HbAtk_3A3DFE
K5_ATK     = $3A3DFE
K5_SCR     = $3E04                  ; (its scripts, the original's $3A bank)
K5_BOMB    = $3E38
K5_BLAST   = $3E5C
K5_BURST   = $3EF7
K5_SHOT    = $3F24
K5_SHAKE   = $3F42                  ; Boss5_Shake
K5_COUNTS  = $3478                  ; Boss5_Counts: bobs from a dip to the next
K5_BSPD    = $3AED                  ; Boss5_BombSpd: the bombs' gravity
K5_FACE    = $0B76                  ; off_3A0B76: Eggman's face's record
K5_EGTHINK = $5503                  ; (Eggman's scripts: the $3E bank)
K5_EGSURP  = $550D
K5_EGRUN   = $5533
K5_WALK1   = $EB0                   ; where the player walks to: before Eggman, before the fight
K5_WALK2   = $EF0
K5_ENDX    = $F60                   ; and the X that ends the act

; ---- helpers. kset: the bytes after the call (offset, value ... $FF) into this object's record; ksetd: into DE's
kset:       ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
ksetd:      pop hl
.l:         ld a, [hl+]
            cp $FF
            jr z, .x
            or e
            ld c, a
            ld b, d
            ld a, [hl+]
            ld [bc], a
            jr .l
.x:         jp hl
; its byte at A: the bits B on
k5_set:     call ozf
            ld a, [hl]
            or b
            ld [hl], a
            ret
; a routine of the bosses' bank (HL)
kbb:        ld a, BOSSB
            jp far_call
; the object that made this one: its field A -> HL (address), A its byte; kcr16: -> HL its word
kcr:        push af
            ld a, $08
            call og16
            pop af
            or l
            ld l, a
            ld a, [hl]
            ret
kcr16:      call kcr
            inc hl
            ld h, [hl]
            ld l, a
            ret
; this object's word A -> DE
kgde:       call og16
            ld d, h
            ld e, l
            ret
; the new object DE at this one's place, X + BC, Y + HL
kat:        push hl
            push bc
            ld a, $12
            call og16
            pop bc
            add hl, bc
            ld b, h
            ld c, l
            ld a, e
            or $12
            ld l, a
            ld h, d
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, $16
            call og16
            pop bc
            add hl, bc
            ld b, h
            ld c, l
            ld a, e
            or $16
            ld l, a
            ld h, d
            ld [hl], c
            inc hl
            ld [hl], b
            ret
; the player walks to one of the two places (A: 10 / 11) at 4 px a step; or looks up (14): not when dying
K5P_W1     = 10
K5P_LOOK   = 14
k5_walk:    ld b, a
            ld a, [death]
            and a
            ret nz
            ld [P_XSP], a
            ld a, 4
            ld [P_XSP + 1], a
            ld a, b
            jr k5_pst
k5_look:    ld a, [death]
            and a
            ret nz
            ld a, K5P_LOOK
k5_pst:     ld [P_3C], a
            ld a, low(p_far)
            ld [P_STATE], a
            ld a, high(p_far)
            ld [P_STATE + 1], a
            ret
; the player's states' bodies (ar.s ps_run, in his stage): Plr_ScnWalkInit / WalkToX (10, 11; on their way 12, 13),
; Plr_ScnLookUp (14), standing or looking (15)
k5_plr:     ld a, [P_3C]
            cp K6P_GRAB                     ; (16 on: Last Utopia's, utopia.s)
            jp nc, k6_plr
            cp 15
            jr z, .an
            cp 14
            jr z, .look
            cp 12
            jr nc, .go
            add a, 2
            ld [P_3C], a
            ld hl, ANI_BOSSWALK
            call k5_sa
            ld hl, hb_unroll
            call k5_p1
            ld hl, P_SF
            res 7, [hl]
            ld a, [P_XSP + 1]
            bit 7, a
            jr z, .go
            set 7, [hl]
.go:        call k5_way
            push af
            ld hl, add_spx
            call k5_p1
            call k5_way                       ; the place passed (the way's sign): there, waiting
            pop bc
            xor b
            bit 7, a
            jr z, .an
            ld a, e
            ld [P_X], a
            ld a, d
            ld [P_X + 1], a
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld hl, ANI_WAITSTART
            jr .st
.look:      ld hl, hb_unroll
            call k5_p1
            ld hl, P_SF
            res 7, [hl]
            ld hl, ANI_LOOKUP
.st:        call k5_sa
            ld a, 15
            ld [P_3C], a
.an:        ld hl, setup_ani
k5_p1:      ld a, 1
            jp far_call
k5_sa:      ld a, l                         ; (set_ani)
            ld [P_ANI], a
            ld a, h
            ld [P_ANI + 1], a
            xor a
            ld [P_ANT], a
            ld [P_ANT + 1], a
            ret
k5_way:       ld de, K5_WALK1                 ; -> DE the place, A the way's high byte
            ld a, [P_3C]
            rra
            jr nc, .w1
            ld de, K5_WALK2
.w1:        ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            ld a, e
            sub l
            ld a, d
            sbc h
            ret
; the player's speed: Z when he stands still
k5_still:   ld hl, P_XSP
            ld a, [hl+]
            or [hl]
            ret

; ---- Boss5_Load / Boss5_Trigger: the player on the ground at its box: his screen height $7E, the camera's X range,
; he walks on, Eggman ahead
k5_load:    call kset
            db $2E, K5_TBOX & 255, $2F, (K5_TBOX >> 8) & 255, $30, K5_TBOX >> 16, $FF
            ld hl, k5_trig
            call s4_prg
k5_trig:    ld a, [P_FL]
            bit 1, a
            ret nz
            call o_touch
            ret nc
            ld a, $7E
            ld [scr_y1], a
            ld a, 1
            ld [ow_y], a
            ld a, $12
            call og16
            push hl
            ld de, $C0
            add hl, de
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            pop hl
            ld de, -$40
            add hl, de
            ld de, $1E0
            call s4_camx
            ld a, K5P_W1
            call k5_walk
            ld hl, eg_init
            call o_newa
            jr c, .n
            ld bc, $C0 + $70
            ld hl, 0
            call kat
.n:         ld e, 0
            ld a, $0C
            call os8
            ld hl, k5_wstop
            call s4_prg
; Boss5_WaitStop: the player at screen X $18; once he stands: the theme (kept), he in front
k5_wstop:   ld a, $18
            ld [scr_x + 1], a
            call k5_still
            ret nz
            ld a, 1
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, 8
            call snd_group
            ld hl, $2A
            call snd_play
            ld hl, k5_wsign
            call s4_prg
; Boss5_WaitSign: until Eggman is off (Signal): the camera held, the player on to the fight's place
k5_wsign:   ld a, $18
            ld [scr_x + 1], a
            ld a, $0C
            call og8
            and a
            ret z
            ld a, [cam_x]
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            ld de, $A0
            call s4_camx
            ld a, K5P_W1 + 1
            call k5_walk
            ld hl, k5_setup
            call s4_prg
; Boss5_Setup
k5_setup:   call k5_still
            ret nz
            ld hl, bo_hits
            call kbb
            ld a, $3E
            call og16
            ld de, $64
            add hl, de
            ld d, h
            ld e, l
            push hl
            ld a, $12
            call os16
            pop hl
            ld de, -$78
            add hl, de
            ld de, $C8
            call s4_camx
            call k5_scrx
            ld hl, k5_init
            jp s4_prg
; CalcPlayerScrX
k5_scrx:    ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ret
; Boss5_Init: $8C right of its stop X, $6E over the floor; next step the two seconds' wait
k5_init:    ld hl, K5_SCR
            call s4_scr
            ld hl, 0                        ; (its flames: $109, light blue; here the player's blue, so the bombs get their greys)
            xor a
            call o_pal
            call kset
            db $0E, $0A, $0F, $10, $14, $10, $1A, 0, $1B, 0, $1C, 0, $1D, 0, $3D, 0, $42, 0, $43, 0
            db $2E, K5_BDY & 255, $2F, (K5_BDY >> 8) & 255, $30, K5_BDY >> 16
            db $32, K5_ATK & 255, $33, (K5_ATK >> 8) & 255, $34, K5_ATK >> 16, $FF
            ld hl, bo_init
            call kbb
            ld a, $12
            call kgde
            ld a, $3E
            call os16
            ld a, $16
            call kgde
            ld a, $40
            call os16
            ld de, $8C
            ld a, $12
            call s4_add
            ld de, $6E
            ld a, $16
            call s4_add
            ld hl, bo_cam
            call kbb
            ld hl, k5_delay
            jp s4_prg
; Boss5_SetDelay / Boss5_Appear: 60 steps, the ground shaking; then Eggman's face, the player looks up
k5_delay:   ld e, 1
            ld a, $3B
            call os8
            ld e, 60
            call s4_tim
            ld hl, $BF
            call snd_play
            ld hl, k5_app
            call s4_prg
k5_app:     call k5_shk
            ld hl, bo_shtick
            call kbb
            ld hl, bo_cam
            call kbb
            call s4_tdn
            ret nz
            ld hl, eggface
            ld a, BOSSB
            call obj_newa
            jr c, .n
            call ksetd
            db $2A, K5_FACE & 255, $2B, K5_FACE >> 8, $2C, $3A, $2D, 0, $FF
.n:         ld b, $20
            ld a, $38
            call k5_set
            ld hl, $AE
            call snd_play
            call k5_look
            ld hl, k5_fly
            call s4_prg
; Boss5_FlyIn: 2 px a step to its stop X
k5_fly:     call k5_shk
            call s4_tdn
            ld de, -2
            ld a, $12
            call s4_add
            ld a, $3E
            call og16
            call cps                        ; +3E < X: on
            jp c, k5_upd
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, [death]                   ; (Boss5_PlrStop)
            and a
            jr nz, .d
            ld a, low(p_stop)
            ld [P_STATE], a
            ld a, high(p_stop)
            ld [P_STATE + 1], a
.d:         ld e, 20
            call s4_tim
            ld hl, k5_wl
            call s4_prg
; Boss5_WaitLaugh, Boss5_StartAtk
k5_wl:      call s4_tdn
            jp nz, k5_upd
            ld b, $10
            ld a, $38
            call k5_set
            ld e, 46
            call s4_tim
            ld hl, k5_start
            call s4_prg
k5_start:   call s4_tdn
            jp nz, k5_upd
            ldh a, [bo_v]                   ; (the background's priority in the HUD's lines too: main.s)
            set 4, a
            ldh [bo_v], a
            ld b, 2
            ld a, $38
            call k5_set
            call kset
            db $3B, 3, $18, $40, $19, $01, $1A, $C0, $1B, $FE, $1C, 0, $1D, 0, $10, $C0, $0D, 0, $0C, 0
            db $42, 0, $43, 0, $44, $78, $46, $3C, $FF
            call rng_next
            ld a, l
            and 3
            add a, 6
            ld e, a
            ld a, $45
            call os8
            ld hl, k5_main
            call s4_prg
; ---- Boss5_Main
k5_main:    call k5_hit
            jr nc, .nh
            ld a, $39
            call og8
            dec a
            bit 7, a
            jp nz, k5_beat                  ; (0 or less)
.nh:        call obj_addspd
            ld a, $3B
            call og8
            cp $0B
            jr z, .dip
            ld a, $10                       ; bobbing: 6 a step, 4 px; at the bottom of the bobs left: a dip
            call ozf
            ld a, [hl]
            add a, 6
            ld [hl], a
            ld de, 4
            call k5_bob
            sub $7E
            cp 6
            jr nc, .edge
            ld a, $45
            call s4_dec
            jr nz, .edge
            ld e, $0B
            ld a, $3B
            call os8
.dip:       ld a, $10                       ; the dip: 3 a step, 32 px, half a turn
            call ozf
            ld a, [hl]
            add a, 3
            ld [hl], a
            ld de, 32
            call k5_bob
            add a, 2
            bit 7, a
            jr nz, .edge
            ld e, 3
            ld a, $3B
            call os8
            call rng_next
            ld a, l
            and 7
            ld l, a
            ld h, 0
            ld de, K5_COUNTS
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            ld e, a
            ld a, $45
            call os8
.edge:      ld a, [lim_x0]                  ; past the camera's range ($10 / $90 in): round
            add a, $10
            ld c, a
            ld a, [lim_x0 + 1]
            adc 0
            ld b, a
            ld a, $12
            call og16
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a                         ; HL = X - left
            push hl
            ld a, [lim_x1]
            add a, $90
            ld l, a
            ld a, [lim_x1 + 1]
            adc 0
            ld h, a
            ld a, l
            sub c
            ld e, a
            ld a, h
            sbc b
            ld d, a                         ; DE = the range
            pop hl
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .in
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld a, $1A
            call kgde
            call s4_neg
            ld a, $1A
            call os16
.in:        ld a, $44                       ; a bomb
            call s4_dec
            jr nz, .nb
            ld a, $38
            call og8
            ld e, $96
            rla
            jr nc, .s
            ld e, $5A
.s:         ld a, $44
            call os8
            ld hl, bm_init
            call o_newa
.nb:        ld a, $46                       ; five shots
            call s4_dec
            jr nz, k5_upd
            ld e, $F0
            ld a, $46
            call os8
            ld a, $80
.sh:        push af
            call k5_shot
            pop af
            add a, $20
            cp $20
            jr nz, .sh
            ld hl, $BD
            call snd_play
; ---- Boss5_Update: the hit's time, the map, the camera, the script; weak after two minutes
k5_upd:     ld a, $38
            call og8
            rra
            jr nc, .n
            ld a, $3C
            call s4_dec
            jr nz, .n
            ld a, $38
            call ozf
            ld a, [hl]
            and $FA
            ld [hl], a
.n:         ld hl, bo_map
            call kbb
            call o_anim
            ld de, 1
            ld a, $42
            call s4_add
            ld hl, $E10 - 1
            call cps
            ret nc
            ld b, $80
            ld a, $38
            jp k5_set
; Boss5_Shake every eighth step of +3D
k5_shk:     ld a, $3D
            call og8
            and 7
            ret nz
            ld a, low(K5_SHAKE)
            ld [bo_shp], a
            ld a, high(K5_SHAKE)
            ld [bo_shp + 1], a
            ld a, $3A
            ld [bo_shp + 2], a
            ret
; its Y: the floor + $6E + 4 + sin(+10) x DE -> A its angle
k5_bob:     ld a, $10
            call og8
            call o_sine
            ld a, $40
            call og16
            add hl, de
            ld de, $6E + 4
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $10
            jp og8
; Boss5_ChkHit: the player's hit: carry
k5_hit:     ld a, $38
            call og8
            rra
            ccf
            ret nc
            call o_atkby
            ret nc
            ld b, 5
            ld a, $38
            call k5_set
            ld e, 30
            ld a, $3C
            call os8
            ld hl, bo_pflash
            ld a, BOSSB
            call obj_newa
            ld hl, $8B
            call snd_play
            call s4_knock
            ld a, $39
            call s4_dec
            jr z, .y
            ld a, [hl]                      ; (4 or less, signed: weak)
            bit 7, a
            jr nz, .w
            cp 5
            jr nc, .y
.w:         ld b, $80
            ld a, $38
            call k5_set
.y:         scf
            ret
; Boss5_Shot: angle A, from cos x 3 + 15, sin x 3 + 6
k5_shot:    push af
            ld de, 3
            call o_sine
            ld bc, 6
            push hl
            ld h, d
            ld l, e
            add hl, bc
            ld b, h
            ld c, l                         ; BC = the Y way
            pop hl
            ld de, 15
            add hl, de
            ld d, h
            ld e, l
            push bc
            ld a, $14
            call og8
            pop bc
            bit 7, a
            call nz, s4_neg
            push bc
            push de
            ld hl, proj_ang
            ld a, OBJB
            call obj_newa
            pop bc
            pop hl
            jr c, .no
            call kat
            call ksetd
            db $38, $8C, $39, $00, $3A, $FF, $3B, $FF, $3E, $FF, $3F, $FF, $18, 0, $19, 4, $0E, 0, $0F, $22
            db $40, K5_SHOT & 255, $41, K5_SHOT >> 8, $42, $3A, $FF
            pop bc
            ld a, e
            or $10
            ld l, a
            ld h, d
            ld [hl], b
            push hl
            ld a, $14
            call og8
            pop hl
            and $C0
            xor $18
            ld b, a
            ld a, l
            or $14
            ld l, a
            ld [hl], b
            ret
.no:        pop af
            ret

; ---- Boss5_Defeated: the player safe for two seconds, the score, the music off; a hop and down
k5_beat:    ld a, $38
            call ozf
            res 1, [hl]
            set 3, [hl]
            ld a, [P_INV + 1]               ; (SetInvulTimeMin 120)
            and a
            jr nz, .i
            ld a, [P_INV]
            cp 120
            jr nc, .i
            ld a, 120
            ld [P_INV], a
.i:         ld hl, 1000
            call add_score
            ld hl, $7F
            call snd_play
            ld hl, $8A
            call snd_play
            call kset
            db $1A, 0, $1B, 0, $1C, 0, $1D, 2, $3D, 60, $FF
            ld hl, k5_dfall
            call s4_prg
k5_dfall:   call s4_tdn
            call obj_addspd
            ld de, -$40
            ld a, $1C
            call s4_add
            ld a, $16                       ; +40 < Y - $14: falling
            call og16
            ld de, -$14
            add hl, de
            push hl
            ld a, $40
            call og16
            pop de
            call cps
            jr c, k5_dupd
            ld de, 0
            ld a, $1C
            call os16
            ld e, 75
            call s4_tim
            ld hl, k5_dw
            call s4_prg
k5_dw:      call s4_tdn
            jr nz, k5_dupd
            ld e, 25
            call s4_tim
            ld hl, k5_dw2
            call s4_prg
k5_dw2:     call s4_tdn
            jr nz, k5_dmap
            ld e, 0                         ; its map and all it made gone; Eggman runs off
            ld a, $3A
            call os8
            ldh a, [bo_v]
            res 4, a
            ldh [bo_v], a
            ld hl, bo_off
            call kbb
            ld hl, bo_kids
            call kbb
            ld hl, eg_flee
            call o_newa
            jr c, .n
            push de                         ; (at the floor's Y)
            ld a, $16
            call kgde
            ld a, $40
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            pop de
            ld bc, 0
            call kat
.n:         ld e, 0
            ld a, $0C
            call os8
            ld hl, k5_wobj
            jp s4_prg
; Boss5_DefUpdate: an explosion on it every four steps
k5_dupd:    ld a, $3D
            call og8
            and 3
            jr nz, k5_dmap
            ld hl, bo_expl
            ld a, BOSSB
            call obj_newa
            jr c, k5_dmap
            ld bc, 0
            ld a, 4
            call s4_put
k5_dmap:    ld hl, bo_map
            jp kbb
; Boss5_WaitObj, Boss5_FreeCam: Eggman gone, 30 steps, then the camera free from the arena's left end on
k5_wobj:    ld a, $0C
            call og8
            and a
            ret z
            ld e, 30
            call s4_tim
            ld hl, k5_free
            call s4_prg
k5_free:    call s4_tdn
            ret nz
            xor a
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld a, $3E
            call og16
            ld de, -$78
            add hl, de
            ld a, l
            ld [lim_x0], a
            ld a, h
            ld [lim_x0 + 1], a
            ld a, [lv_w]
            sub 224
            ld [lim_x1], a
            ld a, [lv_w + 1]
            sbc 0
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
            res 1, [hl]
            call k5_scrx
            ld hl, k5_wplx
            jp s4_prg
; Boss5_WaitPlrX: the player at $F60: the act cleared (DoActClear)
k5_wplx:    ld a, [P_X]
            sub low(K5_ENDX)
            ld a, [P_X + 1]
            sbc high(K5_ENDX)
            ret c
            ld a, 2
            ld [lvl_state], a
            ld hl, k5_wland
            call s4_prg
; Boss5_WaitLand: once on the ground he runs off to the right (Plr_ScnRunInit)
k5_wland:   ld a, [P_FL]
            bit 1, a
            ret nz
            ld hl, P_SF
            res 7, [hl]
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            call k5_run
            ld a, low(p_ssrun)
            ld [P_STATE], a
            ld a, high(p_ssrun)
            ld [P_STATE + 1], a
            ld e, 60
            call s4_tim
            ld hl, k5_ac
            jp s4_prg
; his speed for the next step (1/8 px a step more each time), no hold at the screen's edge; past the level's end: still
k5_run:     xor a
            ld [b6714], a
            ld a, [P_X + 1]
            ld hl, lv_w + 1
            cp [hl]
            jp c, s4_run
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ret
; Boss5_ActClear: 60 steps, then the results, the pose 30 steps on
k5_ac:      call k5_run
            ld a, $3D
            call og8
            cp 20
            jr nz, .p
            ld hl, rs_prep                  ; (the results' copies made ahead)
            ld a, CARDB
            call far_call
.p:         call s4_tdn
            ret nz
            xor a
            ld [bgm_lock], a
            ld a, 4
            call snd_group
            ld hl, $24
            call snd_play
            ld hl, results
            ld a, OBJB
            call obj_newa
            ld e, 30
            call s4_tim
            ld hl, k5_pose
            jp s4_prg
k5_pose:    call k5_run
            call s4_tdn
            ret nz
            ld a, 3
            ld [lvl_state], a
            jp obj_kill

; ---- a bomb (Boss5_BombLoad ..): +2C / +2D its place under the boss (8.8), +38 the boss's flags, +18 its gravity
bm_init:    ld hl, K5_BOMB
            call s4_scr
            ld hl, $106
            ld a, 1
            call o_pal
            ld hl, $106                     ; ($C0 on the NGPC: white, light grey, black)
            xor a
            call o_pal
            call kset
            db $0E, 0, $0F, $10, $14, $11, $11, 0, $15, 0, $2A, 0, $2B, 0, $2C, 0, $2D, 8, $1A, 0, $1B, 0
            db $1C, $80, $1D, $FF, $FF
            call bm_flags
            rla
            ld hl, bm_low
            jr nc, .n
            ld e, 0
            ld a, $1C
            call os8
            ld hl, bm_low
.n:         call s4_prg
bm_low:     call bm_mv                      ; out of the boss, half a pixel (weak: one) a step
            bit 7, d
            jp z, bm_hold0
.d:         ld de, 0
            ld a, $1C
            call os16
            ld e, 3
            call s4_tim
            ld hl, bm_wait
            call s4_prg
bm_wait:    call s4_tdn
            jp nz, bm_hold
            ld b, 1
            call bm_dy
            call bm_flags
            rla
            ld e, 15
            jr nc, .n
            ld e, 8
.n:         call s4_tim
            ld hl, bm_up
            call s4_prg
bm_up:      call s4_tdn
            jr nz, bm_hold
            ld b, -4
            call bm_dy
            ld e, 3
            call s4_tim
            ld hl, bm_down
            call s4_prg
bm_down:    call s4_tdn
            jr nz, bm_hold
            ld b, 1
            call bm_dy
            ld e, 4
            call s4_tim
            ld hl, bm_let
            call s4_prg
bm_let:     call s4_tdn
            jr nz, bm_hold
            call rng_next
            ld a, l
            and 3
            ld l, a
            ld h, 0
            ld de, K5_BSPD
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            ld e, a
            ld d, 0
            ld a, $18
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld e, $12
            call s4_tim
            ld hl, bm_drop
            call s4_prg
bm_drop:    ld a, $3D                       ; with the boss still
            call og8
            cp $0C
            ld hl, $BC
            call z, snd_play
            call bm_mv
            call bm_grav
            call s4_tdn
            jr nz, bm_hold
            ld e, $10                       ; (out of the boss: in front of the arena, ospr.s bit 0)
            ld a, $14
            call os8
            ld hl, bm_fall
            call s4_prg
            jp bm_fall
; (+2C 0 or less: down; the original's test is on the word)
bm_hold0:   ld a, d
            or e
            jr z, bm_low.d
; Boss5_BombHold: 13 px to a side of the boss (by its facing), 7 under it, + its place
bm_hold:    ld a, $12
            call kcr16
            push hl
            ld a, $14
            call kcr
            pop hl
            ld de, 13
            rla
            jr c, .r
            ld de, -13
.r:         add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call kcr16
            ld de, -7
            add hl, de
            push hl
            ld a, $2D
            call og8
            pop hl
            ld e, a
            rla
            sbc a, a
            ld d, a
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
; Boss5_BombUpd
bm_upd:     call o_anim
            call bm_flags
            bit 1, a
            ret z
            call o_hurt
            ret nc
; the boss laughs
bm_laugh:   ld a, $38
            call kcr
            set 4, [hl]
            ret
; Boss5_BombFall: to the floor, then the blast
bm_fall:    ld a, $40
            call kcr16
            push hl
            ld a, $16
            call og16
            ld de, -14
            add hl, de
            ld d, h
            ld e, l
            pop hl
            call cps
            jr nc, .hit
            call obj_addspd
            call bm_grav
            jr bm_upd
.hit:       push hl
            ld hl, K5_BLAST
            call s4_scr
            ld a, 1
            call pal_rem
            xor a
            call pal_rem
            ld hl, $8C
            xor a
            call o_pal
            ld hl, $BA
            call snd_play
            call kset
            db $2E, 0, $2F, 0, $30, 0, $32, 0, $33, 0, $34, 0, $3D, 6, $2B, 0, $39, 0, $FF
            pop de
            ld a, $16
            call os16
            ld hl, bm_blast
            jp s4_prg
; Boss5_Blast: a burst to either side every six steps, 16 px farther each time; it pushes and hurts
bm_blast:   call s4_tdn
            jr nz, .n
            ld e, 6
            call s4_tim
            ld a, $2B
            call ozf
            ld a, [hl]
            add a, $10
            ld [hl], a
            cpl
            inc a
            ld b, $10
            call .b
            ld a, $2B
            call og8
            ld b, $90
            call .b
.n:         call o_hurt
            call c, bm_laugh
            ld a, 1
            call pb_add
            call o_anim
            ret nc
            ld a, $0D
            call kcr
            ld [hl], $0A
            jp obj_kill
.b:         ld c, a                         ; the burst A px (signed) aside, its flags B
            push bc
            ld hl, br_init
            call o_newa
            pop bc
            ret c
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], b
            ld a, c
            rla
            sbc a, a
            ld b, a
            ld hl, 8
            jp kat
; +2C += the Y speed -> DE
bm_mv:      ld a, $1C
            call kgde
            ld a, $2C
            jp s4_add
; the Y speed -= its gravity
bm_grav:    ld a, $18
            call kgde
            call s4_neg
            ld a, $1C
            jp s4_add
bm_dy:      ld a, $2D
            call ozf
            ld a, [hl]
            add a, b
            ld [hl], a
            ret
; the boss's flags -> A, +38
bm_flags:   ld a, $38
            call kcr
            ld e, a
            ld a, $38
            call os8
            ld a, e
            ret
; Boss5_BurstLoad, Boss5_Burst
br_init:    ld hl, K5_BURST
            call s4_scr
            ld hl, $8C
            xor a
            call o_pal
            call kset
            db $0E, 0, $0F, $10, $11, 0, $15, 0, $2E, 0, $2F, 0, $30, 0, $32, 0, $33, 0, $34, 0, $FF
            ld hl, br_run
            call s4_prg
br_run:     call o_hurt
            jr nc, .n
            ld a, $00                       ; (the boss laughs: the blast's maker, while the blast is there)
            call kcr16
            ld a, l
            cp low(bm_blast)
            jr nz, .n
            ld a, h
            cp high(bm_blast)
            jr nz, .n
            ld a, $08
            call kcr16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
.n:         call o_anim
            ret nc
            jp obj_kill

; ---- Eggman (Boss5_EggInit ..): thinks 75 steps, startled 50, runs off to the right; the boss told (Signal)
eg_init:    call eg_set
            ld hl, K5_EGTHINK
            call eg_scr
            ld e, 75
            ld a, $3C
            call os8
            ld hl, eg_think
            call s4_prg
eg_think:   call o_anim
            ld a, $3C
            call s4_dec
            ret nz
            ld e, 50
            ld a, $3C
            call os8
            ld hl, K5_EGSURP
            call eg_scr
            ld hl, eg_surp
            jp s4_prg
eg_surp:    call o_anim
            ld a, $3C
            call s4_dec
            ret nz
            ld de, $300
            jr eg_go
; Boss5_EggFlee: after the fight, 4 px a step
eg_flee:    call eg_set
            ld de, $400
eg_go:      ld a, $1A
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld hl, K5_EGRUN
            call eg_scr
            ld hl, eg_run
            jp s4_prg
eg_run:     call obj_addspd
            call o_anim
            ld a, [ncam_x]                  ; (Obj_ChkOffScrn, 32 px: he runs right)
            ld c, a
            ld a, [ncam_x + 1]
            ld b, a
            ld a, $12
            call og16
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            bit 7, a
            ret nz
            and a
            jr nz, .o
            ld a, l
            cp $C0
            ret c
.o:         ld a, $0C
            call kcr
            ld [hl], 1
            jp obj_kill
eg_set:     ld hl, $1D2
            xor a
            call o_pal
            ld hl, $1D3
            ld a, 1
            call o_pal
            call kset
            db $0E, $9C, $0F, $1F, $14, $18, $FF
            ret
eg_scr:     ld b, $3E
            jp o_script
angel_end:
