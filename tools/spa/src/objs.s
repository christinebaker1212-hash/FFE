section bank 8, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: the object programs, written from what spa.asm's
; ObjNN_Load routines do. Each program is labelled ngp_ and its original address (code_find maps the
; object structures' program pointers to them); the object's RAM keeps the original offsets (oz).
; Programs run in this bank (hbank); the bank-0 services they call give it back.

OBJB       = 8

; ---- Obj03: path swapper (Obj03_Load). Entry +8: the mode (0 toggle, 1 plane 0, 2 plane 1, 3 / 4 by
; the direction crossed); entry +6: the other end of its Y span
ngp_3A0514: call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $46
            call os8
            ld a, [t_ent + 6]               ; DE = the entry's Y, BC = the object's
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $16
            call og16
            ld b, h
            ld c, l
            call cps                        ; Y < entry Y: +3E = Y, +40 = entry Y
            jr c, .lo
            ld a, $3E
            call os16
            ld d, b
            ld e, c
            ld a, $40
            call os16
            jr .pp
.lo:        push de
            ld d, b
            ld e, c
            ld a, $3E
            call os16
            pop de
            ld a, $40
            call os16
.pp:        call o_pprev
            ld e, $18
            ld a, $14
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            ld a, [P_Y]                     ; the player's Y in the span, now or before?
            ld c, a
            ld a, [P_Y + 1]
            ld b, a
            call .span
            jr nc, .in
            ld a, $44
            call og16
            ld b, h
            ld c, l
            call .span
            jr c, o_pprev
.in:        ld a, $12                       ; crossed the swapper's X?
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call cps
            jr nc, .right
            ld a, $42                       ; now left: from the right?
            call og16
            call cps
            jr c, o_pprev
            ld a, $46                       ; right -> left: 3 plane 0, 4 plane 1
            call og8
            cp 3
            jr c, .mode
            jr z, .p0
            jr .p1
.right:     ld a, $42                       ; now right: from the left?
            call og16
            call cps
            jr nc, o_pprev
            ld a, $46                       ; left -> right: 3 plane 1, 4 plane 0
            call og8
            cp 3
            jr c, .mode
            jr z, .p1
            jr .p0
.mode:      cp 1
            jr z, .p0
            jr c, .tg
.p1:        ld hl, P_PLANE
            set 0, [hl]
            jr o_pprev
.p0:        xor a
            ld [P_PLANE], a
            jr o_pprev
.tg:        ld a, [P_PLANE]
            xor 1
            ld [P_PLANE], a
            jr o_pprev
; BC within +3E .. +40? (carry: outside)
.span:      ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld h, b
            ld l, c
            call cps                        ; Y < +3E
            ret c
            ld a, $40
            call og16
            ld d, b
            ld e, c
            jp cps                          ; +40 < Y
; the player's position kept (+42, +44)
o_pprev:    ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $42
            call os16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, $44
            jp os16

; ---- Obj04-0B: springs (Obj04_Load). Entry +6: strength (red: palette $85), +7: solid; structure
; +10: the direction, +11: the solidity flags
ngp_39F7DA: call o_ent
            ld a, [t_ent + 7]
            ld e, a
            ld a, $41
            call os8
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3F
            call os8
            ld a, e
            and a
            jr z, .y
            xor a
            call pal_rem
            ld hl, $85
            xor a
            call o_pal
.y:         ld e, $10
            ld a, $14
            call os8
            call o_st
            ld a, [t_st + 10]
            ld e, a
            ld a, $3E
            call os8
            ld a, [t_st + 11]
            ld e, a
            ld a, $40
            call os8
            ld e, 0
            ld a, $43
            call os8
            ld a, $42
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            ld e, 0
            ld a, $43
            call os8
            call o_atkplr
            jr nc, .draw
            ld a, $3E
            call og8
            ld [sp_dir], a
            ld a, $3F
            call og8
            ld [sp_str], a
            ld hl, plr_spring
            ld a, 1
            call far_call
            jr nc, .draw
            ld e, 1
            ld a, $42
            call os8
            ld a, $43
            call os8
            ld hl, $95                      ; (Spring)
            call snd_play
.draw:      call is_on_screen
            jr c, .nd
            call o_anim
.nd:        ld a, $41
            call og8
            and a
            ret z
            ld a, $43
            call og8
            and a
            ret nz
            ld a, $40
            call og8
            jp pb_add

; ---- Obj0C: item monitor (Obj0C_Load). Entry +6: the item (1 shield, 2 rings, 3 invincibility,
; 4 extra life, 5 speed shoes); the icon and the screen alternate (2 steps / 1 step); hit from
; below it hops up and falls back; broken: the remains (loc_3D47F2) and the rising icon
; (loc_3D471D), which gives the item at its top
ITEMPALS   = $3D4568               ; word_3D4568: the items' palettes
ITEMSCR    = $3D4574               ; off_3D4574: the items' scripts
ITEMICON   = $3D4588               ; off_3D4588: the rising icons' scripts
MONSCR     = $3D48E7               ; AniScr_3D48E7: the monitor
MONBROKE   = $3D499B               ; AniScr_3D499B: the remains

ngp_3D459C: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $42
            call os8
            ld e, 2
            ld a, $46
            call os8
            ld e, 0
            ld a, $47
            call os8
            ld a, $43
            call os8
            ld a, $4A
            call os8
            ld a, $15
            call os8
            ld e, $0A
            ld a, $37
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld e, $0F
            ld a, $45
            call os8
            ld de, 0
            ld a, $1C
            call os16
            ld a, $40
            call os16
            call m_pal                      ; the item's palette into slot 1
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       ld a, $46                       ; the picture: icon 2 steps, screen 1 step
            call og8
            and a
            jr z, .sw
            dec [hl]
            jr .chk
.sw:        ld a, $47
            call og8
            and a
            jr nz, .scr
            ld [hl], a
            ld e, 2
            ld a, $46
            call os8
            ld a, $42
            call og8
            dec a
            ld hl, ITEMSCR & $FFFF
            ld b, ITEMSCR >> 16
            call o_ptr4
            jr .set
.scr:       ld e, 1
            ld a, $46
            call os8
            ld hl, MONSCR & $FFFF
            ld b, MONSCR >> 16
.set:       call o_script
            ld a, $47
            call og8
            xor 1
            ld [hl], a
.chk:       call obj_offkill
            ld a, $2E                       ; hit?
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .bump
            call o_atkby
            jr nc, .bump
            call m_below                    ; from below, going up: it hops
            jr c, .hop
            ld a, $41
            call og8
            bit 7, a
            jr nz, .hop
            ld hl, m_remains                ; broken
            call o_new
            ld hl, m_icon
            call o_new
            jp badnik_destroy
.hop:       ld e, 1
            ld a, $43
            call os8
            ld a, $4A
            call os8
.bump:      ld a, $43                       ; the hop: on the player's head, up at 2, gravity -$40
            call og8
            dec a
            jr nz, .fall
            call m_hop
            ld de, $FFC0
            ld a, $40
            call os16
            ld e, 0
            ld a, $43
            call os8
.fall:      ld a, $4A                       ; falling back: onto the ground
            call og8
            dec a
            jr nz, .solid
            ld e, 9
            ld a, $37
            call os8
            call o_land
            jr nc, .solid
            ld de, 0
            ld a, $4A
            call os16
            ld a, $40
            call os16
            ld a, $1C
            call os16
.solid:     ld e, $0F                       ; its solid sides: all, unless the player attacks
            ld a, [P_ATK + 2]
            and a
            jr z, .sd
            call m_invbox
            jr z, .sd
            ld e, 3                         ; rolling on the ground: top and bottom only
            ld a, [P_FL]
            bit 1, a
            jr z, .sd
            ld a, $45                       ; in the air: rising $0E, falling none
            call og8
            ld e, a
            ld a, [P_YSP + 1]
            bit 7, a
            jr nz, .fl
            ld a, e
            or $0E
            and $FE
            ld e, a
            jr .sd
.fl:        ld a, e
            and $F0
            ld e, a
.sd:        ld a, $45
            call os8
            ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .mv
            ld a, $45
            call og8
            ld b, $32
            call pb_add2
.mv:        call m_yspd                     ; +1C += +40, Y += +1C
            jp o_anim
; the item's palette (word_3D4568[item - 1]) into slot 1 (item: A = +42)
m_pal:      ld a, $42
            call og8
            dec a
            ld hl, ITEMPALS & $FFFF
            ld b, ITEMPALS >> 16
            call o_word2
            ld a, 1
            jp o_pal
; sub_39CE44: the player in the air, going up, below it -> carry
m_below:    ld a, [P_FL]
            bit 1, a
            ret z
            ld a, [P_YSP + 1]
            bit 7, a
            jr nz, .no
            ld a, $16
            call og16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            call cps                        ; object Y < player Y: no
            ccf
            ret nc                          ; (equal also no)
            ld a, l
            cp e
            jr nz, .y
            ld a, h
            cp d
            jr z, .no
.y:         scf
            ret
.no:        and a
            ret
; sub_39D06A: Y = player Y + 10 - the body box's Y start; Y speed 2
m_hop:      ld a, $2E
            call ozf
            ld e, [hl]
            inc hl
            ld d, [hl]
            inc hl
            ld b, [hl]
            ld h, d
            ld l, e
            inc hl
            call ngp_map
            ld a, [hl]
            call rbank
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [P_Y]
            add a, 10
            ld l, a
            ld a, [P_Y + 1]
            adc a, 0
            ld h, a
            ld a, l
            sub c
            ld e, a
            ld a, h
            sbc b
            ld d, a
            ld a, $16
            call os16
            ld de, $200
            ld a, $1C
            jp os16
; the player's attack box is the invincibility one ($39C206)? (Z: yes)
m_invbox:   ld a, [P_ATK]
            cp $06
            ret nz
            ld a, [P_ATK + 1]
            cp $C2
            ret nz
            ld a, [P_ATK + 2]
            cp $39
            ret
; +1C += +40; Y (+15 fraction) += +1C
m_yspd:     ld a, $40
            call og16
            ld b, h
            ld c, l
            ld a, $1C
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld b, d
            ld c, e
            ld a, $15
            call ozf
            jp add_83
; sub_39D6CB: falling onto the ground (Chk4 16 at Y - +37): Y moved, carry
o_land:     ld a, $1D
            call og8
            bit 7, a
            ret z
            ld a, $12
            call og16
            ld a, l
            ldh [c_x], a
            ld a, h
            ldh [c_x + 1], a
            ld a, $37
            call og8
            ld c, a
            ld a, $16
            call og16
            ld a, l
            sub c
            ldh [c_y], a
            ld a, h
            sbc 0
            ldh [c_y + 1], a
            ld a, [P_PLANE]
            push af
            ld a, 1
            ld [P_PLANE], a
            call chk4_10
            pop bc
            ld a, b
            ld [P_PLANE], a
            ld a, h
            or l
            ret z
            ld d, h
            ld e, l
            ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            scf
            ret

; loc_3D47F2: the broken monitor's remains, until the player is 96 px away
m_remains:  call m_child
            ld hl, MONBROKE & $FFFF
            ld b, MONBROKE >> 16
            call o_script
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            bit 7, h
            jr z, .p
            cpl
            ld h, a
            ld a, l
            cpl
            ld l, a
            inc hl
.p:         ld de, -$60
            add hl, de
            jp c, obj_kill
            jp o_anim
; the children: palette $89 in slot 0, the parent's position, flags $10; the parent's item -> +42
m_child:    ld hl, $89
            xor a
            call o_pal
            call m_parent
            ld de, $12
            add hl, de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, $12
            call os16
            ld d, b
            ld e, c
            ld a, $16
            call os16
            call m_parent
            ld de, $42
            add hl, de
            ld e, [hl]
            ld a, $42
            call os8
            ld e, $10
            ld a, $14
            jp os8
; the parent (+8) -> HL
m_parent:   ld a, 8
            jp og16
; loc_3D471D: the item's icon rises 24 px, gives the item, stays 30 steps
m_icon:     call m_child
            ld e, 0
            ld a, $48
            call os8
            ld e, $1E
            ld a, $49
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $42
            call og8
            dec a
            ld hl, ITEMICON & $FFFF
            ld b, ITEMICON >> 16
            call o_ptr4
            call o_script
            call m_pal
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       ld a, $49
            call og8
            and a
            jr nz, .on
            dec a
            ld [hl], a
            jp obj_kill
.on:        ld a, $3E                       ; risen: Y - start
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            jr nz, .up
            ld a, h
            and a
            jr nz, .top
            ld a, l
            cp $18
            jr nc, .top
.up:        ld a, $16                       ; (Y += 1; the sounds at 16 come with the driver)
            call og16
            inc hl
            ld d, h
            ld e, l
            ld a, $16
            call os16
            jr .draw
.top:       ld a, $48
            call og8
            dec a
            jr z, .got
            ld a, $42
            call og8
            call m_item
.got:       ld e, 1
            ld a, $48
            call os8
.draw:      call o_anim
            ld a, $48
            call og8
            dec a
            ret nz
            ld a, $49
            call ozf
            dec [hl]
            ret
; ExecMonitorItem A
m_item:     cp 2
            jr z, .ring
            cp 4
            jp z, extra_life
            cp 5
            jr z, .shoe
            cp 3
            jr z, .inv
            cp 1
            ret nz
            ld hl, P_FL                     ; shield
            set 5, [hl]
            ret
.inv:       ld a, low(600)                  ; invincible 600 frames
            ld [P_INV], a
            ld a, high(600)
            ld [P_INV + 1], a
            ld hl, P_FL
            set 6, [hl]
            ret
.shoe:      ld a, 40
            ld [P_SHOES], a
            ret
.ring:      ld hl, 10
            jp add_rings

objs_end:
