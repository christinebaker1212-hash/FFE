section bank OBJ4B, angel_end
; ---- Sonic Pocket Adventure for Game Boy Color: boss 6 (Last Utopia), our own code from what the original's Boss6_*
; do (boss_last_utopia.c: 3A3F1F-3A5450, Eggman's flight 3E52AF-3E54E0). Its tile map goes through the compositor
; (boss.s bo_*: picture 0, and 1-6 as it turns); its arm, fist, Emerald, face and flames are objects.
; +38 flags (0 hit, 1 it hurts, 2 the hit shown, 3 beaten, 4 laugh, 5 the grab's look, 6 the face hidden), +39 hits,
; +3B its move, +3C the hit's time, +3D timer, +3E its entry's X, +40 its Y, +42 / +43 the arm's and the fist's pose,
; +44 the poses' script, +48 its wait, +49 the order to the arm (which hands it to the fist; $0A back: done), +4A the
; held player's frame; +29 the turn's picture (bits 0-2, 5 turning, 6 to its end, 7 mirrored); +4B the original's
; byte_68E2 (0 the Emerald knocked off, 1 taken by the player, 6 the last hit left, 7 on to Chaotic Space)
K6_BDY     = $3A5774                ; HbBdy_3A5774, HbAtk_3A577A, 3A5780 (the grab)
K6_ATK     = $3A577A
K6_GRAB    = $3A5780
K6_SHK1    = $5959                  ; Boss6_Shake1 (the $3A bank, as the scripts from here on)
K6_FACE    = $0B92                  ; off_3A0B92: Eggman's face's record
K6_POSE    = $4FD6                  ; B6Scr_3A4FD6 ..
K6_TABLE   = $41E9                  ; Boss6_AtkTable
K6_SPIN    = $565C                  ; Boss6sScript
K6_OPEN    = $57E6                  ; pieces on it: opening, the dash's front and flame, the shot fist's flame
K6_DASHF   = $57DC
K6_FLAME   = $57A4
K6_FFLAME  = $5910
K6_ARM     = $57FE
K6_FIST    = $585E
K6_FOFS    = $4E26                  ; Boss6_FistOfs, HoldOfs, SpinScr, EmrOfs
K6_HOFS    = $4FCC
K6_SPSCR   = $51D6
K6_EOFS    = $54C6
K6_SPSPR   = $57B0
K6_EMR     = $5925
K6_EMRH    = $5929
K6_EMRBDY  = $3A594D
K6_EGG1    = $555F                  ; Eggman's scripts (the $3E bank): looking round, waiting, hit, his craft
K6_EGG2    = $5595
K6_EGG3    = $55AD
K6_EGGP    = $55C5
K6_EGGBDY  = $3E55CF
k6_sq      = cap_k + 1
k6_frm     = cap_k                  ; the held player's frame (byte_6715; no capsule in this level)

; ---- helpers. The byte E to its field A (os8), the state's timer (s4_tim), and:
k6_scr:     ld a, l                         ; LoadBoss6Script (HL)
            ld d, h
            ld e, a
            ld a, $44
            call os16
            ld e, 1
            ld a, $48
            jp os8
k6_lay:     ld e, a                         ; the order A to the arm
            ld a, $49
            jp os8
k6_low:     ld hl, $22                      ; its Y: +40 + HL
k6_y:       push hl
            ld a, $40
            call og16
            pop de
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            jp os16
; Boss6_PartLoad's: a piece on this object: script HL ($3A), palettes BC, DE (FFFF: none)
k6_piece:   push de
            push bc
            push hl
            ld hl, k6_part
            call o_newa
            pop hl
            jr c, .no
            ld a, e
            or $2A
            ld c, a
            ld b, d
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            pop hl
            ld a, e
            or $18
            ld c, a
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            pop hl
            ld a, e
            or $2E
            ld c, a
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            ld a, e
            or $1A
            ld l, a
            ld h, d
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            jr .p
.no:        pop bc
            pop bc
            ld d, 0
.p:         push de
            ld e, 0
            ld a, $0D
            call os8
            pop de
            ret
k6_part:    ld a, $2A
            call og16
            ld b, $3A
            call o_script
            ld a, $2E
            call og16
            ld a, l
            and h
            inc a
            ld a, 1
            call nz, o_pal
            ld a, $18
            call og16
            xor a
            call o_pal
            ld a, $0E
            call kcr16
            ld d, h
            ld e, l
            ld a, $0E
            call os16
            ld e, 0
            ld a, $0D
            call os8
            ld hl, .main
            call s4_prg
.main:      ld a, $0D                       ; Boss6_PartMain: its maker done with it (either's Param FF), or its script over
            call kcr
            inc a
            jr z, .gone
            ld a, $0D
            call og8
            inc a
            jr z, .gone
            ld hl, bo_follow
            call kbb
            call k6_anim
            ret nc
.gone:      ld a, $0C
            call kcr
            ld [hl], 1
            jp obj_kill

; ---- Boss6_Load: the hits, the player's screen height $7E, the camera's X at its place - $40 (24 px of way), its Y
; one way
k6_load:    ld hl, bo_hits
            call kbb
            ld a, 1
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, $7E
            ld [scr_y1], a
            ld a, $12
            call og16
            ld de, -$40
            add hl, de
            ld de, $B8
            call s4_camx
            ld a, 1
            ld [ow_y], a
            ld hl, k6_init
            jp s4_prg
; Boss6_Init: $48 right of its entry, $28 under it
k6_init:    call kset
            db $0E, $0A, $0F, $10, $14, $10, $4B, 0, $29, 0, $1A, 0, $1B, 0, $1C, 0, $1D, 0, $3D, 0
            db $2E, K6_BDY & 255, $2F, (K6_BDY >> 8) & 255, $30, K6_BDY >> 16
            db $32, K6_ATK & 255, $33, (K6_ATK >> 8) & 255, $34, K6_ATK >> 16, $FF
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
            ld de, $48
            ld a, $12
            call s4_add
            ld de, -$28
            ld a, $16
            call s4_add
            ld hl, bo_cam
            call kbb
            ld hl, k6_delay
            jp s4_prg
k6_delay:   ld e, 1
            ld a, $3B
            call os8
            ld e, 7
            call s4_tim
            ld hl, k6_lock
            jp s4_prg
; Boss6_LockCam: the camera held at its right limit
k6_lock:    call s4_tdn
            ret nz
            ld a, [lim_x1]
            ld l, a
            ld a, [lim_x1 + 1]
            ld h, a
            ld de, $A0
            call s4_camx
            ld e, $35
            call s4_tim
            ld hl, k6_app
            jp s4_prg
; Boss6_Appear: its arm, Eggman's face, the sound
k6_app:     ld hl, bo_cam
            call kbb
            call s4_tdn
            ret nz
            ld hl, k6a_init
            call o_newa
            ld hl, k6v_init
            call o_newa
            jr c, .n
            call ksetd
            db $2A, K6_FACE & 255, $2B, K6_FACE >> 8, $2C, $3A, $2D, 0, $FF
.n:         call kset
            db $42, 6, $43, 3, $49, 0, $3D, $3C, $FF
            ld hl, K6_POSE
            call k6_scr
            ld hl, $D1
            call snd_play
            ld hl, k6_rise
            call s4_prg
; Boss6_Rise: a pixel a step, the ground shaking
k6_rise:    ld a, $3D
            call og8
            and 7
            jr nz, .n
            ld a, low(K6_SHK1)
            ld [bo_shp], a
            ld a, high(K6_SHK1)
            ld [bo_shp + 1], a
            ld a, $3A
            ld [bo_shp + 2], a
.n:         call s4_tdn
            ld bc, $15
            call k6_up1
            jp c, k6_upd
            ld e, $1E
            call s4_tim
            ld hl, k6_pon
            call s4_prg
; Boss6_PartOn: the face away, its hatch open, the Chaos Emerald comes out
k6_pon:     call s4_tdn
            jp nz, k6_upd
            ld b, $40
            ld a, $38
            call k5_set
            ld hl, k6m_init
            call o_newa
            ld hl, K6_OPEN
            ld bc, $1D3
            ld de, $1D2
            call k6_piece
            ld e, 0
            ld a, $0C
            call os8
            ld hl, k6_pw
            call s4_prg
; Boss6_PartWait: the Emerald in its place (Signal 2)
k6_pw:      ld a, $0C
            call og8
            cp 2
            jp nz, k6_upd
            call k6_face
            ld hl, K6_POSE + 3
            call k6_scr
            ld e, $1E
            call s4_tim
            ld hl, k6_wt
            call s4_prg
k6_wt:      call s4_tdn
            jp nz, k6_upd
            ld hl, k6_rise2
            call s4_prg
k6_rise2:   ld bc, $20
            call k6_up1
            jp c, k6_upd
            ld hl, $20
            call k6_y
            ld e, $0F
            call s4_tim
            ld hl, k6_start
            call s4_prg
; Boss6_StartAtk: the camera's range for the fight
k6_start:   call s4_tdn
            jp nz, k6_upd
            call k6_camf
            ld b, 2
            ld a, $38
            call k5_set
            call kset
            db $3B, 3, $49, $FC, $10, $C0, $4A, 0, $0C, 0, $FF
            ld hl, k6_pause
            call s4_prg
; ---- Boss6_Pause: 45 steps, bobbing; then an attack
k6_pause:   call s4_stop
            ld e, $2D
            call s4_tim
            ld hl, k6_pick
            call s4_prg
k6_pick:    call s4_tdn
            jr z, .go
            ld a, $10
            call ozf
            ld a, [hl]
            add a, 6
            ld [hl], a
            ld de, 4
            call o_sine
            ld hl, $24
            add hl, de
            call k6_y
            jp k6_hits
.go:        ld a, $4B
            call og8
            rra
            jp c, k6_dprep
            ld a, $12                       ; |the player's X - its own| >= $40
            call kgde
            ld a, [P_X]
            sub e
            ld l, a
            ld a, [P_X + 1]
            sbc d
            ld h, a
            bit 7, a
            jr z, .p
            xor a
            sub l
            ld l, a
            sbc a, a
            sub h
            ld h, a
.p:         ld c, 0
            ld a, h
            and a
            jr nz, .f
            ld a, l
            cp $40
            jr c, .c
.f:         ld c, 8
.c:         ld a, [P_FL]                    ; in the air: the table's second half
            bit 1, a
            jr z, .g
            ld a, c
            add a, 16
            ld c, a
.g:         push bc
            call rng_next
            pop bc
            ld a, l
            and 7
            or c
            ld l, a
            ld h, 0
            ld de, K6_TABLE
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            dec a
            jr z, k6_dprep
            dec a
            jp z, k6_hprep
            dec a
            jp z, k6_sprep
            jp k6_gprep
; ---- the dash (Boss6_DashPrep ..): creeping 15 steps, 8 px a step far past the camera's edge, round and back in
k6_dprep:   ld b, $40
            ld a, $38
            call k5_set
            ld hl, K6_DASHF
            ld bc, $1D3
            ld de, $1D2
            call k6_piece
            ld hl, K6_FLAME
            ld bc, $1EF
            ld de, $FFFF
            call k6_piece
            ld hl, K6_POSE + 9
            call k6_scr
            ld de, 0
            ld a, $1C
            call os16
            ld de, -$80
            call s4_spx
            ld e, $0F
            call s4_tim
            ld hl, k6_dgo
            call s4_prg
k6_dgo:     call obj_addspd
            call s4_tdn
            jp nz, k6_hits
            ld hl, K6_POSE + 12
            call k6_scr
            ld de, -$800
            call s4_spx
            ld hl, $D2
            call snd_play
            ld hl, k6_dash
            call s4_prg
k6_dash:    call obj_addspd
            ld de, -$40
            call s4_edge
            jp nc, k6_hits
            call k6_turn
            call k6_face
            ld hl, K6_POSE + 9
            call k6_scr
            ld de, -$200
            call s4_spx
            ld hl, k6_dback
            call s4_prg
k6_dback:   call obj_addspd
            ld de, $30
            call s4_edge
            jp c, k6_hits
            ld e, 0
            ld a, $0D
            call os8
k6_mend:    ld hl, k6_pause                 ; the move over: Boss6_Pause next step
            call s4_prg
            jp k6_hits
; ---- the shot fist (Boss6_ShakePrep ..): shaking 20 steps, it kicks back, waits for the fist's return
k6_hprep:   ld e, $0C
            ld a, $3B
            call os8
            call k6_low
            ld hl, K6_POSE + 18
            call k6_scr
            call s4_stop
            ld e, $14
            call s4_tim
            ld hl, k6_shk
            call s4_prg
k6_shk:     ld a, $3D
            call og8
            and 1
            add a, $22
            ld l, a
            ld h, 0
            call k6_y
            call s4_tdn
            jp nz, k6_hits
            ld a, 1
            call k6_lay
            ld de, $800
            call s4_spx
            ld hl, k6_rec
            call s4_prg
k6_rec:     ld a, $1A
            call og16
            ld a, l
            or h
            jr z, .s
            call obj_addspd
            ld de, -$100
            call s4_fwd
            ld a, $1A
            call s4_add
.s:         ld a, $49
            call og8
            cp $0A
            jp nz, k6_hits
            xor a
            call k6_lay
            ld hl, K6_POSE + 27
            call k6_scr
            ld de, -$200
            call s4_spx
            ld e, $14
            call s4_tim
            ld hl, k6_ret
            call s4_prg
k6_ret:     call obj_addspd
            ld de, $30
            call s4_edge
            jp c, k6_hits
            ld de, 0
            ld a, $1A
            call os16
k6_mend3:   ld e, 3
            ld a, $3B
            call os8
            jp k6_mend
; ---- the spin (Boss6_SpinPrep ..): faster and faster, across to the other side, slower, the way round it faces changed
k6_sprep:   ld e, $0D
            ld a, $3B
            call os8
            ld hl, $24
            call k6_y
            call s4_stop
            call kset                       ; (LoadBoss6sScript, its speed from 0)
            db $22, 0, $23, 0, $24, 0, $25, 0, $1E, K6_SPIN & 255, $1F, K6_SPIN >> 8, $20, $3A, $21, 0
            db $3D, $1E, $FF
            ld a, $29
            call ozf
            set 5, [hl]
            res 6, [hl]
            ld hl, k6_sup
            call s4_prg
k6_sup:     call k6_fast
            ld a, $29
            call og8
            and 7
            jp z, k6_hits
            ld b, $40
            ld a, $38
            call k5_set
            call kset
            db $49, $FF, $42, $FF, $43, $FF, $FF
            ld hl, k6s_init
            call o_newa
            ld hl, k6_spin
            call s4_prg
k6_spin:    call k6_fast
            call s4_tdn
            jp nz, k6_hits
            ld de, -$200
            call s4_spx
            ld hl, k6_smv
            call s4_prg
k6_smv:     call obj_addspd
            call k6_step
            ld de, $30
            call s4_edge
            jp nc, k6_hits
            ld de, 0
            ld a, $1A
            call os16
            ld e, $1E
            call s4_tim
            ld hl, k6_sdn
            call s4_prg
k6_sdn:     ld a, $24
            call ozf
            ld a, [hl]
            sub 4
            cp $10
            jr nc, .l
            ld a, $10
.l:         ld [hl], a
            call k6_step
            call s4_tdn
            jp nz, k6_hits
            ld a, $29
            call ozf
            set 6, [hl]
            ld hl, k6_send
            call s4_prg
k6_send:    call k6_step
            ld a, $29
            call ozf
            bit 5, [hl]
            jp nz, k6_hits
            ld [hl], 0
            call k6_turn
            ld a, $38
            call ozf
            res 6, [hl]
            ld a, $FE
            call k6_lay
            ld hl, K6_POSE + 9
            call k6_scr
            jp k6_mend3
; ---- the grab (Boss6_GrabPrep ..)
k6_gprep:   ld e, $0E
            ld a, $3B
            call os8
            ld hl, K6_POSE + 36
            call k6_scr
            ld e, 0
            ld a, $4A
            call os8
            ld de, 0
            ld a, $1C
            call os16
            ld de, $80
            call s4_spx
            ld e, $14
            call s4_tim
            ld hl, k6_gw
            call s4_prg
k6_gw:      call obj_addspd
            call s4_tdn
            jp nz, k6_hits
            ld de, 0
            ld a, $1A
            call os16
            call rng_next
            ld e, $0F
            bit 2, l
            jr nz, .t
            ld e, $1E
.t:         call s4_tim
            ld hl, k6_gg
            call s4_prg
k6_gg:      call s4_tdn
            jp nz, k6_hits
            ld hl, K6_POSE + 54
            call k6_scr
            ld de, -$600
            call s4_spx
            ld e, 5
            call s4_tim
            ld hl, k6_gl
            call s4_prg
k6_gl:      call obj_addspd
            call s4_tdn
            jp nz, k6_hits
            ld hl, k6_gt
            call s4_prg
k6_gt:      call k6_chkg
            jr nc, .miss
            ld a, $38
            call ozf
            ld a, [hl]
            and $FD
            or $21
            ld [hl], a
            call kset
            db $3C, $78, $1A, 0, $1B, 0, $49, 2, $3D, $1E, $FF
            ld hl, K6_POSE + 70
            call k6_scr
            ld hl, $B4
            call snd_play
            ld hl, k6_gh
            call s4_prg
            jr k6_gh
.miss:      call obj_addspd
            ld de, $40
            call s4_edge
            jp nc, k6_hits
            ld hl, K6_POSE + 64
            call k6_scr
            ld de, 0
            ld a, $1A
            call os16
            ld e, $3C
            call s4_tim
            ld hl, k6_gm
            call s4_prg
k6_gm:      call s4_tdn
            jp nz, k6_hits
            ld de, -$400
            jr k6_ggo
; holding the player: after 30 steps the camera held; the script's word to throw them
k6_gh:      call s4_tdn
            jp nz, k6_hits
            ld a, [cam_x]
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            ld de, $A0
            call s4_camx
            ld hl, K6_POSE + 78
            call k6_scr
            ld e, 0
            ld a, $0C
            call os8
            ld hl, k6_gthr
            call s4_prg
k6_gthr:    ld a, $0C
            call og8
            cp $F6
            jp nz, k6_hits
            ld a, 3
            call k6_lay
            call k6_camf
            ld a, $38
            call ozf
            ld a, [hl]
            and $FE
            or $12
            ld [hl], a
            call kset
            db $0C, 0, $3C, 0, $FF
            ld de, -$600
k6_ggo:     call s4_spx
            ld hl, k6_gd
            call s4_prg
k6_gd:      call obj_addspd
            ld de, -$40
            call s4_edge
            jp nc, k6_hits
            call k6_turn
            ld hl, K6_POSE + 9
            call k6_scr
            ld a, $FC
            call k6_lay
            ld de, -$200
            call s4_spx
            ld hl, k6_gb
            call s4_prg
k6_gb:      call obj_addspd
            ld de, $30
            call s4_edge
            jp c, k6_hits
            ld e, 0
            ld a, $4A
            call os8
            jp k6_mend3

; ---- the pieces of the states. Up a pixel; carry: not yet at +40 + BC
k6_up1:     push bc
            ld de, 1
            ld a, $16
            call s4_add
            ld a, $40
            call og16
            pop bc
            add hl, bc                      ; HL = the height, DE = Y
            push de
            ld d, h
            ld e, l
            pop hl
            jp cps                          ; (HL < DE)
; the camera's range for the fight: +3E - $78, 240 px
k6_camf:    ld a, $3E
            call og16
            ld de, -$78
            add hl, de
            ld de, $F0
            call s4_camx
            jp k5_scrx
k6_turn:    ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ret
; the pieces gone (Param FF), the face back
k6_face:    ld e, $FF
            ld a, $0D
            call os8
            ld a, $38
            call ozf
            res 6, [hl]
            ret
; the spin's speed up by 4 (to $80), and a step of its script
k6_fast:    ld a, $24
            call ozf
            ld a, [hl]
            add a, 4
            cp $81
            jr c, .l
            ld a, $80
.l:         ld [hl], a
; DoBoss6sScript
k6_step:    ld a, $29
            call ozf
            bit 5, [hl]
            ret z
            ld a, $24
            call og8
            ld b, a
            ld a, $22
            call ozf
            ld a, [hl]
            add a, b
            ld [hl], a
            ret nc
.l:         call .rd
            ld a, [pt_buf]
            bit 7, a
            jr z, .fr
            cp $FE                          ; (round again, or on to its end)
            jr nz, .n1
            ld a, $29
            call og8
            bit 6, a
            ld de, 4
            jr nz, .on
            ld a, [pt_buf + 1]
            ld e, a
            ld a, [pt_buf + 2]
            ld d, a
            ld a, $1E
            call os16
            jr .l
.n1:        cp $F6                          ; (its attack box)
            jr nz, .n2
            ld a, [pt_buf + 1]
            ld e, a
            ld a, [pt_buf + 2]
            ld d, a
            ld a, $32
            call os16
            ld de, 4
            jr .on
.n2:        cp $F5
            jr nz, .end
            ld a, [pt_buf + 1]
            ld l, a
            ld a, [pt_buf + 2]
            ld h, a
            call snd_play
            ld de, 3
.on:        ld a, $1E
            call s4_add
            jr .l
.end:       ld a, $29
            call ozf
            res 5, [hl]
            ret
.fr:        ld b, a
            ld a, [pt_buf + 1]
            or b
            ld b, a
            ld a, $29
            call ozf
            ld a, [hl]
            and $78
            or b
            ld [hl], a
            ld de, 2
            ld a, $1E
            jp s4_add
.rd:        ld a, $1E
            call og16
            ld b, $3A
            jp ngp_get4
; Boss6_ChkGrab: its grabbing box on the player (carry): they are in its hand
k6_chkg:    ld a, $32
            call kgde
            push de
            ld de, K6_GRAB & $FFFF
            ld a, $32
            call os16
            call o_atkplr
            pop de
            push af
            ld a, $32
            call os16
            pop af
            ret nc
            ld a, K6P_GRAB
; the player's state A (unless dying: no carry)
k6_pst:     ld b, a
            ld a, [death]
            and a
            ret nz
            ld a, b
            call k5_pst
            scf
            ret
; ---- Boss6_ChkHits: hit by the player, hurting them; the Emerald gone: one hit left
k6_hits:    call k6_hit
            jr nc, .n
            ld a, $39
            call og8
            dec a
            bit 7, a
            jp nz, k6_beat
.n:         ld a, $38
            call og8
            bit 1, a
            jr z, .h
            call o_hurt
            ld b, $10
            ld a, $38
            call c, k5_set
.h:         ld a, $4B
            call ozf
            ld a, [hl]
            and $41
            dec a
            jr nz, k6_upd
            set 6, [hl]
            ld e, 1
            ld a, $39
            call os8
            call k6_hitf
; ---- Boss6_Update: the hit's time, its poses, its map
k6_upd:     ld a, $38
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
.n:         call k6_poses
; Boss6_ShowBody: its picture and way round, off the screen: none
k6_map:     ld hl, bo_shtick
            call kbb
            ld hl, is_on_screen0
            call kbb
            ld e, 0
            jr c, .s
            ld a, $29
            call og8
            and $87
            ld b, a
            ld a, $14
            call og8
            and $80
            xor b
            or $20
            ld e, a
.s:         ld a, $3A
            call os8
            ld hl, bo_cam
            jp kbb
; DoBoss6Script
k6_poses:   ld a, $48
            call ozf
            ld a, [hl]
            and a
            ret z
            dec [hl]
            ret nz
.l:         ld a, $44
            call og16
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            bit 7, a
            jr z, .p
            cp $F6                          ; (the held player's frame)
            jr nz, .n1
            ld a, [pt_buf + 1]
            ld e, a
            ld a, $4A
            call os8
            ld de, 2
            jr .on
.n1:        cp $F5                          ; (the throw)
            jr nz, .n2
            ld e, $F6
            ld a, $0C
            jr .one
.n2:        cp $F4                          ; (a sound)
            jr nz, .n3
            ld a, [pt_buf + 1]
            ld l, a
            ld a, [pt_buf + 2]
            ld h, a
            call snd_play
            ld de, 3
            jr .on
.n3:        cp $FE                          ; ($FD, $FC: the fist harmless, harmful)
            ret nc
            cp $FC
            ret c
            ld e, a
            ld a, $49
.one:       call os8
            ld de, 1
.on:        ld a, $44
            call s4_add
            jr .l
.p:         ld e, a
            ld a, $48
            call os8
            ld a, [pt_buf + 1]
            ld e, a
            ld a, [pt_buf + 2]
            ld d, a
            ld a, $42
            call os16
            ld de, 3
            ld a, $44
            jp s4_add
; Boss6_ChkHit: carry
k6_hit:     ld a, $38
            call og8
            rra
            ccf
            ret nc
            call o_atkby
            ret nc
            call k6_hitf
            ld hl, $8B
            call snd_play
            ld de, $600
            call s4_knkd
            ld a, $39
            call s4_dec
            scf
            ret
k6_hitf:    ld b, 5
            ld a, $38
            call k5_set
            ld e, 30
            ld a, $3C
            call os8
            ld hl, bo_pflash
            ld a, BOSSB
            jp obj_newa

; ---- Boss6_Defeated: the player safe, the score, the music off; a hop and down among explosions
k6_beat:    ld a, $38
            call ozf
            ld a, [hl]
            and $BD
            or 8
            ld [hl], a
            ld a, [P_INV + 1]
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
            db $0D, $FF, $29, 0, $1A, 0, $1B, 0, $1C, 0, $1D, 2, $3D, $5A, $FF
            ld hl, k6_dfall
            call s4_prg
k6_dfall:   call s4_tdn
            call obj_addspd
            ld de, -$40
            ld a, $1C
            call s4_add
            ld a, $16
            call og16
            ld de, -$15
            add hl, de
            push hl
            ld a, $40
            call og16
            pop de
            call cps
            jr c, k6_dupd
            ld de, 0
            ld a, $1C
            call os16
            ld e, $4B
            call s4_tim
            ld hl, k6_dw
            call s4_prg
k6_dw:      call s4_tdn
            jr nz, k6_dupd
            ld e, $19
            call s4_tim
            ld hl, k6_dw2
            call s4_prg
k6_dw2:     call s4_tdn
            jp nz, k6_map
            ld e, 0
            ld a, $3A
            call os8
            ld hl, bo_off
            call kbb
            ld hl, bo_kids
            call kbb
            ld a, $4B                       ; every emerald, this one too: on to Chaotic Space
            call ozf
            bit 1, [hl]
            jr z, .ne
            ld a, [gmode]                   ; (not in a trial)
            and 3
            jr nz, .ne
            push hl
            ld e, SV_EMR
            ld hl, sav_rd
            ld a, SAVEB
            call far_call
            pop hl
            and $3F
            cp $3F
            jr nz, .ne
            set 7, [hl]
.ne:        ld hl, k6e_init
            call o_newa
            jr c, .n
            push de                         ; (at its first Y)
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
            ld a, e
            and $80
            or $0D
            ld e, a
            ld a, $4B
            call og8
            rlca
            and 1
            ld [de], a
.n:         ld e, 0
            ld a, $0C
            call os8
            ld hl, k6_aft
            call s4_prg
            jp k6_aft
k6_dupd:    ld a, $3D
            call og8
            and 3
            jp nz, k6_map
            ld hl, bo_expl
            ld a, BOSSB
            call obj_newa
            jp c, k6_map
            ld bc, 0
            ld a, 4
            call s4_put
            jp k6_map
; Boss6_AfterDef: Eggman off (Signal): the camera free from the arena's left end on, one way
k6_aft:     ld a, $0C
            call ozf
            ld a, [hl]
            and a
            ret z
            ld [hl], 0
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
            sub low(160 + 64 + $30)
            ld [lim_x1], a
            ld a, [lv_w + 1]
            sbc high(160 + 64 + $30)
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
            res 1, [hl]
            call k5_scrx
            ld a, 1
            ld [ow_x], a
            ld a, $4B                       ; (every Emerald: a wall, on foot to it)
            call og8
            rlca
            ld hl, k6_wtold
            jp nc, s4_prg
            ld hl, su_wall
            ld a, OBJ5B
            call obj_newa
            ld hl, k6_wpx
            call s4_prg
; Boss6_WaitPlrX: the player at $3A0
k6_wpx:     ld a, [P_X]
            sub low($3A0)
            ld a, [P_X + 1]
            sbc high($3A0)
            ret c
            jr k6_wl
; Boss6_WaitTold: until the player's touch of Eggman ($0A); Boss6_WaitLand: on the ground: the act cleared
k6_wtold:   ld a, $0C
            call ozf
            ld a, [hl]
            cp $0A
            ret nz
            ld [hl], 0
k6_wl:      ld hl, k6_wland
            call s4_prg
k6_wland:   ld a, [P_FL]
            bit 1, a
            ret nz
            call k6_stand
            ld a, 2
            ld [lvl_state], a
            ld hl, rs_prep                  ; (the results' copies made ahead)
            ld a, CARDB
            call far_call
            ld hl, k6_sclr
            jp s4_prg
k6_stand:   ld a, [death]
            and a
            ret nz
            ld a, low(p_kxhold)
            ld [P_STATE], a
            ld a, high(p_kxhold)
            ld [P_STATE + 1], a
            ret
; Boss6_StartClr: Eggman gone (Signal): the results, the pose 30 steps on; ClearPose, ClearEnd: they go again
k6_sclr:    ld a, $0C
            call ozf
            ld a, [hl]
            and a
            ret z
            ld [hl], 0
            ld a, 4
            call snd_group
            ld hl, $24
            call snd_play
            ld hl, results
            ld a, OBJB
            call obj_newa
            jr c, .n
            ld hl, $0D
            add hl, de
            ld [hl], 3
.n:         ld e, $1E
            call s4_tim
            ld hl, k6_pose
            jp s4_prg
k6_pose:    call s4_tdn
            jr nz, .n
            ld a, 3
            ld [lvl_state], a
.n:         ld a, $0C
            call ozf
            ld a, [hl]
            and a
            ret z
            ld [hl], 0
            ld a, 1
            ld [hud_gone], a
            ld hl, k6_arslt
            jp s4_prg
; Boss6_AfterRslt
k6_arslt:   ld a, $0C
            call og8
            and a
            ret z
            call k6_stand
            ld a, $4B                       ; (every Emerald: PreSuper)
            call og8
            rlca
            ld hl, be_load
            jr nc, .b
            ld hl, su_pre
.b:         ld a, OBJ5B
            jp obj_setprg

; ---- Eggman's face (Boss_Eggface), what the map covers of it left out
k6v_init:   ld hl, eggface
            call k6m_kbb
            ld hl, k6v_main
            jp s4_prg
k6v_main:   ld hl, eggf_main
k6m_kbb:    ld a, [sprq_n]
            ld [k6_sq], a
            call kbb
; the sprites asked for since k6_sq: on the boss's map, so with the pixels it covers left out (build.py K6_MASKS:
; picture x 2 + 1 when it lies the other way round than the map: a list: the sprite, the one instead)
k6_mask:    ld a, [k6_sq]
            ld b, a
            ld a, [sprq_n]
            sub b
            ret z                           ; (none)
            ld b, a
            ld a, $3A
            call kcr
            and a
            ret z                           ; (no map)
            ld c, a
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            xor c
            rlca
            and 1
            ld l, a
            ld a, c
            and 7
            add a, a
            or l
            add a, a
            add a, low(k6_mtab)
            ld l, a
            ld h, high(k6_mtab)
            jr nc, .h
            inc h
.h:         ld a, [hl+]
            ld h, [hl]
            add a, low(k6_mtab)
            ld l, a
            ld a, h
            adc a, high(k6_mtab)
            ld h, a                         ; HL = the picture's list
            ld a, [hl]
            and a
            ret z
            ld a, [k6_sq]
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, high(SPRQ)
.q:         push bc
            push hl
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            ld a, [hl+]
            push de
            ld d, a
.l:         ld a, [hl+]
            cp c
            jr nz, .n
            ld a, [hl]
            cp b
            jr z, .f
.n:         inc hl
            inc hl
            inc hl
            dec d
            jr nz, .l
            pop de
            jr .e
.f:         pop de
            inc hl
            inc hl
            ld a, [hl-]
            ld [de], a
            dec e
            ld a, [hl]
            ld [de], a
            inc e
.e:         ld a, e
            add a, 7
            ld e, a
            pop hl
            pop bc
            dec b
            jr nz, .q
            ret
k6_mtab:    incbin_bytes K6_MASKS
; o_anim, masked
k6_anim:    ld a, [sprq_n]
            ld [k6_sq], a
            call o_anim
            push af
            call k6_mask
            pop af
            ret

; ---- the arm (Boss6_ArmLoad ..): at its shoulder, posed by +42; its orders on to the fist
k6a_init:   ld hl, K6_ARM
            call s4_scr
            ld hl, $1E9
            ld a, 1
            call o_pal
            ld hl, $1E7
            xor a
            call o_pal
            call kset
            db $0E, 0, $0F, $10, $42, 6, $43, 3, $10, 6, $49, 0, $4A, 0, $3A, 0, $FF
            call k6a_pos
            ld hl, k6f_init
            call o_newa
            ld hl, k6a_main
            call s4_prg
k6a_main:   ld a, $38
            call kcr
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jp nz, k6_off
            ld a, $49                       ; an order
            call kcr
            and a
            jr z, .no
            ld [hl], 0
            ld e, a
            ld a, $49
            call os8
            ld a, e
            inc a
            jr z, .hide
            inc a
            jr nz, .no
            call kset
            db $10, 6, $42, 6, $43, 3, $FF
            jr .no
.hide:      call kset
            db $10, $FF, $42, $FF, $43, $FF, $FF
.no:        ld a, $49                       ; the fist's answer
            call ozf
            ld a, [hl]
            cp $0A
            jr nz, .na
            ld [hl], 0
            ld a, $49
            call kcr
            ld [hl], $0A
.na:        ld a, $42
            call og8
            ld e, a
            ld a, $10
            call os8
            push de
            call k6a_pos
            pop de
            inc e
            call nz, o_anim
            ld a, $42
            call kcr16
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld a, $4A
            call kcr
            ld e, a
            ld a, $4A
            jp os8
k6a_pos:    call k6_flg
            ld bc, -9
            jr z, .l
            ld bc, 9
.l:         ld hl, -5
; its place: its maker's + (BC, HL)
k6_at:      push hl
            push bc
            ld a, $12
            call kcr16
            pop bc
            add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call kcr16
            pop bc
            add hl, bc
            ld d, h
            ld e, l
            ld a, $16
            jp os16
; its maker's way round, in front (+14): Z facing left
k6_flg:     ld a, $14
            call kcr
            and $C0
            or $18
            ld e, a
            ld a, $14
            call os8
            bit 7, e
            ret
; the boss beaten: Boss6_PieceFall
k6_off:     call kset
            db $0D, $FF, $1A, 0, $1B, 0, $1C, 0, $1D, 0, $FF
            ld hl, k6_pfall
            call s4_prg
k6_pfall:   ld hl, sc_off32
            ld a, OBJ2B
            call far_call
            jp c, obj_kill
            call obj_addspd
            ld de, -$40
            ld a, $1C
            call s4_add
            ld a, $10
            call og8
            rla
            ret c
            jp o_anim

; ---- the fist (Boss6_FistLoad ..): at the arm's end; +3A 1 flying, +39 1 holding the player, +2A its flame
k6f_init:   ld hl, K6_FIST
            call s4_scr
            ld hl, $1E9
            ld a, 1
            call o_pal
            ld hl, $1E7
            xor a
            call o_pal
            call kset
            db $0E, 2, $0F, $10, $42, 6, $43, 3, $10, 3, $49, 0, $4A, 0, $3A, 0, $39, 0, $38, 0, $FF
            call k6f_pos
            ld hl, k6f_main
            call s4_prg
k6f_main:   ld a, $49
            call kcr
            and a
            jr z, k6f_upd
            ld [hl], 0
            ld e, a
            ld a, $49
            call os8
            ld a, e
            cp $FC
            jr c, .cmd
            ld a, $38
            jr z, .on
            inc e
            jr z, .hide
            inc e
            jr z, .show
            call ozf                        ; ($FD)
            res 1, [hl]
            jr k6f_upd
.on:        call ozf
            set 1, [hl]
            jr k6f_upd
.hide:      call kset
            db $10, $FF, $42, $FF, $43, $FF, $FF
            jr k6f_upd
.show:      call kset
            db $10, 3, $42, 6, $43, 3, $FF
            jr k6f_upd
.cmd:       cp 2
            jr nz, .shot
            ld a, $38                       ; it has the player
            call ozf
            res 1, [hl]
            call kset
            db $3B, $0E, $39, 1, $4A, 0, $0D, 0, $0E, $0A, $0F, $20, $3D, $1E, $FF
            ld hl, k6f_grab
            call s4_prg
            jp k6f_grab
.shot:      call kset
            db $3B, $0C, $3A, 1, $1C, 0, $1D, 0, $FF
            ld hl, K6_FFLAME
            ld bc, $1EF
            ld de, $FFFF
            call k6_piece
            ld a, $2A
            call os16
            ld a, $12
            call kgde
            ld a, $3E
            call os16
            ld de, -$C00
            call s4_spx
            ld hl, $CF
            call snd_play
            ld hl, k6f_fly
            call s4_prg
            jp k6f_fly
; Boss6_FistUpd
k6f_upd:    ld a, $38
            call kcr
            bit 3, a
            jp nz, k6_off
            bit 1, a
            jr z, .nh
            ld a, $38
            call og8
            bit 1, a
            jr z, .nh
            ld a, $10
            call og8
            inc a
            jr z, .nh
            call o_hurt
            jr nc, .nh
            ld a, $08                       ; (the boss laughs)
            call kcr16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
.nh:        ld a, $3A
            call og8
            and a
            call z, k6f_pos
            ld a, $10
            call og8
            inc a
            call nz, o_anim
            ld a, $3A
            call og8
            and a
            jr nz, .fl
            ld a, $42
            call kcr16
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld e, d
            ld a, $10
            call os8
.fl:        ld a, $4A
            call kcr
            ld e, a
            ld a, $4A
            call os8
            ld a, $39
            call og8
            and a
            ret z
; Boss6_HoldPos: the player in it
            ld a, [death]
            and a
            ret nz
            ld a, $4A
            call og8
            ld [k6_frm], a
            ld a, $42                       ; the arm's end by its pose, then the hand's place by the fist's
            call kcr
            ld hl, K6_FOFS
            call k6_ofs
            push bc
            push hl
            ld a, $10
            call og8
            ld hl, K6_HOFS
            call k6_ofs
            pop de
            add hl, de                      ; HL = Y, BC = X
            pop de
            push hl
            ld h, b
            ld l, c
            add hl, de
            ld b, h
            ld c, l
            push bc
            ld a, $12
            call kcr16
            pop bc
            add hl, bc
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, $16
            call kcr16
            pop bc
            add hl, bc
            ld a, l
            ld [P_Y], a
            ld a, h
            ld [P_Y + 1], a
            ld a, $14
            call og8
            and $80
            ld b, a
            ld a, [P_SF]
            and $7F
            or b
            ld [P_SF], a
            ret
; the table HL's pair for A -> BC the X way (by the way round it faces), HL the Y way
k6_ofs:     add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $14
            call og8
            bit 7, a
            call nz, s4_neg
            ld b, d
            ld c, e
            ld a, [pt_buf + 1]
            ld l, a
            rla
            sbc a, a
            ld h, a
            ret
k6f_pos:    call k6_flg
            ld a, $10
            call kcr
            ld hl, K6_FOFS
            call k6_ofs
            jp k6_at
k6f_fly:    call obj_addspd
            ld de, -$50
            call s4_edge
            jp nc, k6f_upd
            ld de, 0
            ld a, $1A
            call os16
            call rng_next
            ld e, $1E
            bit 4, l
            jr nz, .t
            ld e, 2
.t:         call s4_tim
            ld hl, k6f_wait
            call s4_prg
k6f_wait:   call s4_tdn
            jp nz, k6f_upd
            ld a, $2A                       ; its flame out
            call og16
            ld a, h
            and a
            jr z, .n
            ld a, l
            and $80
            or $0D
            ld l, a
            ld [hl], $FF
.n:         ld de, $600
            call s4_spx
            ld hl, k6f_back
            call s4_prg
k6f_back:   call obj_addspd
            ld a, $3E
            call kgde
            ld a, $12
            call og16
            ld a, l
            cp e
            jp nz, k6f_upd
            ld a, h
            cp d
            jp nz, k6f_upd
            call kset
            db $3B, 3, $3A, 0, $FF
k6f_told:   ld a, $49
            call kcr
            ld [hl], $0A
            ld hl, k6f_main
            call s4_prg
            jp k6f_upd
k6f_grab:   call s4_tdn
            jp nz, k6f_upd
            ld hl, k6f_hold
            call s4_prg
k6f_hold:   ld a, $49
            call kcr
            cp 3
            jp nz, k6f_upd
            ld a, K6P_THROW
            call k6_pst
            call kset
            db $39, 0, $4A, 0, $3B, 3, $0E, 2, $0F, $10, $FF
            jr k6f_told

; ---- the sprite over it as it turns (Boss6_SpinSprLd)
k6s_init:   ld hl, K6_SPSPR
            call s4_scr
            ld hl, $1D2
            ld a, 1
            call o_pal
            ld hl, $1D3
            xor a
            call o_pal
            call kset
            db $0E, $0A, $0F, $10, $14, $10, $10, 0, $FF
            ld hl, k6s_main
            call s4_prg
k6s_main:   ld a, $3A
            call kcr
            and 7
            jp z, obj_kill
            ld e, a
            ld a, $10
            call ozf
            ld a, [hl]
            cp e
            jr z, .f
            ld [hl], e
            ld a, e
            dec a
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, K6_SPSCR
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            ld l, a
            ld a, [pt_buf + 1]
            ld h, a
            call s4_scr
.f:         ld hl, bo_follow
            call kbb
            ld a, $3A
            call kcr
            and $80
            or $10
            ld e, a
            ld a, $14
            call os8
            jp k6_anim

; ---- its Chaos Emerald (Boss6_EmrLoad ..): out of the hatch, up, across, down into its place; hit often enough while
; the boss does not spin it breaks loose
k6m_init:   ld hl, K6_EMR
            call s4_scr
            ld hl, $1A6
            xor a
            call o_pal
            ld hl, bo_hits
            call kbb
            call kset
            db $07, 0, $0E, $0F, $0F, $10, $14, $10, $36, 8, $37, 8, $10, 0, $3B, 1, $38, 1, $3D, $3C
            db $2E, K6_EMRBDY & 255, $2F, (K6_EMRBDY >> 8) & 255, $30, K6_EMRBDY >> 16, $FF
            ld bc, -2
            ld hl, $24
            call k6_at
            ld hl, k6m_wait
            call s4_prg
k6m_wait:   call s4_tdn
            jp nz, k6m_main
            ld de, $80
            ld a, $1C
            call os16
            ld e, $18
            call s4_tim
            ld hl, k6m_up
            call s4_prg
k6m_up:     call obj_addspd
            call s4_tdn
            jp nz, k6m_main
            call kset
            db $1A, 0, $1B, 1, $1C, 0, $1D, 0, $3D, $25, $FF
            ld hl, k6m_rgt
            call s4_prg
k6m_rgt:    call obj_addspd
            call s4_tdn
            jp nz, k6m_main
            call kset
            db $1A, 0, $1B, 0, $1C, 0, $1D, $FF, $3D, $1D, $FF
            ld hl, k6m_dn
            call s4_prg
k6m_dn:     call obj_addspd
            call s4_tdn
            jp nz, k6m_main
            call s4_stop
            ld hl, $27                      ; (white a moment)
            call k6m_pal
            ld hl, $B7
            call snd_play
            ld e, 3
            call s4_tim
            ld hl, k6m_set
            call s4_prg
k6m_set:    call s4_tdn
            jp nz, k6m_main
            ld hl, K6_EMRH
            call s4_scr
            ld e, 1
            ld a, $07
            call os8
            ld hl, $1A6
            call k6m_pal
            ld de, $1002
            ld a, $0E
            call os16
            ld a, $0C
            call kcr
            ld [hl], 2
            ld hl, k6m_hold
            call s4_prg
k6m_hold:   ld a, $3B
            call kcr
            dec a
            jr z, k6m_fol
            ld a, $38
            call ozf
            res 0, [hl]
            ld e, 3
            ld a, $3B
            call os8
            ld hl, k6m_hit
            call s4_prg
k6m_hit:    ld a, $38
            call og8
            rra
            jr c, k6m_fol
            ld a, $3B
            call kcr
            cp $0D
            jr z, k6m_fol
            call o_atkby
            jr nc, k6m_fol
            ld b, 5
            ld a, $38
            call k5_set
            ld e, 30
            ld a, $3C
            call os8
            ld hl, $94
            call snd_play
            ld hl, P_FL                     ; (PlrSetRebound)
            set 3, [hl]
            ld a, $39
            call s4_dec
            jr nz, k6m_fol
            ld a, $4B                       ; loose
            call kcr
            set 0, [hl]
            ld hl, K6_EMR
            call s4_scr
            ld b, $18
            ld a, $14
            call k5_set
            ld a, $14
            call kcr
            ld de, $100
            bit 7, a
            call nz, s4_neg
            ld a, $1A
            call os16
            call kset
            db $07, 0, $0E, $32, $0F, $10, $1C, $40, $1D, 5, $FF
            ld hl, $B7
            call snd_play
            ld hl, k6m_bnc
            call s4_prg
            jp k6m_bnc
; Boss6_EmrFollow: its place on the boss by its picture
k6m_fol:    call k6_flg
            res 3, e
            ld a, $14
            call os8
            ld a, $29
            call kcr
            and 7
            add a, a
            ld e, a
            ld d, 0
            ld hl, K6_EOFS
            add hl, de
            ld b, $3A
            call ngp_get4
            ld a, [pt_buf]
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $3A
            call kcr
            bit 7, a
            call nz, s4_neg
            ld b, d
            ld c, e
            ld a, [pt_buf + 1]
            ld l, a
            rla
            sbc a, a
            ld h, a
            call k6_at
; Boss6_EmrMain: its flash, its script; the boss beaten: gone
k6m_main:   ld a, $38
            call og8
            bit 2, a
            jr z, .a
            ld a, $3C
            call ozf
            ld b, [hl]
            dec [hl]
            jr nz, .f
            ld a, $38
            call ozf
            ld a, [hl]
            and $FA
            ld [hl], a
.f:         ld hl, $27
            bit 0, b
            jr z, .p
            ld hl, $1A6
.p:         call k6m_pal
.a:         ld a, $07                       ; (in its place on the boss: masked)
            call og8
            and a
            jr z, .na
            call k6_anim
            jr .an
.na:        call o_anim
.an:        ld a, $38
            call kcr
            bit 3, a
            ret z
            jp obj_kill
k6m_pal:    push hl
            xor a
            call pal_rem
            pop hl
            xor a
            jp o_pal
; Boss6_EmrBounce: falling, back from the camera's edges, bouncing at 3/4; the player takes it once it has landed
k6m_bnc:    ld a, $38
            call og8
            bit 2, a
            jr nz, .f
            ld a, $10
            call og8
            dec a
            jr nz, .f
            call o_touch
            jr nc, .f
            ld a, $4B
            call kcr
            set 1, [hl]
            ld hl, $B7
            call snd_play
            ld hl, ring_sparkle
            ld a, OBJB
            jp far_call
.f:         ld de, -$40
            ld a, $1C
            call s4_add
            call obj_addspd
            call k6_over
            jr nc, .fl
            push hl
            ld a, $1A
            call kgde
            bit 7, d
            call nz, s4_neg                 ; (|the speed|, away from the edge)
            pop hl
            bit 7, h
            push hl
            call z, s4_neg
            ld a, $1A
            call os16
            pop de
            call s4_neg
            ld a, $12
            call s4_add
.fl:        call landf_
            jp nc, k6m_main
            ld e, 1
            ld a, $10
            call os8
            ld a, $1C
            call og16
            ld d, h
            ld e, l
            call s4_neg
            call .q3
            ld a, $1C
            call os16
            ld a, $1A
            call kgde
            call .q3
            ld a, $1A
            call os16
            jp k6m_main
.q3:        sra d                           ; DE / 2 + DE / 4
            rr e
            ld h, d
            ld l, e
            sra h
            rr l
            add hl, de
            ld d, h
            ld e, l
            ret
landf_:     ld hl, o_land
            ld a, OBJB
            jp far_call
; ChkObjInCamX, 8 px in: carry: past an edge by HL (signed)
k6_over:    ld a, [lim_x0]
            add a, 8
            ld e, a
            ld a, [lim_x0 + 1]
            adc a, 0
            ld d, a
            ld a, $12
            push de
            call og16
            pop de
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            bit 7, d
            jr z, .r
            ld h, d
            ld l, e
            scf
            ret
.r:         ld a, [lim_x1]
            add a, $97
            ld e, a
            ld a, [lim_x1 + 1]
            adc a, 0
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            jr nz, .in
            or l
            ret z
            scf
            ret
.in:        and a                           ; (inside: the borrow of the subtraction is no edge)
            ret

; ---- Eggman (Boss6_EggRise ..): up from the wreck, off to the right ahead of the player, waits; touched, he goes down
; +18 the bob's phase, +38 where he stops (then his X), +3A his height
k6e_init:   ld hl, $1D3
            xor a
            call o_pal
            ld hl, $1D2
            ld a, 1
            call o_pal
            call kset
            db $0E, $9C, $0F, $1F, $14, $10, $1A, 0, $1B, 0, $1C, 0, $1D, 2, $3D, 1, $FF
            ld de, $10
            ld a, $16
            call s4_add
            ld hl, K6_EGG1
            call eg_scr
            ld hl, k6p_init
            call o_newa
            ld hl, $41
            call snd_play
            ld hl, k6e_up
            call s4_prg
k6e_up:     call obj_addspd
            call o_anim
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld hl, $140 - 1
            call cps
            ret nc
            ld a, $3A
            call os16
            call kset
            db $1A, 0, $1B, 3, $1C, 0, $1D, 0, $18, 0, $FF
            ld a, $0D
            call og8
            ld de, $3E4
            dec a
            jr nz, .s
            ld de, $3E4 + $50
.s:         ld a, $38
            call os16
            ld hl, k6e_fly
            jp s4_prg
k6e_fly:    call obj_addspd
            call k6e_bob
            call o_anim
            ld de, -$20
            call s4_edge
            ret nc
            ld a, $0C
            call kcr
            ld [hl], 5
            ld hl, k6e_fade
            jp s4_prg
k6e_fade:   ld a, $38
            call og16
            ld de, -$C0
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call og16
            call cps
            jr c, k6e_lead
            ld hl, 0
            call snd_play
            ld hl, k6e_lead
            call s4_prg
k6e_lead:   call obj_addspd
            call k6e_bob
            ld a, [P_X]                     ; (never less than 32 px ahead of the player)
            add a, $20
            ld e, a
            ld a, [P_X + 1]
            adc a, 0
            ld d, a
            ld a, $12
            push de
            call og16
            pop de
            call cps
            ld a, $12
            call c, os16
            call o_anim
            ld a, $38
            call kgde
            ld a, $12
            push de
            call og16
            pop de
            call cps
            ret c
            ld a, $0D
            call og8
            dec a
            jp z, k6e_done
            ld hl, K6_EGG2
            call eg_scr
            call kset
            db $2E, K6_EGGBDY & 255, $2F, (K6_EGGBDY >> 8) & 255, $30, K6_EGGBDY >> 16, $FF
            ld hl, $2D9
            call snd_play
            ld hl, k6e_hit
            jp s4_prg
k6e_hit:    call k6e_bob
            call o_touch
            jp nc, o_anim
            ld de, $100                     ; (knocked back as from $100 to the right)
            ld a, $12
            call s4_add
            ld de, $500
            call s4_knkd
            ld de, -$100
            ld a, $12
            call s4_add
            ld a, $38
            call os16
            ld a, $16
            call kgde
            ld a, $3A
            call os16
            ld hl, K6_EGG3
            call eg_scr
            call kset
            db $1A, $96, $1B, 0, $1C, $4C, $1D, $FF, $3C, 1, $FF
            ld a, $0C
            call kcr
            ld [hl], $0A
            ld hl, k6e_shk
            call s4_prg
k6e_shk:    ld a, $3A                       ; (his place back for the move, then a pixel aside at random)
            call kgde
            ld a, $16
            call os16
            ld a, $38
            call kgde
            ld a, $12
            call os16
            call obj_addspd
            ld a, $16
            call kgde
            ld a, $3A
            call os16
            ld a, $12
            call kgde
            ld a, $38
            call os16
            ld a, $12
            call k6e_rnd
            ld a, $16
            call k6e_rnd
            call o_anim
            ld a, $3C
            call s4_dec
            jr nz, .o
            ld hl, bo_expl
            ld a, BOSSB
            call obj_newa
            jr c, .n
            ld a, $3D
            call og8
            ld bc, 0
            call s4_put
.n:         call kset
            db $3D, 4, $3C, 4, $FF
.o:         ld hl, sc_off32
            ld a, OBJ2B
            call far_call
            ret nc
k6e_done:   ld a, $0C
            call kcr
            ld [hl], 1
            ld hl, bo_kids
            call kbb
            jp obj_kill
k6e_rnd:    push af
            call rng_next
            ld a, l
            and 3
            dec a
            ld e, a
            rla
            sbc a, a
            ld d, a
            pop af
            jp s4_add
k6e_bob:    ld a, $18                       ; Boss6_EggBob: up to 5 px, 32 steps a hop
            call ozf
            ld a, [hl]
            inc a
            and $1F
            ld [hl], a
            add a, a
            add a, a
            ld de, 5
            call o_sine
            ld a, $3A
            push de
            call og16
            pop de
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            jp os16
; his craft (Boss6_EggPart)
k6p_init:   ld hl, $1ED
            xor a
            call o_pal
            ld hl, $1E7
            ld a, 1
            call o_pal
            ld hl, K6_EGGP
            call eg_scr
            call kset
            db $0E, $CE, $0F, $1F, $14, $10, $FF
            ld hl, k6p_main
            call s4_prg
k6p_main:   ld bc, 0
            ld hl, 0
            call k6_at
            jp o_anim

; ---- the player's states (k5_plr: P_3C 16 on). In its hand: the look its script says; thrown: round, back and up,
; hurt when something stops him
k6_plr:     cp K6P_GA
            jp nc, k6g_plr
            sub K6P_GRAB
            jr z, .g0
            dec a
            jr z, .g
            dec a
            jr z, .t0
            dec a
            jr z, .t
            dec a
            jp z, k6l_wait
            dec a
            jp z, k6l_run
            jp k6l_slow
.g0:        ld a, K6P_GRAB + 1
            ld [P_3C], a
            xor a
            ld [k6_frm], a
            ld hl, hb_unroll
            call k5_p1
            xor a
            ld [P_BODY], a
            ld [P_BODY + 1], a
            ld [P_BODY + 2], a
.g:         ld a, [k6_frm]
            add a, a
            ld hl, .tab
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            call k5_sa
            jp k5_plr.an
.tab:       dw ANI_GRAB0, ANI_GRAB1, ANI_GRAB2, ANI_GRAB3, ANI_GRAB4, ANI_GRAB5
.t0:        ld a, K6P_THROW + 1
            ld [P_3C], a
            ld hl, P_SF
            ld a, [hl]
            xor $80
            ld [hl], a
            rla
            ld a, 8
            jr c, .r
            ld a, -8
.r:         ld [P_XSP + 1], a
            ld a, 6
            ld [P_YSP + 1], a
            xor a
            ld [P_XSP], a
            ld [P_YSP], a
            ld hl, hb_set0
            call k5_p1
.t:         ld hl, P_YSP
            ld a, [hl]
            sub $80
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            ld hl, add_speed
            call k5_p1
            call k5_plr.an
            ld hl, P_XSP
            ld a, [hl+]
            or [hl]
            ret nz
            ld a, low(p_leave)
            ld [P_STATE], a
            ld a, high(p_leave)
            ld [P_STATE + 1], a
            jp plr_hit
; ---- the opening (Plr_LUWaitStart ..): the play started: Eggman runs off from here; once he is out of sight Sonic
; after him at 8 px a step, slower from X $1A0, on foot from X $228, where the HUD and the time start
k6l_wait:   call k5_plr.an
            ld a, [lvl_state]
            and a
            ret nz
            ld hl, k6l_egg
            ld a, OBJ4B
            call obj_new
            jr c, .n
            ld a, e
            or $12
            ld l, a
            ld h, d
            ld a, [P_X]
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl+], a
            inc l
            inc l
            ld a, [P_Y]
            sub $0D
            ld [hl+], a
            ld a, [P_Y + 1]
            sbc a, 0
            ld [hl], a
.n:         ld a, 1
            ldh [rSVBK], a
            ld hl, def_ani
            call k5_p1
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            ld a, K6P_LU + 1
            ld [P_3C], a
            ret
k6l_run:    call k6l_mv
            ld de, -$1A0
            call k6l_x
            jr nc, k6l_an
            ld a, K6P_LU + 2
            ld [P_3C], a
k6l_slow:   ld hl, P_GSP
            ld a, [hl]
            sub $38
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            call k6l_mv
            ld de, -$228
            call k6l_x
            jr nc, k6l_an
            ld a, low($228)
            ld [P_X], a
            ld a, high($228)
            ld [P_X + 1], a
            call k6l_an
            ld a, 1
            ld [b6714], a
            ld a, low(p_walk)
            ld [P_STATE], a
            ld a, high(p_walk)
            ld [P_STATE + 1], a
            ret
k6l_an:     jp k5_plr.an
k6l_mv:     ld a, [P_GSP]
            ld [P_XSP], a
            ld a, [P_GSP + 1]
            ld [P_XSP + 1], a
            ld hl, add_spx
            jp k5_p1
k6l_x:     ld a, [P_X]                     ; X + DE: carry when 0 or more
            add a, e
            ld a, [P_X + 1]
            adc a, d
            ret
; LUIntro_Eggman
k6l_egg:    ld hl, $1D2
            xor a
            call o_pal
            ld hl, $1D3
            ld a, 1
            call o_pal
            ld hl, K5_EGRUN
            call eg_scr
            call kset
            db $14, $10, $1A, 0, $1B, 5, $1C, 0, $1D, 0, $FF
            ld hl, .run
            call s4_prg
.run:       call obj_addspd
            call o_anim
            call o_scr
            ld a, [o_sx + 1]
            bit 7, a
            ret nz
            and a
            jr nz, .go
            ld a, [o_sx]
            cp $B0
            ret c
.go:        xor a
            ld [P_GSP], a
            ld a, 8
            ld [P_GSP + 1], a
            jp obj_kill
; ---- Gigantic Angel 2's opening (Plr_GA2Wait .., Obj7A, GA2_Cutscene; card.s: from the level's start, not a star
; post): the play started, Sonic runs in, skids to a halt, looks up; the view goes up to Eggman, who laughs and pulls
; his lever; the floor falls, and Sonic. byte_6714 is the player's Signal: off meanwhile, so no HUD, the time standing
k6g_plr:    sub K6P_GA
            add a, a
            ld hl, .t
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
.t:         dw .wait, .pause, .run, .skid, .stand, .look, .pan, .hold, .delay, .fall
.wait:      ld hl, b6714
            ld a, [hl]
            and a
            jp z, k6l_an
            xor a
            ld [hl], a
            ld [lvl_time], a                ; (the time from the fall on)
            ld a, 9                         ; (10 from the step the card ended in)
            call .next
.pause:     call .cnt
            ret nz
            ld [P_GSP], a
            ld a, 8
            ld [P_GSP + 1], a
            jr .nx
.run:       call k6l_mv
            call k6l_an
            ld de, -$180
            call k6l_x
            ret nc
            ld hl, $A1
            call snd_play
            ld hl, ANI_SKID
            call k5_sa
            ld e, 1
            call .dust
            ld e, 4
            call .dust
.nx:        ld hl, P_3C
            inc [hl]
            ret
.skid:      ld hl, P_XSP
            ld a, [hl]
            sub $68
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            ld hl, add_spx
            call k5_p1
            ld de, -$1A8
            call k6l_x
            jp nc, k6l_an
            ld a, low($1A8)
            ld [P_X], a
            ld a, high($1A8)
            ld [P_X + 1], a
            ld hl, ANI_WAITSTART
            call k5_sa
            ld a, 20
            call .next
.stand:     call .cnt
            ret nz
            ld hl, ANI_LOOKUP
            call k5_sa
            ld a, 10
            jr .next
.look:      call .cnt
            ret nz
            ld a, $4C
            jr .next
.pan:       ld hl, P_CNT                    ; (his screen Y: 2 down a step)
            inc [hl]
            inc [hl]
            ld a, [hl]
            ld [scr_y1], a
            cp $7C
            jp c, k6l_an
            ld a, 1
            ld [P_ANG], a                   ; (PlayerAngle: 1 to Eggman, then the floor's 2)
            call .nx
.hold:      call k6l_an
            ld a, [P_ANG]
            dec a
            ret z
            ld a, 10
.next:      ld [P_CNT], a
            jr .nx
.delay:     call .cnt
            ret nz
            jr .nx
.fall:      xor a
            ld [P_ANG], a
            ld hl, P_XSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            inc a
            ld [b6714], a
            ld a, $4C
            ld [scr_y1], a
            ld hl, ANI_GAFALL
            call k5_sa
            ld hl, p_leave
            jp k5_p1
.cnt:       call k6l_an
            ld hl, P_CNT
            dec [hl]
            ld a, [hl]
            and a
            ret
.dust:      push de
            ld a, 4
            ldh [rSVBK], a
            ld hl, skd_ob2
            ld a, OBJ2B
            call obj_new
            pop bc
            jr c, .dn
            ld a, e
            or $0D
            ld e, a
            ld a, c
            ld [de], a
.dn:        ld a, 1
            ldh [rSVBK], a
            ret
; Obj7A with its twelve blocks (Obj79_SubLoad ..): the floor, 13 cells of the background while it stands (build.py
; ga2_floor); from its signal (+0C: the lever) cell i goes its delay later (its own 7 steps, the others' 1-10 at
; random), faster by its pull ($80-$9E / 256) a step for 15 steps, then 15 blinking. +3C the steps, +3E a byte a cell:
; the pull / 2 in bits 4-7, the delay
k6g_flr:    ld de, $188
            ld a, $12
            call os16
            ld de, $4B8
            ld a, $16
            call os16
            ld hl, $C2
            xor a
            call o_pal
            call kset
            db $14, $10, $0E, 0, $0F, $20, $FF
            ld hl, k6g_egg
            ld a, OBJ4B
            call obj_newa
            ld hl, .w
            call s4_prg
.w:         ld a, $0C
            call og8
            and a
            ret z
            ld b, 13
.r:         push bc
            call rng_next                   ; GetRandom(10) + 1: L x 10 >> 8
            ld a, h
            ld c, a
            ld d, 0
            ld e, l
            ld h, d
            add hl, hl
            add hl, hl
            add hl, de
            add hl, hl
            ld a, c
            and $F0
            add a, h
            inc a
            pop bc
            push af
            ld a, $3D
            add a, b
            call ozf
            pop af
            ld [hl], a
            dec b
            jr nz, .r
            ld a, [hl]
            and $F0
            or 7
            ld [hl], a
            ld hl, .run
            jp s4_prg
.run:       ld a, $3C
            call ozf
            inc [hl]
            ld a, [hl]
            cp 7
            jr nz, .s1
            ld a, 2                         ; (its own cell going: the player told)
            ld [P_ANG], a
.s1:        cp 2                            ; (the script's three sounds)
            jr z, .s2
            cp 9
            jr z, .s2
            cp 16
            jr nz, .s3
.s2:        ld hl, $8F
            call snd_play
.s3:        ld b, 0
.p:         push bc
            call .cell
            pop bc
            inc b
            ld a, b
            cp 13
            jr c, .p
            ld a, $3C
            call og8
            cp 42
            ret c
            jp obj_kill
; cell B: C = the steps it has fallen
.cell:      ld a, $3E
            add a, b
            call og8
            ld d, a
            and 15
            ld e, a
            ld a, $3C
            call og8
            sub e
            jr z, .st
            jr nc, .f
; still in place: drawn if its 16 x 16 is gone from the background
.st:        ld a, b
            xor 1
            cp 13
            ret nc
            push bc
            add a, $3E
            call og8
            and 15
            ld e, a
            ld a, $3C
            call og8
            pop bc
            cp e
            ret c
            ret z
            ld c, 0
            jr .dr
.f:         ld c, a
            cp 1
            call z, .rm
            ld a, c
            cp 16
            jr c, .v
            and 1
            ret z
            ld a, c
            cp 30
            ret nc
.v:         ld a, d                         ; its pull x C (C + 1) / 2, / 256
            swap a
            and 15
            add a, a
            add a, $80
            ld e, a
            ld d, 0
            ld a, c
            cp 20                           ; (far below the screen)
            ret nc
            xor a
.t1:        add a, c
            dec c
            jr nz, .t1
            ld hl, 0                        ; A x DE
.m:         srl a
            jr nc, .m1
            add hl, de
.m1:        sla e
            rl d
            and a
            jr nz, .m
            ld a, h
            cpl
            ld c, a                         ; (up: -(h + 1))
.dr:        ld a, b
            add a, a
            add a, a
            add a, a
            ld b, a
            ld de, $60CC
            ld a, $10
            push af
            push de
            push bc
            call o_scr
            pop bc
            ld hl, o_sx
            ld a, [hl]
            add a, b
            ld [hl+], a
            jr nc, .x
            inc [hl]
.x:         ld a, c
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld hl, o_sy
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc a, d
            ld [hl], a
            ld a, $27
            call og8
            ld c, a
            pop de
            pop af
            jp o_putspr
; the first of a pair falling: their 16 x 16 out of the background
.rm:        push bc
            push de
            ld a, b
            and $FE
            add a, a
            add a, a
            add a, a
            ld hl, $184
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld de, $4BA
            call wall_rm.one
            pop de
            pop bc
            ret
; GA2_Cutscene: Eggman beside his lever (its base an object of its own, behind him): waiting, then, the view up, laughing
; and pulling it; his script sets +0D (the base's look) and +0C, passed on to the floor
k6g_egg:    ld de, $200
            ld a, $12
            call os16
            ld de, $518
            ld a, $16
            call os16
            ld hl, $1D2
            xor a
            call o_pal
            ld hl, $1D3
            ld a, 1
            call o_pal
            call kset
            db $14, $10, $0E, 0, $0F, $20, $FF
            ld hl, .lev
            ld a, OBJ4B
            call obj_newa
            ld hl, $135F
            ld b, $3D
            call o_script
            ld hl, .wt
            call s4_prg
.wt:        call o_anim
            ld a, [P_ANG]
            and a
            ret z
            ld hl, $1369
            ld b, $3D
            call o_script
            ld a, $0C
            call ozf
            ld [hl], 0
            ld hl, .lgh
            jp s4_prg
.lgh:       ld a, $0C
            call og8
            ld e, a
            ld a, $0C
            call kcr
            ld [hl], e
            jp o_anim
.lev:       ld de, $200
            ld a, $12
            call os16
            ld de, $518
            ld a, $16
            call os16
            ld hl, $1D2
            xor a
            call o_pal
            call kset
            db $14, $10, $0E, $FF, $0F, $1F, $FF
            ld hl, $1412
            ld b, $3D
            call o_script
            ld hl, .lr
            call s4_prg
.lr:        ld a, $0D
            call kcr
            ld e, a
            ld a, $0D
            call os8
            jp o_anim
utopia_end:
