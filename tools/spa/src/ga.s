; ==== Gigantic Angel (zone_gigantic_angel.c, badniks.c): its objects, after ar.s in the same bank (its helpers), from
; what the original's routines do. ctr_a: the zone's counter (word_6930, 0-271: game.s lvl_tick)

; ---- helpers
; the word at A of the object -> DE
ogde:       call og16
            ld d, h
            ld e, l
            ret
; the object's word at A += DE
o_add16:    call ozf
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ret
; A (signed) -> DE
sexde:      ld e, a
            rla
            sbc a, a
            ld d, a
            ret
; A (signed) x 8 -> DE
sexde8:     call sexde
            push hl
            ld h, d
            ld l, e
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            pop hl
            ret
; HL / C -> HL (unsigned; C not 0), A the remainder
udiv:       xor a
            ld b, 16
.l:         add hl, hl
            rla
            jr c, .s
            cp c
            jr c, .n
.s:         sub c
            inc l
.n:         dec b
            jr nz, .l
            ret
; solid with its body box, B px across from its place (signed), flags C
sol_at:     ld a, $12
            call og16
            push hl
            ld a, b
            call sexde
            add hl, de
            ld d, h
            ld e, l
            push bc
            ld a, $12
            call os16
            pop bc
            ld a, c
            call pb_add
            pop de
            ld a, $12
            jp os16
; KillChildObjs: the objects this one made (of this bank's kinds), gone
kids_gone:  ld hl, OBJS + 2
            ld b, NOBJ
.l:         ld a, [hl]
            cp OBJ3B
            jr nz, .n
            push hl
            ld a, l
            add a, 6
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [oz]
            cp l
            jr nz, .x
            ldh a, [oz + 1]
            cp h
            jr nz, .x
            pop hl
            push hl
            dec l
            ld a, [hl-]
            or [hl]
            jr z, .x
            push bc
            call .zap
            pop bc
.x:         pop hl
.n:         ld de, $80
            add hl, de
            dec b
            jr nz, .l
            ret
.zap:       ldh a, [oz]
            push af
            ldh a, [oz + 1]
            push af
            ld a, l
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            push hl
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            pop hl
            xor a
            ld [hl+], a
            ld [hl], a
            pop af
            ldh [oz + 1], a
            pop af
            ldh [oz], a
            ret
; the player in front (its way), nearer than C px, within B / 2 px up or down (ChkPlrInFront): carry
in_front:   push bc
            call py_rel
            pop bc
            ld a, b
            srl a
            ld e, a
            ld d, 0
            add hl, de
            ld a, h
            and a
            ret nz
            ld a, l
            cp b
            ret nc
            push bc
            call px_rel
            push hl
            ld a, $14
            call og8
            pop hl
            rla
            call nc, ar_neg
            pop bc
            ld a, h
            and a
            ret nz
            ld a, l
            cp c
            ret

; ---- Obj4F: the piston: up and down by its script (+40 its push, +41 its height); at the push it throws the player on
; it straight up; its blast hurts. +3E its height at rest
ngp_3E08B8: ld a, $16
            call ogde
            ld a, $3E
            call os16
            call rset
            db $14, $10, $0E, $9C, $0F, $1F, $40, 0, $FF
            call go_on
            dw .run
.run:       call o_anim
            ld a, $41
            call og8
            add a, low(ga_pist)
            ld l, a
            ld a, high(ga_pist)
            adc a, 0
            ld h, a
            ld a, [hl]
            call sexde
            ld a, $3E
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $40
            call og8
            and a
            jr z, .np
            call on_me
            jr nc, .np
            ld a, [death]                   ; Obj4F_LaunchUp
            and a
            jr nz, .snd
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_YSP], a
            ld a, 15
            ld [P_YSP + 1], a
            ld a, low(p_board)
            ld [P_STATE], a
            ld a, high(p_board)
            ld [P_STATE + 1], a
.snd:       ld hl, $97
            call snd_play
.np:        ld a, $32
            call b_coll.any
            call nz, o_hurt
            call on_me
            ld a, 1
            jr c, .s
            ld a, $0D
.s:         call pb_add
            jp obj_offkill
ga_pist:    incbin_bytes GA_PIST

; ---- Obj50: the side spring (drawn by the level): throws the player up and to one side (entry +6), 8 px a step each
; way; its box 24 px x entry +7 (build.py syn_chunk)
SYNSPR     = $3F4220
ngp_3E0A6C: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $45
            call os8
            ld a, [t_ent + 7]
            ld hl, SYNSPR & $FFFF
            call syn6
            ld b, SYNSPR >> 16
            ld a, $2E
            call ar_set3
            call go_on
            dw .run
.run:       call o_touch
            jr nc, .off
            ld hl, $95
            call snd_play
            ld a, [death]                   ; Obj50_LaunchPlr
            and a
            jr nz, .off
            ld a, $45
            call og8
            and a
            ld a, 8
            jr z, .r
            ld a, -8
.r:         ld [P_XSP + 1], a
            xor a
            ld [P_XSP], a
            ld [P_YSP], a
            ld a, 8
            ld [P_YSP + 1], a
            ld a, PS_SPR3
            call ps_set
.off:       jp obj_offkill
; HL + 6 x A (A < 32)
syn6:       add a, a
            ld c, a
            add a, a
            add a, c
            add a, l
            ld l, a
            ret nc
            inc h
            ret
; Plr_SpringJump3: thrown by a spring, its animation in a loop (kept when on)
ps_spr3:    ld a, [P_MOVE]
            cp $0C
            jr z, .on
            ld hl, ANI_SPRING2L
            call ps_ani
.on:        ld hl, hb_unroll
            call ps1
            ld hl, set_air
            call ps1
            ld a, low(p_float)
            ld [P_STATE], a
            ld a, high(p_float)
            ld [P_STATE + 1], a
            ld hl, p_float
            jp ps1

; ---- Obj53: the arrow in a wall: every 68 steps of the zone's counter it shoots out 24 px to one of four ways in turn
; (entry +6 its phase), holds 20 steps and goes back
HB_ARRH    = $3E0BEF
HB_ARRV    = $3E0BF5
ngp_3E0AD4: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $42
            call os8
            call rset
            db $14, $10, $0E, $9C, $0F, $1F, $FF
.w0:        call go_on
            dw .wait
.wait:      ld a, [ctr_a + 1]
            and a
            jp nz, obj_offkill
            ld a, [ctr_a]
            ld b, 0
.d:         cp $1E
            jr z, .go
            sub $44
            jp c, obj_offkill
            inc b
            jr .d
.go:        ld a, $42
            call og8
            add a, b
            and 3
            ld e, a
            ld a, $44
            call os8
            ld a, e
            add a, a
            add a, low(ga_ways)
            ld l, a
            ld a, high(ga_ways)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld c, [hl]
            ld d, a
            ld b, e
            ld e, 0
            ld a, $1A
            call os16
            ld d, c
            ld a, $1C
            call os16
            bit 0, b
            ld hl, HB_ARRH & $FFFF
            jr nz, .h
            ld hl, HB_ARRV & $FFFF
.h:         ld b, HB_ARRH >> 16
            ld a, $32
            call ar_set3
            ld a, $43
            call ozf
            ld [hl], 4
            call go_on
            dw .shoot
.shoot:     call obj_addspd
            ld a, $43
            call tdec
            jr nz, .fr
            ld [hl], $14
            call go_on
            dw .hold
.hold:      ld a, $43
            call tdec
            jr nz, .fr
            ld [hl], 4
            call negx
            ld a, $1C
            call og16
            call ar_neg
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            call go_on
            dw .back
.back:      call obj_addspd
            ld a, $43
            call tdec
            jr z, .w0
.fr:        call o_anim
            call o_hurt
            jp obj_offkill
ga_ways:    incbin_bytes GA_WAYS

; ---- Obj54: the platform that slides 36 px one way and back, 20 steps' stop at each end. +18 its slide (8.8)
HB_GAP     = $3DA201
SPR_GAP    = $5F0A
ngp_3DA06C: call ga_pini
            call o_ent
            ld a, [t_ent + 6]
            and a
            ld a, 4
            jr z, .r
            ld a, -4
.r:         ld e, a
            ld a, $1B
            call os8
.turn:      call negx
            ld a, $3E
            call ozf
            ld [hl], 9
            call go_on
            dw .slide
.slide:     call .draw
            ld a, $1A
            call ogde
            ld a, $18
            call o_add16
            ld a, $3E
            call tdec
            jr nz, .sol
            ld [hl], $14
            call go_set
            dw .wait
            jr .sol
.wait:      call .draw
            ld a, $3E
            call tdec
            jr nz, .sol
            call go_set
            dw .turn
.sol:       ld a, $19
            call og8
            ld b, a
            ld c, $0F
            call sol_at
            jp obj_offkill
.draw:      ld a, $19
            call og8
            ld b, a
; the platform's sprite B px across
gap_draw:   ld c, 0
            ld de, SPR_GAP
            ld a, $10
            jp spr_at
ga_pini:    call rset
            db $14, $10, $0E, $9C, $0F, $0F, $18, 0, $19, 0, $1A, 0, $3E, 0, $FF
            ld hl, HB_GAP & $FFFF
            ld b, HB_GAP >> 16
            ld a, $2E
            jp ar_set3

; ---- Obj55: the platform in two halves: together while the player is higher than 16 px over it, else apart. +18 half
; their distance, +3E its step
ngp_3DA109: call ga_pini
            call go_on
            dw .run
.run:       ld a, $18
            call og8
            ld b, a
            push bc
            call gap_draw
            pop bc
            xor a
            sub b
            ld b, a
            call gap_draw
            call py_rel                     ; Obj55_PlrAbove
            ld de, -16
            add hl, de
            ld b, 1
            bit 7, h
            jr z, .a
            ld b, -1
.a:         ld a, $3E
            call ozf
            ld a, [hl]
            add a, b
            bit 7, a
            jr z, .p
            xor a
.p:         cp 7
            jr c, .q
            ld a, 6
.q:         ld [hl], a
            add a, low(ga_slide)
            ld l, a
            ld a, high(ga_slide)
            adc a, 0
            ld h, a
            ld e, [hl]
            ld a, $18
            call os8
            ld b, e
            ld c, $0F
            push bc
            call sol_at
            pop bc
            xor a
            sub b
            ld b, a
            call sol_at
            jp obj_offkill
ga_slide:   incbin_bytes GA_SLIDE

; ---- Obj56 / Obj57: the platforms that rise / sink once stood on, entry +6 x 8 px, 2 px a step; the sinking one
; vanishes entry +8 px down (30 steps' flicker). +40 the range, +3E the depth, +44 its Y, +4A rising
ngp_3DA720: ld e, 1
            jr lift
ngp_3DA65C: ld e, 0
lift:       ld a, $4A
            call os8
            call o_ent
            ld a, [t_ent + 6]
            ld l, a
            ld a, [t_ent + 7]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld a, [t_ent + 8]
            ld e, a
            ld a, [t_ent + 9]
            ld d, a
            ld a, $3E
            call os16
            ld a, $16
            call ogde
            ld a, $44
            call os16
            call rset
            db $1A, 0, $1B, 0, $1C, 0, $1D, 0, $46, 0, $49, $1E, $FF
            call go_on
            dw .run
.run:       ld a, $46
            call og8
            and a
            jr nz, .on
            call on_me
            jr nc, .on
            ld a, $46
            call ozf
            ld [hl], 1
            ld a, $4A
            call og8
            and a
            ld a, 2
            jr nz, .u
            ld a, -2
.u:         ld e, a
            ld a, $1D
            call os8
.on:        ld a, $44                       ; its range reached: |Y - +44| >= +40
            call ogde
            ld a, $16
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            call ar_abs
            push hl
            ld a, $40
            call ogde
            pop hl
            call cps
            jr c, .mv
            push de
            ld a, $4A
            call og8
            pop hl
            and a
            call z, ar_neg
            ld d, h
            ld e, l
            ld a, $44
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld de, 0
            ld a, $1C
            call os16
.mv:        call obj_offkill
            ld a, $49
            call og8
            rrca
            call nc, o_anim
            call obj_addspd
            ld a, $4A
            call og8
            and a
            jr nz, .sol
            ld a, $16                       ; +44 - Y < +3E: solid
            call ogde
            ld a, $44
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            push hl
            ld a, $3E
            call ogde
            pop hl
            call cps
            jr c, .sol
            ld a, $49
            call tdec
            ret nz
            call obj_deact
            jp obj_kill
.sol:       ld a, 1
            jp pb_add

; ---- Obj5A / Obj5B: the switch and its platform (its kind by the structure's +0A): stood on, the platform goes out,
; holds and comes back, then the switch comes up again. The switch: +0C its signal ($FF pressed, 1 back), +3F the
; platform out of range. The platform: +3E its way (8.8), +40 timer, +41 move / +42 hold / +44 wait steps, +43 coming
; back, +45 it moves itself (Obj5B)
SWUPANI    = $3E15DC
SWDNANI    = $3E15CC
SWPLL      = $3E15EC
SWPLS      = $3E15FC
ngp_3E1310: call o_st
            ld a, [t_st + $0A]
            and a
            ld hl, .p5a
            jr z, .k
            ld hl, .p5b
.k:         ld a, OBJ3B
            call obj_newa
            jr nc, .m
            ld e, 1
            ld a, $3F
            call os8
.m:         call rset
            db $14, $10, $0E, $9C, $0F, $0F, $FF
.up:        call scr3
            dw SWUPANI & $FFFF
            db SWUPANI >> 16
            call go_on
            dw .wt
.wt:        call o_anim
            call on_me
            jr nc, .sol
            ld hl, $96
            call snd_play
            call scr3
            dw SWDNANI & $FFFF
            db SWDNANI >> 16
            ld e, $FF
            ld a, $0C
            call os8
            call go_set
            dw .es
            jr .sol
.es:        ld e, 0
            ld a, $0C
            call os8
            call go_on
            dw .wp
.wp:        call o_anim
            ld a, $0C
            call og8
            dec a
            jr nz, .sol
            call go_set
            dw .up
.sol:       ld a, 1
            call pb_add
            call obj_blk
            ret nc
            ld a, $3F
            call og8
            and a
            ret z
            call obj_deact
            call kids_gone
            jp obj_kill
; the switch's record: HL its field A
.sw:        push af
            ld a, 8
            call og16
            pop af
            or l
            ld l, a
            ret
; the switch's entry -> t_ent; the platform's place: the switch's + B, C (x 8 px)
.ent:       ld a, $2A
            call .sw
            ld c, [hl]
            inc hl
            ld b, [hl]
            inc hl
            ld e, [hl]
            ld a, $2A
            call ozf
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            ld [hl], e
            jp o_ent
.pos:       push bc
            ld a, $12
            call .p1
            pop bc
            ld b, c
            ld a, $16
.p1:        push af
            call .sw
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, b
            call sexde8
            add hl, de
            ld d, h
            ld e, l
            pop af
            jp os16
.p5a:       call .ent                       ; Obj5A_Load_5A
            ld a, [t_ent + 6]
            ld b, a
            ld a, [t_ent + 7]
            ld c, a
            call .pos
            ld a, [t_ent + 8]
            and a
            ld a, 4
            jr nz, .r
            ld a, -4
.r:         ld e, a
            ld a, $1B
            call os8
            call rset
            db $41, 6, $42, $5A, $FF
            ld a, [t_ent + 9]
            and a
            jr z, .sh
            call rset
            db $41, 12, $FF
            jr .long
.sh:        call scr3
            dw SWPLS & $FFFF
            db SWPLS >> 16
            jr .pi
.p5b:       call .ent                       ; Obj5A_Load_5B
            ld a, [t_ent + 8]
            ld b, a
            ld a, [t_ent + 9]
            ld c, a
            call .pos
            ld a, [t_ent + 6]               ; its way (px, signed), 2 px a step
            ld l, a
            ld a, [t_ent + 7]
            ld h, a
            bit 7, h
            ld e, 2
            jr z, .r2
            call ar_neg
            ld e, -2
.r2:        srl h
            rr l
            ld a, $1B
            push hl
            call os8
            pop de
            ld a, $41
            call os8
            call rset
            db $42, $2D, $44, 10, $45, 1, $FF
.long:      call scr3
            dw SWPLL & $FFFF
            db SWPLL >> 16
.pi:        ld hl, $C2                      ; Obj5A_PlatInit
            xor a
            call o_pal
            call rset
            db $14, $10, $0E, $9C, $0F, $0F, $FF
            call go_on
            dw .pw
.pw:        call .pdraw
            ld a, $0C
            call .sw
            ld a, [hl]
            inc a
            jr nz, .psol
            ld a, $44
            call og8
            and a
            jr z, .pst
            ld e, a
            ld a, $40
            call os8
            call go_set
            dw .pd
            jr .psol
.pd:        call .pdraw
            ld a, $40
            call tdec
            jr nz, .psol
.pst:       ld bc, 0                        ; Obj5A_PlatStart
            call .mvt
            jr .psol
.pm:        call .pdraw                     ; Obj5A_PlatMove
            ld a, $45
            call og8
            and a
            jr nz, .sp
            ld a, $1A
            call ogde
            ld a, $3E
            call o_add16
            jr .sq
.sp:        call obj_addspd
.sq:        ld a, $40
            call tdec
            jr nz, .psol
            ld a, $43
            call og8
            dec a
            jr nz, .ho
            ld a, $0C
            call .sw
            ld [hl], 1
            call negx
            call go_set
            dw .pw
            jr .psol
.ho:        ld a, $42
            call og8
            ld e, a
            ld a, $40
            call os8
            call go_set
            dw .ph
            jr .psol
.ph:        call .pdraw                     ; Obj5A_PlatHold
            ld a, $40
            call tdec
            jr nz, .psol
            call negx
            ld b, 1
            call .mvt
.psol:      call .off                       ; Obj5A_PlatSolid
            ld b, a
            ld c, $0F
            call sol_at
            call obj_blk
            ld e, 0
            rl e
            ld a, $3F
            call .sw
            ld [hl], e
            ret
; its move from the next step on, +43 = B
.mvt:       ld a, $41
            call og8
            ld e, a
            ld a, $40
            call os8
            ld e, b
            ld a, $43
            call os8
            call go_set
            dw .pm
            ret
; its way out -> A (0: it moves itself)
.off:       ld a, $45
            call og8
            and a
            ld a, 0
            ret nz
            ld a, $3F
            jp og8
.pdraw:     ld a, $12
            call og16
            push hl
            call .off
            call sexde
            ld a, $12
            call o_add16
            call o_anim
            pop de
            ld a, $12
            jp os16

; ---- Obj5C: the long platform on a circle of 20 px, a ball turning at each end. +3E / +40 the centre, +42 its speed,
; +43 its angle
SPR_BALL   = $5F4C
ngp_3E1AD6: ld a, $12
            call ogde
            ld a, $3E
            call os16
            ld a, $16
            call ogde
            ld a, $40
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld b, a
            ld a, [t_ent + 7]
            and a
            jr nz, .n
            sub b
            ld b, a
.n:         ld e, b
            ld a, $42
            call os8
            ld e, $C0
            ld a, $43
            call os8
            call go_on
            dw .run
.run:       call o_anim
            call o_ctr
            ld a, $43
            call og8
            sub $60
            ld de, $E00
            call o_sine                     ; (HL its cosine, DE its sine x 14 px, 8.8)
            ld a, h
            sub $34
            ld b, a
            ld c, d
            push bc
            ld de, SPR_BALL
            ld a, $10
            call spr_at
            pop bc
            ld a, b
            add a, $68
            ld b, a
            ld de, SPR_BALL
            ld a, $10
            call spr_at
            ld a, $43
            call og8
            ld de, $1400
            call o_circ
            ld a, $42
            call og8
            ld e, a
            ld a, $43
            call ozf
            ld a, [hl]
            add a, e
            ld [hl], a
            call obj_offkill
            ld a, 1
            jp pb_add
; its place: the centre (+3E, +40)
o_ctr:      ld a, $3E
            call ogde
            ld a, $12
            call os16
            ld a, $40
            call ogde
            ld a, $16
            jp os16
; its place += the angle A at the radius DE (8.8 px, whole ones)
o_circ:     call o_sine
            push de
            ld a, h
            call sexde
            ld a, $12
            call o_add16
            pop de
            ld a, d
            call sexde
            ld a, $16
            jp o_add16

; ---- Obj5D: platforms on a loop of two straights (24 px each side of the middle) and two half circles: entry +6 the
; straights' length, +8 how many more platforms, +9 their way round. +3E / +40 the middle, +42 half the length, +44
; the platforms' distance, +46 the way, +47 the angle, +4A one of the others
G5D_D      = $DFF2                          ; (WRAM 4's scratch: the place on the loop, the rest of the way)
G5D_R      = $DFF4
RPLANI     = $3E2262
ngp_3E1BD4: ld a, $12
            call ogde
            ld a, $3E
            call os16
            ld a, $16
            call ogde
            ld a, $40
            call os16
            call rset
            db $14, $10, $FF
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            sra d
            rr e
            ld a, $42
            call os16
            ld a, [t_ent + 9]
            push de
            ld e, a
            ld a, $46
            call os8
            pop hl
            add hl, hl
            add hl, hl
            ld de, $80
            add hl, de
            ld a, l
            ld [G5D_R], a
            ld a, h
            ld [G5D_R + 1], a
            ld a, [t_ent + 8]
            ld c, a
            call udiv
            ld h, 0
            inc hl
            ld d, h
            ld e, l
            ld a, $44
            call os16
            ld h, d
            ld l, e
.l:         ld a, l
            ld [G5D_D], a
            ld a, h
            ld [G5D_D + 1], a
            call .mk
            ld a, $44
            call ogde
            ld hl, G5D_R
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc d
            ld [hl], a
            rla
            jr c, .done
            ld a, [G5D_D]
            ld l, a
            ld a, [G5D_D + 1]
            ld h, a
            add hl, de
            jr .l
.done:      ld de, $18
            ld a, $12
            call o_add16
            ld b, 0
            call .spd
            call go_next
            dw .s1
; a platform at HL px round the loop
.mk:        ld a, $42
            push hl
            call ogde
            pop hl
            ld bc, .k1
            call cps
            jr c, .kid
            call .sub
            ld bc, .k2
            ld a, l
            cp $40
            jr c, .c40
.n40:       ld bc, -$40
            add hl, bc
            sla e
            rl d
            ld bc, .k3
            call cps
            jr c, .kid
            call .sub
            srl d
            rr e
            ld bc, .k4
            ld a, l
            cp $40
            jr c, .c40b
.n40b:      ld bc, -$40
            add hl, bc
            ld bc, .k5
            call cps
            ret nc
            jr .kid
.c40:       ld a, h
            and a
            jr nz, .n40
            jr .kid
.c40b:      ld a, h
            and a
            jr nz, .n40b
.kid:       push hl                         ; (HL the rest of the way in its part, BC its start)
            ld h, b
            ld l, c
            ld a, OBJ3B
            call obj_newa
            pop bc
            ret c
            ld a, e
            or $18
            ld l, a
            ld h, d
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, e
            or $4A
            ld l, a
            ld [hl], 1
            ld a, e
            or $3E
            ld e, a
            ld a, $3E
            call ozf
            ld b, 9
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ret
.sub:       ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ret
; the others' starts: on the first straight, right after the group's (.k1) or behind the second half circle (.k5)
.k1:        ld a, $44
            jr .ky
.k5:        ld a, $42
            call og16
            push hl
            ld a, $18
            call ogde
            pop hl
            call ar_neg
            add hl, de
            ld d, h
            ld e, l
            jr .kz
.ky:        call ogde
.kz:        push de
            call o_ctr
            pop de
            ld a, $16
            call o_add16
            ld de, $18
            ld a, $12
            call o_add16
            ld b, 0
            call .spd
            call .kpal
            call go_on
            dw .s1
.k3:        ld a, $18                       ; on the second straight
            call og16
            call ar_neg
            push hl
            ld a, $42
            call ogde
            pop hl
            add hl, de
            push hl
            call o_ctr
            pop de
            ld a, $16
            call o_add16
            ld de, -$18
            ld a, $12
            call o_add16
            ld b, 1
            call .spd
            call .kpal
            call go_on
            dw .s2
.k2:        ld b, 0                         ; on a half circle (2 a px)
            jr .kc
.k4:        ld b, $80
.kc:        ld a, $18
            call og8
            add a, a
            add a, b
            ld e, a
            ld a, $47
            call os8
            push bc
            call .kpal
            pop bc
            ld a, $46                       ; (the lower half: the first one going one way, the second the other)
            call og8
            and a
            jr z, .kr
            ld a, b
            and a
            jr z, .t1
            jr .t2
.kr:        ld a, b
            and a
            jr z, .t2
.t1:        call go_on
            dw .e1
.t2:        call go_on
            dw .e2
.kpal:      call rset
            db $14, $10, $FF
            ld hl, $C2
            xor a
            call o_pal
            jp scr3g
; its Y speed: 1 px a step up on the first straight (B 0) the one way round (+46), down on the second (B 1)
.spd:       ld de, 0
            ld a, $1A
            call os16
            ld a, $46
            call og8
            and a
            ld a, b
            jr nz, .o
            xor 1
.o:         and a
            ld d, 1
            jr z, .p
            ld d, -1
.p:         ld e, 0
            ld a, $1C
            jp os16
; the group's own platform: off, all gone; then its animation
.pre:       ld a, $4A
            call og8
            and a
            jr nz, .an
            call obj_blk
            jr nc, .an
            call obj_deact
            call kids_gone
            jp obj_kill
.an:        jp o_anim
; past the straight's end (|the middle's Y - its Y| > half the length): no carry
.str:       ld a, $16
            call ogde
            ld a, $40
            call og16
            call .sub
            call ar_abs
            push hl
            ld a, $42
            call og16
            pop de
            call cps
            ccf
            ret
.s1:        call .pre
            call .str
            jr c, .mv
            ld a, $46
            call og8
            and a
            ld e, 4
            jr nz, .a1
            ld e, $FC
.a1:        ld a, $47
            call os8
            call go_set
            dw .e1
.mv:        call obj_addspd
.sol:       ld a, 1
            jp pb_add
.s2:        call .pre
            call .str
            jr c, .mv
            ld a, $46
            call og8
            and a
            ld e, $84
            jr nz, .a2
            ld a, $4A
            call og8
            and a
            ld e, $7C
            jr z, .a2
            ld e, $78
.a2:        ld a, $47
            call os8
            call go_set
            dw .e2
            jr .mv
.e1:        call .pre
            ld b, 0
            call .turn
            ld bc, $847C
            call .end
            jr nz, .sol
            ld b, 1
            call .spd
            call go_set
            dw .s2
            jr .sol
.e2:        call .pre
            ld b, 1
            call .turn
            ld bc, $02FE
            call .end
            jr nz, .sol
            ld b, 0
            call .spd
            call go_set
            dw .s1
            jr .sol
; on a half circle: round the first straight's far end (B 0) or its near one (1), 2 on
.turn:      push bc
            call o_ctr
            ld a, $42
            call og16
            push hl
            ld a, $46
            call og8
            pop hl
            pop bc
            and a
            ld a, b
            jr nz, .to
            xor 1
.to:        and a
            call nz, ar_neg
            ld d, h
            ld e, l
            ld a, $16
            call o_add16
            ld a, $46
            call og8
            and a
            ld b, 2
            jr nz, .tw
            ld b, -2
.tw:        inc hl
            ld a, [hl]
            ld c, a
            add a, b
            ld [hl], a
            ld a, c
            ld de, $1800
            jp o_circ
; its angle at the half circle's end: B the one way round, C the other: Z
.end:       ld a, $46
            call og8
            and a
            inc hl
            ld a, [hl]
            jr nz, .eb
            cp c
            ret
.eb:        cp b
            ret
scr3g:      ld hl, RPLANI & $FFFF
            ld b, RPLANI >> 16
            jp o_script

; ---- Obj60: the lava's surface: hurts; its box entry +6 x 8 px wide (build.py syn_chunk)
SYNLAV     = $3F42E0
ngp_3E2280: call o_ent
            ld a, [t_ent + 6]
            ld hl, SYNLAV & $FFFF
            call syn6
            ld b, SYNLAV >> 16
            ld a, $32
            call ar_set3
            call rset
            db $14, $10, $FF
            call go_on
            dw .run
.run:       call o_hurt
            jp obj_offkill

; ---- Obj61: the corkscrew: the player crossing its middle on it is held there and carries it up or down by running
; (+3E its highest Y, +40 its lowest, +42 its turn, 8.8)
HB_CORK1   = $3D0E2E
HB_CORK2   = $3D0E34
ngp_3D0EB0: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $3E
            call os16
            ld a, [t_ent + 8]
            ld e, a
            ld a, [t_ent + 9]
            ld d, a
            ld a, $40
            call os16
            call rset
            db $14, $10, $1A, 0, $1B, 0, $42, 0, $43, 0, $FF
            call ab_palc0
            ld hl, $C6
            ld a, 1
            call o_pal
            ld hl, HB_CORK1 & $FFFF
            ld b, HB_CORK1 >> 16
            ld a, $2E
            call ar_set3
            ld hl, HB_CORK2 & $FFFF
            ld b, HB_CORK2 >> 16
            ld a, $32
            call ar_set3
            call go_on
            dw .run
.run:       call obj_offkill
            call .show
            call .sol
            ld a, [death]
            and a
            ret nz
            call on_me
            ret nc
            ld a, $12                       ; its middle crossed (the X before and now on its two sides)
            call og16
            ld a, [sv_px]
            sub l
            ld a, [sv_px + 1]
            sbc h
            ld b, a
            ld a, [P_X]
            sub l
            ld a, [P_X + 1]
            sbc h
            ld c, a
            xor b
            rla
            ret nc
            ld a, $16                       ; (at its lowest: only to the right)
            call ogde
            ld a, $40
            call og16
            call cps
            jr c, .lk
            bit 7, c
            ret nz
.lk:        ld a, $12                       ; LockPlayerX
            call og16
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld hl, P_FL
            set 7, [hl]
            call go_next
            dw .ride
.ride:      call .show
            ld a, [death]
            and a
            ret nz
            call on_me
            jr nc, .un
            ld a, [P_XSP]                   ; the player's speed, at most $140
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld de, $140
            call .clip
            ld a, $1C
            call os16
            sra d
            rr e
            ld a, $42
            call o_add16
            call obj_addspd
            ld a, [g_timer]
            and 7
            jr nz, .ns
            ld a, $1C
            call og16
            ld a, h
            or l
            ld hl, $CD
            call nz, snd_play
.ns:        ld a, $16
            call ogde
            ld a, $3E
            call og16
            call cps
            jr nc, .lo
            call .stop
.lo:        ld a, $16
            call og16
            push hl
            ld a, $40
            call ogde
            pop hl
            call cps
            jr nc, .sol
            ld h, d
            ld l, e
            call .stop
            jr .sol
.un:        call .free
.sol:       ld a, 3
            call pb_add
            ld a, $0C
            ld b, $32
            jp pb_add2
.stop:      ld d, h                         ; its Y at the end HL, the player let go
            ld e, l
            ld a, $16
            call os16
.free:      ld hl, P_FL                     ; UnlockPlayerX
            res 7, [hl]
            call go_set
            dw .run
            ret
; HL within +-DE -> DE
.clip:      bit 7, h
            jr nz, .neg
            call cps
            ret nc
            ld d, h
            ld e, l
            ret
.neg:       call ar_neg
            call cps
            jr nc, .nn
            ld d, h
            ld e, l
.nn:        xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ret
.show:      ld a, $43
            call og8
            and 3
            add a, a
            add a, a
            add a, low(ga_cork)
            ld l, a
            ld a, high(ga_cork)
            adc a, 0
            ld h, a
            push hl
            call o_scr
            pop hl
            ld b, $28
            call .one
            ld b, $27
.one:       ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, b
            call og8
            ld c, a
            ld a, $10
            call o_putspr
            pop hl
            ret
ga_cork:    incbin_bytes GA_CORK

; ---- Obj51 / Obj52: a row of crushers from the ceiling / the floor (+4A): entry +6 px in +7 steps, +8 steps' stop, +9
; of them. +44 the speed, +46 timer, +47 the stop, +48 the px, +49 how many, +18 the way so far (8.8). Its box: syn_chunk
SPR_CRD    = $5C42
SPR_CRU    = $5C7C
SYNCRU     = $3F43A0
ngp_3E8358: call ab_palc0
            call o_st
            call o_ent
            ld a, [t_st + $0A]
            ld e, a
            ld a, $4A
            call os8
            ld a, [t_ent + 9]
            ld e, a
            ld a, $49
            call os8
            ld a, [t_st + $0A]
            and a
            ld a, e
            ld hl, SYNCRU & $FFFF
            jr z, .d
            ld hl, (SYNCRU & $FFFF) + $30
.d:         call syn6
            ld b, SYNCRU >> 16
            ld a, $2E
            call ar_set3
            ld a, [t_ent + 8]
            ld e, a
            ld a, $47
            call os8
            ld a, [t_ent + 6]
            ld e, a
            ld a, $48
            call os8
            ld h, e
            ld l, 0
            ld a, [t_ent + 7]
            ld c, a
            call udiv
            ld d, h
            ld e, l
            ld a, $44
            call os16
            ld a, $44
            call og16
            call ar_neg
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            call rset
            db $14, $10, $0E, $9C, $0F, $1F, $1A, 0, $1B, 0, $FF
.w0:        ld a, $47
            call og8
            ld e, a
            ld a, $46
            call os8
            call go_set
            dw .pause
            call .draw
            jr .chk
.pause:     call .draw
            ld a, $46
            call tdec
            jr nz, .chk
            ld a, $1C
            call og16
            call ar_neg
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            call rset
            db $18, 0, $19, 0, $FF
            call go_set
            dw .move
            jr .chk
.move:      call .draw
            call obj_addspd
            ld a, $44
            call ogde
            ld a, $18
            call o_add16
            ld a, $19
            call og8
            ld b, a
            ld a, $48
            call og8
            ld c, a
            ld a, b
            cp c
            jr c, .chk
            call go_set
            dw .w0
            call .scr
            jr nc, .del
            ld a, $4A                       ; the crushing way's end: its sound
            call og8
            ld b, a
            ld a, $1D
            call og8
            rlca
            xor b
            rrca
            jr nc, .push
            ld hl, $8F
            call snd_play
            jr .push
.chk:       call .scr
            jr nc, .del
.push:      ld a, $0F
            call pb_add
.del:       jp obj_offkill
.draw:      ld a, $4A
            call og8
            ld de, SPR_CRD
            and a
            jr z, .dd
            ld de, SPR_CRU
.dd:        ld a, $49
            call og8
            ld b, 0
.dl:        push af
            push bc
            push de
            ld c, 0
            ld a, $10
            call spr_at
            pop de
            pop bc
            ld a, b
            add a, $18
            ld b, a
            pop af
            dec a
            jr nz, .dl
            ret
; Obj51_OffScrn: in view: carry
.scr:       ld a, $12
            call og16
            push hl
            ld a, $49
            call og8
            ld b, a
            xor a
.m:         add a, 12
            dec b
            jr nz, .m
            ld e, a
            ld d, 0
            push de
            ld hl, -12
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call o_add16
            pop de
            ld bc, $4424
            call in_scr
            pop de
            push af
            ld a, $12
            call os16
            pop af
            ret

; ---- Obj62: the Shellcracker: walks to and fro (entry +6; 0: stands), the player in front of it within 64 px: its
; claw shoots out 42 px. +3E the claw's X, +40 its way (entry +7), +41 / +42 its walk, +43 the attack done, +44 the claw
; ($FF in, 1 out, 0 back), +45 it stands, +10 the claw's timer
SHCSTAND   = $3E0E20
SHCWALK    = $3E0E30
SHCCLAW    = $3E0E50
SHCSHOT    = $3E0E71
HB_CLAW    = $3E0E8D
SPR_CLAW   = $5DFC
ngp_3E0BFC: ld a, $12
            call ogde
            ld a, $3E
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld h, a
            ld l, 0
            ld c, $48
            call udiv
            ld a, l
            ld e, l
            ld a, $42
            call os8
            srl e
            ld a, $41
            call os8
            call rset
            db $1A, 0, $1B, 0, $1C, 0, $1D, 0, $43, 0, $44, $FF, $45, 0, $14, $10, $FF
            ld a, $41
            call og8
            and a
            jr z, .st
            call rset
            db $1A, $B8, $1B, $FF, $FF
            jr .w
.st:        call .stand
            call rset
            db $42, $1E, $41, $1E, $45, 1, $FF
.w:         ld a, [t_ent + 7]
            ld e, a
            ld a, $40
            call os8
            ld a, e
            and a
            jr z, .g
            call rset
            db $14, $90, $FF
.g:         call go_on
            dw .walk
.stand:     call scr3
            dw SHCSTAND & $FFFF
            db SHCSTAND >> 16
            ret
.swalk:     call scr3
            dw SHCWALK & $FFFF
            db SHCWALK >> 16
            ret
.turn:      ld a, $45
            call og8
            and a
            call z, .swalk
            call negx
            ld a, $42
            call og8
            ld e, a
            ld a, $41
            call os8
            call rset
            db $43, 0, $44, $FF, $FF
            call go_on
            dw .walk
.walk:      call obj_addspd
            call to_floor
            ld a, $43
            call og8
            and a
            jr nz, .t
            ld bc, $3040
            call in_front
            jr c, .att
.t:         ld a, $41
            call tdec
            jp nz, .fr
            call go_set
            dw .turn
            jp .fr
.att:       ld a, $10
            call ozf
            ld [hl], 10
            call .stand
            call go_on
            dw .prep
.prep:      ld a, $10
            call tdec
            jp nz, .fr
            call scr3
            dw SHCCLAW & $FFFF
            db SHCCLAW >> 16
            ld a, $12
            call ogde
            ld a, $3E
            call os16
            call rset
            db $44, 1, $43, 1, $FF
.cm:        ld a, $10                       ; Obj62_ClawMove
            call ozf
            ld [hl], 7
            call go_set
            dw .ext
            jr .claw
.ext:       ld a, $40
            call og8
            ld b, a
            ld a, $44
            call og8
            cp b
            ld de, 6
            jr z, .e
            ld de, -6
.e:         ld a, $3E
            call o_add16
            ld a, $10
            call tdec
            jr nz, .claw
            ld a, $44
            call og8
            and a
            jr z, .in
            ld a, $10
            call ozf
            ld [hl], 5
            call go_set
            dw .hold
            jr .claw
.in:        call go_set
            dw .walk
            ld a, $45
            call og8
            and a
            push af
            call z, .swalk
            pop af
            call nz, .stand
            jp .fr
.hold:      ld a, $10
            call tdec
            jr nz, .claw
            ld a, $44
            call ozf
            ld [hl], 0
            jr .cm
.claw:      ld a, $12                       ; Obj62_DrawClaw: with the object at the claw's place
            call og16
            push hl
            call .atc
            ld a, $14
            call og8
            ld bc, 0
            ld de, SPR_CLAW
            call spr_at
            ld a, $32
            call ozf
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            push bc
            ld b, [hl]
            push bc
            ld hl, HB_CLAW & $FFFF
            ld b, HB_CLAW >> 16
            ld a, $32
            call ar_set3
            call o_hurt
            pop bc
            pop hl
            ld a, $32
            call ar_set3
            pop de
            ld a, $12
            call os16
.fr:        call o_anim                     ; Obj62_Frame
            ld a, $2E
            call b_coll.any
            jr z, .h
            call o_atkby
            jr nc, .h
            ld a, $44
            call og8
            inc a
            jr z, .die
            ld a, $12
            call og16
            push hl
            call .atc
            call .shot
            pop de
            ld a, $12
            call os16
.die:       jp badnik_destroy
.h:         ld a, $32
            call b_coll.any
            call nz, o_hurt
            jp obj_offkill
.atc:       ld a, $3E
            call ogde
            ld a, $12
            jp os16
.shot:      ld hl, proj                     ; (loc_3D3AC6: thrown back 1 px a step, up 4, falling)
            ld a, OBJB
            call obj_newa
            ret c
            call ga_shp
            call cset
            db $1A, 0, $1B, $FF, $1C, 0, $1D, 4, $18, $80, $19, $FF, $3C, 0, $3D, $F8, $38, $C3, $39, 0, $3A, $FF
            db $3B, $FF, $3E, $FF, $3F, $FF, $0E, $D4, $0F, $1E
            db $40, SHCSHOT & 255, $41, (SHCSHOT >> 8) & 255, $42, SHCSHOT >> 16, $FF
            ret
; a shot DE: at the object's place, its flags the object's mirroring ^ $18
ga_shp:     ld bc, 0
            call ar_cpos
            ld a, $14
            call og8
            and $C0
            xor $18
            ld b, a
            ld a, e
            or $14
            ld l, a
            ld h, d
            ld [hl], b
            ret

; ---- Obj63: the Slicer: the player in front of it within 80 px: throws its two blades, which home in on them 120
; steps, then fall. +3E its way, +10 its script's sign
SLCANI     = $3E0FF5
BLDANI     = $3E1010
ngp_3E0E94: call rset
            db $0E, $9C, $0F, $1F, $14, $10, $10, 0, $FF
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3E
            call os8
            ld a, e
            and a
            jr z, .g
            call rset
            db $14, $90, $FF
.g:         call go_on
            dw .wt
.wt:        ld bc, $4050
            call in_front
            jp nc, b_frame
            call scr3
            dw SLCANI & $FFFF
            db SLCANI >> 16
            call go_on
            dw .thr
.thr:       ld a, $10
            call og8
            and a
            jp z, b_frame
            ld hl, .bl
            ld a, OBJ3B
            call obj_newa
            call go_on
            dw b_frame
.bl:        ld a, 8                         ; Slider_Blades
            call og16
            ld a, l
            or $3E
            ld l, a
            ld b, [hl]
            ld a, l
            and $80
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            push hl
            ld hl, 10
            ld a, b
            and a
            jr nz, .r
            ld hl, -10
.r:         add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call os16
            pop hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, $10
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call rset
            db $0E, $9C, $0F, $1F, $14, $10, $10, $55, $18, 0, $19, 2, $3E, $78, $3F, 0, $FF
            ld a, b
            and a
            jr z, .l
            call rset
            db $14, $90, $10, $2B, $FF
.l:         ld hl, $C5
            xor a
            call o_pal
            call scr3
            dw BLDANI & $FFFF
            db BLDANI >> 16
            call go_on
            dw .home
.home:      call ang_plr
            ld c, a
            ld a, $10
            call ozf
            ld a, [hl]
            sub c
            rla
            ld a, 2
            jr c, .t
            ld a, -2
.t:         add a, [hl]
            ld [hl], a
            push af
            ld a, $18
            call ogde
            pop af
            call ang_spd
            call obj_addspd
            ld a, 8                         ; the Slicer gone: harmless, falling
            call og16
            ld a, [hl+]
            or [hl]
            jr nz, .al
            call rset
            db $3F, 1, $1A, 0, $1B, 0, $FF
            jr .f
.al:        ld a, $3E
            call tdec
            jr nz, .bf
.f:         call go_set
            dw .fall
            jr .bf
.fall:      call obj_addspd
            ld de, -$80
            ld a, $1C
            call o_add16
.bf:        call o_anim
            ld a, $3F
            call og8
            and a
            call z, o_hurt
            call is_on_screen
            ret nc
            jp obj_kill

; ---- Obj64: the Asteron: the player within 64 px: flies to them 40 steps at 1.5 px, inside its field (entry +6 up, +7
; down, +8 left, +9 right), flashes 20 steps, bursts: four spikes, itself the fifth, up. +3E / +40 / +44 / +42 the field
ASTFLASH   = $3E12A9
ASTUP      = $3E12C7
ngp_3E1066: ld hl, $C1
            ld a, 1
            call o_pal
            call rset
            db $0E, $9C, $0F, $1F, $14, $18, $FF
            call o_ent
            ld a, [t_ent + 8]
            ld bc, $3E12
            call .less
            ld a, [t_ent + 9]
            ld bc, $4012
            call .more
            ld a, [t_ent + 7]
            ld bc, $4416
            call .less
            ld a, [t_ent + 6]
            ld bc, $4216
            call .more
            call go_on
            dw .wt
.wt:        call px_rel
            call .w64
            jp nc, b_frame
            call py_rel
            call .w64
            jp nc, b_frame
            ld a, $46
            call ozf
            ld [hl], $28
            call go_set
            dw .chase
            jp b_frame
.w64:       ld de, $40
            add hl, de
            ld a, h
            and a
            ret nz
            ld a, l
            cp $80
            ret
; the field's edge B: the object's place at C, less / more A
.less:      cpl
            ld e, a
            ld d, $FF
            inc de
            jr .fld
.more:      ld e, a
            ld d, 0
.fld:       ld a, c
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, b
            jp os16
.chase:     call ang_plr
            ld de, $180
            call ang_spd
            call obj_addspd
            ld bc, $123E
            call .min
            ld bc, $1240
            call .max
            ld bc, $1642
            call .max
            ld bc, $1644
            call .min
            ld a, $46
            call tdec
            jp nz, b_frame
            ld [hl], $14
            call scr3
            dw ASTFLASH & $FFFF
            db ASTFLASH >> 16
            call go_set
            dw .burst
            jp b_frame
; the place at B not below / above the edge C (unsigned)
.min:       call .two
            ret nc
            jr .setp
.max:       call .two
            ret c
.setp:      ld a, b
            jp os16
.two:       ld a, c
            call ogde
            ld a, b
            call og16
            ld a, l
            sub e
            ld a, h
            sbc d
            ret
.burst:     ld a, $46
            call tdec
            jp nz, b_frame
            call scr3
            dw ASTUP & $FFFF
            db ASTUP >> 16
            call rset
            db $1A, 0, $1B, 0, $1C, 0, $1D, 5, $FF
            ld bc, $73D7                    ; (angle, its script $3E12D7 / $3E12E7)
            ld h, $18
            call .spk
            ld bc, $A6E7
            ld h, $18
            call .spk
            ld bc, $0DD7
            ld h, $98
            call .spk
            ld bc, $DAE7
            ld h, $98
            call .spk
            ld a, $14
            call ozf
            res 7, [hl]
            ld hl, $C0
            call snd_play
            call go_on
            dw .fly
.fly:       call obj_addspd
            jp b_frame
.spk:       push hl                         ; (loc_3D3A56: 5 px a step at the angle, mirrored with its flags)
            push bc
            ld hl, proj_ang
            ld a, OBJB
            call obj_newa
            jr c, .no
            ld bc, 0
            call ar_cpos
            pop bc
            ld a, e
            or $10
            ld l, a
            ld h, d
            ld [hl], b
            ld a, e
            or $40
            ld l, a
            ld [hl], c
            pop bc
            ld a, e
            or $14
            ld l, a
            ld [hl], b
            call cset
            db $18, 0, $19, 5, $38, $C1, $39, 0, $3A, $FF, $3B, $FF, $3E, $FF, $3F, $FF, $0E, $9C, $0F, $1F
            db $41, $12, $42, $3E, $FF
            ret
.no:        pop bc
            pop hl
            ret
#if T_PROF
; test builds (--prof): the step's marks kept (game.s prof_end)
prof_endb:   ld a, 3
            ldh [rSVBK], a
            ld a, [prof_r]
            inc a
            and 15
            ld [prof_r], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $DC00
            add hl, de
            ld de, prof_t
            ld b, 36
.c:         ld a, [de]
            inc de
            ld [hl+], a
            dec b
            jr nz, .c
            ld a, 1
            ldh [rSVBK], a
            ret
#endif
#if T_PROFO
; test builds (--prof): the object's program before its run, its lines added up by program
prof_o1b:   ldh a, [rLY]
            ld hl, po_t
            sub [hl]
            jr nc, .p
            add a, 154
.p:         ld c, a                         ; C = lines
            ld a, 7
            ldh [rSVBK], a
            ld hl, $DE80                     ; (below $E000; the boss compositor's BW_BUF before it)
            ld b, 48
.f:         ld a, [hl]                      ; (this program's entry, or a free one)
            inc hl
            or [hl]
            dec hl
            jr z, .new
            ld a, [po_a]
            cp [hl]
            jr nz, .n
            inc hl
            ld a, [po_a + 1]
            cp [hl]
            dec hl
            jr z, .add
.n:         ld de, 8
            add hl, de
            dec b
            jr nz, .f
            jr .x
.new:       ld a, [po_a]
            ld [hl+], a
            ld a, [po_a + 1]
            ld [hl+], a
            ld a, [po_a + 2]
            ld [hl-], a
            dec hl
.add:       inc hl
            inc hl
            inc hl
            ld a, [hl]                      ; (+3: the most lines in one step)
            cp c
            jr nc, .mx
            ld [hl], c
.mx:        inc hl
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl+], a
            inc [hl]
            jr nz, .x
            inc hl
            inc [hl]
.x:         ld a, 4
            ldh [rSVBK], a
            ret
#endif
ga_end:
