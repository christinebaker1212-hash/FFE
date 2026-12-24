section bank OBJ4B, fcb_end
; ---- Aerobase's boss: Silver Sonic (boss_silver_sonic.c: Boss4_Load .. Boss4_End, his rising panel, debris, shots
; and effects), our own code from what the original's does. A sprite object (no background map). His fields:
; +38 bits: 0 hit (invulnerable), 1 fighting, 2 the hit shown, 3 beaten; +39 the hits left; +3B 3: his colours blink;
; +3C the invulnerable steps; +3D the state's timer; +3E his first X; +40 the floor's Y; +42 the steps; +44 his place in
; the list of moves; +48 1: shots at the jump's top. +0D (Param) $FF: his effect goes.
; Colours: slot 1 (his body) $11D, $136 while hit; slot 0 (his eye, his joints) $132, fading to $11F, then $11F and
; $11E by turns, a step each: the palette stays $11F's, its colours are written over (s4_blink), the slot kept

S4_APPEAR  = $32E8                  ; (AniScr_3A32E8 ..: all in the original's $3A bank)
S4_STAND   = $3306
S4_CHARGE  = $3340
S4_TURN    = $3378
S4_DASH    = $3398
S4_BRAKE   = $33AE
S4_SKID    = $33DD
S4_FX      = $33FF
S4_BEATEN  = $340B
S4_GETUP   = $3422
S4_FX2     = $342C
S4_SHU     = $3436                  ; the shots: down / up, aslant, aside
S4_SHD     = $344C
S4_SHS     = $3462
S4_PANEL   = $3688                  ; ($3E)
S4_DEBRIS  = $368C
S4_SHAKE   = $1456                  ; BossShakeBig

; the object's program from the next step: HL (this bank)
s4_prg:     ld a, OBJ4B
            jp obj_setprg
; SetAniScriptObj: the script HL of the original's $3A bank
s4_scr:     ld b, $3A
            jp o_script
; the object's byte at offset A decremented -> Z at 0
s4_dec:     call ozf
            dec [hl]
            ret
; the timer +3D <- E
s4_tim:     ld a, $3D
            jp os8
; the timer down -> Z at its end
s4_tdn:     ld a, $3D
            jr s4_dec
; the object's word at offset A += DE -> DE (the sum, written)
s4_add:     push af
            call og16
            add hl, de
            ld d, h
            ld e, l
            pop af
            jp os16
s4_neg:     xor a
            sub e
            ld e, a
            sbc a, a
            sub d
            ld d, a
            ret
; DE forward: negated when he faces right (SprFlags bit 7)
s4_fwd:     ld a, $14
            call og8
            bit 7, a
            ret z
            jr s4_neg
; X speed <- DE forward / both speeds 0
s4_spx:     call s4_fwd
            ld a, $1A
            jp os16
s4_stop:    ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            jp os16
s4_kill:    jp obj_kill                     ; (its palettes given back too)

; ChkObjInCamX: the object's X against the camera's X limits narrowed by DE -> carry: past them; Z and carry off when
; within; NZ, H bit 7: past the left one
s4_edge:    ld hl, lim_x0
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, de
            push de
            push hl
            ld a, $12
            call og16
            pop de                          ; HL = X, DE = the left end
            push hl
            call cps
            pop hl
            pop de
            jr c, .l
            push hl
            ld a, [lim_x1]
            ld l, a
            ld a, [lim_x1 + 1]
            ld h, a
            ld bc, $9F
            add hl, bc
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a                         ; HL = the right end
            pop de
            call cps                        ; (carry: the end < X)
            ret
.l:         scf
            ret

; ---- Boss4_Load: the hits, the music kept, the player's screen height $70, the camera's X at his place - $40 (Boss4:
; no other limit), one way up; the Metal Sonic theme's group
k4_load:    ld hl, bo_hits
            ld a, BOSSB
            call far_call
            ld a, 1
            ld [bgm_lock], a
            ld a, $70
            ld [scr_y1], a
            ld a, $12
            call og16
            ld de, -$40
            add hl, de
            ld de, $A0
            call s4_camx
            ld a, 1
            ld [ow_y], a
            ld a, 9
            call snd_group
            ld hl, s4_init
            jp s4_prg
; DoBossCam_X: the X limits [HL, HL + DE - 160] (boss.s bo_camx's work)
s4_camx:    ld a, l
            ld [lim_x0], a
            ld a, h
            ld [lim_x0 + 1], a
            add hl, de
            ld de, -160
            add hl, de
            ld a, l
            ld [lim_x1], a
            ld a, h
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
            ret
; Boss4_Init: 76 px to the right of his place, crouched, his palettes, the theme
s4_init:    ld hl, S4_APPEAR
            call s4_scr
            ld de, $1064
            ld a, $0E
            call os16
            ld hl, $11D
            ld a, 1
            call o_pal
            ld hl, $132
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld de, $4C
            ld a, $12
            call s4_add
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            call s4_stop
            ld de, 0
            ld a, $42
            call os16
            ld hl, $2B
            call snd_play
            ld hl, s4_delay
            jp s4_prg
; Boss4_SetDelay / Boss4_WaitIntro: 60 steps, then the panel over him; Boss4_WaitRise: until it breaks (Signal)
s4_delay:   ld e, 60
            call s4_tim
            ld hl, s4_wintro
            jp s4_prg
s4_wintro:  call s4_tdn
            ret nz
            ld hl, sp_init
            call o_newa
            ld e, 0
            ld a, $0C
            call os8
            ld hl, s4_wrise
            call s4_prg
s4_wrise:   ld a, $0C
            call og8
            and a
            ret z
            ld e, $27
            call s4_tim
            ld hl, s4_pfade
            call s4_prg
; Boss4_PalFade: 39 steps, then slot 0 fades to $11F (SetPaletteFade, speed 8 of 256 a step: +49 its progress)
s4_pfade:   call s4_tdn
            jp nz, s4_upd
            ld e, 0
            ld a, $49
            call os8
            ld e, 60
            call s4_tim
            ld hl, s4_start
            call s4_prg
; Boss4_StartAtk: 60 steps, then the arena: the camera's X limits 16 px wider to the left; the moves' list
s4_start:   call s4_tdn
            jr z, .go
            call s4_fade
            jp s4_upd
.go:        xor a
            call pal_rem
            ld hl, $11F
            xor a
            call o_pal
            ld a, [lim_x0]
            ld l, a
            ld a, [lim_x0 + 1]
            ld h, a
            ld de, -$10
            add hl, de
            ld de, $B0
            call s4_camx
            ld a, [cam_x]                   ; CalcPlayerScrX
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ld e, 3
            ld a, $3B
            call os8
            ld a, $38
            call ozf
            set 1, [hl]
            ld de, 0
            ld a, $42
            call os16
            ld a, $44
            call os16
            ld e, 0
            ld a, $0C
            call os8
; Boss4_Pause: 45 steps standing; Boss4_NextMove: the next move of the list
s4_pause:   call s4_stop
            ld e, 45
            call s4_tim
            ld hl, s4_next
            call s4_prg
s4_next:    call s4_tdn
            jp nz, s4_hits
            ld a, $44
            call ozf
            ld a, [hl]
            inc [hl]
            cp 11
            jr c, .n
            ld [hl], 0
.n:         ld hl, S4_MOVES                 ; (Boss4_Moves1's bytes from the owner's ROM; the end goes back to its start)
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl]
            push af
            ld e, 0
            ld a, $48
            call os8
            pop af
            and a
            jp z, s4_chrg
            dec a
            jp z, s4_dash
            dec a
            jp z, s4_sj
            dec a
            jp z, s4_jump
            dec a
            jp z, s4_turn
            ld e, 1                         ; Boss4_ShotJump
            ld a, $48
            call os8
            jp s4_sj

; ---- Boss4_ChkHits: a step of a move: the player's hits, or he hurts the player; then the update
s4_hits:    ld a, $38
            call og8
            bit 0, a
            jr nz, .no
            call o_atkby
            jr nc, .no
            ld a, $38
            call ozf
            ld a, [hl]
            or 5
            ld [hl], a
            ld e, 30
            ld a, $3C
            call os8
            ld a, $39
            call s4_dec
            ld hl, $8B
            call snd_play
            ld a, [P_FL]                    ; (in the air: knocked away from him, 4 px a step)
            bit 1, a
            call nz, s4_knock
            ld a, $39
            call og8
            dec a
            bit 7, a
            jp nz, s4_beat
            jr s4_upd
.no:        call o_hurt
; Boss4_Update: the hit's flash, the eye's colours, the script
s4_upd:     ld a, $38
            call og8
            bit 0, a
            call nz, s4_flash
            ld a, $3B
            call og8
            cp 3
            call z, s4_blink
            ld a, $42
            call ozf
            inc [hl]
            jr nz, .a
            inc hl
            inc [hl]
.a:         jp o_anim
; the flash: slot 1's palette $11D / $136 by the time left (odd: his own), then bits 0 and 2 off
s4_flash:   ld a, 1
            call pal_rem
            ld a, $3C
            call og8
            rra
            ld hl, $11D
            jr c, .p
            ld hl, $136
.p:         ld a, 1
            call o_pal
            ld a, $3C
            call s4_dec
            ret nz
            ld a, $38
            call ozf
            ld a, [hl]
            and $FA
            ld [hl], a
            ret
; PlrKnockAway: the player's speeds along the way from him to the player, $400
s4_knock:   ld de, $400
s4_knkd:    push de                         ; (DE the speed)
            ld a, $16
            call og16
            ld a, [P_Y]
            sub l
            ld e, a
            ld a, [P_Y + 1]
            sbc h
            ld d, a
            push de
            ld a, $12
            call og16
            pop de
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            call o_atan
            pop de
            call o_sine
            ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
            ret
; slot 0's colour 1 in the palettes' buffer -> HL (carry: it has no palette of its own, a borrowed one)
s4_c1:      ld a, $27
            call og8
            cp 8                            ; (4-7: its own)
            ccf
            ret c
            sub 4
            ret c
            ld c, a
            add a, a
            add a, a
            add a, a
            add a, low(pal_buf) + 2
            ld l, a
            ld a, high(pal_buf)
            adc 0
            ld h, a
            ld a, 1                         ; B: its bit in pal_dirty
            inc c
.b:         dec c
            jr z, .m
            add a, a
            jr .b
.m:         ld b, a
            ret
; the eye: white and red by turns ($11E on odd steps, $11F): colour 1 alone differs
s4_blink:   ld a, $42
            call og8
            ld e, a
            call s4_c1
            ret c
            ld a, e
            rra
            ld de, $001F
            jr nc, .w
            ld de, $7FFF
.w:         ld a, e
            ld [hl+], a
            ld [hl], d
            ld a, [pal_dirty]
            or b
            ld [pal_dirty], a
            ret
; the fade from $132 to $11F: colour 1 from black to red, 1/32 a step, the red reached at $F0
s4_fade:    ld a, $49
            call ozf
            ld a, [hl]
            cp $F0
            ret nc
            add a, 8
            ld [hl], a
            ld e, 31
            cp $F0
            jr nc, .s
            rrca
            rrca
            rrca
            and 31
            ld e, a
.s:         call s4_c1
            ret c
            ld a, e
            ld [hl+], a
            ld [hl], 0
            ld a, [pal_dirty]
            or b
            ld [pal_dirty], a
            ret

; ---- his shots (Boss4_ShotRing): eight around, 10 px out from 15 above his place, 4 px a step; the sound $C0.
; An entry: the angle, its flags, the script
s4_ring:    ld hl, .t
            ld b, 8
.l:         push bc
            ld a, [hl+]
            ld c, a                         ; C = the angle
            ld a, [hl+]
            ld b, a                         ; B = the flags
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            call s4_shot
            pop hl
            pop bc
            dec b
            jr nz, .l
            ld hl, $C0
            jp snd_play
.t:         db $80, $00
            dw S4_SHS
            db $A0, $40
            dw S4_SHD
            db $C0, $40
            dw S4_SHU
            db $E0, $C0
            dw S4_SHD
            db $00, $80
            dw S4_SHS
            db $20, $80
            dw S4_SHD
            db $40, $00
            dw S4_SHU
            db $60, $00
            dw S4_SHD
; Boss4_Shot: angle C, flags B, script DE: an object of proj_ang (objs.s: loc_3D3A56)
s4_shot:    push bc
            push de
            ld hl, proj_ang
            ld a, OBJB
            call obj_newa
            ld h, d
            ld l, e
            pop de
            pop bc
            ret c
            push hl                         ; (the shot)
            ld a, l
            or $40
            ld l, a
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], $3A
            pop hl
            push hl
            ld a, l
            or $38
            ld l, a
            ld [hl], low($11D)              ; the palettes $11D, none; the life: none
            inc hl
            ld [hl], high($11D)
            inc hl
            ld a, $FF
            ld [hl+], a
            ld [hl], a
            pop hl
            push hl
            ld a, l
            or $3E
            ld l, a
            ld a, $FF
            ld [hl+], a
            ld [hl], a
            pop hl
            push hl
            ld a, l
            or $18
            ld l, a
            ld a, low($400)
            ld [hl+], a
            ld [hl], high($400)
            pop hl
            push hl
            ld a, l
            or $10
            ld l, a
            ld [hl], c
            pop hl
            push hl
            ld a, l
            or $0E
            ld l, a
            ld [hl], low($2200)
            inc hl
            ld [hl], high($2200)
            pop hl
            push hl
            ld a, $14                       ; his flags (mirrored), the shot's, $18
            call og8
            and $C0
            xor b
            xor $18
            ld b, a
            pop hl
            push hl
            ld a, l
            or $14
            ld l, a
            ld [hl], b
            push bc
            ld a, c                         ; 10 px out along the angle
            ld de, 10
            call o_sine
            pop bc
            push de
            push hl
            ld a, $14
            call og8
            pop de                          ; (X off: mirrored with him)
            bit 7, a
            call nz, s4_neg
            ld a, $12
            call og16
            add hl, de
            ld b, h
            ld c, l
            ld a, $16
            call og16
            pop de
            add hl, de
            ld de, 15
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, l
            or $12
            ld l, a
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            inc hl
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
            ret

; ---- the flames behind him in a dash (Boss4_FxLoad / FxMain): made with its angle A (+10: bits 6-7 mirror it)
s4_fxnew:   push af
            ld hl, sf_init
            call o_newa
            pop bc
            jr c, .n
            ld a, e
            or $10
            ld e, a
            ld a, b
            ld [de], a
.n:         ld e, 0                         ; (his Param: it stays)
            ld a, $0D
            jp os8
sf_init:    ld hl, S4_FX
            call sf_set
            ld hl, sf_main
            call s4_prg
sf_main:    call sf_par                     ; -> B his flags, or gone
            ld a, $10
            call og8
            and $C0
            ld c, a
            ld de, 0
            bit 7, c
            jr z, .z
            ld e, 4
.z:         bit 7, b
            call z, s4_neg
            ld a, b
            xor c
            call sf_at
            jp o_anim
; its script HL, palette $130, over him (his SprKey + 2)
sf_set:     call s4_scr
            ld hl, $130
            xor a
            call o_pal
            ld a, $08
            call og16
            ld a, l
            or $0E
            ld l, a
            ld a, [hl+]
            add a, 2
            ld e, a
            ld a, [hl]
            adc a, 0
            ld d, a
            ld a, $0E
            jp os16
; his Param $FF: gone; else B = his flags
sf_par:     ld a, $08
            call og16
            ld a, l
            or $0D
            ld l, a
            ld a, [hl]
            inc a
            jp z, s4_kill
            ld a, l
            and $80
            or $14
            ld l, a
            ld b, [hl]
            ret
; its flags A; its place: his, X + DE
sf_at:      push de
            ld e, a
            ld a, $14
            call os8
            ld a, $08
            call og16
            ld a, l
            or $12
            ld l, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            inc hl
            inc hl
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, $16
            call os16
            pop hl
            add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            jp os16
; the sparks over him beaten (Boss4_Fx2Load / Fx2Main)
sg_init:    ld hl, S4_FX2
            call sf_set
            ld hl, sg_main
            call s4_prg
sg_main:    call sf_par
            ld a, b
            ld de, 0
            call sf_at
            jp o_anim

; ---- the charged dash (Boss4_Charge .. ChargeEnd): curled up 7 steps, spun up for 45, 6 px a step to the arena's
; end, spun down, turned round
s4_chrg:    ld hl, s4_chsnd
s4_curl:    call s4_prg                     ; (the jumps' start too)
            ld hl, S4_CHARGE
            call s4_scr
            call s4_stop
            ld e, 7
            call s4_tim
            ldh a, [oz]                     ; (and on into the state)
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
s4_chsnd:   call s4_tdn
            jp nz, s4_hits
            ld hl, s4_chup
            call s4_spin
s4_chup:    call s4_spup
            jp nz, s4_hits
            ld hl, s4_chdsh
            call s4_prg
s4_chdsh:   call obj_addspd
            ld de, $10
            call s4_edge
            jp nc, s4_hits
            ld hl, s4_chdn
            call s4_spdn0
s4_chdn:    call s4_spdn
            jp nz, s4_hits
            ld hl, s4_chend
            call s4_prg
s4_chend:   call s4_tdn
            jp nz, s4_hits
s4_mend:    ld hl, s4_pause                 ; the move over: Boss4_Pause next step
            call s4_prg
            jp s4_hits
; the spin's sound, slow; 45 steps; then the state HL
s4_spin:    call s4_prg
            ld hl, $C2
            call snd_play
            ld de, $10
            ld a, $24
            call os16
            ld e, 45
            jp s4_tim
; a step faster ($100 - 4 x the steps left) -> Z at the end: full speed, 6 px a step forward
s4_spup:    ld a, $3D
            call og8
            call s4_ansp
            call s4_tdn
            ret nz
            ld de, $100
            ld a, $24
            call os16
            ld de, -$600
            call s4_spx
            xor a
            ret
; the animation's speed <- $100 - 4 x A
s4_ansp:    ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, 0
            sub l
            ld e, a
            ld a, 1
            sbc h
            ld d, a
            ld a, $24
            jp os16
; the spin down: stopped, 45 steps, the state HL; a step of it -> Z at the end: turned round, 5 steps
s4_spdn0:   call s4_prg
            ld de, 0
            ld a, $1A
            call os16
            ld e, 45
            jp s4_tim
s4_spdn:    ld a, $3D
            call og8
            ld b, a
            ld a, 45
            sub b
            call s4_ansp
            call s4_tdn
            ret nz
            ld hl, S4_TURN
            call s4_scr
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld e, 5
            call s4_tim
            xor a
            ret

; ---- the dash (Boss4_DashPrep .. DashEnd): his flames 15 steps, 6 px a step until 88 px from the arena's end, braking
; with a turn, then the same back
s4_dash:    call s4_dprep
            ld hl, s4_dgo
            call s4_prg
s4_dgo:     ld bc, s4_drun
s4_dgo0:    call s4_dwait
s4_drun:    ld bc, s4_drun2
s4_drun0:   call s4_dstep
s4_drun2:   ld bc, s4_dbrk
s4_drn20:   call s4_dnear
s4_dbrk:    ld bc, s4_dstp
s4_dbrk0:   call s4_dbrake
s4_dstp:    call s4_dslow
            jp nz, s4_hits
            xor a                           ; (Angle 0)
            call s4_fxnew
            ld e, 15
            call s4_tim
            ld hl, s4_dgo2
            call s4_prg
; the dash back (Boss4_DashGo2 .. DashStop2)
s4_dgo2:    ld bc, s4_drn2
            call s4_dwait
s4_drn2:    ld bc, s4_drn22
            call s4_dstep
s4_drn22:   ld bc, s4_dbrk2
            call s4_dnear
s4_dbrk2:   ld bc, s4_dstp2
            call s4_dbrake
s4_dstp2:   call s4_dslow
            jp nz, s4_hits
; standing 3 steps, the move over (Boss4_DashEnd, Boss4_TurnEnd)
s4_d3:      ld hl, S4_STAND
            call s4_scr
            ld de, 0
            ld a, $1A
            call os16
            ld e, 3
            call s4_tim
            ld hl, s4_chend
            call s4_prg
            jp s4_chend
; the dash's start: his script, the flames, 15 steps
s4_dprep:   ld hl, S4_DASH
            call s4_scr
            xor a
            call s4_fxnew
            call s4_stop
            ld e, 15
            jp s4_tim
; (the four below: a state's step; not at its end: s4_hits and the step over; else the state BC set and back into it)
; the wait before a dash: then 6 px a step forward, its sound, 12 steps
s4_dwait:   ld de, -$600
s4_dwt:     push bc
            push de
            call s4_tdn
            pop de
            pop bc
            jr nz, s4_dno
            push bc
            call s4_spx
            ld hl, $A9
            call snd_play
            ld e, 12
            call s4_tim
            pop hl
            jp s4_prg
s4_dno:     pop hl                          ; (the caller's step over)
            jp s4_hits
; 12 steps on
s4_dstep:   push bc
            call obj_addspd
            call s4_tdn
            pop hl
            jr nz, s4_dno
            jp s4_prg
; on until 88 px from the arena's end: then braking, his script
s4_dnear:   push bc
            call obj_addspd
            ld de, $58
            call s4_edge
            pop hl
            jr nc, s4_dno
            call s4_prg
            ld hl, S4_BRAKE
            call s4_scr
            ld e, 0
            ld a, $0C
            jp os8
; braking (1/4 px a step) until his script says so (Signal): turned round, the flames gone
s4_dbrake:  push bc
            ld de, $40
            call s4_acc
            call obj_addspd
            ld a, $0C
            call og8
            pop hl
            and a
            jr z, s4_dno
            call s4_prg
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld e, $FF
            ld a, $0D
            jp os8
; X speed += DE forward
s4_acc:     call s4_fwd
            ld a, $1A
            jp s4_add
; braking the other way round -> Z: standing
s4_dslow:   ld de, -$40
s4_dsl:     call s4_acc
            call obj_addspd
            ld a, $1A
            call og16
            ld a, h
            or l
            ret

; ---- the dash with a skid (Boss4_TurnPrep .. TurnEnd): as the dash, braking backwards, then back without turning
s4_turn:    call s4_dprep
            ld hl, s4_tgo
            call s4_prg
s4_tgo:     ld bc, s4_trun
            call s4_dwait
s4_trun:    ld bc, s4_trun2
            call s4_dstep
s4_trun2:   ld bc, s4_tskd
            call s4_tnear
s4_tskd:    ld de, $40
            call s4_tslow
            jp nz, s4_hits
            ld hl, S4_SKID
            call s4_scr
            ld a, $80
            call s4_fxnew
            ld e, 15
            call s4_tim
            ld hl, s4_twt
            call s4_prg
s4_twt:     ld bc, s4_tdsh
            ld de, $600
            call s4_dwt
s4_tdsh:    ld bc, s4_tdsh2
            call s4_dstep
s4_tdsh2:   ld bc, s4_tstp
            call s4_tnear
s4_tstp:    ld de, -$40
            call s4_tslow
            jp nz, s4_hits
            jp s4_d3
; on until 88 px from the end, then 12 steps on the timer
s4_tnear:   push bc
            call obj_addspd
            ld de, $58
            call s4_edge
            pop hl
            jp nc, s4_dno
            call s4_prg
            ld e, 12
            jp s4_tim
; the flames gone at the timer's end (his Param $FF that step alone), X speed += DE forward -> Z: standing
s4_tslow:   push de
            call s4_tdn
            ld e, 0
            jr nz, .p
            dec e
.p:         ld a, $0D
            call os8
            pop de
            jr s4_dsl

; ---- the charged jump (Boss4_ChrgJump .. SJumpEnd; with +48 shots at its top): spun up, 5 steps on, a leap, on to the
; arena's end, spun down
s4_sj:      ld hl, s4_sjsnd
            jp s4_curl
s4_sjsnd:   call s4_tdn
            jp nz, s4_hits
            ld hl, s4_sjup
            call s4_spin
s4_sjup:    call s4_spup
            jp nz, s4_hits
            ld e, 5
            call s4_tim
            ld hl, s4_sjdsh
            call s4_prg
s4_sjdsh:   call obj_addspd
            call s4_tdn
            jp nz, s4_hits
            call s4_leap
            ld hl, s4_sjair
            call s4_prg
s4_sjair:   call s4_grav
            ld a, $48
            call og8
            and a
            jr z, .n
            ld a, $1C
            call og16
            ld a, h
            or l
            call z, s4_ring
.n:         call s4_land
            jp c, s4_hits
            ld de, -$600
            call s4_spx
            ld de, 0
            ld a, $1C
            call os16
            ld hl, s4_chdsh                 ; (Boss4_SJumpDsh2 .. SJumpEnd: as the charged dash's)
            call s4_prg
            jp s4_chdsh
; the leap: X $240 forward, Y $880
s4_leap:    ld de, -$240
            call s4_spx
            ld de, $880
            ld a, $1C
            jp os16
; in the air: its speeds, falling
s4_grav:    call obj_addspd
            ld de, -$80
            ld a, $1C
            jp s4_add
; -> carry: above the floor; else set on it
s4_land:    ld a, $40
            call og16
            push hl
            ld a, $16
            call og16
            ld d, h
            ld e, l
            pop hl                          ; HL = the floor, DE = Y
            call cps
            ret c
            ld d, h
            ld e, l
            ld a, $16
            call os16
            and a
            ret

; ---- the jump (Boss4_Jump .. JumpEnd): a leap, spinning on the spot, then the charged dash's way
s4_jump:    ld hl, s4_jup
            jp s4_curl
s4_jup:     call s4_tdn
            jp nz, s4_hits
            call s4_leap
            ld hl, $C2
            call snd_play
            ld hl, s4_jair
            call s4_prg
s4_jair:    call s4_grav
            call s4_land
            jp c, s4_hits
            call s4_stop
            ld e, 45
            call s4_tim
            ld hl, s4_jdsh
            call s4_prg
s4_jdsh:    call s4_tdn
            jp nz, s4_hits
            ld de, -$600
            call s4_spx
            ld hl, s4_chdsh
            call s4_prg
            jp s4_chdsh

; ---- beaten (Boss4_Defeated): the act cleared (DoActClear: the time stopped, no power-ups; the camera's limits stay
; here), 120 steps invulnerable, 1000 points, the music stopped, explosions for 75 steps
s4_beat:    ld a, $38
            call ozf
            res 1, [hl]
            set 3, [hl]
            ld a, 2
            ld [lvl_state], a
            ld a, [P_INV + 1]               ; SetInvulTimeMin 120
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
            ld e, $FF
            ld a, $0D
            call os8
            ld e, 0
            ld a, $29
            call os8
            ld hl, S4_BEATEN
            call s4_scr
            xor a
            call pal_rem
            ld hl, $132
            xor a
            call o_pal
            call s4_stop
            ld e, 75
            call s4_tim
            ld hl, s4_burst
            call s4_prg
s4_burst:   call s4_pull
            call s4_tdn
            jr z, .end
            ld a, $3D
            call og8
            and 3
            jr nz, .e
            ld hl, bo_expl                  ; an explosion at his place, 16 px up
            ld a, BOSSB
            call obj_newa
            jr c, .e
            ld bc, 16
            ld a, 4
            call s4_put
.e:         ld a, $29                       ; his script asks for the sparks (CollPlane 1)
            call og8
            dec a
            jp nz, s4_ban
            ld e, 0
            ld a, $29
            call os8
            ld a, $0D
            call os8
            ld hl, sg_init
            call o_newa
            jp s4_ban
.end:       ld e, 90
            call s4_tim
            ld hl, s4_wclr
            call s4_prg
; Boss4_ActClear: 90 steps, then StartActClear (the results: Param 3), the pose 30 steps on
s4_wclr:    call s4_pull
            ld a, $3D
            call og8
            cp 20
            jr nz, .p
            ld hl, rs_prep                  ; (the results' copies made ahead)
            ld a, CARDB
            call far_call
.p:         call s4_tdn
            jr nz, s4_ban
            xor a
            ld [bgm_lock], a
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
.n:         ld e, 30
            call s4_tim
            ld e, 0
            ld a, $0C
            call os8
            ld hl, s4_pose
            call s4_prg
; Boss4_ClearPose: the pose after 30 steps; the results told: the HUD off: the card's words go (TCardOut_Load: res.s rs_idle)
s4_pose:    call s4_tdn
            jr nz, .n
            ld a, 3
            ld [lvl_state], a
.n:         ld a, $0C
            call og8
            and a
            jr z, s4_ban
            ld a, 1
            ld [hud_gone], a
            ld e, 0
            ld a, $0C
            call os8
            ld hl, s4_wtal
            call s4_prg
; Boss4_WaitTally: the words gone: the player stands and waits (Plr_ScnHold: as Plr_KnuxHold,
; whose signal does not come), he gets up
s4_wtal:    ld a, $0C
            call og8
            and a
            jr z, s4_ban
            ld a, low(p_kxhold)
            ld [P_STATE], a
            ld a, high(p_kxhold)
            ld [P_STATE + 1], a
            ld hl, S4_GETUP
            call s4_scr
            ld e, 30
            call s4_tim
            ld hl, s4_flee
            call s4_prg
            jr s4_flee
; his script; the hit's flag off at its time's end
s4_ban:     ld a, $38
            call og8
            bit 2, a
            jr z, .a
            ld a, $3C
            call s4_dec
            jr nz, .a
            ld a, $38
            call ozf
            res 2, [hl]
.a:         jp o_anim
; Boss4_Flee: 30 steps, the escape's sound, off to the right at 6 px a step: at once, or first to the left, braking
s4_flee:    call s4_tdn
            jr nz, s4_ban
            ld hl, $A7
            call snd_play
            ld a, $12
            call og16
            push hl
            ld a, $3E
            call og16
            pop de                          ; (X <= his first X)
            call cps
            jr nc, s4_frgt
            ld a, $14
            call ozf
            res 7, [hl]
            ld de, -$500
            ld a, $1A
            call os16
            ld e, 14
            call s4_tim
            ld hl, s4_frun
            call s4_prg
s4_frun:    call obj_addspd
            call s4_tdn
            jr nz, s4_ban
            ld hl, S4_BRAKE
            call s4_scr
            ld e, 0
            ld a, $0C
            call os8
            ld hl, s4_fbrk
            call s4_prg
s4_fbrk:    call s4_fslw
            ld a, $0C
            call og8
            and a
            jr z, s4_ban
            ld hl, S4_GETUP
            call s4_scr
            ld a, $14
            call ozf
            set 7, [hl]
            ld hl, s4_ftrn
            call s4_prg
s4_ftrn:    call s4_fslw
            ld a, $1B
            call og8
            and a
            jr nz, s4_ban
s4_frgt:    ld a, $14
            call ozf
            set 7, [hl]
            ld de, $600
            ld a, $1A
            call os16
            ld hl, s4_fout
            call s4_prg
s4_fslw:    call obj_addspd
            ld de, $40
            ld a, $1A
            jp s4_add
; Boss4_FleeOut: 24 px past the screen: the burst there, the big shake, $8A
s4_fout:    call obj_addspd
            ld de, -$18
            call s4_edge
            jr nc, s4_ban
            ld hl, bo_kids
            ld a, BOSSB
            call far_call
            ld hl, sb_init
            call o_newa
            jr c, .n
            ld bc, 16
            xor a
            call s4_put
.n:         ld hl, S4_SHAKE
            ld b, $3A
            ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, b
            ld [bo_shp + 2], a
            ld hl, $8A
            call snd_play
            ld e, 90
            call s4_tim
            ld hl, s4_wend
            call s4_prg
; Boss4_EndWait: 90 steps, then the camera free (sub_39D0B9), one way right; the player runs off
s4_wend:    call s4_shk
            call s4_tdn
            ret nz
            ld hl, P_SF
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld hl, lim_en
            res 0, [hl]
            res 1, [hl]
            ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ld a, 1
            ld [ow_x], a
            ld a, 1
            ld [b6714], a
            ld hl, P_SF
            res 7, [hl]
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            call s4_run
            ld a, low(p_ssrun)
            ld [P_STATE], a
            ld a, high(p_ssrun)
            ld [P_STATE + 1], a
            ld e, 120
            call s4_tim
            ld hl, s4_end
            call s4_prg
; Boss4_End: 120 steps, then the act's end (EndActClear)
s4_end:     call s4_shk
            ld a, $3D                       ; (the step the state starts in: its speed set already)
            call og8
            cp 120
            call nz, s4_run
            call s4_tdn
            ret nz
            xor a
            ld [bgm_lock], a
            ld a, 4
            ld [lvl_state], a
            ld hl, bo_kids
            ld a, BOSSB
            call far_call
            jp obj_kill
; the player's speed for the next step (Plr_ScnRunRight: 1/8 px a step faster each step)
s4_run:     ld hl, P_GSP
            ld a, [hl]
            add a, $20
            ld [hl+], a
            ld [P_XSP], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            ld [P_XSP + 1], a
            ret
s4_shk:     ld hl, bo_shtick
            ld a, BOSSB
            jp far_call
; the camera beaten: a pixel a step to the arena's right end, where the results' words are drawn for (results.py)
s4_pull:    ld hl, lim_x0
            ld a, [lim_x1]
            cp [hl]
            ret z
            inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret
; the new object DE at this one's place, Y + BC; its Param A
s4_put:     ld h, d
            ld l, e
            push af
            ld a, l
            or $0D
            ld l, a
            pop af
            ld [hl], a
            push hl
            push bc
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call og16
            pop bc
            add hl, bc
            ld b, h
            ld c, l
            pop hl
            ld a, l
            and $80
            or $12
            ld l, a
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            inc hl
            inc hl
            ld [hl], c
            inc hl
            ld [hl], b
            ret

; ---- the panel he comes out of (Boss4_PanelInit .. PanelBrk): palette $131, 24 px under him; after 30 steps up a
; pixel a step for 24, 15 steps, eight explosions 5 steps apart, 20 steps, then broken into five pieces
sp_init:    ld hl, $131
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, $10C8
            ld a, $0E
            call os16
            call s4_ppos
            ld de, -$18
            ld a, $16
            call s4_add
            ld hl, S4_PANEL
            ld b, $3E
            call o_script
            ld de, 0
            ld a, $1A
            call os16
            ld de, $100
            ld a, $1C
            call os16
            ld e, 30
            ld a, $38
            call os8
            ld hl, sp_wait
            call s4_prg
sp_wait:    ld a, $38
            call s4_dec
            ret nz
            ld hl, $C1
            call snd_play
            ld e, 24
            ld a, $38
            call os8
            ld hl, sp_rise
            call s4_prg
sp_rise:    call obj_addspd
            call o_anim
            ld a, $38
            call s4_dec
            ret nz
            ld e, 15
            ld a, $38
            call os8
            ld hl, sp_hold
            jp s4_prg
sp_hold:    call o_anim
            ld a, $38
            call s4_dec
            ret nz
            ld bc, $0508
            call sx_new
            ld e, 20
            ld a, $38
            call os8
            ld hl, sp_done
            jp s4_prg
sp_done:    call o_anim
            ld a, $38
            call s4_dec
            ret nz
            ld e, 5
            ld a, $38
            call os8
            ld a, $08
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 1
            ld hl, sp_brk
            call s4_prg
sp_brk:     ld hl, $131
            call sd_new
            jr nc, .k
            ld d, 0
.k:         push de
            ld a, $38
            call s4_dec
            ld a, [hl]
            add a, a
            ld hl, S4_BRKSP                 ; PanelBreakSpd
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, [hl+]
            ld c, a
            ld b, [hl]
            pop de
            ld a, d
            and a
            jr z, .n
            ld a, e
            or $1A
            ld e, a
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
.n:         ld a, $38
            call og8
            and a
            ret nz
            jp s4_kill
; its place <- its maker's
s4_ppos:    ld a, $08
            call og16
            ld a, l
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            ld a, [hl+]
            ld b, [hl]
            ld c, a
            ld a, $12
            call os16
            ld d, b
            ld e, c
            ld a, $16
            jp os16
; Boss4_FleeBurst / FleeDbr: eight explosions 3 steps apart, eight pieces ($C3) thrown left at random speeds, one a step
sb_init:    ld bc, $0308
            call sx_new
            ld e, 8
            ld a, $10
            call os8
            ld hl, sb_dbr
            call s4_prg
sb_dbr:     ld hl, $C3
            call sd_new
            push de
            push af
            call rng_next                   ; -((R & $7FF) + $200)
            ld a, h
            and 7
            add a, 2
            ld h, a
            xor a
            sub l
            ld c, a
            sbc a, a
            sub h
            ld b, a
            pop af
            pop de
            jr c, .n
            ld a, e
            or $1A
            ld e, a
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
.n:         ld a, $10
            call s4_dec
            ret nz
            jp s4_kill
; explosions at its maker's place (Boss4_ExplInit / ExplSpawn): C of them, B steps apart
sx_new:     push bc
            ld hl, sx_init
            call o_newa
            pop bc
            ret c
            ld a, e
            or $38
            ld e, a
            ld a, b
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            ret
sx_init:    call s4_ppos
            ld a, $38
            call og8
            ld e, a
            ld a, $10
            call os8
            ld hl, sx_main
            call s4_prg
sx_main:    ld a, $10
            call s4_dec
            ret nz
            ld hl, bo_expl
            ld a, BOSSB
            call obj_newa
            jr c, .n
            ld a, $3A                       ; (the first silent, then a sound now and then)
            call og8
            ld bc, 0
            call s4_put
.n:         ld e, 4
            ld a, $3A
            call os8
            ld a, $38
            call og8
            ld e, a
            ld a, $10
            call os8
            ld a, $39
            call s4_dec
            ret nz
            jp s4_kill
; ---- a piece of debris (Boss4_DebrisLd / Debris) of palette HL -> DE (carry: none)
sd_new:     push hl
            ld hl, sd_init
            call o_newa
            pop bc
            ret c
            push de
            ld a, e
            or $18
            ld e, a
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            pop de
            and a
            ret
sd_init:    ld a, $18
            call og16
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, $10C8
            ld a, $0E
            call os16
            call rng_next                   ; SetDebrisShape
            ld a, l
            and 7
            ld hl, S4_DBSH
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld e, [hl]
            ld a, $3D
            call os8
            ld hl, S4_DEBRIS
            ld b, $3E
            call o_script
            call s4_ppos
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3A
            call os16
            call rng_next                   ; up: (R & $7FF) + $600; the bounce $100 less
            ld a, h
            and 7
            add a, 6
            ld d, a
            ld e, l
            ld a, $1C
            call os16
            dec d
            ld a, $38
            call os16
            ld e, 1
            ld a, $10
            call os8
            ld e, 0
            ld a, $3C
            call os8
            ld hl, sd_main
            call s4_prg
sd_main:    ld de, -$80                     ; Boss4_DbrPhys: falling, slowing across by 8 a step
            ld a, $1C
            call s4_add
            ld a, $1A
            call og16
            ld de, -8
            bit 7, h
            jr z, .p
            ld de, 8
.p:         add hl, de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            call obj_addspd
            ld a, $3A
            call og16
            push hl
            ld a, $16
            call og16
            ld d, h
            ld e, l
            pop hl                          ; (its first height < Y: in the air)
            call cps
            jr c, .air
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $38
            call og16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $10
            call ozf
            ld a, [hl]
            dec a
            jr nz, .air
            ld [hl], a
            ld e, 20
            ld a, $3C
            call os8
.air:       ld a, $10
            call og8
            dec a
            jp z, o_anim
            ld a, $3C
            call s4_dec
            jp z, s4_kill
            ld a, [hl]
            rra
            ret nc
            jp o_anim
S4_MOVES:   incbin_bytes S4_MVT             ; Boss4_Moves1, PanelBreakSpd, DebrisShapes
S4_BRKSP:   incbin_bytes S4_BRT
S4_DBSH:    incbin_bytes S4_DBT
silver_end:
