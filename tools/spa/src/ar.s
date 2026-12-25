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
            ld a, low(plr_bub)              ; (GetAirBubble: the player's next step)
            ld [P_STATE], a
            ld a, high(plr_bub)
            ld [P_STATE + 1], a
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
; ==== the zone's objects (zone_aquatic_relix.c, badniks.c), and two of the first zones' (Obj27, Obj2E)

; ---- helpers of this bank
; the program goes on at the address after the call, now and in the steps to come (dw)
go_on:      pop hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, OBJ3B
            jp obj_setprg
; the same from the next step on (dw); this step's end
go_next:    pop hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, OBJ3B
            jp obj_setprg
; the program from the next step on (dw); this step goes on after it
go_set:     pop hl
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld h, d
            ld l, e
            ld a, OBJ3B
            jp obj_setprg
; the script after the call (dw low, db high)
scr3:       pop de
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld a, [de]
            ld b, a
            inc de
            push de
            jp o_script
; bytes of the record, after the call: (offset, value)s, $FF
rset:       pop hl
.l:         ld a, [hl+]
            cp $FF
            jr z, .x
            ld e, a
            ldh a, [oz]
            or e
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            ld a, [hl+]
            ld [de], a
            jr .l
.x:         jp hl
; the same into the new object at DE (kept)
cset:       pop hl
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
; the palette HL in slot 0 in its own one's place
pal_sw:     push hl
            xor a
            call pal_rem
            pop hl
            xor a
            jp o_pal
; the player stands on this object (word_6748 = IZ) -> carry
on_me:      ld a, [P_40]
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
; the player's X - the object's -> HL (carry: HL < 0)
px_rel:     ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            bit 7, h
            ret z
            scf
            ret
py_rel:     ld a, $16
            call og16
            ld a, [P_Y]
            sub l
            ld l, a
            ld a, [P_Y + 1]
            sbc h
            ld h, a
            ret
; |HL| -> HL
ar_abs:     bit 7, h
            ret z
ar_neg:     xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
            ret
; the player nearer than A px across (carry)
near_x:     push af
            call px_rel
            call ar_abs
            pop bc
            ld a, h
            and a
            ret nz
            ld a, l
            cp b
            ret
; GetAngleToPlr -> A
ang_plr:    call py_rel
            push hl
            call px_rel
            pop de
            jp o_atan
; speeds from the angle A, radius DE
ang_spd:    call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            jp os16
; Obj_LandOnFloor (objs.s; carry)
landf:      ld hl, o_land
            ld a, OBJB
            jp far_call
; Obj_PutOnFloor: on the ground under the body box's lower corners (the higher of both)
to_floor:   ld a, $2E
            call ozf
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld a, d
            or e
            or b
            ret z
            ld h, d
            ld l, e
            call ngp_get4
            ld a, $14
            call og8
            bit 7, a
            ld a, [pt_buf]
            jr z, .r
            ld b, a                         ; mirrored: from X - 1 - start - (size - 1)
            ld a, [pt_buf + 2]
            add a, b
            cpl
            inc a
.r:         ld e, a                         ; the left corner's X
            rla
            sbc a, a
            ld d, a
            ld a, $12
            call og16
            add hl, de
            push hl
            ld a, [pt_buf + 2]
            dec a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [pt_buf + 1]              ; Y: the box's lower edge - 8
            sub 8
            ld [pt_buf + 3], a
            call .chk
            pop de
            push hl
            ld h, d
            ld l, e
            call .chk
            pop de
            ld a, l                         ; (both 0-16)
            cp e
            jr nc, .m
            ld a, e
.m:         sub 8
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $16
            call ozf
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ret
.chk:       ld a, l
            ldh [c_x], a
            ld a, h
            ldh [c_x + 1], a
            ld a, [pt_buf + 3]
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $16
            call og16
            add hl, de
            ld a, l
            ldh [c_y], a
            ld a, h
            ldh [c_y + 1], a
            ld a, [P_PLANE]
            push af
            ld a, 1
            ld [P_PLANE], a
            call chk4_10
            call rbank
            pop bc
            ld a, b
            ld [P_PLANE], a
            ret
; DoBadnikFrame (jumped to)
b_frame:    call o_anim
b_hits:     call b_coll
            jp obj_offkill
; destroyed by the player's attack (does not return then), or the player hurt
b_coll:     ld a, $2E
            call .any
            jr z, .h
            call o_atkby
            jr nc, .h
            pop hl
            jp badnik_destroy
.h:         ld a, $32
            call .any
            ret z
            jp o_hurt
.any:       call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            ret
; +o a step less (A: the offset): Z at 0
tdec:       call ozf
            dec [hl]
            ret
; the sprite DE at the object's position + B px across, C px up, flags A, the palette of slot 0
spr_at:     push af
            push de
            push bc
            call o_scr
            pop bc
            ld a, b
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld hl, o_sx
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ld a, c
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld hl, o_sy
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc d
            ld [hl], a
            ld a, $27
            call og8
            ld c, a
            pop de
            pop af
            jp o_putspr
; the parent (+08) gone: gone too
par_live:   ld a, 8
            call og16
            ld a, [hl+]
            or [hl]
            ret nz
            pop hl
            jp obj_kill

; ---- Obj27 (NSI 2; AR's Obj42): the falling platform: falls ever faster once stood on; lands (entry +9), or stops
; being solid past its range (entry +6 x 8 px). +3E range, +42 gravity, +44 its Y, +46 falling, +47 at full speed
ngp_3DA486: call o_ent
            ld a, [t_ent + 6]
            ld l, a
            ld a, [t_ent + 7]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $44
            call os16
            call rset
            db $37, 8, $1A, 0, $1B, 0, $1C, 0, $1D, 0, $46, 0, $47, 0, $43, $FF, $FF
            ld a, [t_ent + 8]
            and a
            ld e, $80
            jr z, .g
            ld e, $C0
.g:         push af
            ld a, $42
            call os8
            pop af
            jr nz, .t
            ld hl, $81
            ld a, 1
            call o_pal
.t:         ld a, [t_ent + 9]
            and a
            jr z, .z
            ld a, 1
.z:         ld e, a
            ld a, $48
            call os8
            call go_on
            dw .run
.run:       ld a, $46
            call og8
            dec a
            jr nz, .st
            inc hl
            ld a, [hl]
            dec a
            jr z, .st
            call grav
            jr nc, .st
            ld a, $47
            call ozf
            ld [hl], 1
.st:        call on_me
            jr nc, .no
            ld a, $46
            call ozf
            ld [hl], 1
.no:        call obj_blk
            jr c, .out
            call o_anim
            ld a, $46
            call og8
            dec a
            call z, obj_addspd
            ld a, $48
            call og8
            dec a
            jr z, .land
            ld a, $16                       ; its range: start - Y
            call og16
            ld d, h
            ld e, l
            ld a, $44
            call og16
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc d
            ld b, a
            ld a, $3E
            call og16
            ld a, c                         ; (fallen < range: solid on top)
            sub l
            ld a, b
            sbc h
            ret nc
            ld a, 1
            jp pb_add
.land:      call landf
            jr nc, .s
            call to_floor
            ld de, 0
            ld a, $1C
            call os16
.s:         ld a, $0F
            jp pb_add
.out:       call go_next
            dw .back
.back:      ld a, $44                       ; Obj27_Reset: back at its height, free once off the screen
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call is_on_screen
            ret nc
            call obj_deact
            jp obj_kill
; the Y speed + the word at +42, not below -$F00 (carry: it was there)
grav:       ld a, $1C
            call og16
            ld a, h
            bit 7, a
            jr z, .a
            cp $F1
            jr c, .f
            jr nz, .a
            ld a, l
            and a
            jr z, .f
.a:         push hl
            ld a, $42
            call og16
            pop de
            add hl, de
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            and a
            ret
.f:         ld de, -$F00
            ld a, $1C
            call os16
            scf
            ret

; ---- Obj2E (SP 2): six bullets along an arch, across 48 px from its start and again. +3E its end, +40 / +42 its
; start, +46 its side, +49 its wait
O2EATK     = $3DAF1C
ngp_3DADD7: ld hl, $129
            call pal_sw
            call o_ent
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $42
            call os16
            call rset
            db $1C, 0, $1D, 0, $0E, 0, $0F, $10, $14, $10, $49, $3C, $FF
            ld hl, O2EATK & $FFFF
            ld b, O2EATK >> 16
            ld a, $32
            call ar_set3
            ld a, [t_ent + 8]
            ld e, a
            ld a, $46
            call os8
            ld a, [t_ent + 6]
            ld l, a
            ld a, [t_ent + 7]
            ld h, a
            ld bc, $30
            ld a, e
            and a
            jr nz, .r
            call ar_neg
            ld bc, -$30
.r:         ld d, h
            ld e, l
            ld a, $1A
            call os16
            ld a, $40
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            call go_on
            dw .wt
.wt:        ld a, $49
            call tdec
            ret nz
            call go_on
            dw .run
.run:       call obj_addspd
            ld a, $12
            call og16
            push hl
            ld a, $3E
            call og16
            pop de                          ; HL: the end - X, its other side when going left
            call .rel
            ld a, h                         ; past the end by 6: over again
            rla
            jr nc, .go
            ld a, l
            cp -5
            jr nc, .go
            ld a, $40
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld hl, ngp_3DADD7
            ld a, OBJ3B
            jp obj_setprg
.go:        ld a, $12                       ; the bullets from X back towards the start
            call og16
            push hl                         ; (kept: X, Y)
            ld a, $16
            call og16
            push hl
            ld b, 6
.b:         push bc
            ld a, $12
            call og16
            push hl
            ld a, $3E
            call og16
            pop de
            call .rel
            bit 7, h
            jr nz, .sk                      ; (past the end: not shown)
            ld a, $30                       ; the distance from the start: $30 - (end - X)
            sub l
            ld l, a
            ld h, 0
            ld de, ar_arch
            add hl, de
            ld e, [hl]
            ld d, 0
            ld a, $42
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld de, $2A2E
            ld bc, 0
            ld a, $10
            call spr_at
            call o_hurt
.sk:        ld a, $46                       ; the next one a px behind, not past the start
            call og8
            and a
            ld de, -1
            jr nz, .n
            ld de, 1
.n:         ld a, $12
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $40
            call og16
            call .rel
            pop bc
            bit 7, h
            jr nz, .m
            ld a, h
            or l
            jr nz, .e
.m:         dec b
            jr nz, .b
.e:         pop de
            ld a, $16
            call os16
            pop de
            ld a, $12
            call os16
            jp obj_offkill
; HL - DE, the other way when going left (+46 = 0)
.rel:       ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            push hl
            ld a, $46
            call og8
            pop hl
            and a
            ret nz
            jp ar_neg
ar_arch:    incbin_bytes AR_ARCH
; the object's 3 bytes at A <- B:HL (an original address)
ar_set3:    push hl
            call ozf
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            ret

; ---- (two of Secret Plant's, from objs.s: its bank is full)
; ---- Obj29: Secret Plant vanishing platforms (Obj29_Load): entry +6 of them, 24 px apart, on a 78-step
; cycle, each 5 steps behind the last; obj29_AniFrm (7-byte entries: step limit, sprite, bank, solid)
; picks the frame; solid ($0F, HbBdy_3DB092) only in the first; palette $12B, under water $18F
T29        = $3DB058
T29BDY     = $3DB092
ngp_3DAF6A: ld hl, $12B
            xor a
            call o_pal
            ld hl, $18F
            ld a, 1
            call o_pal
            ld e, $18
            ld a, $14
            call os8
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $42
            call os8
            ld de, 0
            ld a, $3E
            call os16
            ld de, $4E
            ld a, $40
            call os16
            ld hl, T29BDY & $FFFF
            ld b, T29BDY >> 16
            ld a, $49
            call ar_set3
            ld hl, t29                      ; the table, once (56 bytes)
            ld c, 14
            ld de, T29 & $FFFF
.tc:        push bc
            push hl
            push de
            ld h, d
            ld l, e
            ld b, T29 >> 16
            call ngp_get4
            pop de
            pop hl
            ld bc, pt_buf
            ld a, [bc]
            ld [hl+], a
            inc bc
            ld a, [bc]
            ld [hl+], a
            inc bc
            ld a, [bc]
            ld [hl+], a
            inc bc
            ld a, [bc]
            ld [hl+], a
            inc de
            inc de
            inc de
            inc de
            pop bc
            dec c
            jr nz, .tc
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       ld a, $3E
            call og16
            inc hl
            ld a, l
            cp $4E
            jr nz, .w
            ld hl, 0
.w:         ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, e
            ld [p29_t], a
            ld a, $12
            call og16
            ld a, l
            ld [p29_x], a
            ld a, h
            ld [p29_x + 1], a
            push hl                         ; (X kept)
            ld a, $42
            call og8
            ld [p29_n], a
            and a
            jr z, .end
.one:       ld a, [p29_t]                   ; the entry: the first limit above t
            ld c, a
            ld hl, t29
.f:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            and e
            inc a
            jr z, .nx                       ; ($FFFF: none)
            ld a, c
            cp e
            jr c, .got
            ld de, 5
            add hl, de
            jr .f
.got:       ld e, [hl]                      ; sprite
            inc hl
            ld d, [hl]
            inc hl
            inc hl
            ld a, [hl]                      ; solid?
            push af
            push de
            ld a, [p29_x]
            ld e, a
            ld a, [p29_x + 1]
            ld d, a
            ld a, $12
            call os16
            call o_scr
            ld a, [wtr_lvl]                 ; (IsPosInWater: under the water: palette 2)
            ld b, a
            ld a, [wtr_lvl + 1]
            or b
            ld a, $27
            jr z, .pl
            ld a, $16
            call og16
            ld a, [wtr_lvl]
            sub l
            ld a, [wtr_lvl + 1]
            sbc h
            ld a, $27
            jr c, .pl
            ld a, $28
.pl:        call og8
            ld c, a
            pop de
            ld a, $18
            call o_putspr
            pop af
            dec a
            jr nz, .nx
            ld a, $0F
            ld b, $49
            call pb_add2
.nx:        ld a, [p29_x]                   ; on: X + 24, t - 5 (mod 78)
            add a, $18
            ld [p29_x], a
            ld a, [p29_x + 1]
            adc a, 0
            ld [p29_x + 1], a
            ld a, [p29_t]
            sub 5
            jr nc, .t
            add a, $4E
.t:         ld [p29_t], a
            ld hl, p29_n
            dec [hl]
            jr nz, .one
.end:       pop de
            ld a, $12
            call os16
            jp obj_offkill

; ---- Obj2C: Secret Plant door (Obj2C_Load): rises 64 px as the player comes from the open side
; (entry +8: the other side), one step of byte_3DB887 a step, back as he goes away; solid ($0F)
DOOR2CT    = $3DB887
DOOR2CBDY  = $3DB8C2
ngp_3DB7E6: ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld de, $1F9C
            ld a, $0E
            call os16
            ld e, 0
            ld a, $40
            call os8
            call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $41
            call os8
            ld a, e
            and a
            ld e, $10
            jr z, .f
            ld e, $90
.f:         ld a, $14
            call os8
            ld hl, $12A
            ld a, 1
            call o_pal
            ld hl, DOOR2CBDY & $FFFF
            ld b, DOOR2CBDY >> 16
            ld a, $49
            call ar_set3
            ld hl, .run
            ld a, OBJ3B
            call obj_setprg
.run:       call o_anim
            ld a, $12                       ; +1 when the player is right of it, -1 left
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            sub e
            ld a, [P_X + 1]
            sbc d
            ld c, 1
            jr nc, .s
            ld c, -1
.s:         ld a, $41
            call og8
            dec a
            jr nz, .n
            xor a
            sub c
            ld c, a
.n:         ld a, $40
            call og8
            add a, c
            bit 7, a
            jr z, .p
            xor a
.p:         cp $0D
            jr nz, .q
            ld a, $0C
.q:         ld e, a
            ld a, $40
            call os8
            ld hl, DOOR2CT & $FFFF          ; Y = base + byte_3DB887[+40]
            ld b, DOOR2CT >> 16
            ld a, e
            add a, l
            ld l, a
            jr nc, .r
            inc h
.r:         call ngp_get4
            ld a, [pt_buf]
            ld e, a
            ld d, 0
            ld a, $3E
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $0F
            ld b, $49
            call pb_add2
            jp obj_offkill

; ---- Obj39: Grounder: walks its range (entry +6) from its start both ways, half a second's stop at each end.
; +3E its start, +40 range, +42 way, +43 the stop
GNDANI     = $3DF317
ngp_3DF1CE: ld e, $FF                       ; (from the level: its way in the entry)
            ld a, $0C
            call os8
o39_init:   call scr3
            dw GNDANI & $FFFF
            db GNDANI >> 16
            call o_ent
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            call rset
            db $43, 0, $1C, 0, $1D, 0, $FF
            ld a, [t_ent + 9]
            and a
            ld hl, $FB
            call nz, pal_sw
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $40
            call os16
            ld a, $0C
            call og8
            cp $FF
            jr nz, .w
            ld a, [t_ent + 8]
.w:         ld e, a
            ld a, $42
            call os8
            ld a, e
            and a
            ld de, $150
            jr nz, .s
            ld de, -$150
.s:         ld a, $1A
            call os16
            ld a, d
            cpl
            call face
            call go_on
            dw .run
.run:       ld a, $43
            call og8
            and a
            jr nz, .wait
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            call ar_abs
            ld d, h
            ld e, l
            ld a, $40
            call og16
            ld a, e
            sub l
            ld a, d
            sbc h
            rla                             ; (signed: nearer than its range)
            jr c, .mv
            ld a, $43
            call ozf
            ld [hl], $1E
            ld a, $1A
            call og16
            call ar_neg
            ld d, h
            ld e, l
            ld a, $1A
            call os16
.mv:        call obj_addspd
            call to_floor
            jr .fr
.wait:      dec [hl]
            ld b, [hl]
            ld a, $1B                       ; the way it goes; while it stops, the way it came from
            call og8
            cpl
            ld c, a
            ld a, b
            and a
            ld a, c
            jr z, .f
            cpl
.f:         call face
.fr:        call obj_offkill
            call b_coll
            jp o_anim
; flags bit 7 <- bit 7 of A
face:       and $80
            ld c, a
            ld a, $14
            call ozf
            ld a, [hl]
            and $7F
            or c
            ld [hl], a
            ret

; ---- Obj3A: Chop Chop: swims (entry +6 x 2 steps) one way and back; the player in front within 120 px at its
; height: charges. +3E the timer, +3F its swim's steps
CHOPANI    = $3DF438
ngp_3DF33C: call o_ent
            call rset
            db $14, $10, $1A, $80, $1B, $FF, $1C, 0, $1D, 0, $FF
            ld a, [t_ent + 6]
            add a, a
            ld e, a
            ld a, $3F
            call os8
            srl e
            ld a, $3E
            call os8
.swim:      call go_on
            dw .sw
.sw:        call .front
            jr c, .chg
            call obj_addspd
            ld a, $3E
            call tdec
            jp nz, b_frame
            ld [hl], 4
            call go_on
            dw .pause
.pause:     ld a, $3E
            call tdec
            jp nz, b_frame
            ld hl, .turn
            ld a, OBJ3B
            call obj_setprg
            jp b_frame
.turn:      ld a, $1A
            call og16
            call ar_neg
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld a, $3E
            call ozf
            ld [hl], 4
            call go_on
            dw .tw
.tw:        ld a, $3E
            call tdec
            jp nz, b_frame
            inc hl
            ld a, [hl-]
            ld [hl], a
            jr .swim
.chg:       call ang_plr
            ld de, $400
            call ang_spd
            call scr3
            dw CHOPANI & $FFFF
            db CHOPANI >> 16
            call go_on
            dw .on
.on:        call obj_addspd
            jp b_frame
; ChkPlrInFront: within 16 px up or down and 120 px in front (carry)
.front:     call py_rel
            ld a, l
            add a, 16
            ld l, a
            ld a, h
            adc a, 0
            ret nz
            ld a, l
            cp 32
            ret nc
            call px_rel
            push hl
            ld a, $14
            call og8
            pop hl
            rla
            call nc, ar_neg
            ld a, h
            and a
            ret nz
            ld a, l
            cp 120
            ret

; ---- Obj3B: Whisp: waits for the player within 120 x 80 px, then four swoops at them, then off. +10 the angle,
; +18 the speed, +3F the timer, +40 the swoops left
ngp_3DF456: call rset
            db $14, $18, $40, 4, $FF
            call go_on
            dw .wt
.wt:        call .face
            call px_rel
            ld de, 120
            add hl, de
            ld a, h
            and a
            jp nz, b_frame
            ld a, l
            cp 240
            jp nc, b_frame
            call py_rel
            ld de, 80
            add hl, de
            ld a, h
            and a
            jp nz, b_frame
            ld a, l
            cp 160
            jp nc, b_frame
.aim:       ld de, $400
            ld a, $18
            call os16
            call ang_plr
            ld e, a
            ld d, $2A                       ; (aimed to one side)
            bit 6, a
            jr z, .a
            ld d, -$2A
.a:         add a, d
            ld e, a
            ld a, $10
            call os8
            ld a, $3F
            call ozf
            ld [hl], $2D
            ld hl, .sw
            ld a, OBJ3B
            call obj_setprg
            jp b_frame
.sw:        call ang_plr
            ld c, a                         ; C: to the player, B: its own angle, 4 nearer
            ld a, $10
            call ozf
            ld b, [hl]
            ld a, b
            sub c
            rla
            ld a, 4
            jr c, .t
            ld a, -4
.t:         add a, b
            ld b, a
            ld [hl], a
            ld a, c                         ; faster towards the player, else slower ($100 to $400)
            sub b
            add a, $40
            rla
            ld de, $60
            jr nc, .u
            ld de, -$60
.u:         ld a, $18
            call og16
            add hl, de
            ld a, h
            dec a
            cp $80
            jr c, .lo
            ld hl, $100
.lo:        ld a, h
            cp 4
            jr c, .hi
            ld hl, $400
.hi:        ld d, h
            ld e, l
            ld a, $18
            call os16
            ld a, $10
            call og8
            call ang_spd
            call .face
            call obj_addspd
            ld a, $3F
            call tdec
            jp nz, b_frame
            ld [hl], $0A
            call go_on
            dw .rest
.rest:      ld a, $3F
            call tdec
            jp nz, b_frame
            inc hl
            dec [hl]
            jr nz, .aim
            ld a, $60
            ld de, $400
            call ang_spd
            call rset
            db $14, $18, $FF
            call go_on
            dw ngp_3DF33C.on
.face:      ld a, $12                       ; to the player (right too when level, unsigned)
            call og16
            ld a, [P_X]
            sub l
            ld a, [P_X + 1]
            sbc h
            ld e, $98
            jr nc, .fr
            ld e, $18
.fr:        ld a, $14
            jp os8

; ---- Obj41: the Grounder in a wall: the player within 80 px and it in view: the bricks fly, a Grounder comes out
BRICKSPR   = $4F10
ngp_3E03A0: call rset
            db $14, $10, $FF
            call go_on
            dw .wt
.wt:        ld a, $51
            call near_x
            jr nc, .no
            ld hl, ncam_x                   ; ChkObjInView
            ld a, $12
            call .in
            jr nc, .no
            ld a, $16
            call .in
            jr nc, .no
            ld de, $0808
            ld bc, $0500
            call .brick
            ld de, $00F8
            ld bc, $0100
            call .brick
            call px_rel                     ; (its way: to the player)
            ld e, 0
            jr c, .l
            inc e
.l:         ld a, $0C
            call os8
            ld hl, $85
            call pal_sw
            ld hl, o39_init
            ld a, OBJ3B
            jp obj_setprg
.no:        call obj_offkill
            jp o_anim
; the object's coordinate at A - [HL] < 160 (X), 152 (Y): carry; HL + 2
.in:        ld b, a
            push hl
            call og16
            ld d, h
            ld e, l
            pop hl
            ld a, e
            sub [hl]
            inc hl
            ld e, a
            ld a, d
            sbc a, [hl]
            inc hl
            and a
            ret nz
            ld a, b
            cp $16
            ld a, e
            jr z, .y
            cp 160
            ret
.y:         cp 152
            ret
; a pair of bricks at D px up, E px across, Y speed BC
.brick:     push bc
            push de
            ld hl, .bk
            ld a, OBJ3B
            call obj_newa
            pop bc
            jr c, .f
            call ar_cpos
            pop bc
            ld a, e
            or $1C
            ld l, a
            ld h, d
            ld [hl], c
            inc hl
            ld [hl], b
            ret
.f:         pop bc
            ret
.bk:        ld hl, $8F
            call snd_play
            ld hl, $1BF
            xor a
            call o_pal
            call rset
            db $42, $0F, $FF
            call go_on
            dw .br
.br:        ld a, $42
            call tdec
            jp z, obj_kill
            ld a, $40                       ; 2 px a step apart, falling
            call ozf
            inc [hl]
            inc [hl]
            ld a, $1C
            call ozf
            ld a, [hl]
            sub $80
            ld [hl+], a
            jr nc, .g
            dec [hl]
.g:         call obj_addspd
            ld a, $40
            call og8
            ld b, a
            ld c, -8
            ld de, BRICKSPR
            ld a, $18
            call spr_at
            ld a, $40
            call og8
            add a, 8
            cpl
            inc a
            ld b, a
            ld c, 0
            ld de, BRICKSPR
            ld a, $18
            jp spr_at
; the new object DE at the object's position + C px across, B px up (DE kept)
ar_cpos:       ld a, $12
            call .p
            ld c, b
            ld a, $16
.p:         push bc
            push af
            ld a, c
            rla
            sbc a, a
            ld b, a
            pop af
            push af
            call og16
            add hl, bc
            ld b, h
            ld c, l
            pop af
            or e
            ld l, a
            ld h, d
            ld [hl], c
            inc hl
            ld [hl], b
            pop bc
            ret

; ---- Obj40: the arrow launcher: awake once the player was within 40 px; farther again: opens, an arrow three steps
; later. +3E 0 / 1 awake / 2 open, +3F the arrow's wait
LAUNCHANI  = $3E0609
ARROWANI   = $3E063F
ngp_3E04FC: call go_on
            dw .run
.run:       ld a, $3F
            call og8
            and a
            jr z, .w
            dec [hl]
            call z, .shot
.w:         ld a, $28
            call near_x
            ld b, 0
            rl b                            ; B: 1 near
            ld a, $3E
            call og8
            and a
            jr nz, .a
            or b
            jr z, .fr
            ld [hl], 1
            jr .fr
.a:         dec a
            or b
            jr nz, .fr
            ld [hl], 2
            inc hl
            ld [hl], 3
            ld hl, $89
            call pal_sw
            call scr3
            dw LAUNCHANI & $FFFF
            db LAUNCHANI >> 16
.fr:        call obj_offkill
            ld a, $3E
            call og8
            and a
            ret z
            jp o_anim
.shot:      ld hl, proj_ang                 ; (loc_3D3A56, in the first objects' bank: speed $500 its way, 60 steps)
            ld a, OBJB
            call obj_newa
            ret c
            ld bc, 0
            push bc
            ld a, $14
            call og8
            pop bc
            ld c, 8
            rla
            jr nc, .r
            ld c, -8
.r:         call ar_cpos
            ld a, $14
            call og8
            and $C0
            xor $10
            ld b, a
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], b
            call cset
            db $10, 0, $18, 0, $19, 5, $38, $89, $39, 0, $3A, $FF, $3B, $FF, $3E, $3C, $3F, 0
            db $0E, 0, $0F, $22, $40, ARROWANI & 255, $41, (ARROWANI >> 8) & 255, $42, ARROWANI >> 16, $FF
            ret
; (called by its script: sub_3E05CB) its first palette back, asleep
ngp_3E05CB: ld hl, $85
            call pal_sw
            ld a, $3E
            call ozf
            ld [hl], 0
            ret

; ---- Obj3D: three platforms on a circle, a chain of two links each; +3E / +40 the centre, +44 the radius, +18 the
; turn's speed, +46 the links. The other two (.ch) go with the first
P3DANI     = $3DA001
ngp_3D9D87: call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $10
            call os8
            ld a, $55
            call .kid
            ld a, $AB
            call .kid
            call .wet
            ld hl, $1BF
            call nc, pal_sw
            call .set
            call go_on
            dw .run
.run:       call circ_go
            ld hl, circ_kill
            ld a, OBJB
            jp far_call
.ch:        ld a, 8                         ; the parent's entry, centre and angle
            call og16
            push hl
            ld a, l
            or $2A
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld h, d
            ld l, e
            ld a, $2A
            call ar_set3
            pop hl
            push hl
            ld a, l
            or $10
            ld l, a
            ld b, [hl]
            ld a, $10
            call ozf
            ld a, [hl]
            add a, b
            ld [hl], a
            pop hl
            ld a, l
            or $3E
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, $12
            call os16
            pop hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $16
            call os16
            call o_ent
            call .set
            call .wet
            ld hl, $19A
            jr c, .p
            ld hl, $1BF
.p:         xor a
            call o_pal
            call scr3
            dw P3DANI & $FFFF
            db P3DANI >> 16
            call go_on
            dw .cr
.cr:        call par_live
            jp circ_go
.kid:       push af
            ld hl, .ch
            ld a, OBJ3B
            call obj_newa
            pop bc
            ret c
            ld a, e
            or $10
            ld l, a
            ld h, d
            ld [hl], b
            ret
; CircPlat_Init
.set:       ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, [t_ent + 7]
            ld e, a
            ld d, 0
            ld a, $44
            call os16
            call rset
            db $46, 2, $0E, 0, $0F, $1F, $14, $10, $18, 1, $FF
            ld a, [t_ent + 6]
            and a
            ret nz
            ld a, $18
            call ozf
            ld [hl], $FF
            ret
; IsPosInWater (its Y): carry
.wet:       ld a, $16
            call og16
            ld a, [wtr_lvl]
            sub l
            ld a, [wtr_lvl + 1]
            sbc a, h
            ccf
            ret
; CircPlat_Move: its chain, drawn, the angle on, its place, solid on top
circ_go:    call chain
            ld hl, circ_step
            ld a, OBJB
            jp far_call
; DrawPlatChain: +46 links from the centre out along the angle +10
chain:      ld a, $46
            call og8
            ld b, a
            inc a
            ld c, a
            ld a, $44                       ; the radius / (links + 1)
            call og8
            ld e, -1
.d:         inc e
            sub c
            jr nc, .d
            ld c, e                         ; C: a link's distance
            ld a, $12                       ; (its place kept)
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            ld d, 0
            ld e, 0
.k:         ld a, e
            add a, c
            ld e, a
            push bc
            push de
            ld a, $10
            call og8
            ld d, 0
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $3E
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            pop de
            ld a, $40
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $14
            call og8
            ld de, $4E22
            ld bc, 0
            call spr_at
            pop de
            pop bc
            dec b
            jr nz, .k
            pop de
            ld a, $16
            call os16
            pop de
            ld a, $12
            jp os16

; ---- Obj3E: the swinging platform, three links: the zone's counter (game.s ctr_a, 0-$73) through the swing's table
ngp_3D9E7D: call o_ent
            call ngp_3D9D87.set
            call rset
            db $46, 3, $FF
            ld a, [t_ent + 6]
            ld e, a
            ld a, $44
            call os8
            ld a, [t_ent + 7]
            ld e, a
            ld a, $47
            call os8
            call go_on
            dw .run
.run:       ld a, $3E                       ; (far off the screen: nothing of it shows; it never unloads)
            call .far
            ret c
            ld a, $40
            call .far
            ret c
            ld a, $10
            call ozf
            ld a, [hl]
            push af
            add a, $40
            ld [hl], a
            call chain
            pop af
            ld e, a
            ld a, $10
            call os8
            call o_anim
            ld a, $47
            call og8
            and a
            ld a, [ctr_a]
            jr z, .p
            add a, $3A
            cp $74
            jr c, .p
            sub $74
.p:         ld c, 0                         ; C: bit 7 the other way
            cp $3A
            jr c, .h
            sub $3A
            ld c, $80
.h:         cp $1D
            ld b, 0
            jr z, .z
            jr c, .t
            ld b, a
            ld a, $3A
            sub b
            ld b, a
            ld a, c
            xor $80
            ld c, a
            ld a, b
.t:         ld hl, ar_swing
            add a, l
            ld l, a
            jr nc, .i
            inc h
.i:         ld b, [hl]
.z:         ld a, b
            bit 7, c
            jr z, .n
            cpl
            inc a
.n:         sub $80
            ld e, a
            ld a, $10
            call os8
            ld a, $10                       ; (its place on the circle: a quarter further)
            call ozf
            ld a, [hl]
            push af
            add a, $40
            ld [hl], a
            ld hl, circ_pos
            ld a, OBJB
            call far_call
            pop af
            ld e, a
            ld a, $10
            call os8
            ld a, 1
            jp pb_add
; the centre's word at A more than 256 px from the player: carry
.far:       ld b, a
            call og16
            ld a, b
            cp $3E
            ld de, P_X
            jr z, .x
            ld de, P_Y
.x:         ld a, [de]
            ld c, a
            inc de
            ld a, [de]
            ld d, a
            ld a, l
            sub c
            ld a, h
            sbc d
            inc a
            cp 2
            ccf
            ret
ar_swing:   incbin_bytes AR_SWING

; ---- Obj43: the falling block: the player within 120 px: shakes ten steps, falls, lands. +42 its gravity, +46 falling,
; +47 has shaken, +49 the shake, +4A has landed
ngp_3DA582: call rset
            db $37, 8, $42, $80, $43, $FF, $FF
            call go_on
            dw .run
.run:       ld a, $49
            call og8
            and a
            jr nz, .shake
            ld a, $78
            call near_x
            jr nc, .f
            ld a, $46
            call ozf
            ld [hl], 1
            inc hl
            ld a, [hl]
            and a
            jr nz, .f
            inc hl
            inc hl
            ld [hl], $0A
.f:         ld a, $46
            call og8
            and a
            call nz, grav
            jr .k
.shake:     dec [hl]
            ld a, [hl]
            jr nz, .s
            dec hl
            dec hl
            ld [hl], 1
.s:         rra
            ld de, 2
            jr c, .u
            ld de, -2
.u:         ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
.k:         call obj_offkill
            call o_anim
            ld a, $46
            call og8
            and a
            call nz, obj_addspd
            call landf
            jr nc, .p
            ld de, 0
            ld a, $1C
            call os16
            call to_floor
            ld a, $49
            call ozf
            ld [hl], 0
            inc hl
            ld a, [hl]
            and a
            jr nz, .p
            ld [hl], 1
            ld hl, $8F
            call snd_play
.p:         ld a, $0F
            jp pb_add

; ---- Obj3F: the pillar: sunk 48 px, rises when the player comes near, stands solid, breaks when attacked into nine
; pieces. +18 its Y, +48 / +49 timers; broken: +46 the spread, +40 its helper (.hp: the pieces' heights at +38)
PILTOP     = $3DF9B8
PILBOX     = $3DF9B2
ngp_3DF7BC: ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $18
            call os16
            ld hl, -$30
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call rset
            db $14, $10, $0E, $9C, $0F, $1F, $FF
            call go_on
            dw .wt
.wt:        call o_anim
            call o_touch
            jr nc, .solid
            call rset
            db $48, $0C, $49, 0, $FF
            ld hl, PILTOP & $FFFF
            ld b, PILTOP >> 16
            ld a, $2E
            call ar_set3
            ld hl, $8E
            call snd_play
            ld hl, .rise
            jr .sset
.rise:      call o_anim
            ld a, $49
            call ozf
            inc [hl]
            ld a, [hl]
            cp 2
            jr nz, .r
            ld [hl], 0
            ld a, $16
            call ozf
            ld a, [hl]
            add a, 8
            ld [hl+], a
            jr nc, .r
            inc [hl]
.r:         ld a, $48
            call tdec
            jr nz, .solid
            ld a, $18
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, .stand
.sset:      ld a, OBJ3B
            call obj_setprg
.solid:     ld hl, PILBOX & $FFFF           ; (its solid sides: a box of its own, at the attack box's place)
            ld b, PILBOX >> 16
            ld a, $32
            call ar_set3
            ld a, $0C
            ld b, $32
            call pb_add2
            jp obj_offkill
.stand:     call o_anim
            call o_atkby
            jr nc, .solid
            ld hl, $8D
            call snd_play
            xor a                           ; (the player up by a px a step)
            ld [P_YSP], a
            inc a
            ld [P_YSP + 1], a
            ld hl, .hp
            ld a, OBJ3B
            call obj_newa
            jr c, .gone
            ld a, $40
            call os16
            call rset
            db $46, 0, $47, 0, $48, $1A, $FF
            ld hl, .crumble
            jr .st2
.gone:      ld hl, obj_offkill
.st2:       ld a, OBJ3B
            call obj_setprg
            jp obj_offkill
.crumble:   ld a, $46                       ; the pieces: outwards one after the other, by the heights
            call ozf
            ld a, [hl]
            sub $C0
            ld [hl+], a
            ld e, a
            ld a, [hl]
            sbc a, 2
            ld [hl], a
            ld d, a                         ; DE: the spread
            ld a, $40
            call og16
            ld a, l
            add a, $39                      ; (the height words' high bytes)
            ld c, a
            ld b, h                         ; BC: the heights
            ld a, $48
            call og8
            rrca
            and $80
            or $18
            ld [pt_buf], a                  ; the flags
            ld hl, ar_pillar
            ld a, 9
.pc:        push af
            push hl
            ld hl, $380
            add hl, de
            bit 7, h
            jr nz, .o
            ld hl, 0
.o:         ld d, h
            ld e, l
            pop hl
            push de
            ld a, [bc]
            inc bc
            inc bc
            push bc
            ld c, a                         ; up
            ld a, [pt_buf]
            rla
            ld a, d
            jr nc, .q
            cpl                             ; (mirrored: 1 - it)
            add a, 2
.q:         ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, [pt_buf]
            push af
            call spr_at
            pop af
            xor $80
            ld [pt_buf], a
            pop hl
            pop bc
            pop de
            pop af
            dec a
            jr nz, .pc
            ld a, $48
            call tdec
            jp nz, obj_offkill
            jr .gone
; the helper: each step its Y speed, $60 more a piece (up to $200), onto the nine heights; then $80 less
.hp:        call rset
            db $1C, 0, $1D, 2, $4B, $1B, $FF
            call go_on
            dw .hr
.hr:        call par_live
            ld a, $1C
            call og16
            ld d, h
            ld e, l
            ld a, $38
            call ozf
            ld b, 9
.h:         ld a, e
            add a, $60
            ld e, a
            jr nc, .c
            inc d
.c:         ld a, d                         ; (signed: at most $200)
            rla
            jr c, .ad
            ld a, d
            cp 2
            jr c, .ad
            jr nz, .no
            ld a, e
            and a
            jr nz, .no
.ad:        ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl+], a
            jr .n
.no:        inc hl
            inc hl
.n:         dec b
            jr nz, .h
            ld a, $1C
            call ozf
            ld a, [hl]
            sub $80
            ld [hl+], a
            jr nc, .l
            dec [hl]
.l:         ld a, $4B                       ; (its pieces gone: it too)
            call tdec
            ret nz
            jp obj_kill
ar_pillar:  incbin_bytes AR_PILLAR

; ---- Obj49: the crumbling platform: six pieces falling one after the other once stood on. +3E the count, +3F-+44 the
; pieces gone
ngp_3E065E: ld a, $12
            call og16
            dec hl
            ld d, h
            ld e, l
            ld a, $12
            call os16
            call rset
            db $0E, $9C, $0F, $1F, $14, $10, $FF
            call go_on
            dw .wt
.wt:        call o_anim
            call on_me
            jr nc, .s
            ld hl, .run                     ; (the record's fields: 0 from its start)
            ld a, OBJ3B
            call obj_setprg
            ld hl, $8D
            call snd_play
.s:         ld a, $2E
            call b_coll.any
            ld a, $0F
            call nz, pb_add
            jp obj_offkill
.run:       ld b, 0                         ; B: the piece
.p:         push bc
            ld a, $3F
            add a, b
            call og8
            and a
            jr nz, .nx
            ld a, $3E
            call og8
            ld c, a
            ld hl, ar_crumb
            ld e, b
            ld d, 0
            add hl, de
            ld a, c
            sub [hl]
            bit 7, a
            jr nz, .z
            ld c, a
            ld a, b
            cp 3
            jr nz, .f
            push bc
            ld hl, 0
            ld b, h
            ld a, $2E
            call ar_set3                    ; (the fourth falls: not solid any more)
            pop bc
            jr .f
.z:         ld c, 0
.f:         ld hl, ar_crumbf
            ld e, c
            ld d, 0
            add hl, de
            ld a, [hl]
            cp $FE
            jr z, .nx
            jr c, .d
            ld a, $3F
            add a, b
            call ozf
            ld [hl], 1
            jr .nx
.d:         cpl
            inc a
            ld c, a
            ld a, b
            add a, a
            ld e, a
            ld hl, ar_crumbs
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld b, 0
            ld a, $18
            call spr_at
.nx:        pop bc
            inc b
            ld a, b
            cp 6
            jr nz, .p
            ld a, $3E
            call ozf
            inc [hl]
            inc hl
            ld b, 6
            xor a
.c:         add a, [hl]
            inc hl
            dec b
            jr nz, .c
            cp 6
            jr nz, .s
            ld hl, obj_offkill
            ld a, OBJ3B
            call obj_setprg
            jp obj_offkill
ar_crumb:   incbin_bytes AR_CRUMB
ar_crumbs:  incbin_bytes AR_CRUMBS
ar_crumbf:  incbin_bytes AR_CRUMBF

; ---- Obj44: the spring board: two steps after the player's touch, up at 7, 9 or 11 px a step by where they stand
BOARDANI   = $3E088E
ngp_3E07D0: call go_on
            dw .run
.run:       ld a, $3F
            call og8
            and a
            jr z, .w
            dec [hl]
            call z, .up
.w:         call obj_offkill
            call o_touch
            ld b, 0
            rl b
            ld a, $3E
            call og8
            ld [hl], b
            cp b
            jr nc, .d                       ; (touched now, not before)
            inc hl
            ld [hl], 2
            call scr3
            dw BOARDANI & $FFFF
            db BOARDANI >> 16
            ld hl, $95
            call snd_play
.d:         call o_anim
            ld a, [P_FL]
            bit 1, a
            ret nz
            ld a, 8
            jp pb_add
.up:        ld a, [death]                   ; Obj44_LaunchUp
            and a
            ret nz
            call px_rel
            ld b, 7
            ld de, 4                        ; dx > -5: 9; > 5: 11
            add hl, de
            bit 7, h
            jr nz, .v
            ld b, 9
            ld a, h
            and a
            jr nz, .b
            ld a, l
            cp 10
            jr c, .v
.b:         ld b, 11
.v:         xor a
            ld [P_YSP], a
            ld a, b
            ld [P_YSP + 1], a
            ld a, low(p_board)
            ld [P_STATE], a
            ld a, high(p_board)
            ld [P_STATE + 1], a
            ret
; ==== Aerobase (zone_aerobase.c): Sonic's states with the booster, the fans and the boxes, then the objects
; ---- the states' bodies (plr.s p_far: bank 1 has no room; P_3C, else the look up's count, is the state's number).
; They run in the player's stage; HL routines of the player's bank through ps1
PS_BGRAB   = 0                              ; Plr_BoosterGrab, Ride, Shot
PS_BRIDE   = 1
PS_BSHOT   = 2
PS_FSTART  = 3                              ; Plr_FanStart, FanFloat
PS_FFLOAT  = 4
PS_WSTART  = 5                              ; Plr_WindStart, WindBlown
PS_WBLOWN  = 6
PS_XGRAB   = 7                              ; Plr_GrabBox, HoldBox
PS_XHOLD   = 8
PS_SPR3    = 9                              ; Plr_SpringJump3 (ga.s)
ps_run:     ld a, [P_3C]
            cp 10                           ; (10 and up: Gigantic Angel's, angel.s)
            jr nc, .g
            add a, a
            add a, low(ps_tab)
            ld l, a
            ld a, high(ps_tab)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
.g:         cp K6P_CS                       ; (Chaotic Space's: chaos.s)
            ld hl, cs_plr
            ld a, CHAOSB
            jp nc, far_call
            ld hl, k5_plr
            ld a, OBJ4B
            jp far_call
ps_tab:     dw ps_bgrab, ps_bride, ps_bshot, ps_fstart, ps_ffloat, ps_wstart, ps_wblown, ps_xgrab, ps_xhold, ps_spr3
ps1:        ld a, 1
            jp far_call
ps_ani:     ld a, l                         ; (set_ani)
            ld [P_ANI], a
            ld a, h
            ld [P_ANI + 1], a
            xor a
            ld [P_ANT], a
            ld [P_ANT + 1], a
            ret
; the player in the state A (these), and from an object: ps_set; ps_is: in the state B of these? Z
ps_set:     ld [P_3C], a
            ld a, low(p_far)
            ld [P_STATE], a
            ld a, high(p_far)
            ld [P_STATE + 1], a
            ret
ps_is:      ld a, [P_STATE]
            cp low(p_far)
            ret nz
            ld a, [P_STATE + 1]
            cp high(p_far)
            ret nz
            ld a, [P_3C]
            cp b
            ret
ps_leave:   ld a, [death]                   ; SetPlrLeaveGnd
            and a
            ret nz
            ld a, low(p_leave)
            ld [P_STATE], a
            ld a, high(p_leave)
            ld [P_STATE + 1], a
            ret
ps_bgrab:   ld hl, ANI_WAITING
            call ps_ani
            ld hl, hb_unroll
            call ps1
            ld a, PS_BRIDE
            ld [P_3C], a
ps_bride:   ld hl, setup_ani
            call ps1
            ld hl, check_jump
            jr ps1
ps_bshot:   ld hl, ANI_WAITING
            call ps_ani
            xor a
            ld [P_YSP], a
            ld a, 5
            ld [P_YSP + 1], a
            ld a, $14                       ; (the pad locked 20 steps)
            ld [P_HURT], a
            ld hl, p_leave
            jr ps1
ps_fstart:  ld a, [P_MOVE]
            cp $0A
            jr z, .on
            ld hl, ANI_FAN
            call ps_ani
            xor a
            ld [PL + $0D], a
.on:        ld hl, $CC
            call snd_play
            ld hl, hb_unroll
            call ps1
            ld a, PS_FFLOAT
            ld [P_3C], a
ps_ffloat:  ld a, [PL + $0D]                ; Y speed: a sine, 3 px more when under 72 px over the fan
            add a, 8
            ld [PL + $0D], a
            ld de, $80
            call o_sine
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
            ld a, $16
            call ps_link
            ld bc, $48
            add hl, bc
            ld d, h
            ld e, l
            ld a, [P_Y]
            ld l, a
            ld a, [P_Y + 1]
            ld h, a
            call cps
            jr nc, .hi
            ld hl, P_YSP + 1
            inc [hl]
            inc [hl]
            inc [hl]
.hi:        ld a, [P_XSP]                   ; $40 a step left / right, $10 slower, at most 3 px
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld bc, $40
            ld a, [jhold]
            bit 3, a
            jr z, .nr
            add hl, bc
.nr:        ld bc, -$40
            bit 2, a
            jr z, .nl
            add hl, bc
.nl:        ld bc, -$10
            bit 7, h
            jr z, .p
            ld bc, $10
.p:         add hl, bc
            ld de, $300
            call sle_
            jr c, .c1
            ld h, d
            ld l, e
.c1:        ld de, -$300
            call cps
            jr nc, .c2
            ld h, d
            ld l, e
.c2:        ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
ps_fly:     ld hl, on_ground
            call ps1
            ld hl, setup_ani
            jp ps1
; HL <= DE (signed): carry
sle_:       push de
            inc de
            call cps
            pop de
            ret
; the word at A of the object the player is tied to (+40) -> HL
ps_link:    ld l, a
            ldh a, [rSVBK]
            push af
            ld a, 4
            ldh [rSVBK], a
            ld a, [P_40]
            or l
            ld l, a
            ld a, [P_40 + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop af
            ldh [rSVBK], a
            ret
; Y speed 1 px a step by up / down
ps_updn:    ld b, 0
            ld a, [jhold]
            bit 0, a
            jr z, .d
            inc b
.d:         bit 1, a
            jr z, .s
            ld b, $FF
.s:         xor a
            ld [P_YSP], a
            ld a, b
            ld [P_YSP + 1], a
            ret
ps_wstart:  ld hl, $CC
            call snd_play
            ld hl, ANI_FAN
            call ps_ani
            ld a, PS_WBLOWN
            ld [P_3C], a
ps_wblown:  call ps_updn
            ld a, $F8
            ld [P_XSP + 1], a
            xor a
            ld [P_XSP], a
            call ps_fly
            ld hl, P_HURT                   ; (2 from each step's touch of the wind, Obj73)
            ld a, [hl]
            ld [hl], 0
            and a
            ret nz
            jp ps_leave
ps_xgrab:   ld hl, $B4
            call snd_play
            ld hl, ANI_GRAB
            call ps_ani
            ld hl, P_SF
            set 7, [hl]
            ld a, $12
            call ps_link
            ld a, l
            sub $12
            ld [P_X], a
            ld a, h
            sbc a, 0
            ld [P_X + 1], a
            ld a, PS_XHOLD
            ld [P_3C], a
ps_xhold:   call .tied
            jr z, .a
            call ps_updn
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld hl, add_speed
            call ps1
            ld a, $16                       ; within 8 px of the box's height
            call ps_link
            ld de, -8
            add hl, de
            ld d, h
            ld e, l
            call .py
            call cps
            jr c, .set
            ld hl, 16
            add hl, de
            ld d, h
            ld e, l
            call .py
            call sle_
            jr c, .a
.set:       ld a, e
            ld [P_Y], a
            ld a, d
            ld [P_Y + 1], a
.a:         ld hl, setup_ani
            call ps1
            call .tied
            jr z, .off
            ld a, [jpress]
            and $30
            ret z
.off:       xor a
            ld [P_40], a
            ld [P_40 + 1], a
            ld a, [death]
            and a
            ret nz
            ld a, PS_WSTART
            ld [P_3C], a
            ret
.tied:      ld a, [P_40]
            ld l, a
            ld a, [P_40 + 1]
            or l
            ret
.py:        ld a, [P_Y]
            ld l, a
            ld a, [P_Y + 1]
            ld h, a
            ret

; ChkPosOffScrn: the object, C px higher, within DE px across and B px up / down of the view (carry)
in_scr:     push bc
            push de
            ld a, $12
            call og16
            ld a, [ncam_x]
            ld c, a
            ld a, [ncam_x + 1]
            ld b, a
            pop de
            add hl, de                      ; X - camera + DE < 160 + 2 DE
            ld a, l
            sub c
            ld c, a
            ld a, h
            sbc b
            ld b, a
            ld h, d
            ld l, e
            add hl, hl
            ld de, 160
            add hl, de
            ld a, c
            sub l
            ld a, b
            sbc h
            pop de                          ; (D: up / down, E: higher)
            ret nc
            push de
            ld a, $16
            call og16
            pop bc
            push bc
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld a, c
            add a, b
            ld c, a
            ld b, 0
            add hl, bc
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            pop bc
            ld a, b                         ; < 152 + 2 B (B below 128)
            add a, a
            add a, 152
            ld c, a
            ld a, 0
            adc a, 0
            ld b, a
            ld a, l
            sub c
            ld a, h
            sbc b
            ret

; ---- Obj69: the propeller platforms: by GlobalTimer flat and solid 124 steps, turning 4, edge-on 124, turning 4;
; the kind (entry +6) its phase
SPR_PPH    = $6508
SPR_PPV    = $6534
SPR_PPD    = $651E
HB_PP      = $3E2FD1
ngp_3E2DB0: call ab_palc0
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3E
            call os8
            ld hl, HB_PP & $FFFF
            ld b, HB_PP >> 16
            ld a, $2E
            call ar_set3
            call rset
            db $32, 0, $33, 0, $34, 0, $14, $10, $FF
            call go_on
            dw .run
.run:       ld a, $3E
            call og8
            ld c, a
            ld a, [g_timer]
            bit 0, c
            jr z, .e
            add a, $40
.e:         ld b, a
            and $7F
            cp $7C
            ld de, SPR_PPD
            jr nc, .d
            ld a, c                         ; kinds 0, 3: flat first; 1, 2: edge-on first
            rrca
            xor c
            rrca
            and $80
            xor b
            rla
            ld de, SPR_PPV
            jr c, .d
            ld de, SPR_PPH
            call .put
            ld a, 1
            call pb_add
            jp obj_offkill
.d:         call .put
            jp obj_offkill
.put:       ld a, $14
            call og8
            ld bc, 0
            jp spr_at
ab_palc0:   ld hl, $C0
            xor a
            jp o_pal

; ---- Obj71: the speed booster: Sonic on it is carried off to the right ever faster, thrown up after 64 px
SPR_BST    = $654A
HB_BST     = $3D0FD0
ngp_3D0FDF: ld hl, HB_BST & $FFFF
            ld b, HB_BST >> 16
            ld a, $2E
            call ar_set3
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            call ab_palc0
            call rset
            db $14, $10, $0E, $FF, $0F, $1F, $FF
            call go_on
            dw .run
.run:       call obj_offkill
            call .show
            ld a, [P_FL]
            bit 1, a
            ret nz
            call o_touch
            ret nc
            ld a, PS_BGRAB                  ; PlacePlrAtObj
            call ps_set
            ld hl, P_SF
            res 7, [hl]
            call .at
            ld de, 0
            ld a, $1A
            call os16
            call go_next
            dw .go
.go:        call .show
            ld a, $1B
            call ozf
            ld a, [hl]
            add a, 4
            ld [hl], a
            call obj_addspd
            ld b, PS_BRIDE
            call ps_is
            jr nz, .nr
            call .at
            ld a, $1A
            call og16
            ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
.nr:        ld a, $3E                       ; 64 px from its start
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            bit 7, a
            ret nz
            and a
            jr nz, .far
            ld a, l
            cp $40
            ret c
.far:       ld b, PS_BRIDE
            call ps_is
            jr nz, .off
            ld a, [death]
            and a
            jr nz, .off
            ld a, PS_BSHOT                  ; DoSpeedBooster
            call ps_set
            ld hl, $97
            call snd_play
.off:       call go_next
            dw .done
.done:      call obj_offkill
.show:      ld a, $14
            call og8
            ld de, SPR_BST
            ld bc, 0
            jp spr_at
.at:        ld a, $12                       ; the player on it: 4 px right, 17 up
            call og16
            ld de, 4
            add hl, de
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, $16
            call og16
            ld de, $11
            add hl, de
            ld a, l
            ld [P_Y], a
            ld a, h
            ld [P_Y + 1], a
            ret

; ---- Obj72: a fan's lift: Sonic in it floats, out of its (taller) box he falls
HB_FAN     = $3D10A6
HB_FANT    = $3D10AC
ngp_3D10B2: call go_on
            dw .run
.run:       call obj_offkill
            ld hl, HB_FAN & $FFFF
            call .box
            ret nc
            ld a, [death]                   ; Plr_StartFan
            and a
            ret nz
            ld b, PS_FFLOAT
            call ps_is
            ret z
            ld a, PS_FSTART
            call ps_set
            call ps_tie
            call go_next
            dw .in
.in:        ld hl, HB_FANT & $FFFF
            call .box
            ret c
            call ps_leave
            call go_next
            dw .run
.box:       ld b, HB_FAN >> 16
            ld a, $2E
            call ar_set3
            jp o_touch
; the player tied to this object
ps_tie:     ldh a, [oz]
            ld [P_40], a
            ldh a, [oz + 1]
            ld [P_40 + 1], a
            ret

; ---- Obj73: the wind that blows Sonic left
HB_WIND    = $3F4208                        ; (HbBdy_3D110C begins as a list's end does: build.py syn_chunk)
ngp_3D1112: ld hl, HB_WIND & $FFFF
            ld b, HB_WIND >> 16
            ld a, $2E
            call ar_set3
            call go_on
            dw .run
.run:       call obj_offkill
            call px_rel                     ; (a box of 256 x 256: the middle and well outside told from the
            call .ax                        ;   distance alone)
            ret c
            push af
            call py_rel
            call .ax
            pop bc
            ret c
            or b
            jr z, .in
            call o_touch
            ret nc
.in:        ld a, [PL + $30]
            and a
            ret z
            ld a, [death]                   ; Plr_FanPush
            and a
            ret nz
            ld b, PS_XHOLD
            call ps_is
            ret z
            ld b, PS_XGRAB
            call ps_is
            ret z
            ld a, 2
            ld [P_HURT], a
            ld b, PS_WBLOWN
            call ps_is
            ret z
            ld a, PS_WSTART
            jp ps_set
; HL (a distance) -> A 0: within 104, 1: between; carry: over 160
.ax:        ld de, 160
            add hl, de
            ld a, h
            cp 2
            jr nc, .o
            and a
            ld a, l
            jr z, .lo
            cp 8
            jr c, .i
            cp 64
            jr nc, .o
.b:         ld a, 1
            and a
            ret
.lo:        cp 56
            jr c, .b
.i:         xor a
            ret
.o:         scf
            ret

; ---- Obj74: four boxes in the wind that Sonic can hold on to; after 60 steps, or let go, they fly off one by one
HB_BOX     = $3D1144
BOXANI     = $3D114A
BOXANI2    = $3D1164
BOXANI3    = $3D116A
ngp_3D11C2: call rset
            db $14, $10, $0E, 0, $0F, $10, $FF
            call .pals
            ld hl, HB_BOX & $FFFF
            ld b, HB_BOX >> 16
            ld a, $2E
            call ar_set3
            call scr3
            dw BOXANI & $FFFF
            db BOXANI >> 16
            call go_on
            dw .run
.run:       call obj_offkill
            call o_anim
            call o_touch
            ret nc
            ld a, [death]                   ; Obj74_GrabPlr
            and a
            ret nz
            ld b, PS_WBLOWN
            call ps_is
            ret nz
            ld a, PS_XGRAB
            call ps_set
            call ps_tie
            ld a, $3E
            call ozf
            ld [hl], $3C
            call go_next
            dw .held
.held:      call o_anim
            call on_me
            jr nc, .brk
            ld a, $3E
            call tdec
            ret nz
            xor a
            ld [P_40], a
            ld [P_40 + 1], a
.brk:       ld a, $0E
            call ozf
            ld [hl], $0A
            ld bc, $08E8                    ; (B up, C across)
            ld a, 10
            call .one
            ld bc, $F8E8
            ld a, 7
            call .one
            ld bc, $08F8
            ld a, 4
            call .one
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            call obj_deact
            ld a, $12
            call .m8
            ld a, $16
            call .m8
            ld a, $3E
            call ozf
            ld [hl], 1
            ld hl, $8D
            call snd_play
            call go_next
            dw .box
.m8:        push af
            call og16
            ld de, -8
            add hl, de
            ld d, h
            ld e, l
            pop af
            jp os16
.one:       push af
            push bc
            ld hl, .box
            ld a, OBJ3B
            call obj_newa
            pop bc
            jr c, .no
            call ar_cpos
            pop af
            ld c, a
            ld a, e
            or $3E
            ld l, a
            ld h, d
            ld [hl], c
            call cset
            db $0E, 9, $0F, $10, $FF
            ret
.no:        pop af
            ret
.pals:      call ab_palc0
            ld hl, $C7
            ld a, 1
            jp o_pal
.box:       call .pals                      ; ABBox_Flying
            call scr3
            dw BOXANI2 & $FFFF
            db BOXANI2 >> 16
            call go_on
            dw .dly
.dly:       call o_anim
            ld a, $3E
            call tdec
            ret nz
            ld [hl], $3C
            call scr3
            dw BOXANI3 & $FFFF
            db BOXANI3 >> 16
            ld de, -$A00
            ld a, $1A
            call os16
            call go_next
            dw .fly
.fly:       ld a, $1A
            call og16
            ld de, -$80
            add hl, de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            call obj_addspd
            call o_anim
            ld a, $3E
            call tdec
            ret nz
            jp obj_kill

; ---- Obj75: the hidden turret: opens once in view (its script opens out a part and lets it shoot), a shot a second
; straight ahead. +3E the shot's wait, +3F shooting, +41 facing left
TURANI     = $3E3D1C
TURPART    = $3E3D60
TURSHOT    = $3E3D80
ngp_3E3B9A: call rset
            db $14, $10, $0E, $4C, $0F, 4, $3E, 1, $3F, 0, $41, 0, $FF
            call px_rel                     ; (the player's X - its X <= 0: left)
            jr c, .l
            ld a, h
            or l
            jr nz, .r
.l:         call rset
            db $14, $90, $41, 1, $FF
.r:         call go_on
            dw .wt
.wt:        ld bc, 0                        ; ChkObjInView
            ld d, b
            ld e, b
            call in_scr
            jr nc, .run
            call scr3
            dw TURANI & $FFFF
            db TURANI >> 16
            call go_on
            dw .run
.run:       ld a, $3F
            call og8
            dec a
            jr nz, .ns
            ld a, $3E
            call tdec
            jr nz, .ns
            ld [hl], $3C
            call .shot
.ns:        call obj_offkill
            call b_coll
            jp o_anim
.shot:      ld hl, proj_ang
            ld a, OBJB
            call obj_newa
            ret c
            ld a, $14
            call og8
            ld bc, $FC0C
            rla
            jr nc, .sr
            ld c, -$0C
.sr:        call ar_cpos
            ld a, $14
            call og8
            and $C0
            xor $10
            ld b, a
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], b
            call cset
            db $10, 0, $18, $80, $19, 3, $38, $33, $39, 1, $3A, $FF, $3B, $FF, $3E, $FF, $3F, $FF
            db $0E, 0, $0F, 9, $40, TURSHOT & 255, $41, (TURSHOT >> 8) & 255, $42, TURSHOT >> 16, $FF
            ret
; (its opening script calls these) shooting from now on; the part it opens out
ngp_3E3C92: ld e, 1
            ld a, $3F
            jp os8
ngp_3E3C97: ld hl, .part
            ld a, OBJ3B
            call obj_newa
            ret c
            ld a, $14
            call og8
            ld b, a
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], b
            ret
.part:      ld hl, $133
            xor a
            call o_pal
            ld hl, $134
            ld a, 1
            call o_pal
            call rset
            db $0E, $E8, $0F, 3, $FF
            ld a, 8
            call og16
            push hl
            ld de, $12
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $12
            call os16
            pop hl
            ld de, $16
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $16
            call os16
            call scr3
            dw TURPART & $FFFF
            db TURPART >> 16
            call go_on
            dw .prun
.prun:      ld a, 8                         ; until the turret is gone (its program another one: destroyed)
            call og16
            ld a, [hl+]
            cp low(ngp_3E3B9A.run)
            jp nz, obj_kill
            ld a, [hl]
            cp high(ngp_3E3B9A.run)
            jp nz, obj_kill
            jp o_anim

; ---- Obj76: a platform that runs entry +6 px up (+7 = 1) or down, a pixel a step, vanishes and starts again. +3E
; the middle of its run (its place for the unload), +40 its height, +42 the steps left, +44 the run
ngp_3E3DAA: call rset
            db $14, $10, $0E, 0, $0F, $20, $1A, 0, $1B, 0, $1C, 0, $1D, 1, $FF
            ld hl, $141
            ld a, 1
            call o_pal
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $44
            call os8
            ld a, [t_ent + 6]               ; half its run
            srl a
            ld e, a
            ld d, 0
            ld a, [t_ent + 7]
            and a
            jr nz, .up
            ld a, $1D
            call ozf
            ld [hl], $FF
            ld a, [t_ent + 6]               ; (-run >> 1: rounded down)
            cpl
            inc a
            ld e, a
            ld d, $FF
            jr nz, .n0
            ld d, 0
.n0:        sra d
            rr e
.up:        ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $3E
            call os16
.rst:       ld a, $42
            call ozf
            ld [hl], 2
            call go_on
            dw .hid
.hid:       ld a, $42
            call tdec
            ret nz
            ld [hl], 3
            ld b, $28
            call .pal
            ld a, $40
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call go_set
            dw .app
            jr .sol
.app:       call o_anim
            ld a, $42
            call tdec
            jr nz, .sol
            ld b, $27
            call .pal
            ld a, $44
            call og8
            ld e, a
            ld a, $42
            call os8
            call go_set
            dw .mov
            jr .sol
.mov:       call o_anim
            call obj_addspd
            ld a, $42
            call tdec
            jr nz, .sol
            ld [hl], 3
            ld b, $28
            call .pal
            call go_set
            dw .van
            jr .sol
.van:       call o_anim
            ld a, $42
            call tdec
            jr nz, .sol
            call go_set
            dw .rst
.sol:       ld a, 1                         ; Obj76_Solid
            call pb_add
            ld a, $16
            call og16
            push hl
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call obj_blk
            pop de
            jr c, .out
            ld a, $16
            jp os16
.out:       call obj_deact
            jp obj_kill
.pal:       ld a, b
            call og8
            ld e, a
            ld a, $26
            jp os8

; ---- Obj77: the propeller: hurts; its sound once a second for all of them (AB_PSND: the time of the last)
AB_PSND    = $DCF2                          ; (WRAM 6, 2)
ngp_3E3FDE: call rset
            db $14, $18, $0E, $64, $0F, $20, $FF
            call go_on
            dw .run
.run:       ld a, 6
            ldh [rSVBK], a
            ld a, [AB_PSND]
            ld e, a
            ld a, [AB_PSND + 1]
            ld d, a
            ld a, 4
            ldh [rSVBK], a
            ld a, [g_timer]
            sub e
            ld e, a
            ld a, [g_timer + 1]
            sbc d
            jr nz, .due
            ld a, e
            cp 60
            jr c, .q
.due:       ld bc, $3008
            ld de, $18
            call in_scr
            jr nc, .q
            ld hl, $CB
            call snd_play
            ld a, 6
            ldh [rSVBK], a
            ld a, [g_timer]
            ld [AB_PSND], a
            ld a, [g_timer + 1]
            ld [AB_PSND + 1], a
            ld a, 4
            ldh [rSVBK], a
.q:         call o_anim
            call o_hurt
            jp obj_offkill

; ---- Obj78: the rocket's flame (drawn by the level's palettes): burns for the first 96 steps of the zone's 160 (ctr_a);
; +44 half its width. Its box: build.py syn_chunk (the length, entry +6)
SYNFLM     = $3F4180
ngp_3E3ED8: call o_ent
            ld a, [t_ent + 6]
            add a, a
            ld c, a
            add a, a
            add a, c                        ; (6 bytes each)
            add a, low(SYNFLM)
            ld l, a
            ld a, high(SYNFLM & $FFFF)
            adc a, 0
            ld h, a
            ld b, SYNFLM >> 16
            ld a, $32
            call ar_set3
            ld a, [t_ent + 6]
            swap a
            and $F0
            and $7F
            ld e, a
            ld a, $44
            call os8
            ld d, 0
            ld a, $12
            call og16
            add hl, de
            ld de, -15
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call og16
            ld de, -$14
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call rset
            db $14, $10, $FF
            call go_on
            dw .run
.run:       ld a, [ctr_a]
            and a
            jr nz, .q
            ld a, $44
            call og8
            ld e, a
            ld d, 0
            ld hl, $10
            add hl, de
            ld d, h
            ld e, l
            ld bc, $2000
            call in_scr
            jr nc, .q
            ld hl, $B8
            call snd_play
.q:         ld a, [ctr_a]
            cp $60
            call c, o_hurt
            jp obj_offkill

; ---- Obj79: a platform sliding out and in by the zone's second counter (ctr_b, of 152) and its phase (entry +6 x 38):
; +40 its frame (for its script), solid on top only while out
ngp_3E4062: call rset
            db $14, $10, $0E, $9C, $0F, $1F, $FF
            call o_ent
            ld a, [t_ent + 6]
            ld b, a
            xor a
            inc b
            jr .m
.ml:        add a, $26
.m:         dec b
            jr nz, .ml
            ld e, a
            ld a, $3E
            call os8
            call .frm
            call go_on
            dw .run
.run:       call o_anim
            call .frm
            and a
            ld a, 1
            call nz, pb_add
            jp obj_offkill
.frm:       ld a, $3E                       ; Obj79_GetFrame -> A: solid
            call og8
            ld b, a
            ld a, [ctr_b]
            add a, b
            jr c, .w
            cp $98
            jr c, .n
.w:         sub $98
.n:         ld hl, ab_79f
.l:         cp [hl]                         ; (limits: words below 256)
            inc hl
            inc hl
            jr c, .f
            inc hl
            inc hl
            jr .l
.f:         ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, $40
            call os8
            ld a, d
            ret
ab_79f:     incbin_bytes AB_79F

; ---- the objects' palettes: the NGPC has 16 sprite palettes, the Game Boy Color 4 for the objects (GBC OBJ palettes
; 4-7, Sonic's 0-3). An object that finds no slot free takes one none of whose users is near the view, else borrows
; the loaded palette nearest in colour (bit 7); what it really wants is kept in PQ_WANT (WRAM 6: an id for each
; object's two slots, $FFFF none), and pq_tune gives it its own colours as soon as a slot can be had
PQ_WANT    = $DC80                          ; (112 bytes, after FD_BUF)
PQ_SUM     = $DCF6                          ; (2) pq_same
PQ_CNT     = $DCF8                          ; (1)
PQ_NEXT    = $DCF0                          ; (2) the record pq_tune looks at next (its +27; 0: the first)
; the current object's +27 + pa_s -> HL
pq_slot:    ld a, [pa_s]
            add a, $27
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ret
; HL = a record's +27 / +28 -> HL its place in PQ_WANT (A changed)
pq_ent:     ld a, l                         ; (index = (HL - OBJS) / 128, times 4, + 2 for +28)
            add a, a
            ld a, h
            rla
            sub ($D1 * 2) & 255
            add a, a
            add a, a
            bit 3, l                        ; (+28)
            jr z, .a
            add a, 2
.a:         add a, low(PQ_WANT)
            ld l, a
            ld h, high(PQ_WANT)
            ret
; (chaos.s) the current object's palette slot D ($27, with it the default +26, / $28) := B, a fixed OBJ palette | $80: as
; one of Sonic's, no share kept, never changed by pq_tune
pq_fix:     ldh a, [oz + 1]
            ld h, a
            ldh a, [oz]
            or d
            ld l, a
            ld [hl], b
            ld a, d
            cp $27
            jr nz, .s
            dec l
            ld [hl], b
            inc l
.s:         ld de, $FFFF
; its wanted id := DE (HL: the record's +27 / +28, kept)
pq_put:     push hl
            call pq_ent
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld a, e
            ld [hl+], a
            ld [hl], d
            pop af
            ldh [rSVBK], a
            pop hl
            ret
; (objs.s hud_yld) the HUD (the current object) gives its palette away
pq_hud:     xor a
            call pal_rem
            ldh a, [oz + 1]
            ld h, a
            ldh a, [oz]
            or $27
            ld l, a
            ld a, $80
            ld [hl-], a
            ld [hl+], a
            ld a, $80 + 60
            ld [hud_yl], a
            ld de, 8
            jr pq_put
; its wanted id -> DE
pq_get:     push hl
            call pq_ent
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop af
            ldh [rSVBK], a
            pop hl
            ret
; (obj2.s pal_add) the palette pa_id for the current object's slot pa_s, which is free
pq_add:     ld a, [pa_id]
            ld l, a
            ld a, [pa_id + 1]
            ld h, a
            ld a, 65                        ; (a new object: taken as in the view)
            ld [ps_k], a
            call pal_son                    ; (colours equal to one of Sonic's palettes: his, no slot taken)
            jr nc, .ns
            or $80
            ld b, a
            call pq_slot
            ld de, $FFFF
            call pq_put
            ld a, b
            jr .set
.ns:        call pq_find
            jr c, .own
            call pal_near                   ; (the nearest, borrowed; counted, so the slot is not given to another id
            call pal_cnt                    ;   while the borrower shows it)
            or $80
            ld b, a
            ld a, [pa_id]
            ld e, a
            ld a, [pa_id + 1]
            ld d, a
            call pq_slot
            call pq_put
            ld a, b
            jr .set
.own:       ld b, a
            call pq_slot
            ld a, b
.set:       ld [hl], a
            ld c, a
            ld a, l
            and $80
            or $26
            ld l, a
            ld [hl], c
            ret
; the palette pa_id in a slot of its own, counted -> carry, A the GBC palette (4-7); no carry: none to be had
pq_find:    call .f0
            ret c
            ld a, [hud_yl]                  ; (none: the HUD asked for its own, objs.s hud_yld; without one: not to
            rlca                            ;   take one for a time)
            jr c, .fw
            and a
            ret nz
            ld a, [hud_kp]
            rlca
            ld a, 6
            jr nc, .fs
.fw:        ld a, $80 + 60
.fs:        ld [hud_yl], a
            and a
            ret
.f0:        ld a, [pa_id]
            ld e, a
            ld a, [pa_id + 1]
            ld d, a
            and a
            jr nz, .go
            ld a, e                         ; (the rings', with Gigantic Angel: none, objs.s pal_nearc)
            cp $1B
            jr nz, .go
            ldh a, [bo_v]
            bit 4, a
            ret nz
.go:
            ld hl, pal_ids                  ; loaded?
            ld c, 4
.f:         ld a, [hl+]
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr z, .got
.n:         inc hl
            inc hl
            inc c
            ld a, c
            cp 8
            jr nz, .f
            ld hl, pal_ids + 2              ; a free one?
            ld c, 4
.g:         ld a, [hl]
            and a
            jr z, .new
            inc hl
            inc hl
            inc hl
            inc c
            ld a, c
            cp 8
            jr nz, .g
.st:        call .w                         ; one none of whose owners is near the view; for an object in the view
            ret c                           ;   (ps_k 65) then one of none in it
            ld a, [ps_k]
            rrca
            ret nc
            ld a, 24
            ld [ps_k], a
.w:         call pq_used
            ld c, 4
.s:         srl d
            jr c, .sn
            ld a, [ln_on]
            cp c
            jr nz, .take
.sn:        inc c
            ld a, c
            cp 8
            jr nz, .s
            and a
            ret
.take:      ld a, c
            ld [pa_slot], a
            call pq_rec
            ld a, [pa_slot]
            ld c, a
            sub 4
            ld l, a
            add a, a
            add a, l
            add a, low(pal_ids) + 2
            ld l, a
            ld a, high(pal_ids)
            adc a, 0
            ld h, a
            ld a, [pa_id]
            ld e, a
            ld a, [pa_id + 1]
            ld d, a
.new:       dec hl                          ; (HL: its count)
            ld [hl], d
            dec hl
            ld [hl], e
            push hl
            push bc
            ld a, e
            ld b, d
            ld d, h
            ld e, l
            ld h, b
            ld l, a
            call pal_ld_r                   ; (HL id -> the palette of DE's entry)
            pop bc
            pop hl
            inc hl
.got:       inc hl
            inc [hl]
            ld a, c
            scf
            ret
; the palettes in use, for the asker of pa_id (WRAM 4): D bits 0-3 the slots 4-7 with a user near the view (the margin
; ps_k: pq_near). A borrower that wants pa_id does not count (it gets it with the asker), nor one of a palette
; without an owner any more (it gets the nearest again in its turn). One pass over the objects
pq_used:    xor a
            ld [ps_hud], a                  ; (the slots with a borrower near)
            ld d, a                         ; D: an owner near, E: an owner
            ld e, a
            ld hl, OBJS + $27
            ld b, NOBJ
.l:         ld a, [hl+]
            ld c, [hl]
            dec l
            and $3C                         ; (one of 4-7 in either?)
            cp 4
            jr z, .in
            ld a, c
            and $3C
            cp 4
            jr z, .in
.n:         ld a, l
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            ld a, [ps_hud]                  ; (borrowers only where there is an owner)
            and e
            or d
            ld d, a
            xor a
            ld [ps_hud], a
            ret
.in:        ld a, [ps_hud]                  ; (its slots known as in use by now: the rings of a hit, all with one)
            and e
            or d
            ld c, a
            call .kn
            jr nz, .i2
            inc l
            call .kn
            dec l
            jr z, .n
.i2:        push de
            call pq_near
            pop de
            sbc a, a
            ld c, a                         ; C: $FF near
            call .r
            inc l
            call .r
            dec l
            jr .n
.kn:        ld a, [hl]                      ; Z: the slot at HL is in C, or none of 4-7
            and $3C
            cp 4
            jr nz, .kz
            ld a, [hl]
            and 3
            push hl
            add a, low(.bit)
            ld l, a
            ld a, high(.bit)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            bit 7, [hl]                     ; (an owner is looked at: E)
            jr z, .ko
            and c
            jr z, .k1
.kz:        xor a
            ret
.ko:        and e
            and c
            jr nz, .kz
.k1:        inc a
            ret
.r:         ld a, [hl]                      ; the slot at HL
            and $3C
            cp 4
            ret nz
            ld a, [hl]
            and 3
            push hl
            add a, low(.bit)
            ld l, a
            ld a, high(.bit)
            adc a, 0
            ld h, a
            ld a, [hl]
            pop hl
            bit 7, [hl]
            jr nz, .b
            push af
            or e
            ld e, a
            pop af
            and c
            or d
            ld d, a
            ret
.b:         and c
            ret z
            push de
            push af
            call pq_get
            pop af
            ld c, a
            ld a, [pa_id]
            cp e
            jr nz, .bs
            ld a, [pa_id + 1]
            cp d
            jr z, .bx
.bs:        ld a, [ps_hud]
            or c
            ld [ps_hud], a
.bx:        pop de
            ld c, $FF
            ret
.bit:       db 1, 2, 4, 8
; the record HL points into: near the view (64 px)? carry: yes; an object in screen places (X under 256): always; an
; empty record: no (HL, BC kept)
pq_near:    push hl
            push bc
            ld a, l
            and $80
            ld l, a
            ld a, [hl+]
            or [hl]
            jr z, .no
            ld a, l
            or $13
            ld l, a
            ld a, [hl-]
            and a
            jr z, .yes
            ld d, a
            ld e, [hl]
            ld a, [cam_x]
            ld c, a
            ld a, [cam_x + 1]
            ld b, a
            call .sub
            ld b, 160
            call .rel                       ; X - camera + 64 under 288
            jr nc, .no
            ld a, l
            and $80
            or $16
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [scam_y]
            ld c, a
            ld a, [scam_y + 1]
            ld b, a
            call .sub
            ld b, 144
            call .rel                       ; Y (up) - camera + 64 under 272
            jr nc, .no
.yes:       scf
.no:        pop bc
            pop hl
            ret
.sub:       ld a, e
            sub c
            ld e, a
            ld a, d
            sbc a, b
            ld d, a
            ret
.rel:       ld a, [ps_k]                    ; DE (the place in the view) + the margin, under B + twice it? carry
            ld c, a
            add a, e
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            ld a, c
            add a, a
            add a, b
            ld c, a
            ld a, 0
            adc a, 0
            ld b, a
            ld a, e
            sub c
            ld a, d
            sbc a, b
            ret
; palette pa_slot (4-7) goes to another id: its owners are borrowers from now on, its id kept as what they want; its
; count: all its users
pq_rec:     ld a, [pa_slot]
            sub 4
            ld l, a
            add a, a
            add a, l
            add a, low(pal_ids)
            ld l, a
            ld a, high(pal_ids)
            adc a, 0
            ld h, a
            push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [pa_slot]
            ld c, a
            ld hl, OBJS + $26
            ld b, NOBJ
.l:         ld a, [hl]
            cp c
            jr nz, .a
            set 7, [hl]
.a:         inc l
            ld a, [hl]
            cp c
            call z, .o
            inc l
            ld a, [hl]
            cp c
            call z, .o
            ld a, l
            add a, $7E
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            pop hl
            ret
.o:         set 7, [hl]
            jp pq_put
; every 4th step (game.s): one borrower in the view (else one near it) gets its own colours, when a slot can be had
pq_tune:    ld bc, $0304                    ; (each 4th step; with a boss each 8th: in turn those in the view, those near)
            ldh a, [bo_v]
            and a
            jr z, .g
            ld bc, $0708
.g:         ld a, [fc_tick]
            and b
            ret nz
            ldh a, [in_step]                ; (a heavy step, its second frame well begun: not in this one)
            dec a
            jr z, .g1
            ldh a, [rLY]
            cp 48
            ret nc
.g1:        ld a, 4
            ldh [rSVBK], a
            ld a, [fc_tick]
            and c
            ld b, NOBJ
            jr nz, .go
            xor a                           ; first every borrower whose own colours are loaded by now: they are his at once
            ld [ps_hud], a
            ld hl, OBJS + $27
.q:         ld a, [hl+]
            bit 7, a
            jr z, .q1
            bit 6, a                        ; (borrowed, not lent; not $FF, none)
            jr nz, .q1
            dec l
            call .own
            inc l
.q1:        ld a, [hl]
            bit 7, a
            jr z, .q2
            bit 6, a
            call z, .own
.q2:        ld a, l
            add a, $7F
            ld l, a
            jr nc, .q3
            inc h
.q3:        dec b
            jr nz, .q
            ld a, [ps_hud]                  ; (no borrower: done)
            and a
            jp z, .qx
            xor a
            ld [ps_hud], a
            ldh a, [bo_v]                   ; (with a boss, a search in vain not again for a second while the same
            and a                           ;   palettes are loaded)
            jr z, .qs
            call pq_same
            jp c, .qx
.qs:        ld b, NOBJ | $80                ; (bit 7: those in the view)
.go:        ld a, 6                         ; (the record after the last one tried: one search a time)
            ldh [rSVBK], a
            ld hl, PQ_NEXT
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            jr nz, .st
            ld hl, OBJS + $27
.st:        ld a, 4
            ldh [rSVBK], a
.l:         ld a, [hl+]
            bit 7, a
            jr z, .b
            bit 6, a
            jr nz, .b
            dec l
            call .try
            jr c, .done
            inc l
.b:         ld a, [hl-]
            bit 7, a
            jr z, .n
            bit 6, a
            jr nz, .n
            inc l
            call .try
            dec l
            jr c, .done
.n:         ld a, l                         ; (.nx, but at the last of a page)
            rla
            jr c, .n1
            set 7, l
            jr .n2
.n1:        call .nx
.n2:        dec b
            ld a, b
            and $7F
            jr nz, .l
            jr .e
.done:      call .nx
.e:         ld d, h
            ld e, l
            ld a, 6
            ldh [rSVBK], a
            ld hl, PQ_NEXT
            ld a, e
            ld [hl+], a
            ld [hl], d
.qx:        ld a, 1
            ldh [rSVBK], a
            ret
.nx:        ld a, l                         ; the next record (round)
            and $80
            or $27
            add a, $80
            ld l, a
            ret nc
            inc h
            ld a, h
            cp high(OBJS + NOBJ * $80)
            ret nz
            ld h, high(OBJS)
            ret
; HL: a borrowed slot: the id it wants loaded? .try gives it that (HL, B kept)
.own:       ld a, 1
            ld [ps_hud], a
            call pq_get
            push hl
            ld hl, pal_ids
            ld c, 4
.w:         ld a, [hl+]
            cp e
            ld a, [hl+]
            jr nz, .w1
            cp d
            jr z, .w2
.w1:        inc hl
            dec c
            jr nz, .w
            pop hl
            ret
.w2:        pop hl
; HL: a borrowed slot -> carry: seen to (or no use looking on in this step)
.try:       call pq_get
            ld a, d
            inc a
            ret z                           ; (Sonic's own colours: as it should be; carry clear)
            ld a, d                         ; the HUD ($8): only a palette nobody has
            and a
            jr nz, .ob
            ld a, e
            cp 8
            jr nz, .ob
            ld a, [hud_yl]
            and a
            ret nz
            push hl
            ld hl, pal_ids + 2
            ld c, 4
.hf:        ld a, [hl+]
            and a
            jr z, .hg
            inc hl
            inc hl
            dec c
            jr nz, .hf
            pop hl
            ret
.hg:        pop hl
.ob:        ld a, 24                        ; in the view?
            ld [ps_k], a
            call .nr
            ld a, 65
            jr c, .see
            bit 7, b
            ret nz
            ld a, 64
            ld [ps_k], a
            call .nr
            ret nc
            ld a, 64
.see:       ld [ps_k], a
            push hl
            push bc
            ld a, e
            ld [pa_id], a
            ld a, d
            ld [pa_id + 1], a
            ld b, h                         ; (its own share given back first: the last user's slot is free for it)
            ld c, l
            call .cnt
            jr c, .s0
            dec [hl]
.s0:        push bc
            call pq_find
            pop bc
            jr nc, .fail
            ld e, a                         ; E: the new one
            ld h, b
            ld l, c
.put:       ld d, [hl]
            ld [hl], e
            ld a, l
            and $80
            or $26
            ld l, a
            ld a, [hl]
            cp d
            jr nz, .x
            ld [hl], e
.x:         pop bc
            pop hl
            scf
            ret
.fail:      ld h, b                         ; (none: the nearest of the colours loaded now; not again and again while
            ld l, c                         ;   the same are loaded)
            push hl
            call pq_same
            pop hl
            ld a, [hl]
            jr c, .kp
            push hl
            call pal_near
            pop hl
.kp:        push hl
            call pal_cnt
            or $80
            pop hl
            ld e, a
            jr .put
.nr:        push de
            call pq_near
            pop de
            ret
; the count of the palette slot BC (a record's +27 / +28) shows -> HL; carry: one of Sonic's
.cnt:       ld a, [bc]
            and $3F
            sub 4
            ret c
            ld l, a
            add a, a
            add a, l
            add a, low(pal_ids) + 2
            ld l, a
            ld a, high(pal_ids)
            adc a, 0
            ld h, a
            and a
            ret
; carry: the palettes loaded are those of the last 6 calls (PQ_SUM: a sum of their ids, PQ_CNT the calls left)
pq_same:    ld hl, pal_ids
            ld de, 0
            ld c, 4
.l:         ld a, [hl+]
            add a, e
            rlca
            ld e, a
            ld a, [hl+]
            add a, d
            rlca
            add a, e
            ld d, a
            inc hl
            dec c
            jr nz, .l
            ldh a, [rSVBK]
            push af
            ld a, 6
            ldh [rSVBK], a
            ld hl, PQ_SUM
            ld a, [hl]
            ld [hl], e
            inc l
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr z, .s
.n:         ld [hl], d
            inc l
            ld [hl], 6
            dec l
.s:         inc l
            ld a, [hl]
            sub 1                           ; (carry: none left)
            jr c, .x
            ld [hl], a
.x:         pop de                          ; (the flags kept)
            ld a, d
            ldh [rSVBK], a
            ret
; ---- (spr.s spr_build) the OAM after Sonic: each request's frame, if ready (DE = the next OAM entry). More sprites than
; the 40: those over it are made too, and take the places from entry SO_X0 on in the picture between (OAMMID), the
; step's own picture keeping what was there: each of them shows in every other picture (30 times a second, on the Color's
; screen nearly steady), nothing is gone for longer. More than fit there too (SO_EX): every other step the second half
; of the requests first (from an object's first request: ospr.s fc_own)
SO_EX      = $DDA2                          ; (WRAM 6, after hud_rb)
SO_X0      = 160 - 12 * 4
so_objs:    ld a, 6
            ldh [rSVBK], a
            ld hl, SO_EX
            ld b, [hl]
            ld [hl], 0
            ld a, 1
            ldh [rSVBK], a
            ld a, [sprq_n]
            ld c, a
            ld hl, SPRQ
            ld a, b
            and a
            jr z, .all
            ld a, [g_timer]
            rra
            jr nc, .all
            ld a, 4
            ldh [rSVBK], a
            ld a, c
            and $FE
            add a, a
            add a, a
            add a, low(SPRQ) + 7            ; (request n / 2's palette byte: its object, bits 3-7)
            ld l, a
            ld b, [hl]
.al:        ld a, l
            cp 8
            jr c, .al0
            sub 8
            ld l, a
            ld a, [hl]
            xor b
            and $F8
            jr z, .al
            ld a, l
            add a, 8
            ld l, a
.al0:       ld a, 1
            ldh [rSVBK], a
            ld a, l
            and $F8
            ld l, low(SPRQ)
            sub l
            rrca
            rrca
            rrca
            ld b, a                         ; (its number)
            push bc
            ld a, c
            ld [so_n], a
            cp b
            ld a, b
            call nz, spr_qi_r
            pop bc
            ld c, b
            ld hl, SPRQ
.all:       ld a, c
            call spr_q_r
            ld a, e
            cp 160
            ret c
            ld a, [so_n]                    ; full: a request cut (s_cnt bit 7), or some not begun
            ld b, a
            ld a, [so_i]
            ld c, a
            ldh a, [s_cnt]
            rla
            jr nc, .nc
            ld a, c
            and a
            jr z, .nc
            dec c
.nc:        ld a, c
            cp b
            ret nc
            ld b, 6                         ; the step's entries from SO_X0 on aside, those over in their place, for the
            call .cp                        ;   picture between only (mid_seg)
            push bc
            ld e, SO_X0
            ld a, c
            ld hl, SPRQ
            call spr_qi_r
            pop bc
            ld a, e
            cp 160
            jr c, .fit
            ld a, 6
            ldh [rSVBK], a
            ld [SO_EX], a
.fit:       ld b, 0
.cp:        ld a, 6                         ; B <> 0: OAMBUF from SO_X0 -> HUD_TMP, 0: back; WRAM 1, E 160
            ldh [rSVBK], a
            ld hl, HUD_TMP
            ld de, OAMBUF + SO_X0
            ld a, b
            and a
            jr z, .b
.a:         ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, e
            cp 160
            jr c, .a
            jr .r
.b:         ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, e
            cp 160
            jr c, .b
.r:         ld a, 1
            ldh [rSVBK], a
            ret
ar_end:

; ---- PathMove_Delay's sprite (Spr_03BA_60BE, priority $1000: behind him): while Sonic waits in one of Gigantic
; Angel's tubes, a column of light on him in every other step (from the tube's object, objs.s ngp_39FB34)
tub_sp:     ld a, [PL]
            cp low(p_pathr)
            ret nz
            ld a, [PL + 1]
            cp high(p_pathr)
            ret nz
            ld a, [P_INV2]
            rra
            ret nc
            ld hl, scam_x
            ld a, [P_X]
            sub [hl]
            ld [o_sx], a
            inc hl
            ld a, [P_X + 1]
            sbc [hl]
            ld [o_sx + 1], a
            ld hl, P_Y                      ; (Y up: the camera's + 151 - his)
            ld a, [scam_y]
            sub [hl]
            ld c, a
            inc hl
            ld a, [scam_y + 1]
            sbc [hl]
            ld b, a
            ld hl, 151
            add hl, bc
            ld a, l
            ld [o_sy], a
            ld a, h
            ld [o_sy + 1], a
            ld de, $60BE
            ld c, 0                         ; (Sonic's first palette)
            ld a, $10
            jp o_putspr
