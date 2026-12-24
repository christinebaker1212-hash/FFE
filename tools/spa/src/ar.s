; ---- water, and Aquatic Relix's objects, in a bank of their own (OBJ3B): our own code from what the original's
; does (player_status.c CheckWater, hud.c DoAirInWater, sound.c DoDrownJingle, objects_common.c Obj3C_*)
section bank OBJ3B, $4000
ar_dnum:    incbin_bytes AR_DNUM        ; (DrownNumSprOfs: 6 sprites, the air's last seconds)

AIRFULL    = $384                       ; (900 steps; the count shown and the jingle from $167 on)
AIRLOW     = $168
SPLANI     = $39C1E1                    ; AniScr_39C1E1: the splash
BUBANI     = $3DF777                    ; AniScr_3DF777: the large bubble; AniScr_3DF7A1: its pop
POPANI     = $3DF7A1

; CheckWater (plr.s plr_tail, on the water levels; not on a path): the player on the other side of the water's
; level than at the last step's end
wtr_chk:    ld hl, P_PY
            call w_in
            sbc a, a
            ld b, a
            ld hl, P_Y
            call w_in
            sbc a, a
            ld c, a                         ; C: $FF in the water now
            and a
            jr z, .na
            ld a, [air_on]                  ; (in the water: the air's object, below)
            and a
            jr nz, .na
            push bc
            ld hl, air_main
            call w_new                      ; (air_on: its slot + 1)
            jr c, .nf
            ld a, d
            sub high(OBJS)
            ld d, a
            sla e
            rl d
            ld a, d
            inc a
            ld [air_on], a
.nf:        pop bc
.na:        ld a, c
            xor b
            ret z
            push bc
            ld hl, wtr_pal                  ; (DoPlrPal_Normal)
            ld a, 1
            call far_call
            pop bc
            ld a, [death]
            and a
            ret nz
            push bc
            ld hl, $A0                      ; (the splash)
            call snd_play
            ld hl, w_spl
            call w_new
            jr c, .ns
            ldh a, [rSVBK]
            push af
            ld a, 4
            ldh [rSVBK], a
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
            ld a, [wtr_lvl]
            ld [hl+], a
            ld a, [wtr_lvl + 1]
            ld [hl], a
            pop af
            ldh [rSVBK], a
.ns:        pop bc
            ld hl, P_GSP + 1                ; the ground, X and Y speeds: halved going in
            bit 0, c
            jr z, .out
            ld b, 3
.h:         sra [hl]
            dec hl
            rr [hl]
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .h
            ret
.out:       ld hl, P_GSP                    ; doubled coming out, at most $F00 (the Y speed upwards only)
            ld b, 3
.d:         sla [hl]
            inc hl
            rl [hl]
            ld a, [hl]
            bit 7, a
            jr nz, .n
            cp $0F
            jr c, .ok
            ld [hl], $0F
            jr .z
.n:         cp $F1                          ; (-$F00 = $F100)
            jr nc, .ok
            ld a, b
            dec a
            jr z, .ok
            ld [hl], $F1
.z:         dec hl
            ld [hl], 0
            inc hl
.ok:        inc hl
            dec b
            jr nz, .d
            ret
; carry: Y at HL, + 8, not above the water's level
w_in:       ld a, [hl+]
            add a, 7
            ld e, a
            ld a, [hl]
            adc a, 0
            ld d, a
            ld hl, wtr_lvl
            ld a, e
            sub [hl]
            inc hl
            ld a, d
            sbc a, [hl]
            ret
; a new object with this bank's program HL -> DE (carry: none); the WRAM bank kept
w_new:      ldh a, [rSVBK]
            push af
            ld a, OBJ3B
            call obj_new
            jr c, .f
            pop af
            ldh [rSVBK], a
            and a
            ret
.f:         pop af
            ldh [rSVBK], a
            scf
            ret

; WaterSplashInit, WaterSplash_Ani
w_spl:      ld e, $18
            ld a, $14
            call os8
            ld de, $FE00
            ld a, $0E
            call os16
            ld hl, 0
            xor a
            call o_pal
            ld hl, SPLANI & $FFFF
            ld b, SPLANI >> 16
            call o_script
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       call o_anim
            ret nc
            jp obj_kill

; the air (DoAirInWater, in the original a part of the HUD's object; DoDrownJingle, an object of its own there):
; +3E the steps left, +40 the jingle's end (its count)
air_main:   ld de, AIRFULL
            ld a, $3E
            call os16
            ld e, $18
            ld a, $14
            call os8
            ld hl, 8                        ; (the HUD's palette)
            xor a
            call o_pal
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       ld a, [death]
            and a
            jr nz, .gone
            ld hl, P_Y                      ; (the player's Y itself here, no + 8)
            ld a, [wtr_lvl]
            sub [hl]
            inc hl
            ld a, [wtr_lvl + 1]
            sbc a, [hl]
            jr nc, .in
            ld de, AIRFULL
            ld a, $3E
            call os16
            ld a, [drn]
            and a
            jr nz, .jin
            ld hl, P_Y                      ; (the air full and no jingle: back when in the water again)
            call w_in
            ret c
.gone:      xor a
            ld [drn], a
            ld [air_on], a
            jp obj_kill
.in:        ld a, $3E
            call og16
            ld a, h
            or l
            jr z, .z
            dec hl
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld h, d
            ld l, e
.z:         ld a, h                         ; HL: the steps left
            cp high(AIRLOW)
            jr c, .low
            jr nz, .jin
            ld a, l
            cp low(AIRLOW)
            jr c, .low
; the jingle's own steps (DrownJingle_Chk, _End): the air back, in the water after the bubble's sound
.jin:       ld a, [drn]
            and a
            ret z
            dec a
            jr nz, .end
            ld hl, P_Y
            call w_in
            jr nc, .bgm
            ld hl, $7F
            call snd_play
            ld hl, $9F
            call snd_play
            ld a, 2
            ld [drn], a
            ld e, 20
            ld a, $40
            call os8
.end:       ld a, $40
            call ozf
            dec [hl]
            ret nz
.bgm:       xor a
            ld [drn], a
            jp restore_bgm
.low:       ld a, [drn]
            dec a
            jr z, .num
            push hl
            ld a, 1                         ; (the jingle: the level's music waits, bgc.s rbgm_b)
            ld [drn], a
            ld a, $0C
            call snd_group
            ld hl, $2E
            call snd_play
            pop hl
.num:       push hl
            ld de, -60                      ; the number: the steps left / 60, above the player's head
            ld b, $FF
.dv:        inc b
            add hl, de
            jr c, .dv
            ld a, b
            add a, a
            add a, low(ar_dnum)
            ld l, a
            ld h, high(ar_dnum)
            ld e, [hl]
            inc hl
            ld d, [hl]
            push de
            ld a, $12
            call ozf
            ld a, [P_X]
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl+], a
            inc l
            inc l
            ld a, [P_Y]
            add a, $18
            ld [hl+], a
            ld a, [P_Y + 1]
            adc a, 0
            ld [hl], a
            call o_scr
            ld a, [o_sx]
            ld d, a
            ld a, [o_sy]
            ld e, a
            call o_hd
            ld a, $27
            call og8
            and 7
            ld c, a
            pop de
            ld a, $18
            call o_putspr
            pop hl
            ld a, h
            or l
            ret nz
            ld hl, $87                      ; out of air: DoDeath 3 (Death_Drown)
            call snd_play
            ld a, 3
            ld [death], a
            ld hl, p_drown
            ld a, 1
            jp far_call

; ---- Obj3C: the air bubbles' spout (Obj3C_Load, Obj3C_Main): the player near it for 90 steps, a large bubble;
; then 150 steps' rest. +40 the rest's steps, +43 the wait's
ngp_3DF5BE: ld e, $18
            ld a, $14
            call os8
            ld e, 0
            ld a, $40
            call os8
            ld e, $5A
            ld a, $43
            call os8
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       ld a, $40
            call ozf
            ld a, [hl]
            and a
            jr z, .w
            dec [hl]
            jr .rs
.w:         ld a, $29                       ; (|Y| > $28, |X| > $60: not near)
            call w_neary
            jr nc, .rs
            ld a, $61
            call w_nearx
            jr nc, .rs
            ld a, $43
            call ozf
            ld a, [hl]
            and a
            jr z, .mk
            dec [hl]
            jr .an
.mk:        ld e, $96
            ld a, $40
            call os8
            ld hl, w_bub
            ld a, OBJ3B
            call obj_newa
            jr c, .an
            ld a, $12                       ; (the new one at the spout)
            call w_cpw
            ld a, $16
            call w_cpw
            jr .an
.rs:        ld e, $5A
            ld a, $43
            call os8
.an:        call obj_offkill
            jp o_anim
; the word at +A copied into the new object DE (kept)
w_cpw:      ld c, a
            call og16
            ld a, e
            or c
            ld c, l
            ld b, h
            ld l, a
            ld h, d
            ld [hl], c
            inc l
            ld [hl], b
            ret
; the player's X (Y) less the object's, made positive as the original does it (by the low byte's bit 7: far off it
; goes wrong its way): carry when below A
w_nearx:    ld b, a
            ld a, $12
            ld de, P_X
            jr w_near
w_neary:    ld b, a
            ld a, $16
            ld de, P_Y
w_near:     push de
            call og16
            pop de
            ld a, [de]
            inc de
            sub l
            ld l, a
            ld a, [de]
            sbc a, h
            ld h, a
            bit 7, l
            jr z, .p
            xor a
            sub l
            ld l, a
            sbc a, a
            sub h
            ld h, a
.p:         ld a, h
            rla
            ret c                           ; (below 0)
            ld a, h
            and a
            ret nz
            ld a, l
            cp b
            ret
; the large bubble (Obj3C_InitBub, Obj3C_Bubble): up at $80, swaying. +3E the spout's X, +41 the steps left once
; breathed, +42 the sway's angle, +44 1: breathed
w_bub:      ld e, 9
            ld a, $41
            call os8
            ld hl, $9B
            xor a
            call o_pal
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld de, $80
            ld a, $1C
            call os16
            ld e, $18
            ld a, $14
            call os8
            ld hl, BUBANI & $FFFF
            ld b, BUBANI >> 16
            call o_script
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       ld a, $16                       ; IsPosInWater (its Y itself)
            call og16
            ld a, [wtr_lvl]
            sub l
            ld a, [wtr_lvl + 1]
            sbc a, h
            jp c, obj_kill
            ld a, $44
            call og8
            and a
            jr z, .sw
            ld a, $41
            call ozf
            dec [hl]
            jr nz, .sw
            ld hl, .pop
            ld a, OBJ3B
            jp obj_setprg
.sw:        ld a, $42
            call ozf
            inc [hl]
            inc [hl]
            ld a, [hl]                      ; X: the spout's + the sine's value (at most $100) / 32
            ld de, $100
            call o_sine                     ; (DE)
            ld h, d
            ld a, e
            ld b, 5
.sh:        sra h
            rra
            dec b
            jr nz, .sh
            ld c, a
            ld b, h
            ld a, $3E
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            call obj_addspd
            ld a, $F1
            call w_nearx
            jp nc, obj_kill
            ld a, $16                       ; (above the player by more than $C8)
            call og16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            bit 7, h
            jr nz, .ny
            and a
            jp nz, obj_kill
            ld a, l
            cp $C9
            jp nc, obj_kill
.ny:        ld a, $44
            call og8
            and a
            jr nz, .an
            ld a, $2E                       ; (no body box yet: still growing)
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .an
            call o_touch
            jr nc, .an
            ld e, 1
            ld a, $44
            call os8
            ld a, [air_on]                  ; Obj3C_Breathe: the air back ($390)
            and a
            call nz, air_fill
            ld hl, plr_bub                  ; (GetAirBubble)
            ld a, 1
            call far_call
            ld a, [P_SF]                    ; at the player's mouth
            rla
            ld de, 7
            jr nc, .r
            ld de, -7
.r:         ld a, [P_X]
            add a, e
            ld e, a
            ld a, [P_X + 1]
            adc a, d
            ld d, a
            ld a, $12
            call os16
            ld a, [P_Y]
            add a, 4
            ld e, a
            ld a, [P_Y + 1]
            adc a, 0
            ld d, a
            ld a, $16
            call os16
.an:        jp o_anim
; Obj3C_Pop, Obj3C_PopAnim
.pop:       ld e, 3
            ld a, $40
            call os8
            ld hl, POPANI & $FFFF
            ld b, POPANI >> 16
            call o_script
            ld hl, .pa
            ld a, OBJ3B
            call obj_setprg
.pa:        call o_anim
            ld a, $40
            call ozf
            dec [hl]
            ret nz
            jp obj_kill
; the air object's steps left: the bubble's $390 (air_on: its slot + 1)
air_fill:   dec a
            ld l, a
            ld h, 0                         ; (slot x $80 + OBJS + $3E)
            rr l
            ld a, 0
            rra
            ld h, l
            ld l, a
            ld a, h
            add a, high(OBJS)
            ld h, a
            ld a, l
            add a, $3E
            ld l, a
            ld [hl], low($390)
            inc l
            ld [hl], high($390)
            ret
ar_end:
