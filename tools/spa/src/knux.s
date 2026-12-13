section bank OBJ2B, objcc_end
; ---- Aquatic Relix 2's boss: Knuckles (boss_knuckles.c: Boss3_Load, objKnuckles, Knux_*), our own code from
; what the original's does. A sprite object (no background map): his states, hits and collision with the level
; (Obj_AirColl7) as the original's. +38 his flashing after a hit (odd: hidden), +39 a timer, +3A the hits left,
; +3B set while his attack box hurt the player this step; +36 / +37 his collision size (7 x 13 tall, 7 x 10 low).

KX_STAND   = $3D1626                ; AniScr_3D1626: standing
KX_HURT    = $3D165E                ; knocked back
KX_ROLL    = $3D1674                ; jumping / rolling
KX_DEFEND  = $3D16B6
KX_DUCK    = $3D16E1                ; backing off a hit on the ground
KX_GLIDE   = $3D1701
KX_DROP    = $3D1717
KX_KO      = $3D1737
KX_KOBNC   = $3D175B
KX_PUNCH   = $3D176F
KX_CHARGE  = $3D17E2
KX_EMSPR   = $77B4                  ; Spr_0489_77B4: the emerald
kx_t       = $DFF2                  ; (the boss scratch BO_T, within this object's run: the scans' results)

; the object's program from the next step: HL (this bank)
ksetp:      ld a, OBJ2B
            jp obj_setprg
; SetAniScriptObj: the script at B:HL
kscr:       jp o_script
; the object's byte at offset A decremented -> Z at 0
kdec:       call ozf
            dec [hl]
            ret
; the object's word at offset A += DE -> HL (the sum, written)
kadd16:     push af
            call og16
            add hl, de
            ld d, h
            ld e, l
            pop af
            jp os16
; DE negated
kneg:       xor a
            sub e
            ld e, a
            sbc a, a
            sub d
            ld d, a
            ret

; ---- Boss3_Load: Knuckles made (he runs after this object); then waits for his signal (the fight over)
k3_load:    ld hl, kx_init
            call o_newa
            ld e, 0
            ld a, $0C
            call os8
            ld hl, k3_wait
            call ksetp
; Boss3_WaitEnd: (the cutscene and Sky Chase come later: until then the act ends here, EndActClear)
k3_wait:    ld a, $0C
            call og8
            and a
            ret z
            ld a, 4
            ld [lvl_state], a
            ld hl, k3_done
            jp ksetp
k3_done:    ret

; ---- objKnuckles: the hits (Opts_BossHitCnt), his palettes, standing, the player's screen height $7B and the
; camera one way up, at his spot
kx_init:    ld a, [opt_diff]
            and a
            ld e, 6
            jr z, .e
            ld e, 8
.e:
#if T_BOSS1
            ld e, 1
#endif
            ld a, $3A
            call os8
            call kx_pals
            ld hl, KX_STAND & $FFFF
            ld b, KX_STAND >> 16
            call kscr
            ld a, $7B                       ; SetPlrScrPosY, SetCamOneWayY
            ld [scr_y1], a
            ld a, 1
            ld [ow_y], a
            ld e, $10
            ld a, $14
            call os8
            ld de, $1FF6
            ld a, $0E
            call os16
            ld e, 1
            ld a, $29
            call os8
            ld e, 0
            ld a, $38
            call os8
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            call kx_tall
            ld de, $1948
            ld a, $12
            call os16
            ld de, $2B5
            ld a, $16
            call os16
            ld hl, kx_intro
            call ksetp
; Knux_Intro: the player brought toward X $18F0 (4 px a step from the left); landed: the boss music (sound group 7,
; $29), the music kept (sub_39D0AA 0), the player held (Plr_KnuxHold); a second standing
kx_intro:   call o_anim
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld hl, $18F0
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a                         ; HL = $18F0 - X
            bit 7, h
            jr nz, .s
            ld a, h
            and a
            jr nz, .f
            ld a, l
            cp 3
            jr c, .s
.f:         ld hl, 4
.s:         add hl, de
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, 3
            ld [P_HURT], a
            ld a, [P_FL]
            bit 1, a
            ret nz
            ld a, 7
            call snd_group
            ld hl, $29
            call snd_play
            ld a, 1
            ld [bgm_lock], a
            ld hl, p_kxhold
            ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ld hl, KX_STAND & $FFFF
            ld b, KX_STAND >> 16
            call kscr
            ld e, 60
            ld a, $39
            call os8
            ld hl, kx_wait
            jp ksetp
; Knux_Wait: then the first punch
kx_wait:    call o_anim
            ld a, $39
            call kdec
            ret nz
            ld hl, KX_PUNCH & $FFFF
            ld b, KX_PUNCH >> 16
            call kscr
            ld hl, kx_lock
            jp ksetp
; Knux_LockCam: the punch over: the player let go (byte_6714), the camera's X held in [$18C0, $18D0]
kx_lock:    call o_anim
            ret nc
            ld a, 1
            ld [b6714], a
            ld hl, $18C0
            ld a, l
            ld [lim_x0], a
            ld a, h
            ld [lim_x0 + 1], a
            ld hl, $18D0
            ld a, l
            ld [lim_x1], a
            ld a, h
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
; Knux_Stand: 45 steps standing, tall
kx_stand:   ld hl, KX_STAND & $FFFF
            ld b, KX_STAND >> 16
            call kscr
            call kx_tall
            ld e, 45
            ld a, $39
            call os8
            ld hl, kx_stmain
            call ksetp
; Knux_StandMain: hit on the ground: the player turned, he backs off (12 steps at 4 px); else his frame, a hit;
; a player within 24 px not attacking: the punch next (unless the wait ends first: an attack chosen)
kx_stmain:  call kx_gndhit
            jr nc, .n
            ld hl, P_SF
            ld a, [hl]
            xor $80
            ld [hl], a
            ld de, 0
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld hl, KX_DUCK & $FFFF
            ld b, KX_DUCK >> 16
            call kscr
            ld de, 0
            ld a, $1C
            call os16
            ld de, -$400
            call kx_spdx
            ld e, 12
            ld a, $39
            call os8
            ld hl, kx_mvcnt
            call ksetp
            jp kx_mvcnt
.n:         call kx_frame
            call kx_chkhit
            call kx_pdx
            ld a, h
            and a
            jr nz, .w
            ld a, l
            cp $19
            jr nc, .w
            call kx_patk
            jr c, .w
            ld hl, kx_punch
            call ksetp
.w:         ld a, $39
            call kdec
            ret nz
            ; (fall through)
; Knux_ChooseAtk: a player 64 px or more away: mostly the spin dash, else the jump; nearer: mostly the punch,
; else the jump, a quarter of those the spin dash
kx_choose:  ld e, 0
            ld a, $38
            call os8
            call kx_pdx
            ld a, h
            and a
            jr nz, .far
            ld a, l
            cp $40
            jr c, .near
.far:       ld hl, kx_spchrg
            call ksetp
            call rng_next
            bit 7, l
            ret z
            ld hl, kx_jump
            jp ksetp
.near:      ld hl, kx_punch
            call ksetp
            call rng_next
            bit 7, l
            ret z
            ld hl, kx_jump
            call ksetp
            call rng_next
            ld a, l
            and 3
            ret nz
            ld hl, kx_spchrg
            jp ksetp
; Knux_Next: half the time another attack, else standing
kx_next:    call rng_next
            bit 0, l
            jr nz, kx_choose
            ld hl, kx_stand
            jp ksetp
; Knux_MoveCount: moving (stopped at the screen's edge) until the count ends, then standing
kx_mvcnt:   call obj_addx
            call kx_frame
            call kx_edge
            jr nc, .c
            ld de, 0
            ld a, $1A
            call os16
.c:         ld a, $39
            call kdec
            ret nz
            ld hl, kx_stand
            jp ksetp
; Knux_Hurt: the hit sound; hits left: knocked up and back, flashing 200 steps; else DoActClear, knocked out
kx_hurt:    ld hl, $8B
            call snd_play
            ld a, $3A
            call og8
            dec a
            bit 7, a
            jr nz, .ko
            ld de, $600
            ld a, $1C
            call os16
            ld de, $100
            ld a, $14
            call og8
            bit 7, a
            call nz, kneg
            ld a, $1A
            call os16
            ld hl, KX_HURT & $FFFF
            ld b, KX_HURT >> 16
            call kscr
            ld e, 200
            ld a, $38
            call os8
            ld hl, kx_hfall
            call ksetp
            jr kx_hfall
.ko:        ld hl, cap_clr                  ; (DoActClear: the camera's left limit at its right, the act's time
            ld a, BOSSB                     ;   stopped)
            call far_call
            ld de, $200
            call kx_kospd
            ld de, $600
            ld a, $1C
            call os16
            ld hl, KX_KO & $FFFF
            ld b, KX_KO >> 16
            call kscr
            ld e, 13
            ld a, $37
            call os8
            ld hl, kx_kofall
            jp ksetp
; Knux_HurtFall: landed: half the time an attack, else standing 15 steps before a punch
kx_hfall:   call kx_fall
            ret c
            call rng_next
            bit 0, l
            jp z, kx_choose
            ld hl, KX_STAND & $FFFF
            ld b, KX_STAND >> 16
            call kscr
            call kx_tall
            ld e, 15
            ld a, $39
            call os8
            ld hl, kx_prep
            jp ksetp
; Knux_PrePunch: then not flashing, the punch toward the player
kx_prep:    call kx_frame
            ld a, $39
            call kdec
            ret nz
            ld e, 0
            ld a, $38
            call os8
            ld hl, KX_PUNCH & $FFFF
            ld b, KX_PUNCH >> 16
            call kscr
            call kx_face
            ld hl, kx_pnext
            jp ksetp
; Knux_PunchNext: the punch over: the jump, unless (the player in the air) xor (AdvanceRNG > $C0): the spin dash
kx_pnext:   call kx_frame
            ret nc
            ld hl, kx_jump
            call ksetp
            ld a, [P_FL]
            srl a
            and 1
            ld c, a
            call rng_next
            ld a, l
            cp $C1
            ld a, 0
            adc a, 0
            xor 1                           ; (1: L > $C0)
            xor c
            ret nz
            ld hl, kx_spchrg
            jp ksetp
; Knux_Punch: toward the player, tall; Knux_PunchEnd: the punch over: the next move
kx_punch:   call kx_face
            ld hl, KX_PUNCH & $FFFF
            ld b, KX_PUNCH >> 16
            call kscr
            call kx_tall
            ld hl, kx_pend
            call ksetp
kx_pend:    call kx_frame
            ret nc
            jp kx_next
; Knux_KOFall: landed: the emerald thrown out, its sound, bounced up
kx_kofall:  call kx_fall
            ret c
            ld hl, ke_init
            call o_newa
            ld hl, $B7
            call snd_play
            ld hl, KX_KOBNC & $FFFF
            ld b, KX_KOBNC >> 16
            call kscr
            ld de, 0
            ld a, $1A
            call os16
            ld de, $400
            ld a, $1C
            call os16
            ld hl, kx_koland
            jp ksetp
; Knux_KOLand: landed again: 1000 points, StartActClear (sound group 4, Act Clear, the results
; told to come back here, Param 1), the clear pose
kx_koland:  call kx_fall
            ret c
            ld hl, 1000
            call add_score
            ld a, 4
            call snd_group
            ld hl, $24
            call snd_play
            ld hl, results                  ; (the front plane's limits cleared: the level camera keeps DoActClear's)
            ld a, OBJB
            call obj_new
            jr c, .n
            ld hl, $0D
            add hl, de
            ld [hl], 1
.n:         ld e, 0
            ld a, $0C
            call os8
            ld a, 3                         ; SetClearPose
            ld [lvl_state], a
            ld hl, kx_kowait
            jp ksetp
; Knux_KOWait: the results over: the boss told; Knux_KODone
kx_kowait:  call kx_frame
            ld a, $0C
            call og8
            and a
            ret z
            ld a, $08
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
            ld hl, kx_kodone
            jp ksetp
kx_kodone:  jp kx_frame
; Knux_Jump: its sound, rolling, low, 7 px up; Knux_JumpRise: at the top toward the player, gliding
kx_jump:    ld hl, $85
            call snd_play
            ld hl, KX_ROLL & $FFFF
            ld b, KX_ROLL >> 16
            call kscr
            call kx_low
            ld de, 0
            ld a, $1A
            call os16
            ld de, $700
            ld a, $1C
            call os16
            ld hl, kx_jrise
            call ksetp
kx_jrise:   ld de, -$80
            ld a, $1C
            call kadd16
            call obj_addspd
            call kx_frame
            ld a, $1C
            call og16
            bit 7, h
            jr nz, .t
            ld a, h
            or l
            ret nz
.t:         call kx_face
            ld hl, KX_GLIDE & $FFFF
            ld b, KX_GLIDE >> 16
            call kscr
            call kx_tall
            ld de, $540
            call kx_spdx
            ld de, -$E0
            ld a, $1C
            call os16
            ld hl, kx_glide
            jp ksetp
; Knux_Glide: hit unless he hurt the player this step; at the screen's edge or 32 px past the player: dropping
kx_glide:   call obj_addspd
            call kx_frame
            ld a, $3B
            call og8
            and a
            call z, kx_chkhit
            call kx_edgep
            ret nc
            ld hl, KX_DROP & $FFFF
            ld b, KX_DROP >> 16
            call kscr
            ld de, 0
            ld a, $1A
            call os16
            ld hl, kx_drop
            jp ksetp
; Knux_Drop: with gravity until he lands, then defending
kx_drop:    ld de, -$80
            ld a, $1C
            call kadd16
            call obj_addspd
            call kx_chkhit
            call kx_air
            jr nc, .f
            ld hl, kx_defend
            call ksetp
.f:         jp kx_frame
; Knux_Defend; Knux_DefendLoop: the script over: turned round, the next move
kx_defend:  ld hl, KX_DEFEND & $FFFF
            ld b, KX_DEFEND >> 16
            call kscr
            ld hl, kx_defl
            call ksetp
kx_defl:    call kx_chkhit
            call kx_frame
            ret nc
            call kx_turn
            jp kx_next
; Knux_SpinChrg: the charge's palette ($ED in slot 1), script and sound, low, 30 steps
kx_spchrg:  ld a, 1
            call pal_rem
            ld hl, $ED
            ld a, 1
            call o_pal
            ld hl, KX_CHARGE & $FFFF
            ld b, KX_CHARGE >> 16
            call kscr
            ld hl, $A3
            call snd_play
            call kx_low
            ld e, 30
            ld a, $39
            call os8
            ld hl, kx_sprel
            call ksetp
; Knux_SpinRel: then his palette back, rolling at 8 px forward, the release sound
kx_sprel:   call kx_frame
            ld a, $39
            call kdec
            ret nz
            ld a, 1
            call pal_rem
            ld hl, $161
            ld a, 1
            call o_pal
            ld hl, KX_ROLL & $FFFF
            ld b, KX_ROLL >> 16
            call kscr
            ld hl, $A2
            call snd_play
            ld de, 0
            ld a, $1C
            call os16
            ld de, $800
            call kx_spdx
            ld hl, kx_spin
            jp ksetp
; Knux_Spin: to the screen's edge, then turned round, the next move
kx_spin:    call obj_addx
            call kx_frame
            call kx_edge
            ret nc
            call kx_turn
            jp kx_next

; ---- Knuckles's services
; LoadKnuxPalette: $160 in slot 0, $161 in slot 1
kx_pals:    ld hl, $160
            xor a
            call o_pal
            ld hl, $161
            ld a, 1
            jp o_pal
; Knux_StandSize / Knux_LowSize: 7 x 13 / 7 x 10, the feet kept (Y + 3 / - 3)
kx_tall:    ld e, 7
            ld a, $36
            call os8
            ld a, $37
            call og8
            cp 13
            ret z
            ld [hl], 13
            ld de, 3
            ld a, $16
            jp kadd16
kx_low:     ld e, 7
            ld a, $36
            call os8
            ld a, $37
            call og8
            cp 10
            ret z
            ld [hl], 10
            ld de, -3
            ld a, $16
            jp kadd16
; turned round (SprFlags bit 7)
kx_turn:    ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ret
; Knux_FacePlr: facing right when the player is right of him
kx_face:    ld a, $14
            call ozf
            res 7, [hl]
            push hl
            ld a, $12
            call og16
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            call cps                        ; (his X < the player's: right)
            pop hl
            ret nc
            set 7, [hl]
            ret
; Knux_SetSpdX: DE forward (negated facing left)
kx_spdx:    ld a, $14
            call og8
            bit 7, a
            call z, kneg
            ld a, $1A
            jp os16
; Knux_SetKOSpd: DE toward the screen's middle (negated right of X $50)
kx_kospd:   push de
            call o_scr
            pop de
            ld a, [o_sx + 1]
            bit 7, a
            jr nz, .s
            and a
            jr nz, .n
            ld a, [o_sx]
            cp $51
            jr c, .s
.n:         call kneg
.s:         ld a, $1A
            jp os16
; |the player's X - his| -> HL
kx_pdx:     ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            bit 7, h
            ret z
            xor a
            sub l
            ld l, a
            sbc a, a
            sub h
            ld h, a
            ret
; IsPlrAttacking (an attack box other than the invincibility one) -> carry
kx_patk:    ld a, [P_ATK]
            ld b, a
            ld a, [P_ATK + 1]
            ld c, a
            ld a, [P_ATK + 2]
            ld d, a
            or b
            or c
            ret z
            ld a, b
            cp $06
            jr nz, .y
            ld a, c
            cp $C2
            jr nz, .y
            ld a, d
            cp $39
            ret z
.y:         scf
            ret
; Knux_ChkGndHit: the player on the ground hits him -> carry
kx_gndhit:  ld a, [P_FL]
            bit 1, a
            ret nz
            jp o_atkby
; Knux_ChkHit: not flashing and hit: a hit off, Knux_Hurt next; the player in the air above him rebounds
kx_chkhit:  ld a, $38
            call og8
            and a
            ret nz
            call o_atkby
            ret nc
            ld a, $3A
            call kdec
            ld hl, kx_hurt
            call ksetp
            ld a, [P_FL]
            bit 1, a
            ret z
            ld a, $16
            call og16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            call cps
            ret nc
            ld hl, P_FL                     ; (PlrSetRebound)
            set 3, [hl]
            ret
; Knux_DoFrame: the flashing count down (odd: hidden, SprFlags bit 1), the script, and while he has hits, his
; attack box on the player (+3B: hurt) -> carry: the script ended
kx_frame:   ld a, $38
            call ozf
            ld a, [hl]
            and a
            jr z, .z
            dec [hl]
            ld a, [hl]
.z:         and 1
            add a, a
            ld b, a
            ld a, $14
            call ozf
            ld a, [hl]
            and $FD
            or b
            ld [hl], a
            ld a, b
            and a
            jr z, .an
            ld a, [hl]                      ; (hidden: the script run, its sprites not shown: AddSpriteObject
            and $18                         ;   skips a sprite with bit 1)
            ld c, a
            ld a, [hl]
            and $E7
            ld [hl], a
            push hl
            push bc
            call o_anim
            sbc a, a
            pop bc
            pop hl
            ld e, a
            ld a, [hl]
            or c
            ld [hl], a
            ld a, e
            jr .d
.an:        call o_anim
            sbc a, a
.d:         push af
            ld a, $3A
            call og8
            and a
            jr z, .x
            call o_hurt
            sbc a, a
            and 1
            ld e, a
            ld a, $3B
            call os8
.x:         pop af
            add a, a
            ret
; Knux_ChkEdge: at the screen's edge he moves toward (X 136 or more moving right, 24 or less left) -> carry
kx_edge:    call o_scr
            ld a, $1B
            call og8
            ld b, a
            ld a, [o_sx]
            ld l, a
            ld a, [o_sx + 1]
            ld h, a
            bit 7, b
            jr nz, .l
            ld de, $88
            call cps
            ccf
            ret
.l:         ld d, h
            ld e, l
            ld hl, $18
            call cps                        ; (X > $18: no carry)
            ccf
            ret
; Knux_ChkEdgePlr: the edge, or 32 px past the player -> carry
kx_edgep:   call kx_edge
            ret c
            ld a, $14
            call og8
            ld b, a
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            bit 7, b
            jr z, .l
            ld de, $20                      ; facing right: X + 32 < his
            add hl, de
            ld a, $12
            push hl
            call og16
            ld d, h
            ld e, l
            pop hl
            jp cps
.l:         ld de, -$20                     ; facing left: his < X - 32
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call og16
            jp cps
; Knux_Fall: gravity, the move, Obj_AirColl7, his frame -> carry: not landed
kx_fall:    ld de, -$80
            ld a, $1C
            call kadd16
            call obj_addspd
            call kx_air
            sbc a, a
            push af
            call kx_frame
            pop af
            add a, a
            ccf
            ret

; ---- Obj_AirColl7 (Obj_AirBGColl with both reaches 7): falling, the floor under his feet (the larger push up of
; two sensors at his sides, X +/- radius, Y - radius; the floor's angle); rising, the ceiling (AirCollCeil); then the
; walls on both sides, the side he moves toward first (AirCollWallL / R, 16 px) -> carry: landed
kx_air:     ld a, $1D
            call og8
            bit 7, a
            jr z, .ce
            call kx_ybot
            push hl
            call kx_xr
            pop hl
            push hl
            ld bc, $0407
            call kscan
            ld a, e
            ld [kx_t], a
            ld a, l
            ld [kx_t + 1], a
            ld a, h
            ld [kx_t + 2], a
            call kx_xl
            pop hl
            ld bc, $0407
            call kscan                      ; HL = the left's, E its angle
            ld b, e
            ld a, [kx_t + 1]
            ld e, a
            ld a, [kx_t + 2]
            ld d, a
            call cps                        ; (left < right: the right's)
            jr nc, .k
            ld h, d
            ld l, e
            ld a, [kx_t]
            ld b, a
.k:         ld a, h
            or l
            jr z, .w0
            ld d, h
            ld e, l
            ld a, $16
            call kadd16
            ld e, b
            ld a, $10
            call os8
            call kx_walls
            scf
            ret
.w0:        call kx_walls
            and a
            ret
.ce:        call kx_ceil
            call kx_walls
            and a
            ret
; the walls: moving left, AirCollWallL then R; else R then L
kx_walls:   ld a, $1B
            call og8
            bit 7, a
            jr z, .r
            call kx_wl
            jr kx_wr
.r:         call kx_wr
; AirCollWallL: BGCollChk2 (right) from X - radius at Y +/- radius, 16 px: the larger; a push: X += it, no X speed
kx_wl:      call kx_xl
            call kx_ytop
            ld bc, $0210
            call kscan
            push hl
            call kx_xl
            call kx_ybot
            ld bc, $0210
            call kscan
            pop de                          ; DE = the top's, HL = the bottom's
            call cps
            jr nc, kx_wpush
            ld h, d
            ld l, e
            jr kx_wpush
; AirCollWallR: BGCollChk1 (left) from X + radius: the smaller
kx_wr:      call kx_xr
            call kx_ytop
            ld bc, $0110
            call kscan
            push hl
            call kx_xr
            call kx_ybot
            ld bc, $0110
            call kscan
            pop de
            push hl
            ld h, d
            ld l, e
            pop de                          ; (HL = the top's, DE = the bottom's)
            call cps
            jr c, kx_wpush
            ld h, d
            ld l, e
kx_wpush:   ld a, h
            or l
            ret z
            ld d, h
            ld e, l
            ld a, $12
            call kadd16
            ld de, 0
            ld a, $1A
            jp os16
; AirCollCeil: BGCollChk3 (down) from X +/- radius, Y + radius, 16 px: the smaller; a push, unless the floor
; (ChkFloorSens, reach: the push) is then met: Y += it, no Y speed
kx_ceil:    call kx_xr
            call kx_ytop
            ld bc, $0310
            call kscan
            push hl
            call kx_xl
            call kx_ytop
            ld bc, $0310
            call kscan
            pop de                          ; DE = the right's, HL = the left's
            push hl
            push de
            pop hl
            pop de                          ; HL = the right's, DE = the left's
            call cps
            jr c, .m
            ld h, d
            ld l, e
.m:         ld a, h
            or l
            ret z
            ld a, l
            ld [kx_t], a
            ld a, h
            ld [kx_t + 1], a
            xor a
            sub l
            ld [kx_t + 2], a                ; (the reach: - the push, low byte)
            ld d, h
            ld e, l
            ld a, $16
            call og16
            push hl                         ; (Y kept)
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call kx_xr
            call kx_ybot
            ld a, [kx_t + 2]
            ld c, a
            ld b, 4
            call kscan
            ld a, h
            or l
            jr nz, .f
            call kx_xl
            call kx_ybot
            ld a, [kx_t + 2]
            ld c, a
            ld b, 4
            call kscan
            ld a, h
            or l
.f:         pop de
            push af
            ld a, $16
            call os16                       ; (Y back)
            pop af
            ret nz
            ld a, [kx_t]
            ld e, a
            ld a, [kx_t + 1]
            ld d, a
            ld a, $16
            call kadd16
            ld de, 0
            ld a, $1C
            jp os16
; X + / - the radius -> DE; Y - / + the radius -> HL
kx_xr:      ld a, $36
            call og8
            ld e, a
            ld d, 0
            ld a, $12
            call og16
            add hl, de
            ld d, h
            ld e, l
            ret
kx_xl:      ld a, $36
            call og8
            cpl
            ld e, a
            ld d, $FF
            inc de
            ld a, $12
            call og16
            add hl, de
            ld d, h
            ld e, l
            ret
kx_ybot:    push de
            ld a, $37
            call og8
            cpl
            ld e, a
            ld d, $FF
            inc de
            ld a, $16
            call og16
            add hl, de
            pop de
            ret
kx_ytop:    push de
            ld a, $37
            call og8
            ld e, a
            ld d, 0
            ld a, $16
            call og16
            add hl, de
            pop de
            ret
; one scan of the level (coll.s chk1-chk4 by B) from X DE, Y HL, C pixels, on the object's plane (+29) ->
; HL the distance (0: none), E the angle
kscan:      ld a, e
            ldh [c_x], a
            ld a, d
            ldh [c_x + 1], a
            ld a, l
            ldh [c_y], a
            ld a, h
            ldh [c_y + 1], a
            ld a, c
            ldh [c_n], a
            ld a, [P_PLANE]
            push af
            ld a, $29
            call og8
            ld [P_PLANE], a
            ld hl, .r
            push hl
            ld a, b
            dec a
            jp z, chk1
            dec a
            jp z, chk2
            dec a
            jp z, chk3
            jp chk4
.r:         pop af
            ld [P_PLANE], a
            ret

; ---- Knux_EmrldInit: the emerald knocked out of him: palette $1A6, at his place, in front of him, toward the
; screen's middle at 2 px, 5 px up; Knux_EmrldFall: down to Y $2B2, then up at half its speeds; Knux_EmrldBnc,
; Knux_EmrldRest: on the ground, shown
ke_init:    ld hl, $1A6
            xor a
            call o_pal
            ld a, $08                       ; (Obj_CopySpeed: the creator's position)
            call og16
            ld a, l
            or $0E
            ld l, a
            ld a, [hl+]                     ; +0E: his priority + 1
            ld e, a
            ld d, [hl]
            inc de
            inc l
            inc l
            inc l
            ld a, [hl+]                     ; +12
            ld c, a
            ld b, [hl]
            inc l
            ld a, [hl+]                     ; +14
            and $7F
            push af
            inc l
            ld a, [hl+]                     ; +16
            ld h, [hl]
            ld l, a
            push hl
            ld a, $0E
            call os16
            ld d, b
            ld e, c
            ld a, $12
            call os16
            pop de
            ld a, $16
            call os16
            pop af
            ld e, a
            ld a, $14
            call os8
            ld de, $200
            call kx_kospd
            ld de, $500
            ld a, $1C
            call os16
            ld hl, ke_fall
            call ksetp
ke_fall:    ld de, -$80
            ld a, $1C
            call kadd16
            call obj_addspd
            ld a, $16
            call og16
            ld de, $2B3
            call cps
            jr nc, ke_spr                   ; (Y <= $2B2: landed)
            ld de, $2B2
            ld a, $16
            call os16
            ld a, $1C                       ; Y speed / 2 (arithmetic), made positive; X speed / 2
            call og16
            sra h
            rr l
            bit 7, h
            jr z, .p
            xor a
            sub l
            ld l, a
            sbc a, a
            sub h
            ld h, a
.p:         ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $1A
            call og16
            sra h
            rr l
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            ld hl, ke_bnc
            call ksetp
ke_bnc:     ld de, -$80
            ld a, $1C
            call kadd16
            call obj_addspd
            ld a, $16
            call og16
            ld de, $2B3
            call cps
            jr nc, ke_spr                   ; ($2B2 < Y: in the air)
            ld de, $2B2
            ld a, $16
            call os16
            ld hl, ke_spr
            call ksetp
; AddSprObj_Plane2: the emerald's sprite (palette slot 0)
ke_spr:     call o_scr
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            ld de, KX_EMSPR
            jp o_putspr
