; the objects' scratch (within one object's run): WRAM 4 (mapped while objects run), the boss scratch BO_T
; (boss.s $DFF2: only the boss objects use it, within their own runs); the fixed work RAM has no room left
LR_C       = $50                            ; (the slot's bytes +50..+66: before 8, after 8, sprite known, +14, sprite 2, dx, dy, flags)
lr_ct      = $DFF0                          ; (WRAM 4, only these)
lr_cp      = $DFF1
cc_fv      = $DFF2
cc_tv      = $DFF3
cc_pv      = $DFF4
cc_xv      = $DFF6
cc_yv      = $DFF8

section bank OBJ2B, $4000
; ---- Cosmic Casino's objects (zone_cosmic_casino.c; the listing's Obj31-Obj36, Obj4A-Obj4E): our own code
; from what the original's does, in a bank of their own (the objects' bank 8 is full). Their tables are the
; owner's ROM's, copied here at build time (build.py cc_tabs).
cc_o32:     incbin_bytes CC_O32         ; ($4000: off_3DE46D's four lists' offsets, then the lists
                                        ;   (byte_3DE47D ..), then o31_BumpAngles (8))
cc_o33:     incbin_bytes CC_O33         ; (word_3DE62C's corners (6 x (x, y) words), stru_3DE644 (7 x (limit,
                                        ;   offset into the lists)), the lists (byte_3DE660 ..), word_3DE68A)

O33COR     = cc_o33
O33STR     = cc_o33 + 24
O33LST     = cc_o33 + 38
O33SPD     = cc_o33 + 38 + 42

; ---- Obj35: the pinball flipper (Obj35_Load, Obj35_Main). +3E a one-second count. Its attack box on the
; player: the player is thrown curled up to the side it came from (Obj35_LaunchPlr), with the flipper's sound
; and its flip (AniScr_3DED7A); its body box solid from above
FLIPANI    = $3DED7A
ngp_3DECDC: ld e, $3C
            ld a, $3E
            call os8
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg             ; (and on into it, as the original)
.run:       ld a, $3E
            call ozf
            dec [hl]
            jr nz, .k
            ld [hl], $3C
.k:         call obj_offkill
            ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .d
            call o_atkplr
            jr nc, .d
            ld a, $12                       ; GetSavedPlrPos's X - the flipper's (the sign of the 16 bits)
            call og16
            ld a, [sv_px]
            sub l
            ld a, [sv_px + 1]
            sbc h
            and $80
            ld b, a
            ld a, $14
            call ozf
            ld a, b
            and a
            jr nz, .l
            set 7, [hl]                     ; (the player to its right: thrown right)
            jr .go
.l:         res 7, [hl]
            ld a, 1
.go:        call cc_launch
            ld hl, $9E                      ; (CC Pinball Flipper)
            call snd_play
            ld hl, FLIPANI & $FFFF
            ld b, FLIPANI >> 16
            call o_script
.d:         call o_anim
            ld a, 1
            jp pb_add

; Obj35_LaunchPlr: unless dying, the player curled up and thrown off the ground at 15 px a step, left when A
cc_launch:  ld c, a
            ld a, [death]
            and a
            ret nz
            push bc
            ld hl, hb_roll
            ld a, 1
            call far_call
            pop bc
            ld hl, P_SF
            res 7, [hl]
            ld de, $F00
            ld a, c
            and a
            jr z, .r
            set 7, [hl]
            ld de, -$F00
.r:         ld a, e
            ld [P_XSP], a
            ld a, d
            ld [P_XSP + 1], a
            ld a, low(p_leave)
            ld [P_STATE], a
            ld a, high(p_leave)
            ld [P_STATE + 1], a
            ret

; ---- Obj34: the round bumper (Obj34_Load .. Obj34_Hit). Touched: the player thrown from it at 8 px a step
; along the angle from the bumper to the player's middle of this step and the last, give or take 2 (GetRandom),
; the bumper's sound; 10 steps of its lit picture (AniScr_3DECC0), the body box back after 2
O34BOX     = $3DECD6
O34ANI     = $3DECC0
ngp_3DEBE8: ld e, $18
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            ld hl, $183
            xor a
            call o_pal
            ld hl, O34BOX & $FFFF
            ld b, O34BOX >> 16
            ld a, $2E
            call cc_set3
            ld hl, .wait
            ld a, OBJ2B
            call obj_setprg
.wait:      ld bc, $0C0C
            call cc_vis
            jp c, obj_offkill
            call o_touch
            jp nc, obj_offkill
            ld hl, P_X                      ; (GetPlayerPos + GetSavedPlrPos) / 2 (16 bits), less the bumper's
            ld de, sv_px
            ld a, $12
            call cc_mid
            push hl
            ld hl, P_Y
            ld de, sv_py
            ld a, $16
            call cc_mid
            ld d, h
            ld e, l
            pop hl
            call o_atan
            ld b, a
            push bc
            call rng_next                   ; GetRandom(5) - 2: (AdvanceRNG x 5) >> 16
            ld b, h
            ld c, l
            ld e, 0
            add hl, hl
            rl e
            add hl, hl
            rl e
            add hl, bc
            ld a, e
            adc a, $FE
            pop bc
            add a, b
            ld de, $800
            call o_sine
            call cc_setspd2
            ld hl, O34ANI & $FFFF
            ld b, O34ANI >> 16
            call o_script
            ld e, 10
            ld a, $3E
            call os8
            ld e, 2
            ld a, $3F
            call os8
            ld hl, $94                      ; (Bumper)
            call snd_play
            ld hl, .hit
            ld a, OBJ2B
            call obj_setprg             ; (and on into it, as the original)
.hit:       call o_anim
            ld a, $3F
            call ozf
            ld a, [hl]
            and a
            jr z, .t
            dec [hl]
            jr nz, .t
            ld hl, O34BOX & $FFFF
            ld b, O34BOX >> 16
            ld a, $2E
            call cc_set3
.t:         ld a, $3E
            call ozf
            dec [hl]
            jp nz, obj_offkill
            ld hl, .wait
            ld a, OBJ2B
            call obj_setprg
            jp obj_offkill
; ([HL] + [DE]) / 2 (16 bits, the carry lost, as the original's) - the object's word at A -> HL
cc_mid:     push af
            ld a, [de]
            add a, [hl]
            ld c, a
            inc de
            inc hl
            ld a, [de]
            adc a, [hl]
            srl a
            ld b, a
            rr c
            pop af
            push bc
            call og16
            pop bc
            ld a, c
            sub l
            ld l, a
            ld a, b
            sbc h
            ld h, a
            ret

; ---- Obj32: the triangle bumper (Obj32_Load, Obj32_Main; entry +6 -> +3E: bit 0 flipped both ways, bit 1
; upright). Touched (its body box) or hit (its attack box), the player bounces off the face it moves into:
; within a face's range of its movement's angle (off_3DE46D's lists), the face's angle by the side it is on
; (o31_BumpAngles); straight into it, the face square to that side. CalcBumpSpd at $C00 with a $400 push
O32A1      = $3DE493
O32B1      = $3DE499
O32A2      = $3DE49F
O32B2      = $3DE4A5
ngp_3DE2E0: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3E
            call os8
            ld a, e
            ld c, $10
            bit 0, a
            jr z, .f
            ld c, $D0
.f:         ld e, c
            ld a, $14
            call os8
            ld hl, O32A1 & $FFFF
            ld de, O32B1 & $FFFF
            ld a, [t_ent + 6]
            bit 1, a
            jr z, .b
            ld hl, O32A2 & $FFFF
            ld de, O32B2 & $FFFF
.b:         push de
            ld b, O32A1 >> 16
            ld a, $2E
            call cc_set3
            pop hl
            ld b, O32A1 >> 16
            ld a, $32
            call cc_set3
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       ld bc, $2020
            call cc_vis
            jp c, obj_offkill
            call o_touch
            jr c, .t
            call o_atkplr
            jr c, .a
            jp obj_offkill
.t:         call cc_pang
            call .s3f
            ld a, $3E
            call og8
            bit 1, a
            jr z, .t0
            ld a, e
            and $7F
            cp $40
            jr nz, .ck
            jr .face
.t0:        ld a, e
            and $7F
            jr z, .face
.a:         call cc_pang
            call .s3f
.ck:        ld a, $3F
            call og8
            and a
            jr nz, .rng
            ld a, $3E
            call og8
            cp 3
            jr nz, .rng
            ld a, $80
            call .s3f
            jr .side
.rng:       ld a, $3E                       ; the face whose range holds the movement's angle (lo <= A < hi)
            call og8
            ld hl, cc_o32
            add a, l
            ld l, a
            ld a, [hl]
            add a, low(cc_o32 + 4)
            ld l, a
            ld a, high(cc_o32 + 4)
            adc a, 0
            ld h, a
            ld a, $3F
            push hl
            call og8
            pop hl
            ld d, a
            ld b, [hl]
            inc hl
.rl:        ld a, d
            ld c, 0
            cp [hl]
            jr c, .r1
            inc c
.r1:        inc hl
            cp [hl]
            jr nc, .r2
            inc c
.r2:        inc hl
            ld a, c
            cp 2
            jr z, .side
            dec b
            jr nz, .rl
            jp obj_offkill
.side:      call cc_side                    ; the side's face (o31_BumpAngles)
            ld e, a
            ld a, $3E
            call og8
            add a, a
            add a, e
            add a, low(cc_o32 + 4 + 14)
            ld l, a
            ld a, high(cc_o32 + 4 + 14)
            adc a, 0
            ld h, a
            ld a, [hl]
            jr .bump
.face:      call cc_side                    ; straight in: the face square to the player's side
            ld b, a
            ld a, $3E
            call og8
            bit 1, a
            ld a, b
            jr nz, .fy
            rrca                            ; (X: 0 to the right, $80 to the left)
            and $80
            jr .bump
.fy:        rrca                            ; (Y: $40 below, $C0 above)
            and $80
            add a, $40
.bump:      ld b, a
            ld a, $3F
            call og8
            ld c, a
            ld a, b
            ld de, $C00
            ld hl, $400
            call cc_bump
            jp nc, obj_offkill
            call cc_setspd
            ld hl, $9D                      ; (CC Triangle Bumper)
            call snd_play
            jp obj_offkill
.s3f:       ld e, a
            ld a, $3F
            jp os8
; 1 when the player (GetPlayerPos) is left of the object (above it, upright: +3E bit 1), else 0 (unsigned)
cc_side:    ld a, $3E
            call og8
            ld de, P_X
            ld b, $12
            bit 1, a
            jr z, .x
            ld de, P_Y
            ld b, $16
.x:         ld a, b
            call og16
            ld a, [de]
            sub l
            inc de
            ld a, [de]
            sbc h
            ld a, 0
            rla
            ret

; GetPlrSpdAngle: the angle of the player's speeds -> A
cc_pang:    ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld a, [P_YSP]
            ld e, a
            ld a, [P_YSP + 1]
            ld d, a
            jp o_atan

; CalcBumpSpd (sub_3DE42B): face angle A, the movement's C, the bounce's size DE, the push HL -> carry with
; HL, DE the speeds (X, Y), when the movement goes into the face (A - C + $40 >= $80): the movement mirrored
; in the face at half the size, plus the push out of it
cc_bump:    ld b, a
            sub c
            add a, $40
            cp $80
            ccf
            ret nc
            ld a, l
            ld [cc_pv], a
            ld a, h
            ld [cc_pv + 1], a
            ld a, b
            ld [cc_fv], a
            ld a, c
            add a, $80
            ld c, a
            ld a, b
            sub c
            add a, b                        ; 2 A - C - $80
            call o_sine
            sra h
            rr l
            sra d
            rr e
            ld a, l
            ld [cc_xv], a
            ld a, h
            ld [cc_xv + 1], a
            ld a, e
            ld [cc_yv], a
            ld a, d
            ld [cc_yv + 1], a
            ld a, [cc_pv]
            ld e, a
            ld a, [cc_pv + 1]
            ld d, a
            ld a, [cc_fv]
            call o_sine
            ld a, [cc_xv]
            add a, l
            ld l, a
            ld a, [cc_xv + 1]
            adc a, h
            ld h, a
            ld a, [cc_yv]
            add a, e
            ld e, a
            ld a, [cc_yv + 1]
            adc a, d
            ld d, a
            scf
            ret

; Obj32_SetPlrSpd: speeds HL (X), DE (Y): in the air the player's speeds; on the ground the ground speed their
; size (Y's unless 0), the player turned round unless its ground speed was negative
cc_setspd:  ld a, [P_FL]
            bit 1, a
            jr nz, cc_setspd2
            ld a, d
            or e
            jr z, .x
            ld h, d
            ld l, e
.x:         bit 7, h
            jr z, .p
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.p:         ld a, [P_GSP + 1]
            bit 7, a
            jr nz, .s
            ld a, [P_SF]
            xor $80
            ld [P_SF], a
.s:         ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ret
; SetPlrSpeed: HL X, DE Y
cc_setspd2: ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
            ret

; ---- Obj33: the square bumper (Obj33_Load .. Obj33_Wobble). Touched: the player bounces off its side or
; corner (stru_3DE644 by the angle from the bumper to the player's last position; a corner's own angle
; decides between a side and the corner), CalcBumpSpd at $A00 with an $800 push, its body box off for 3 steps
; and its picture shaken (word_3DE68A, halved and turned each step); the bumper's sound
O33BOX     = $3DE6B4
O33SPR     = $4AB2                 ; Spr_02F4_4AB2
ngp_3DE4AC: ld hl, O33BOX & $FFFF
            ld b, O33BOX >> 16
            ld a, $2E
            call cc_set3
            ld de, $F9C
            ld a, $0E
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld e, 0
            ld a, $43
            call os8
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       ld bc, $100C
            call cc_vis
            jp c, obj_offkill
            call o_touch
            call c, cc_o33b
            call o_scr
            ld a, $1C
            ld hl, o_sy
            call .wob
            ld a, $1A
            ld hl, o_sx
            call .wob
            ld a, $26
            call og8
            ld c, a
            ld de, O33SPR
            ld a, $10
            call o_putspr
            ld a, $43
            call ozf
            ld a, [hl]
            and a
            jp z, obj_offkill
            dec [hl]
            jp nz, obj_offkill
            ld hl, O33BOX & $FFFF
            ld b, O33BOX >> 16
            ld a, $2E
            call cc_set3
            jp obj_offkill
; the shake at the object's word A (sub_3DE61F: towards 0 by $80, its sign turned), its high byte x 2 added
; to the screen position at HL
.wob:       push hl
            push af
            call ozf
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            or d
            jr z, .w0
            ld bc, -$80
            bit 7, d
            jr z, .wp
            ld bc, $80
.wp:        ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
.w0:        pop af
            call os16
            pop hl
            ld a, d
            add a, a
            ld c, a
            sbc a, a
            ld b, a
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ret
; Obj33_Bounce
cc_o33b:    call cc_pang
            ld [cc_fv], a
            ld e, a
            ld a, $10
            call os8
            ld a, [sv_px]
            ld e, a
            ld a, [sv_px + 1]
            ld d, a
            ld a, $3E
            call os16
            ldh a, [sv_py]
            ld e, a
            ldh a, [sv_py + 1]
            ld d, a
            ld a, $40
            call os16
            ld a, $12                       ; the angle from the bumper to the player's last position
            call og16
            ld b, h
            ld c, l
            ld a, [sv_px]
            sub c
            ld l, a
            ld a, [sv_px + 1]
            sbc b
            ld h, a
            push hl
            ld a, $16
            call og16
            ld b, h
            ld c, l
            ldh a, [sv_py]
            sub c
            ld e, a
            ldh a, [sv_py + 1]
            sbc b
            ld d, a
            pop hl
            call o_atan
            ld hl, O33STR                   ; the first entry whose limit is at least the angle
.f:         cp [hl]
            jr c, .g
            jr z, .g
            inc hl
            inc hl
            jr .f
.g:         inc hl
            ld a, [hl]
            add a, low(O33LST)
            ld l, a
            ld a, high(O33LST)
            adc a, 0
            ld h, a
            ld a, [hl+]
            and a
            jr z, .face
            call .cor
            jr nc, .face
            inc hl
            inc hl
            call .cor
            jr nc, .face
            inc hl
            inc hl
.face:      ld a, [hl+]
            ld e, [hl]
            push af
            ld a, $42
            call os8
            ld a, [cc_fv]
            ld c, a
            pop af
            ld de, $A00
            ld hl, $800
            call cc_bump
            ret nc
            call cc_setspd2
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld e, 3
            ld a, $43
            call os8
            ld a, $42
            call og8
            add a, a
            add a, a
            add a, low(O33SPD)
            ld l, a
            ld a, high(O33SPD)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, $1A
            call os16
            pop hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $1C
            call os16
            ld hl, $94                      ; (Bumper)
            jp snd_play
; the corner [HL] (HL + 1 after): carry when its angle (Obj33_CornerAng) is below the movement's
.cor:       ld a, [hl+]
            push hl
            add a, a
            add a, a
            add a, low(O33COR)
            ld l, a
            ld a, high(O33COR)
            adc a, 0
            ld h, a
            call .ang
            pop hl
            ld b, a
            ld a, [cc_fv]
            ld c, a
            ld a, b
            cp c
            ret
; the angle from the player's last position (+3E, +40) to the corner at [HL] (x, y words) from the object
.ang:       ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            push de
            ld a, $12
            call og16
            add hl, bc
            ld a, $3E
            call .sub
            pop de
            push hl
            ld a, $16
            call og16
            add hl, de
            ld a, $40
            call .sub
            ld d, h
            ld e, l
            pop hl
            jp o_atan
.sub:       push hl
            call og16
            ld b, h
            ld c, l
            pop hl
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ret

; ---- Obj36: the rectangle bumper (Obj36_Load, Obj36_Flat / Slant / Slant2; entry +6: 0 flat, 1 slanted, 2
; slanted the other way). Five hits (+40); its attack box on the player: 100 points every step of the touch; a
; new touch (+42) the bumper's sound, its shake (AniScr_3DF162 / 3DF19E), the points' picture (InitPtsSprite,
; while +0C is clear) and the player thrown off: flat, up or down at half its Y speed turned, plus $600 (at most
; $800); slanted, both speeds so, $440 (at most $800), away from the slant's line. At one hit left the other
; palette ($182); after the fifth, gone
O36SLA     = $3DF186
O36SHF     = $3DF162
O36SHS     = $3DF19E
ngp_3DEDF4: ld e, 0
            ld a, $0C
            call os8
            ld a, $42
            call os8
            ld e, 5
            ld a, $40
            call os8
            call o_ent
            ld a, [t_ent + 6]
            and a
            jr z, .flat
            dec a
            jr z, .s
            ld a, $14
            call ozf
            set 7, [hl]
.s:         ld hl, O36SLA & $FFFF
            ld b, O36SLA >> 16
            call o_script
            ld hl, .slant
            ld a, OBJ2B
            jp obj_setprg
.flat:      ld hl, .fl
            ld a, OBJ2B
            call obj_setprg             ; (and on into it, as the original)
.fl:        call .hit
            jr nc, .draw
            ld hl, O36SHF & $FFFF
            ld b, O36SHF >> 16
            call o_script
            call .ppos
            ldh a, [sv_py]                    ; (GetSavedPlrPos's Y - the bumper's: above or below)
            sub l
            ldh a, [sv_py + 1]
            sbc h
            ld bc, $600
            bit 7, a
            jr z, .fdn
            ld bc, -$600
.fdn:       ld a, [P_YSP]
            ld e, a
            ld a, [P_YSP + 1]
            ld d, a
            call cc_bnc
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            call cc_setspd2
.draw:      jp o_anim
.slant:     ld e, 0                         ; (a slant: +0C cleared each step, as the original's)
            ld a, $0C
            call os8
            call o_ent
            ld a, [t_ent + 6]
            cp 2
            jr nz, .sl
            ld hl, .slant2
            ld a, OBJ2B
            jp obj_setprg
.sl:        call .hit
            jr nc, .draw
            ld hl, O36SHS & $FFFF
            ld b, O36SHS >> 16
            call o_script
            call cc_lin1                    ; beyond the slant's line or not
            ld bc, $440
            bit 7, a
            jr z, .s1
            ld bc, -$440
.s1:        push bc
            call cc_xbnc
            pop bc
            jr .sy
.slant2:    call .hit
            jr nc, .draw
            ld hl, O36SHS & $FFFF
            ld b, O36SHS >> 16
            call o_script
            call cc_lin2
            ld bc, $440
            bit 7, a
            jr z, .s2
            ld bc, -$440
.s2:        push bc
            xor a                           ; (X the other way)
            sub c
            ld c, a
            ld a, 0
            sbc b
            ld b, a
            call cc_xbnc
            pop bc
.sy:        ld a, [P_YSP]
            ld e, a
            ld a, [P_YSP + 1]
            ld d, a
            call cc_bnc
            jr .setxy
; the touch: carry for a new one (score, sound, points, palette, +40 counted), +42 kept
.hit:       call obj_offkill
            ld a, $40
            call og8
            and a
            jp z, obj_kill
            ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .no
            call o_atkplr
            jr nc, .no
            ld hl, 100
            call add_score
            ld a, $42
            call og8
            dec a
            ret z                           ; (still touching: no carry)
            ld a, $0C
            call ozf
            ld a, [hl]
            and a
            jr nz, .pd
            ld [hl], 1
            ld hl, cc_pts
            call o_newa
.pd:        ld e, 1
            ld a, $42
            call os8
            ld a, $40
            call ozf
            dec [hl]
            ld a, [hl]
            dec a
            jr nz, .snd
            xor a
            call pal_rem
            ld hl, $182
            xor a
            call o_pal
.snd:       ld hl, $9C                      ; (CC Rectangle Bumper)
            call snd_play
            scf
            ret
.no:        ld e, 0
            ld a, $42
            call os8
            and a
            ret
; the bumper's Y -> HL
.ppos:      ld a, $16
            jp og16
.setxy:     ld a, [cc_xv]
            ld l, a
            ld a, [cc_xv + 1]
            ld h, a
            call cc_setspd2
            jp o_anim
; the sign of GetSavedPlrPos's Y - (the object's X + Y - the player's X) (cc_lin1), or - (the player's X - the object's X + its Y) (cc_lin2)
cc_lin1:    ld a, $12
            call og16
            ld a, [sv_px]
            ld e, a
            ld a, [sv_px + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            jr cc_liny
cc_lin2:    ld a, $12
            call og16
            ld a, [sv_px]
            sub l
            ld l, a
            ld a, [sv_px + 1]
            sbc h
            ld h, a
cc_liny:    push hl
            ld a, $16
            call og16
            pop de
            add hl, de
            ldh a, [sv_py]
            sub l
            ldh a, [sv_py + 1]
            sbc h
            ret
; the X speed turned and halved plus BC, at most $800 either way -> cc_xv
cc_xbnc:    ld a, [P_XSP]
            ld e, a
            ld a, [P_XSP + 1]
            ld d, a
            call cc_bnc
            ld a, e
            ld [cc_xv], a
            ld a, d
            ld [cc_xv + 1], a
            ret
; -(DE >> 1) + BC (DE <- ), at most $800 the way of BC (the sign of the difference, as the original's)
cc_bnc:     sra d
            rr e
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, b
            ld d, a
            bit 7, b
            jr nz, .m
            ld a, e                         ; (up to $800: DE - $800 negative, else $800)
            sub low($800)
            ld a, d
            sbc high($800)
            bit 7, a
            ret nz
            ld de, $800
            ret
.m:         ld a, e                         ; (down to -$800)
            add a, low($800)
            ld a, d
            adc a, high($800)
            bit 7, a
            ret z
            ld de, -$800
            ret

; InitPtsSprite / ShowPtsSprite: "100" over its maker for 60 steps, rising a pixel a step for the first 10;
; then its maker's +0C cleared
PTSSPR     = $4AFC                 ; Spr_02F7_4AFC
cc_pts:     ld hl, 0
            xor a
            call o_pal
            ld e, 60
            ld a, $43
            call os8
            ld de, 0
            ld a, $3E
            call os16
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       ld a, $43
            call ozf
            dec [hl]
            jr nz, .s
            ld a, 8
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], 0
            jp obj_kill
.s:         ld a, [hl]
            cp 50
            jr c, .p
            ld a, $3E
            call ozf
            inc [hl]
            jr nz, .p
            inc hl
            inc [hl]
.p:         ldh a, [oz]                     ; (ConvertToScrPos at its maker's place)
            push af
            ldh a, [oz + 1]
            push af
            ld a, 8
            call og16
            ld a, l
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            call o_scr
            pop af
            ldh [oz + 1], a
            pop af
            ldh [oz], a
            ld a, $3E
            call og16
            ld de, 16
            add hl, de
            ld a, [o_sy]
            sub l
            ld [o_sy], a
            ld a, [o_sy + 1]
            sbc h
            ld [o_sy + 1], a
            ld a, $27
            call og8
            ld c, a
            ld de, PTSSPR
            ld a, $18
            jp o_putspr

; ---- Obj31: the elevator (Obj31_Load .. Obj31_Draw; entry +6: 0 down, else up; +7 the travel in 8 px).
; Blinks its first 8 steps (+42). The player standing on it within 6 px of its middle: its sound, the player's
; X held (LockPlayerX) and the ride at 4 px a step; at the end the X let go; once the player is off, 20 steps,
; then back (no box) and round again
O31BOX     = $3DE1AF
ngp_3DE056: ld e, 8
            ld a, $42
            call os8
            ld a, $16
            call ozf
            ld a, [hl]
            sub 8
            ld [hl+], a
            jr nc, .y
            dec [hl]
.y:         ld e, $10
            ld a, $14
            call os8
            ld de, $1FFF
            ld a, $0E
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $41
            call os8
            ld a, e
            and a
            ld de, $400
            jr z, .u
            ld de, -$400
.u:         ld a, $1C
            call os16
            ld de, 0
            ld a, $1A
            call os16
.rst:       call .dist
            ld hl, O31BOX & $FFFF
            ld b, O31BOX >> 16
            ld a, $2E
            call cc_set3
            ld hl, .wait
            ld a, OBJ2B
            call obj_setprg             ; (and on into it, as the original)
.wait:      call .draw
            call cc_on
            jr nc, .end
            ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            jr nc, .ab
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.ab:        ld a, h
            and a
            jr nz, .end
            ld a, l
            cp 6
            jr nc, .end
            ld hl, $90                      ; (CC Elevator)
            call snd_play
            ld a, [death]                   ; LockPlayerX
            and a
            jr nz, .lk
            ld a, $12
            call og16
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld hl, P_FL
            set 7, [hl]
.lk:        ld hl, .move
            jr .set
.move:      call .step
            jr nz, .end
            ld hl, P_FL                     ; UnlockPlayerX
            res 7, [hl]
            ld hl, .woff
            jr .set
.woff:      call .draw
            call cc_on
            jr c, .end
            ld e, 20
            ld a, $40
            call os8
            ld hl, .delay
            jr .set
.delay:     call .draw
            ld a, $40
            call ozf
            dec [hl]
            jr nz, .end
            call .neg
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            call .dist
            ld hl, .ret
            jr .set
.ret:       call .step
            jr nz, .end
            call .neg
            ld hl, .rst
.set:       ld a, OBJ2B
            call obj_setprg
.end:       ld a, 1
            call pb_add
            jp obj_offkill
; Obj31_Step: drawn, moved, 4 px less to go (Z: none)
.step:      call .draw
            call obj_addspd
            ld a, $3E
            call ozf
            ld a, [hl]
            sub 4
            ld [hl+], a
            ld c, a
            ld a, [hl]
            sbc 0
            ld [hl], a
            or c
            ret
; Obj31_SetDist: entry +7 x 8 -> +3E
.dist:      call o_ent
            ld a, [t_ent + 7]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld a, $3E
            jp os16
; its Y speed turned
.neg:       ld a, $1C
            call ozf
            xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc [hl]
            ld [hl], a
            ret
; Obj31_Draw: blinking while +42 counts down (shown when its bit 1 is set after the count)
.draw:      ld a, $42
            call ozf
            ld a, [hl]
            and a
            jp z, o_anim
            dec a
            ld [hl], a
            and 2
            ret z
            jp o_anim
; the player stands on this object (sub_39D09B: word_6748 = IZ) -> carry
cc_on:      ld a, [P_40]
            ld b, a
            ldh a, [oz]
            cp b
            jr nz, .n
            ld a, [P_40 + 1]
            ld b, a
            ldh a, [oz + 1]
            cp b
            jr nz, .n
            scf
            ret
.n:         and a
            ret

; ---- Obj4B (Obj4B_Load): touched, the player curled up (Plr_HBox_Roll) unless dying
O4BBOX     = $3CFD68
ngp_3CFD6E: ld hl, O4BBOX & $FFFF
            ld b, O4BBOX >> 16
            ld a, $2E
            call cc_set3
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       call obj_offkill
            call o_touch
            ret nc
            ld a, [death]
            and a
            ret nz
            ld hl, hb_roll
            ld a, 1
            jp far_call

; ---- Obj4D: the conveyor belt (Obj4D_Load, Obj4D_Main; entry +6 its speed (8.8), +8 its length: the box from
; CnvBelt_HBoxes). The player on the ground touching it moved by its speed; the player dying: gone
CNVBOX     = $3D0292
ngp_3D02A2: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $1A
            call os16
            ld a, [t_ent + 8]
            and a
            jr z, .z
            dec a
.z:         ld hl, CNVBOX & $FFFF
            ld b, CNVBOX >> 16
            call o_ptr4
            ld a, $2E
            call cc_set3
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       call obj_offkill
            ld a, [death]
            and a
            jp nz, obj_kill
            ld a, [P_FL]
            bit 1, a
            ret nz
            call o_touch
            ret nc
            ld a, $1A
            call og16
            ld a, h
            ld c, a
            add a, a
            sbc a, a
            ld b, a
            ld a, [P_XS]
            add a, l
            ld [P_XS], a
            ld a, [P_X]
            adc a, c
            ld [P_X], a
            ld a, [P_X + 1]
            adc a, b
            ld [P_X + 1], a
            ret

; ---- Obj4A: the charge spring (InitChargeSprng, Obj4A_Load .. Obj4A_HoldPlr; entry +6: 0 straight, else at an
; angle; +7 the least travel before it lets go). Touched: the player held curled up in it (Plr_ChrgSpGrab); A / B
; starts the charge (the revving sound each 8 steps, the pull +42 up to $1000, the spring drawn pulled back by it),
; let go: the spring shot along its angle ($80 + pull x $E8 / 256), slowing by $80 a step after 24, the player
; with it; past the least travel the player let go (Plr_LeaveGround); back at its place, held again. The player
; coming back into it moving up caught (unless on a path), the spring sent back the other way
O4ABOX     = $3CFDA8
ngp_3CFE21: call o_ent
            ld a, [t_ent + 7]
            ld e, a
            ld d, 0
            ld a, $18
            call os16
            ld hl, $3CFDAE & $FFFF          ; (straight: AniScr_3CFDAE / 3CFDB2, the player 0, 18 px off, $40)
            ld de, $3CFDB2 & $FFFF
            ld bc, $0012
            ld a, $40
            push af
            ld a, [t_ent + 6]
            and a
            jr z, .s
            pop af
            ld hl, $3CFDBE & $FFFF          ; (at an angle: AniScr_3CFDBE / 3CFDC2, 13, 13, $20)
            ld de, $3CFDC2 & $FFFF
            ld bc, $0D0D
            ld a, $20
            push af
.s:         pop af
            push de
            push hl
            push bc
            ld e, a
            ld a, $10
            call os8
            pop bc
            ld e, b
            ld d, 0
            ld a, $44
            call os16
            ld e, c
            ld a, $46
            call os16
            pop hl
            ld b, $3C
            ld a, $32
            call cc_set3
            pop hl
            ld b, $3C
            ld a, $3E
            call cc_set3
            ld hl, O4ABOX & $FFFF
            ld b, O4ABOX >> 16
            ld a, $2E
            call cc_set3
            ld e, $10
            ld a, $14
            call os8
            ld hl, $185
            xor a
            call o_pal
            ld de, 0
            ld a, $42
            call os16
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $48
            call os16
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $4A
            call os16
.still:     ld a, $32                       ; Obj4A_SetStill
            call .scr
            ld hl, .wait
            ld a, OBJ2B
            call obj_setprg
.wait:      call obj_offkill                ; Obj4A_WaitPlr
            call .draw
            ld a, [death]
            and a
            ret nz
            call o_touch
            ret nc
            ld hl, p_chgrab
            call .pst
            ld hl, .hold
            jr .set
.hold:      call .dhold                     ; Obj4A_Hold
            ret nz
            ld a, [jpress]
            and $30
            ret z
            ld a, $3E
            call .scr
            ld hl, .chg
            jr .set
.chg:       call .dhold                     ; Obj4A_Charge
            ret nz
            ld a, [g_timer]
            and 7
            jr nz, .c1
            ld hl, $A3                      ; (Spindash Revving)
            call snd_play
.c1:        ld a, $42
            call ozf
            ld a, [hl]
            add a, $80
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            cp $10                          ; (up to $1000)
            jr c, .c2
            ld [hl], $10
            dec hl
            ld [hl], 0
.c2:        ld a, [jhold]
            and $30
            ret nz
            ld a, $42                       ; pull x $E8 / 256 + $80
            call og16
            ld a, h
            ld b, l
            ld c, $E8
            call cc_mul                     ; (HL x C >> 8)
            ld de, $80
            add hl, de
            ld d, h
            ld e, l
            ld a, $10
            call og8
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            call os16
            ld hl, $A2                      ; (Spindash Release)
            call snd_play
            ld a, $32
            call .scr
            ld de, 0
            ld a, $42
            call os16
            ld e, $18
            ld a, $0D
            call os8
            ld hl, .launch
.set:       ld a, OBJ2B
            jp obj_setprg
.launch:    call .onpath                    ; Obj4A_Launch
            jr c, .catch0
            call .dhold
            ret nz
            ld a, $0D
            call ozf
            ld a, [hl]
            and a
            jr z, .l0
            dec [hl]
            jr nz, .l1
.l0:        call .slow
.l1:        call obj_addspd
            call .pspd
            ld a, $4A                       ; Y - its place: back (held again) at or above it
            call og16
            push hl
            ld a, $16
            call og16
            pop de
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            jr nz, .home
            or l
            jr z, .home
            push hl
            ld a, $18
            call og16
            pop de                          ; (DE = the travel, HL = the least: on below it)
            ld a, e
            sub l
            ld a, d
            sbc h
            bit 7, a
            ret nz
            call .pspd
            ld hl, p_leave
            call .pst
            ld hl, .catch0
            jr .set
.home:      ld a, $48
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $4A
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, .hold
            jr .set
.catch0:    ld hl, .catch                   ; Obj4A_SetCatch
            ld a, OBJ2B
            call obj_setprg
.catch:     call obj_offkill                ; Obj4A_Catch
            call .draw
            ld a, [P_YSP + 1]
            bit 7, a
            ret z
            call .onpath
            ret c
            call o_touch
            ret nc
            ld hl, p_chgrab
            call .pst
            ld a, $46                       ; at the player, less its offset (the fraction too)
            call og16
            ld a, [P_Y]
            sub l
            ld e, a
            ld a, [P_Y + 1]
            sbc h
            ld d, a
            ld a, $16
            call os16
            ld a, [P_YS]
            ld e, a
            ld a, $15
            call os8
            ld a, [P_YSP]                   ; its speed: the player's Y speed's size, the other way along its angle
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            bit 7, h
            jr z, .cp
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.cp:        ld d, h
            ld e, l
            ld a, $10
            call og8
            add a, $80
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            call os16
            call .slow
            call obj_addspd
            ld hl, .launch
            jr .set
; Obj4A_SlowDown: its speeds less $80 along its angle
.slow:      ld a, $10
            call og8
            ld de, $80
            call o_sine
            push de
            ld a, $1A
            call .sub
            pop hl
            ld a, $1C
.sub:       push hl
            call ozf
            pop de
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc d
            ld [hl], a
            ret
; SetPlrSpeed(+1A, +1C)
.pspd:      ld a, $1C
            call og16
            ld d, h
            ld e, l
            ld a, $1A
            call og16
            jp cc_setspd2
; the player's state <- HL
.pst:       ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ret
; the script at the object's 3 bytes A
.scr:       call ozf
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld h, d
            ld l, e
            jp o_script
; Obj4A_PlrOnPath: carry when the player is in PlrPathMovement or its run
.onpath:    ld a, [P_STATE]
            ld e, a
            ld a, [P_STATE + 1]
            ld d, a
            ld hl, p_path
            call .eq
            ret c
            ld hl, p_pathr
.eq:        ld a, l
            cp e
            jr nz, .ne
            ld a, h
            cp d
            jr nz, .ne
            scf
            ret
.ne:        and a
            ret
; Obj4A_Draw: drawn at its place plus the pull
.draw:      ld a, $12
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            call .pull
            push de
            ld a, $48
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $4A
            call og16
            pop de
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call o_anim
            pop de
            ld a, $16
            call os16
            pop de
            ld a, $12
            jp os16
; Obj4A_DrawHold: drawn, the player held at it (unless dying; NZ: dying)
.dhold:     call .draw
            ld a, [death]
            and a
            ret nz
            call .pull                      ; Obj4A_HoldPlr: the pull + its position + the player's offset
            push de
            ld a, $12
            call og16
            add hl, bc
            push hl
            ld a, $44
            call og16
            pop de
            add hl, de
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, $16
            call og16
            pop de
            add hl, de
            push hl
            ld a, $46
            call og16
            pop de
            add hl, de
            ld a, l
            ld [P_Y], a
            ld a, h
            ld [P_Y + 1], a
            xor a
            ret
; Obj4A_GetPull: BC (X), DE (Y) = -(the pull along its angle (x $C0 / 256 at $20) / 256)
.pull:      ld a, $42
            call og16
            ld a, $10
            push hl
            call og8
            pop hl
            cp $20
            jr nz, .p0
            push af
            ld a, h
            ld b, l
            ld c, $C0
            call cc_mul
            pop af
.p0:        ld d, h
            ld e, l
            call o_sine
            ld a, h                         ; (>> 8, arithmetic, then turned)
            ld c, a
            add a, a
            sbc a, a
            ld b, a
            xor a
            sub c
            ld c, a
            ld a, 0
            sbc b
            ld b, a
            ld a, d
            ld e, a
            add a, a
            sbc a, a
            ld d, a
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ret
; (A:B) x C >> 8 -> HL (unsigned, 16 x 8 bits)
cc_mul:     push af
            ld h, 0
            ld l, b
            ld e, c
            call cc_m8                      ; low byte x C
            ld l, h                         ; (its high byte)
            ld h, 0
            pop af
            push hl
            ld l, a
            ld h, 0
            call cc_m8                      ; high byte x C
            pop de
            add hl, de
            ret
; HL (a byte) x E -> HL
cc_m8:      ld d, 0
            ld b, 8
            ld a, l
            ld hl, 0
.l:         add hl, hl
            rla
            jr nc, .n
            add hl, de
.n:         dec b
            jr nz, .l
            ret

; ---- Obj4C: the flipper the player rides (Obj4C_SetAngle .. Obj4C_Flip; entry +6: 0 angle $94, else $EC and
; mirrored). The player touching it from the flipper's side is held on it curled up (Plr_FlipperGrab), set on its
; slope, and pushed along it each step (+3E, +40: $20 along its angle); A / B flips it (its sound and picture),
; the player thrown off by how far along it is; off its end (40 px) let go. From the other side the player
; bounces back (its speeds and ground speed turned, doubled when slow), not held again for 2 steps
O4CBOX     = $3D0095
O4CANI     = $3D0072
O4CFLP     = $3D0076
ngp_3D017C: ld hl, O4CBOX & $FFFF
            ld b, O4CBOX >> 16
            ld a, $2E
            call cc_set3
            ld e, 0
            ld a, $42
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld hl, $182
            xor a
            call o_pal
            call o_ent
            ld a, [t_ent + 6]
            and a
            ld a, $94
            jr z, .a
            ld a, $14
            call ozf
            set 7, [hl]
            ld a, $EC
.a:         ld e, a
            push af
            ld a, $10
            call os8
            pop af
            ld de, $20
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            pop de
            ld a, $40
            call os16
.reset:     ld hl, O4CANI & $FFFF
            ld b, O4CANI >> 16
            call o_script
            ld hl, .main
            ld a, OBJ2B
            call obj_setprg
.main:      call obj_offkill
            call o_anim
            call .chk
            ret nc
            ld hl, p_flgrab
            call .pst
            call .place
            ld hl, .hold
.set:       ld a, OBJ2B
            jp obj_setprg
.hold:      call o_anim
            ld a, [death]
            and a
            ret nz
            ld a, $3E
            call og16
            ld de, P_XSP
            call .add
            ld a, $40
            call og16
            ld de, P_YSP
            call .add
            call .dx
            ld a, h
            and a
            jr nz, .off
            ld a, l
            cp 40
            jr c, .on
.off:       ld hl, p_leave
            call .pst
            ld hl, .reset
            jr .set
.on:        ld a, [jpress]
            and $30
            ret z
            ld hl, p_leave
            call .pst
            call .dx
            ld a, l
            ld de, $F00
            call o_sine
            ld a, $10
            call og8                        ; (HL: the object's)
            ld h, d
            ld l, e
            cp $EC
            jr z, .e
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.e:         ld de, $F00
            call cc_setspd2
            ld hl, $9E                      ; (CC Pinball Flipper)
            call snd_play
            ld hl, O4CFLP & $FFFF
            ld b, O4CFLP >> 16
            call o_script
            ld hl, .flip
            jr .set
.flip:      call o_anim
            ret nc
            ld hl, .reset
            jr .set
; |the player's X - the flipper's| -> HL
.dx:        ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            bit 7, h
            ret z
            jp cc_neg
; [DE] += HL (a word)
.add:       ld a, [de]
            add a, l
            ld [de], a
            inc de
            ld a, [de]
            adc a, h
            ld [de], a
            ret
.pst:       ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ret
; Obj4C_ChkPlr: carry when the player is to be held; a bounce off its other side
.chk:       ld a, $42
            call ozf
            ld a, [hl]
            and a
            jr z, .c0
            dec [hl]
            jr z, .c0
            and a
            ret
.c0:        call o_touch
            ret nc
            ld a, $12                       ; the angle from it to the player's last position
            call og16
            ld a, [sv_px]
            sub l
            ld c, a
            ld a, [sv_px + 1]
            sbc h
            ld b, a
            push bc
            ld a, $16
            call og16
            ldh a, [sv_py]
            sub l
            ld e, a
            ldh a, [sv_py + 1]
            sbc h
            ld d, a
            pop hl
            call o_atan
            ld b, a
            ld a, $10
            call og8
            ld c, a
            ld a, b
            sub c
            bit 7, a
            ld a, c
            jr z, .pl
            cp $EC                          ; (below its angle: held at $94, bounced at $EC)
            jr z, .bnc
            jr .grab
.pl:        cp $EC
            jr nz, .bnc
.grab:      ld e, 0
            ld a, $42
            call os8
            scf
            ret
.bnc:       ld hl, P_XSP                    ; |X speed| + |Y speed| under $300: all doubled; then all turned
            call .abs
            push de
            ld hl, P_YSP
            call .abs
            pop hl
            add hl, de
            ld a, h
            cp 3
            jr nc, .nd
            ld hl, P_XSP
            call .dbl
            ld hl, P_YSP
            call .dbl
            ld hl, P_GSP
            call .dbl
.nd:        ld hl, P_XSP
            call .ng
            ld hl, P_YSP
            call .ng
            ld hl, P_GSP
            call .ng
            ld e, 2
            ld a, $42
            call os8
            and a
            ret
.abs:       ld a, [hl+]
            ld e, a
            ld d, [hl]
            bit 7, d
            ret z
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ret
.dbl:       sla [hl]
            inc hl
            rl [hl]
            ret
.ng:        xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc [hl]
            ld [hl], a
            ret
; Obj4C_PlacePlr: the player facing along it, set on its slope ($8A / 256 down a pixel along), not behind its end
.place:     ld a, $10
            call og8
            cp $94
            ld hl, P_SF
            jr z, .r
            res 7, [hl]
            ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            jr .p
.r:         set 7, [hl]
            ld a, $12
            call og16
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
.p:         bit 7, h
            jr z, .q
            ld a, $12
            call og16
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld hl, 0
.q:         ld a, h
            ld b, l
            ld c, $8A
            call cc_mul
            push hl
            ld a, $16
            call og16
            pop de
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, $13
            add hl, de
            ld a, l
            ld [P_Y], a
            ld a, h
            ld [P_Y + 1], a
            ret
; HL = -HL
cc_neg:     xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
            ret

; ---- Obj4E: the points machine (Obj4E_Load, Obj4E_Main, Obj4E_ChkGrab, Obj4E_GivePts, Obj4E_AniSnd,
; Obj4E_WaitLeave; entry +6 = 0; +6 set: the slot machine, Obj4E_WaitReels, Obj4E_WaitPrize, slot.s). The player
; touching it within 15 px of its middle is held in it (Plr_CCPtsGrab, its sound): entry +7 (at least 1) times 100
; points, one each 16 steps with the points' picture, its sound each 8 steps; then let go up at $200. Touched
; further out, the player bounces off (the speed toward it turned, the bumper's sound)
O4EBOX     = $3D030A
O4EANI     = $3D0310
ngp_3D07F3: ld hl, O4EBOX & $FFFF
            ld b, O4EBOX >> 16
            ld a, $2E
            call cc_set3
            ld e, $18
            ld a, $14
            call os8
            ld hl, O4EANI & $FFFF
            ld b, O4EANI >> 16
            call o_script
            ld hl, $183
            xor a
            call o_pal
            ld hl, .main
            ld a, OBJ2B
            call obj_setprg
.main:      call obj_offkill
            ld a, [death]
            and a
            jp nz, obj_kill
            call .chk
            ret nc
            ld hl, $9B                      ; (CC Points)
            call snd_play
            ld a, low(p_ptgrab)
            ld [P_STATE], a
            ld a, high(p_ptgrab)
            ld [P_STATE + 1], a
            ld a, $12
            call og16
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, $16
            call og16
            ld de, 4                        ; (Sonic: 4 px lower)
            add hl, de
            ld a, l
            ld [P_Y], a
            ld a, h
            ld [P_Y + 1], a
            call o_ent
            ld hl, t_ent + 6
            ld a, [hl+]
            and a
            jr nz, .slot
            ld a, [hl]
            and a
            jr nz, .n
            inc a
.n:         inc a
            ld e, a
            ld a, $45
            call os8
            ld e, 1
            ld a, $44
            call os8
            ld hl, .give
            ld a, OBJ2B
            call obj_setprg
.give:      call .snd
            ld a, $44
            call ozf
            dec [hl]
            ret nz
            inc hl
            dec [hl]
            jr z, .done
            dec hl
            ld [hl], 16
            ld hl, cc_pts
            call o_newa
            ld hl, 100
            jp add_score
.done:      ld hl, 0
            ld de, -$200
            call cc_setspd2
            ld a, low(p_leave)
            ld [P_STATE], a
            ld a, high(p_leave)
            ld [P_STATE + 1], a
            ld hl, .leave
            ld a, OBJ2B
            call obj_setprg
.leave:     call o_touch
            ret c
            ld hl, .main
            ld a, OBJ2B
            jp obj_setprg
.snd:       ld a, [g_timer]                 ; Obj4E_AniSnd
            and 7
            jr nz, .g
            ld hl, $9B
            call snd_play
.g:         jp o_anim
; the slot machine: the reels made (slot.s: they put the prize into +42), held at screen X $50; then the prize
; (its signal at +0C when it is paid)
.slot:      ld hl, slm_reels
            call .new
            ld de, 0
            ld a, $42
            call os16
            ld hl, .wreel
            ld a, OBJ2B
            call obj_setprg
.wreel:     call .hold
            ld a, $42
            call og16
            ld a, l
            or h
            ret z
            ld hl, slm_pay
            call .new
            ld e, 0
            ld a, $0C
            call os8
            ld hl, .wpay
            ld a, OBJ2B
            call obj_setprg
.wpay:      call .hold
            ld a, $0C
            call og8
            and a
            ret z
            jr .done
.hold:      ld a, $50                       ; (SetPlrScrPosX)
            ld [scr_x + 1], a
            jr .snd
.new:       ld a, MOVB
            jp obj_newa
; Obj4E_ChkGrab: carry to hold; a bounce off its side
.chk:       call o_touch
            ret nc
            ld a, $12
            call og16
            ld a, [sv_px]
            sub l
            ld c, a
            ld a, [sv_px + 1]
            sbc h
            ld b, a
            ld h, b
            ld l, c
            bit 7, h
            call nz, cc_neg
            ld a, h
            and a
            jr nz, .far
            ld a, l
            cp 16
            ret c
.far:       push bc
            ld a, $16
            call og16
            ldh a, [sv_py]
            sub l
            ld e, a
            ldh a, [sv_py + 1]
            sbc h
            ld d, a
            pop hl
            call o_atan
            add a, $20
            ld hl, P_XSP
            cp $40
            jr c, .t
            ld hl, P_YSP
            cp $80
            jr c, .t
            ld hl, P_XSP
            cp $C0
            jr c, .t
            ld hl, P_YSP
.t:         xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc [hl]
            ld [hl], a
            ld hl, $9D                      ; (CC Triangle Bumper)
            call snd_play
            and a
            ret

; ---- Obj68: the moving spikes (Obj68_Load .. Obj68_Cycle; entry +6: n spikes in a row, 16 px apart). A cycle
; of 77 steps (+10): hidden 60, half up 1 (its sound), up 15, half up 1. Shown: hurting (the attack box along their
; tips), solid at the sides. Its two boxes, built in RAM by the original (WriteHitboxData), are the same bytes
; made by build.py (syn_chunk) at the original's empty $3F4000
SYNBOX     = $3F4000
O68UP      = $63D2                 ; Spr_03DA_63D2
O68HALF    = $63E4                 ; Spr_03DB_63E4
ngp_3E29E4: ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $4A
            call os8
            ld a, e
            swap a
            and $F0
            srl a
            ld e, a
            ld a, $1A
            call os8
            ld a, [t_ent + 6]
            and 31
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            push hl
            ld de, SYNBOX & $FFFF
            add hl, de
            ld b, SYNBOX >> 16
            ld a, $2E
            call cc_set3
            pop hl
            ld de, (SYNBOX + 6) & $FFFF
            add hl, de
            ld b, SYNBOX >> 16
            ld a, $32
            call cc_set3
            ld e, $10
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            ld e, 0
            ld a, $10
            call os8
            ld a, $4B
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $18
            call os16
            ld a, $1A
            call og8
            ld e, a
            ld d, 0
            ld a, $12
            call og16
            add hl, de
            ld de, -6
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       ld e, 0
            ld a, $4B
            call os8
            ld a, $10
            call og8
            cp $3C
            jr c, .tail
            jr z, .h1
            cp $4C
            jr c, .up
            jr .half
.h1:        ld e, 1
            ld a, $4B
            call os8
.half:      ld a, $18
            call og16
            ld de, -8
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld de, O68HALF
            jr .draw
.up:        ld a, $18
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld de, O68UP
.draw:      push de                         ; the row at (+1C, +18)
            ld a, $12
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            ld a, $1C
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $18
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call o_scr
            pop de
            ld a, $16
            call os16
            pop de
            ld a, $12
            call os16
            pop de
            ld a, $4A
            call og8
            and a
            jr z, .vis
            ld b, a
.sl:        push bc
            push de
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            call o_putspr
            ld hl, o_sx
            ld a, [hl]
            add a, 16
            ld [hl+], a
            jr nc, .sn
            inc [hl]
.sn:        pop de
            pop bc
            dec b
            jr nz, .sl
.vis:       ld a, $1A
            call og8
            ld c, a
            ld b, 8
            call cc_vis
            jr c, .tail
            ld a, $4B
            call og8
            dec a
            jr nz, .s
            ld hl, $91                      ; (Spike Move)
            call snd_play
.s:         ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            call nz, o_hurt
            ld a, $0C
            call pb_add
.tail:      call obj_offkill
            ld a, $10
            call ozf
            ld a, [hl]
            inc a
            cp $4D
            jr nz, .c
            xor a
.c:         ld [hl], a
            ret

; ---- Obj13: the wall before the end in Duel Mode's Get the Rings (Obj13_Load, Obj13_Main): its box from
; off_3D30B4 by entry +6; in the story only the off-screen check (no duel here)
O13TAB     = $3D30B4
ngp_3D30C0: call o_ent
            ld a, [t_ent + 6]
            ld hl, O13TAB & $FFFF
            ld b, O13TAB >> 16
            call o_ptr4
            ld a, $2E
            call cc_set3
            ld hl, .run
            ld a, OBJ2B
            call obj_setprg
.run:       call obj_offkill
            ld a, [gmode]
            cp 7
            ret nz
            ld a, $0C                       ; (both sides)
            jp pb_add

; ---- helpers
; the object's 3 bytes at A <- B:HL (an original address)
cc_set3:    push hl
            call ozf
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            ret
; sub_39D858: carry when the object is not within B (x) / C (y) px of the screen (the step before's camera)
cc_vis:     ld a, $12
            call og16
            ld a, [ncam_x]
            ld e, a
            ld a, [ncam_x + 1]
            ld d, a
            call .d
            ret c
            ld a, $16
            call og16
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld b, c
            ld a, $F8
            jr .e
.d:         xor a
.e:         add a, 160
            ld [cc_tv], a
            ld a, l                         ; HL - DE + B
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld e, b
            ld d, 0
            add hl, de
            ld a, b                         ; carry: HL >= 2 B + 160 (152)
            add a, a
            ld e, a
            ld a, 0
            adc a, 0
            ld d, a
            ld a, [cc_tv]
            add a, e
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            ld a, l
            sub e
            ld a, h
            sbc d
            ccf
            ret

; ---- ScatterRings (Plr_TakeHit with rings): half the rings, rounded up, at most 8, as objects from the player's
; position, flying out at LostRingAngles (+k-1) x $300 (X less $40, mirrored when he faces left), each flickering
; on its own phase (k odd / even); the sound $88. It takes the rings. (A far call from plr.s: hbank OBJ2B.)
LRANG      = $3CDF07                   ; LostRingAngles
LRANI      = $3CDF0F                   ; AniScr_3CDF0F
ls_scatter: ld hl, rings
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, 0                        ; DE: the rings kept: none; in the ring duel all but 10
            ld a, [gmode]
            cp 7
            jr nz, .a
            ld a, l
            sub 10
            ld c, a
            ld a, h
            sbc a, e
            jr c, .a
            ld d, a
            ld e, c
            ld hl, 10
.a:         ld a, e
            ld [rings], a
            ld a, d
            ld [rings + 1], a
            ld a, h
            or l
            ret z
            inc hl
            srl h
            rr l
            ld a, h
            and a
            ld a, 8
            jr nz, .n
            ld a, l
            cp 9
            jr c, .n
            ld a, 8
.n:         push af                         ; (k on the stack, from n down to 1)
.l:         ld hl, lr_init
            ld a, OBJ2B
            call obj_new                    ; (DE the new one, WRAM 4)
            jr c, .nx
            ld hl, $12                      ; X, Y: the player's
            add hl, de
            ld a, [P_X]
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl], a
            ld hl, $16
            add hl, de
            ld a, [P_Y]
            ld [hl+], a
            ld a, [P_Y + 1]
            ld [hl], a
            pop af
            push af
            ld c, a
            and 1                           ; +38: the flicker's phase, k mod 2 + 1
            inc a
            ld hl, $38
            add hl, de
            ld [hl], a
            push de
            ld a, c                         ; the angle: LostRingAngles[k - 1]
            dec a
            push af
            srl a
            ld hl, LRANG & $FFFF
            ld b, LRANG >> 16
            call o_word2
            pop af
            rrca                            ; (k - 1 odd: the word's high byte)
            ld a, l
            jr nc, .lo
            ld a, h
.lo:        ld de, $300
            call o_sine                     ; HL = cos x $300, DE = sin x $300
            ld a, l                         ; X speed: cos - $40
            sub $40
            ld l, a
            ld a, h
            sbc 0
            ld h, a
            ld a, [P_SF]                    ; (facing left: X turned; the sprite flags $10 | $80 below)
            bit 7, a
            jr z, .r
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.r:         ld b, d
            ld a, e
            pop de
            push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            push hl
            ld hl, $1C                      ; +1C the Y speed
            add hl, de
            ld [hl+], a
            ld [hl], b
            pop bc
            ld hl, $1A                      ; +1A the X speed
            add hl, de
            ld a, c
            ld [hl+], a
            ld [hl], b
            ld hl, $14
            add hl, de
            ld a, [P_SF]
            and $80
            or $10
            ld [hl], a
.nx:        ld a, 1
            ldh [rSVBK], a
            pop af
            dec a
            push af
            jr nz, .l
            pop af
            ld hl, $88                      ; (Ring Loss)
            jp snd_play
; LostRing: radii 8, the ring's script, sort key $1000, palette $1B, 45 steps untouchable, 150 to live
lr_init:
            ld e, 8
            ld a, $36
            call os8
            ld a, $37
            call os8
            ld hl, LRANI & $FFFF
            ld b, LRANI >> 16
            call o_script
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $1B
            xor a
            call o_pal
            ld e, $2D
            ld a, $39
            call os8
            ld de, $96
            ld a, $3A
            call os16
            ld hl, lr_main
            ld a, OBJ2B
            call obj_setprg                 ; (and on into it, as the original)
; LostRing_Main: gone at the end of its time or off the screen (the camera +- 40); touched once touchable: a ring
; (AddRings 1, the sound $9A) and the sparkle; falling at $18 a step, bouncing off the floor at 3/4 of its speed;
; shown every other step (+38)
lr_main:    ldh a, [oz + 1]                 ; (up to 8 of them a step: straight at the object's bytes)
            ld h, a
            ldh a, [oz]
            or $3A
            ld l, a
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld c, a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            or c
            jr z, .gone
            ld a, l                         ; (GetCameraPos: the step before's camera)
            and $80
            or $12
            ld l, a
            ld a, [ncam_x]
            ld c, a
            ld a, [ncam_x + 1]
            ld b, a
            call .rel
            cp $F0
            jr nc, .gone
            ld a, l
            add a, $16 - $13
            ld l, a
            ld a, [ncam_y]
            ld c, a
            ld a, [ncam_y + 1]
            ld b, a
            call .rel
            cp $E8
            jr nc, .gone
            ld a, l
            and $80
            or $39
            ld l, a
            ld a, [hl]
            and a
            jr z, .t
            dec [hl]
            jr .mv
.t:         call o_touch
            jr nc, .mv
            ld hl, 1
            call add_rings
            ld hl, $9A                      ; (Ring)
            call snd_play
            ld hl, ring_sparkle             ; (RingSparkles: its palette out, the sparkle's in, and on into it)
            ld a, OBJB
            jp far_call
.gone:      xor a
            call pal_rem
            ld a, 1
            call pal_rem
            jp obj_kill
; [HL] - BC + 40 (X / Y on the screen): A its low byte, $FF when over 8 bits; HL on by one
.rel:       ld a, [hl+]
            sub c
            ld e, a
            ld a, [hl]
            sbc a, b
            ld d, a
            ld a, e
            add a, $28
            ld e, a
            ld a, d
            adc a, 0
            ld a, e
            ret z
            ld a, $FF
            ret
.mv:        ldh a, [oz + 1]                 ; Obj_LandOnFloor (objs.s, bank OBJB; falling only): Y speed -(Y) x 3/4
            ld h, a
            ldh a, [oz]
            or $1D
            ld l, a
            bit 7, [hl]
            jr z, .g
            ld hl, o_land
            ld a, OBJB
            call far_call
            jr nc, .g
            ld a, $1C
            call og16
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
            sra h
            rr l
            ld d, h
            ld e, l
            sra h
            rr l
            add hl, de
            ld d, h
            ld e, l
            ld a, $1C
            call os16
.g:         ldh a, [oz + 1]                 ; gravity: $18 down (Y up)
            ld h, a
            ldh a, [oz]
            or $1C
            ld l, a
            ld a, [hl]
            sub $18
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            call obj_addspd
            ldh a, [oz + 1]                 ; shown every other step
            ld h, a
            ldh a, [oz]
            or $38
            ld l, a
            dec [hl]
            ld b, 0
            jr nz, .a
            ld [hl], 2
            ld b, $10
.a:         ld a, l
            and $80
            or $14
            ld l, a
            ld a, [hl]
            and $E7
            or b
            ld [hl], a
            ; the animation. The rings of one hit are all at the same place of the script: worked out by the first
            ; (and by the first one shown, for the sprite), its bytes +1E..+25 before and after kept in its slot
            ; (LR_C), the others take them. lr_cp: that slot (bit 5: the page's second half), lr_ct: its step
            push bc
            ldh a, [fstep]
            ld c, a
            ld a, [lr_ct]
            cp c
            jr nz, .full
            ld a, [lr_cp]                   ; the same bytes before?
            ld d, a
            res 5, d
            and $20
            add a, a
            add a, a
            or LR_C
            ld e, a
            ld a, l
            and $80
            or $1E
            ld l, a
.cp:
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            ld a, [de]
            cp [hl]
            jr nz, .full
            inc e
            inc l
            pop bc
            push bc
            bit 4, b
            jr z, .take
            ld a, e                         ; (shown: its sprite known? and the facing the same)
            add a, 8
            ld e, a
            ld a, [de]
            and a
            jr z, .full
            inc e
            ld a, l
            and $80
            or $14
            ld l, a
            ld a, [de]
            cp [hl]
            jr nz, .full
            ld a, e
            sub 9
            ld e, a
.take:      ld a, l                         ; its bytes after
            and $80
            or $1E
            ld l, a
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            pop bc
            bit 4, b
            ret z
            inc e                           ; the sprite: as do_sprite_anim, at the place on the screen
            inc e
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            push bc
            inc e
            ld a, [de]
            ld [an_dx], a
            inc e
            ld a, [de]
            ld [an_dy], a
            inc e
            ld a, [de]
            ld [an_f], a
            ld a, [hl]                      ; (+26: its own palette)
            ld [an_pl], a
            ld a, l
            and $80
            or $12
            ld l, a
            pop de
            jp an_putw
.full:      ldh a, [oz + 1]                 ; its bytes before
            ld h, a
            ldh a, [oz]
            ld e, a
            or $1E
            ld l, a
            ld a, e
            or LR_C
            ld e, a
            ld d, h
            ld b, 8
.f1:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .f1
            pop bc
            push bc
            ld a, [sprq_n]                  ; (priority bits 0: the NGPC shows no sprite: the animation's step only,
            push af                         ;   the requests refused as if the list were full)
            bit 4, b
            jr nz, .f2
            ld a, SPRQ_MAX
            ld [sprq_n], a
.f2:        call o_anim
            pop de                          ; (D: the requests before)
            pop bc
            bit 4, b
            jr nz, .f3
            ld a, d
            ld [sprq_n], a
.f3:        push bc
            push de
            ldh a, [oz + 1]                 ; its bytes after
            ld h, a
            ld d, a
            ldh a, [oz]
            ld e, a
            or $1E
            ld l, a
            ld a, e
            or LR_C + 8
            ld e, a
            ld b, 8
.f4:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .f4
            ldh a, [fstep]
            ld [lr_ct], a
            ld a, l
            and $80
            rrca
            rrca
            or d
            ld [lr_cp], a
            pop bc                          ; (B: the requests before)
            pop hl
            bit 4, h
            ld h, 0
            jr z, .f5
            ld a, [sprq_n]                  ; one request made: its sprite kept
            dec a
            cp b
            jr nz, .f5
            inc h
.f5:        ld a, h
            ld [de], a
            and a
            ret z
            inc e
            ld a, e
            and $80
            or $14
            ld l, a
            ld h, d
            ld a, [hl]
            ld [de], a
            inc e
            ld a, b
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            inc e
            ld a, [an_dx]
            ld [de], a
            inc e
            ld a, [an_dy]
            ld [de], a
            inc e
            ld a, [an_f]
            ld [de], a
            ret

; an_put of the sprite DE with an_dx .. an_pl set, HL = the object's +12: its place made the screen's meanwhile (as
; do_sprite_anim; objcc.s lr_main)
an_putw:    ld a, [hl]
            ld c, a
            ld a, [scam_x]
            cpl
            scf
            adc a, c
            ld [hl+], a
            ld a, [hl]
            ld b, a
            push bc
            ld a, [scam_x + 1]
            cpl
            adc a, b
            ld [hl+], a
            inc hl
            inc hl
            ld c, [hl]
            inc hl
            ld b, [hl]
            push bc
            ld a, [scam_y + 1]
            ld b, a
            ld a, [scam_y]
            add a, 151
            jr nc, .n
            inc b
.n:         sub c
            dec hl
            ld [hl+], a
            ld a, b
            pop bc
            push bc
            sbc a, b
            ld [hl], a
            call an_put
            pop bc
            ldh a, [oz]
            or $17
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, b
            ld [hl-], a
            ld [hl], c
            pop bc
            ld a, l
            sub 3
            ld l, a
            ld a, b
            ld [hl-], a
            ld [hl], c
            ret

; ---- the rings' colours (palette $1B: scattered rings, sparkles; or the power-up's, $9B) with the four object palettes taken: the NGPC has
; 16, so in a level (no arena: pal_steal's case) a palette none of whose owners is near the view is lent to them:
; its colours theirs, its id (pal_ids) and count as they are. The slots' bytes: bit 7 borrowed, bit 6 the lent one.
; Given back (ln_tick, each step) when an owner comes near the view or no object shows it any more.
; (objs.s pal_nearc) -> carry and A = $40 | the palette, or none
ln_get:     ld a, [lim_en]
            and a
            ret nz
            ld a, [ln_on]
            and a
            jr z, .no
            call ln_col                     ; (one at a time: these colours, or none)
            ld c, a
            ld a, [pa_id]
            cp c
            ld a, [ln_on]
            jr z, .on
            and a
            ret
.no:        ldh a, [rSVBK]
            push af
            ld a, 4
            ldh [rSVBK], a
            ld c, a
.s:         call ln_chk
            jr nc, .take
            inc c
            ld a, c
            cp 8
            jr nz, .s
            pop af
            ldh [rSVBK], a
            and a
            ret
.take:      ld a, c
            ld [ln_on], a
            call ln_ent                     ; its id kept, the rings' colours in
            ld a, [de]
            ld [ln_id], a
            inc de
            ld a, [pa_id]
            ld l, a
            and $80
            ld h, a
            ld a, [de]
            or h
            ld [ln_id + 1], a
            dec de
            ld h, 0
            call pal_ld_r
            pop af
            ldh [rSVBK], a
            ld a, [ln_on]
.on:        or $40
            scf
            ret
; the lent colours' palette id -> A
ln_col:     ld a, [ln_id + 1]
            and $80
            or $1B
            ret
; palette C (4-7) -> DE = its entry in pal_ids
ln_ent:     ld a, c
            sub 4
            ld e, a
            add a, a
            add a, e
            add a, low(pal_ids)
            ld e, a
            ld a, high(pal_ids)
            adc a, 0
            ld d, a
            ret
; an owner of palette C (or an earlier borrower) within 40 px of the view? carry: yes (WRAM 4; BC kept)
ln_chk:     ld hl, OBJS
            ld b, NOBJ
.l:         ld a, [hl+]
            or [hl]
            jr z, .n
            ld a, l
            and $80
            or $27
            ld l, a
            ld a, [hl+]
            and $7F
            cp c
            jr z, .ow
            ld a, [hl]
            and $7F
            cp c
            jr nz, .n
.ow:        push bc
            ld a, l
            and $80
            or $12
            ld l, a
            ld a, [cam_x]
            ld c, a
            ld a, [cam_x + 1]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, d                         ; (X under 256: perhaps in screen places)
            and a
            jr z, .near
            call .rel                       ; X - camera + 40: off from 240
            and a
            jr nz, .off
            ld a, e
            cp 240
            jr nc, .off
            ld a, l
            and $80
            or $16
            ld l, a
            ld a, [scam_y]
            ld c, a
            ld a, [scam_y + 1]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call .rel                       ; Y: off from 232
            and a
            jr nz, .off
            ld a, e
            cp 232
            jr nc, .off
.near:      pop bc
            scf
            ret
.off:       pop bc
.n:         ld a, l
            and $80
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            and a
            ret
.rel:       ld a, e                         ; DE - BC + 40 -> DE, A = D
            sub c
            ld e, a
            ld a, d
            sbc a, b
            ld d, a
            ld a, e
            add a, 40
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            ret
; each step while one is lent (ring.s b2_step, WRAM 1 mapped)
ln_tick:    ld a, 4
            ldh [rSVBK], a
            ld a, [ln_on]
            ld c, a
            ld hl, OBJS                     ; shown by an object?
            ld b, NOBJ
.u:         ld a, [hl+]
            or [hl]
            jr z, .un
            ld a, l
            and $80
            or $27
            ld l, a
            call ln_is
            jr z, .us
            inc l
            call ln_is
            jr z, .us
.un:        ld a, l
            and $80
            add a, $80
            ld l, a
            jr nc, .uk
            inc h
.uk:        dec b
            jr nz, .u
            call ln_back                    ; (no more)
            jr .x
.us:        call ln_ent                     ; its owners' still, none near?
            ld a, [ln_id]
            ld l, a
            ld a, [de]
            cp l
            jr nz, .rel
            inc de
            ld a, [ln_id + 1]
            and $7F
            ld l, a
            ld a, [de]
            cp l
            jr nz, .rel
            call ln_chk
            jr nc, .x
.rel:       push bc                         ; given back; its borrowers to another one lent, or the nearest colours
            call ln_back
            call ln_col
            ld [pa_id], a
            xor a
            ld [pa_id + 1], a
            ld hl, pal_nearc
            ld a, OBJB
            call far_call
            pop bc
            or $80
            ld b, a                         ; (B: their new byte, C: the palette they leave)
            ld a, 4
            ldh [rSVBK], a
            ld hl, OBJS + $26
.m:         call ln_is
            jr nz, .m1
            ld [hl], b
.m1:        inc l
            call .one
            inc l
            call .one
            ld a, l
            add a, $80 - 2
            ld l, a
            jr nc, .mk
            inc h
.mk:        ld a, h
            cp high(OBJS + $80 * NOBJ)
            jr nz, .m
.x:         ld a, 1
            ldh [rSVBK], a
            ret
.one:       call ln_is
            ret nz
            ld [hl], b
            push bc
            call ln_ent                     ; (the counts)
            inc de
            inc de
            ld a, [de]
            and a
            jr z, .o0
            dec a
            ld [de], a
.o0:        pop bc
            push bc
            ld a, b
            call pal_cnt
            pop bc
            ret
; the byte at HL: a borrower's of the lent palette C? (Z)
ln_is:      ld a, c
            or $C0
            cp [hl]
            ret
; the lent palette's own colours again (its id's now); C kept
ln_back:    push bc
            call ln_ent
            xor a
            ld [ln_on], a
            ld [pnc_tab + 2], a             ; (pal_nearc's kept answer: colours changed)
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            dec de
            call pal_ld_r
            pop bc
            ret

; ---- the power-up (PowerUp_Init, PowerUp_Invinc, PowerUp_InvLoop): with the shield its bubble at the player, every
; other step (he is shown in the steps between: P_BLK); invincible, nine stars in threes round three points of his
; trail (now, 2 and 4 steps back), circling at 12 px, every other step. Gone with both (the NGPC's waits on).
; +0D the stars' frame, +10 their angle, +38..+47 the trail, +32 its oldest point, +48 the mode (1 shield, 2 stars),
; +47 the shield's toggle
PWANI      = $39C1F6                ; AniScr_39C1F6
pw_x       = $DFF2                  ; (the boss scratch BO_T, within this object's run) a trail point on the screen
pw_y       = $DFF4
pw_main:    ldh a, [oz + 1]
            ld h, a
            ldh a, [oz]
            or $48
            ld l, a                         ; HL: the mode
            ld a, [SUP_ON]                  ; (Super Sonic: neither shown)
            and a
            jr z, .n
            ld [hl], 0
            ret
.n:         ld a, [P_FL]
            bit 6, a
            jp nz, .inv
            bit 5, a
            jr nz, .sh
            xor a                           ; neither: gone
            ld [pw_on], a
            cp [hl]
            jr z, .g
            ld [P_BLK], a
.g:         call pal_rem
            jp obj_kill
; the shield
.sh:        call .rt
            ld a, [hl]
            dec a
            jr z, .sm
            ld [hl], 1
            ld hl, $8C                      ; (Shield)
            call snd_play
            call pw_pal
            ld hl, PWANI & $FFFF
            ld b, PWANI >> 16
            call o_script
            ld e, 1
            ld a, $47
            call os8
.sm:        call pw_at
            ld a, $47
            call ozf
            ld a, [hl]
            xor $11
            ld [hl], a
            ld b, a
            xor $11                         ; (the NGPC's runs before the player, here after him: the value it would
            ld [P_BLK], a                   ;   give him in his next step)
            bit 0, b
            ret nz
            jp o_anim
; its palette borrowed (none was free): asked for again every 8 steps (HL kept)
.rt:        ld a, [g_timer]
            and 7
            ret nz
            ld a, [hl]
            and a
            ret z
            push hl
            ld a, $27
            call ozf
            ld a, [hl]
            and $C0
            cp $80
            call z, pw_pl
            pop hl
            ret
; the stars
.inv:       call .rt
            ld a, [hl]
            cp 2
            jr z, .im
            ld [hl], 2
            call pw_pal
            ld e, 0
            ld a, $10
            call os8
            ld a, $0D
            call os8
            ld a, $38                       ; the trail: all at the player
            call ozf
            ld b, 4
.it:        call pw_pp
            dec b
            jr nz, .it
.im:        ld a, $44                       ; the oldest point -> +32, the others on by one, his place first
            call ozf
            ld d, h
            ld a, l
            and $80
            or $32
            ld e, a
            ld b, 4
.c1:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c1
            dec l                           ; (+47 <- +43 ... +3C <- +38)
            ld a, l
            sub 4
            ld e, a
            ld b, 12
.c2:        ld a, [de]
            ld [hl-], a
            dec e
            dec b
            jr nz, .c2
            ld a, l
            and $80
            or $38
            ld l, a
            call pw_pp
            call pw_at
            ld a, [P_INV]                   ; (counted down already: the NGPC's next step's)
            ld [P_BLK], a
            rrca
            ret nc
            ld a, $10
            call ozf
            ld a, [hl]
            add a, 4
            ld [hl], a
            ld c, a                         ; C the angle, B the frame
            ld a, l
            sub $10 - $0D
            ld l, a
            ld a, [hl]
            add a, 4
            ld [hl], a
            ld b, a
            ld a, $38
            call .th
            ld a, b
            add a, 4
            ld b, a
            ld a, c
            add a, $1C
            ld c, a
            ld a, $40
            call .th
            ld a, b
            add a, 4
            ld b, a
            ld a, c
            add a, $1C
            ld c, a
            ld a, $32
; PowerUp_3Stars round the point at +A (BC kept): its screen place -> pw_x, pw_y
.th:        push bc
            call ozf
            ld a, [scam_x]
            ld e, a
            ld a, [hl+]
            sub e
            ld [pw_x], a
            ld a, [scam_x + 1]
            ld e, a
            ld a, [hl+]
            sbc a, e
            ld [pw_x + 1], a
            ld a, [scam_y]
            add a, 151
            ld e, a
            ld a, [scam_y + 1]
            adc a, 0
            ld d, a
            ld a, e
            sub [hl]
            ld [pw_y], a
            inc hl
            ld a, d
            sbc a, [hl]
            ld [pw_y + 1], a
            call .star
            ld a, b
            add a, 4
            ld b, a
            ld a, c
            add a, $55
            ld c, a
            call .star
            ld a, b
            add a, 4
            ld b, a
            ld a, c
            add a, $AA - $55
            ld c, a
            call .star
            pop bc
            ret
; PowerUp_Star: angle C, frame B (BC kept)
.star:      push bc
            ld a, c
            ld de, $C00
            call o_sine                     ; H: cos x 12, D: sin x 12
            ld c, h                         ; BC: cos x 12, 16 bits
            ld a, h
            rla
            sbc a, a
            ld b, a
            ld hl, pw_x
            ld a, [hl+]
            add a, c
            ld [o_sx], a
            ld a, [hl+]
            adc a, b
            ld [o_sx + 1], a
            ld a, d                         ; BC: sin x 12; Y: up is less
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [hl+]                     ; (pw_y after pw_x)
            sub c
            ld [o_sy], a
            ld a, [hl]
            sbc a, b
            ld [o_sy + 1], a
            pop bc
            push bc
            ld a, 4
            ldh [rSVBK], a
            ld a, b
            and $0C
            srl a
            add a, low(.fr)
            ld l, a
            ld a, high(.fr)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $27
            call ozf
            ld a, [hl]
            and 7
            ld c, a
            ld a, $10
            call o_putspr
            pop bc
            ret
.fr:        dw $2914, $291E, $2924, $291E   ; off_39CF92: Spr_01A9, 01AA, 01AB, 01AA
; the palette $9B, the sprite flags, the player's sort key
pw_pal:     call pw_pl
            ld e, $10
            ld a, $14
            call os8
            ld de, $2000
            ld a, $0E
            jp os16
pw_pl:      xor a
            call pal_rem
            ld hl, $9B
            xor a
            jp o_pal
; the player's X, Y at HL (HL on by 4)
pw_pp:      ld a, [P_X]
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl+], a
            ld a, [P_Y]
            ld [hl+], a
            ld a, [P_Y + 1]
            ld [hl+], a
            ret
; the object at the player, and its move for the picture between (also in the steps nothing is drawn)
pw_at:      ld a, $12
            call ozf
            ld a, [P_X]
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl+], a
            inc l
            inc l
            ld a, [P_Y]
            ld [hl+], a
            ld a, [P_Y + 1]
            ld [hl], a
            call o_scr
            ld a, [o_sx]
            ld d, a
            ld a, [o_sy]
            ld e, a
            jp o_hd

objcc_end:

