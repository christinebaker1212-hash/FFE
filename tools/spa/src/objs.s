section bank 8, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: the object programs, written from what spa.asm's
; ObjNN_Load routines do. Each program is labelled ngp_ and its original address (code_find maps the
; object structures' program pointers to them); the object's RAM keeps the original offsets (oz).
; Programs run in this bank (hbank); the bank-0 services they call give it back.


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

; ---- Obj01 / 02: spikes (Obj01_Load; drawn in the level's art). Entry +6: the size (1-8 pairs),
; +7: solid (0 no, 1 both sides, 2 left, 3 right); structure +10: the mirror flags
SPKATK     = $39FAF4               ; Spikes_AtkBox
SPKBDY     = $39FB14               ; Spikes_BdyBox
ngp_39F9D8: call o_ent
            ld a, [t_ent + 6]
            dec a
            cp 8
            jr c, .s
            xor a
.s:         inc a
            ld e, a
            ld a, $3F
            call os8
            ld a, [t_ent + 7]
            ld e, a
            ld a, $41
            call os8
            ld a, e
            ld e, $0C
            cp 2
            jr c, .m
            ld e, 4
            jr z, .m
            ld e, 8
.m:         ld a, $40
            call os8
            call o_st
            ld a, [t_st + 10]
            ld e, a
            ld a, $3E
            call os8
            ld a, e
            or $10
            ld e, a
            ld a, $14
            call os8
            ld a, $3F                       ; the boxes for the size
            call og8
            dec a
            push af
            ld hl, SPKATK & $FFFF
            ld b, SPKATK >> 16
            call o_ptr4
            ld a, $32
            call o_set3
            pop af
            ld hl, SPKBDY & $FFFF
            ld b, SPKBDY >> 16
            call o_ptr4
            ld a, $2E
            call o_set3
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            call o_hurt
            ld a, $41
            call og8
            and a
            ret z
            ld a, $40
            call og8
            jp pb_add
; the object's 3-byte pointer at offset A <- B:HL
o_set3:     push hl
            call ozf
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            ret

; ---- Obj0E: star post (Obj0E_Load). Entry +6: its number, +7: the camera side on a restart; the
; top spins round once when touched (8 px about the post, steps of $20), then blinks
POSTSCR    = $3D938D               ; AniScr_3D938D: the post
POSTTOP    = $2A1C                 ; Spr_01B5_2A1C: the top
ngp_3D9278: ld hl, $85
            ld a, 1
            call o_pal
            ld e, $40
            ld a, $10
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld a, $27
            call og8
            ld e, a
            ld a, $26
            call os8
            ld e, 1
            ld a, $3E
            call os8
            ld hl, POSTSCR & $FFFF
            ld b, POSTSCR >> 16
            call o_script
            call o_ent
            ld a, [t_ent + 6]               ; already passed (number <= the last one): blinking
            call .passed
            jr c, .blk
            ld hl, .wait
            ld a, OBJB
            call obj_setprg
.wait:      ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .draw
            call o_touch
            jr nc, .draw
            call o_ent                      ; ActivateLmpPost
            ld a, [t_ent + 6]
            call .passed
            jr c, .blk
            ld a, [t_ent + 6]
            ld [lp_id], a
            ld a, [t_ent + 7]
            ld [lp_p2], a
            ld a, $12
            call og16
            ld a, l
            ld [lp_x], a
            ld a, h
            ld [lp_x + 1], a
            ld a, $16
            call og16
            ld de, 13
            add hl, de
            ld a, l
            ld [lp_y], a
            ld a, h
            ld [lp_y + 1], a
            ld a, [lvl_time]
            ld [lp_time], a
            ld a, [lvl_time + 1]
            ld [lp_time + 1], a
            ld e, 0
            ld a, $3F
            call os8
            ld hl, $84                      ; (Lamp Post)
            call snd_play
            ld hl, .spin
            ld a, OBJB
            call obj_setprg
.spin:      call .blink
            ld a, $10
            call ozf
            ld a, [hl]
            add a, $20
            ld [hl], a
            cp $40
            jr nz, .draw
.blk:       ld hl, .bl
            ld a, OBJB
            call obj_setprg
.bl:        call .blink
.draw:      ld a, $10                       ; the top: 8 px round the post's top (30 px up)
            call og8
            ld de, 8
            call o_sine
            push de
            push hl
            call o_scr
            pop de
            ld hl, o_sx
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            pop de
            ld hl, o_sy
            ld a, [hl]
            sub 30
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl-], a
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc d
            ld [hl], a
            ld a, $3E
            call og8
            and a
            ld a, $27
            jr z, .p
            ld a, $28
.p:         call og8
            ld c, a
            ld de, POSTTOP
            ld a, $10
            call o_putspr
            call o_anim
            jp obj_offkill
; lampPostID >= A (signed: $FF none): carry
.passed:    ld c, a
            ld a, [lp_id]
            xor $80
            ld b, a
            ld a, c
            xor $80
            ld c, a
            ld a, b
            cp c
            ccf
            ret
.blink:     ld a, $3F
            call ozf
            ld a, [hl]
            inc a
            cp 3
            jr c, .b1
            push hl
            ld a, $3E
            call ozf
            ld a, [hl]
            xor 1
            ld [hl], a
            pop hl
            xor a
.b1:        ld [hl], a
            ret

; ---- Obj0F: signpost (Obj0F_Load). Touched: the camera stops at its right end, the time stops; the
; sign drops from the screen's top (5 px a step), spins, waits 30 steps, stops on Sonic's face;
; then the act's results (LoadTitleCard)
SIGNSPIN   = $3CE58F               ; AniScr_3CE58F
SIGNEND    = $3CE5ED               ; AniScr_3CE5ED
ngp_3CE40E: ld e, $10
            ld a, $14
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld e, 0
            ld a, $41
            call os8
            ld a, $42
            call os8
            ld hl, .wait
            ld a, OBJB
            jp obj_setprg
.wait:      call o_touch
            jr nc, .draw
            ld hl, 4
            xor a
            call o_pal
            ld hl, 5
            ld a, 1
            call o_pal
            ld hl, $AA                      ; (Signpost Falling)
            call snd_play
            call sign_end                   ; sub_39E9BF
            ld hl, SIGNSPIN & $FFFF
            ld b, SIGNSPIN >> 16
            call o_script
            ld a, [ncam_y]                  ; from just above the screen
            add a, $98
            ld e, a
            ld a, [ncam_y + 1]
            adc a, 0
            ld d, a
            ld a, $16
            call os16
            ld hl, .fall
            ld a, OBJB
            call obj_setprg
.fall:      ld a, $16
            call og16
            ld de, -5
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $3E
            call og16
            ld a, e                         ; Y >= its place: on
            sub l
            ld a, d
            sbc h
            jr nc, .draw
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, 30
            ld a, $40
            call os8
            ld hl, .w30
            ld a, OBJB
            call obj_setprg
.w30:       ld a, $40
            call ozf
            dec [hl]
            jr nz, .draw
            ld hl, .face
            ld a, OBJB
            call obj_setprg
.face:      ld a, $41
            call og8
            dec a
            jr nz, .draw
            ld hl, $24                      ; (Act Clear)
            call snd_play
            ld hl, SIGNEND & $FFFF
            ld b, SIGNEND >> 16
            call o_script
            ld a, 3
            ld [lvl_state], a
            xor a                           ; sub_3CE4FD: no more camera limits; the results
            ld [lim_en], a
            ld hl, results
            call o_new
            ld hl, .draw
            ld a, OBJB
            call obj_setprg
.draw:      call obj_offkill
            jp o_anim
; sub_39E9BF: the end of an act: the camera's left limit set to its right one (the level's end:
; the camera settles there), the time stops
sign_end:   ld a, [lim_en]
            bit 0, a
            jr nz, .l
            ld a, [lv_w]                    ; (no limits yet: the level's: width - 160)
            sub 160
            ld [lim_x1], a
            ld a, [lv_w + 1]
            sbc 0
            ld [lim_x1 + 1], a
.l:         ld a, [lim_x1]
            ld [lim_x0], a
            ld a, [lim_x1 + 1]
            ld [lim_x0 + 1], a
            ld a, [lim_en]
            or 1
            ld [lim_en], a
            ld a, 2
            ld [lvl_state], a
            ret

; ---- the act's results (LoadTitleCard; its screen comes with the results / title cards): for now
; the tally's time, then the next act
results:    ld e, 150
            ld a, $44
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       ld a, $44
            call ozf
            dec [hl]
            ret nz
            ld a, 4                         ; sub_39EA85
            ld [lvl_state], a
            jp obj_kill

; ---- Obj18-1B (and Aquatic Relix's 45-48): moving platforms (Obj_PltfrmLoad). Entry +6: speed,
; +8: direction (0 positive), +9: the range either side (0: still); structure +10: palette 2,
; +12: axis (0 vertical), +13: solid sides. At each end it stops for 3 steps, then turns
ngp_3A033A: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $18
            call os16
            ld a, [t_ent + 8]
            push af
            ld e, a
            ld a, $10
            call os8
            ld a, [t_ent + 6]               ; DE = speed, negated for direction 1, 0 when still
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            pop af
            and a
            jr z, .p
            call negde
.p:         ld a, [t_ent + 9]
            and a
            jr nz, .r
            ld de, 0
.r:         push de
            call o_st
            ld a, [t_st + 13]
            ld e, a
            ld a, $44
            call os8
            pop de
            ld a, [t_st + 12]
            and a
            jr nz, .h
            ld a, $1C                       ; vertical
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld e, 0
            ld a, $42
            call os8
            ld a, [t_ent + 9]
            ld e, a
            ld a, $43
            call os8
            jr .b
.h:         ld a, $1A                       ; horizontal
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld e, 0
            ld a, $43
            call os8
            ld a, [t_ent + 9]
            ld e, a
            ld a, $42
            call os8
.b:         ld a, $12                       ; its start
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
            ld a, [t_st + 10]
            ld l, a
            ld a, [t_st + 11]
            ld h, a
            and l
            inc a
            jr z, .np
            ld a, 1
            call o_pal
.np:        ld e, 0
            ld a, $45
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            call o_anim
            ld a, $45
            call og8
            dec a
            jr z, .pause
            ld a, $43                       ; vertical range: at an end, turn
            call og8
            and a
            jr z, .xc
            ld c, a
            ld a, $40
            ld b, $16
            call plat_end
            jr nc, .xc
            ld a, $1C
            call plat_neg
            jr .turn
.xc:        ld a, $42
            call og8
            and a
            jr z, .move
            ld c, a
            ld a, $3E
            ld b, $12
            call plat_end
            jr nc, .move
            ld a, $1A
            call plat_neg
            jr .turn
.move:      ld a, $1A                       ; X += X speed, Y += Y speed (8.8)
            call og16
            ld b, h
            ld c, l
            ld a, $11
            call ozf
            call add_83
            ld a, $1C
            call og16
            ld b, h
            ld c, l
            ld a, $15
            call ozf
            call add_83
.push:      ld a, $44
            call og8
            jp pb_add
.turn:      ld e, 1
            ld a, $45
            call os8
            ld e, 3
            ld a, $46
            call os8
.pause:     ld a, $46
            call ozf
            dec [hl]
            jr nz, .push
            ld e, 0
            ld a, $45
            call os8
            jr .move
; the position (offset B) at or past an end of its range (start at offset A, range C)? carry
plat_end:   push bc
            call og16                       ; HL = start
            pop bc
            push hl
            ld a, l
            sub c
            ld e, a
            ld a, h
            sbc 0
            ld d, a                         ; DE = start - range
            ld a, b
            push bc
            call og16                       ; HL = position
            pop bc
            call cps                        ; position < start - range... 
            ccf                             ;   (<= : position - 1 < DE)
            jr nc, .lo
            ld a, l
            cp e
            jr nz, .nlo
            ld a, h
            cp d
            jr nz, .nlo
.lo:        pop de
            scf
            ret
.nlo:       pop de                          ; DE = start + range: position < it: inside
            ld a, e
            add a, c
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            call cps
            ccf
            ret
; the word at offset A negated
plat_neg:   push af
            call og16
            ld d, h
            ld e, l
            call negde
            pop af
            jp os16
negde:      xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ret

; ---- the badniks' common end of a step: hit by the player: destroyed; its attack box hurts; off
; the 3 x 3 screens: gone
bad_coll:   ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .h
            call o_atkby
            jr nc, .h
            pop hl                          ; (BadnikDestroy: not back to the program)
            jp badnik_destroy
.h:         ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            call nz, o_hurt
            jp obj_offkill

; ---- Obj20: Chopper (Obj20_Load): jumps out of the water at 6.4 px a step, gravity $52
ngp_3D3106: ld de, 0
            ld a, $1A
            call os16
            ld e, $10
            ld a, $14
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
.jump:      ld de, $666
            ld a, $1C
            call os16
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_addspd
            ld a, $1C
            call og16
            ld de, -$52
            add hl, de
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld e, 0
            bit 7, d
            jr z, .up
            inc e                           ; (falling: +41 = 1; back at its start: jump again)
            ld a, $41
            call os8
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call og16
            ld a, l                         ; (DE = start; Y > start: on)
            cp e
            jr nz, .ne
            ld a, h
            cp d
            jr z, .again
.ne:        call cps
            jr nc, .draw
.again:     ld hl, .jump
            ld a, OBJB
            call obj_setprg
            jr .draw
.up:        ld a, $41
            call os8
.draw:      call o_anim
            jp bad_coll

; ---- the HUD (DoHUD_Main, story mode: ShowHUD_Time, ShowHUD_Rings, ShowHUDLifes): sprites at fixed
; screen places; the lives at the screen's bottom (NGPC y 148: 8 lines higher on the GBC's 144)
HEXNUM     = $39D4A4               ; HexNumSprites: 0-F
HUDNUM     = $39D890               ; HUDNumbers: 0-9 (the zero rings' flash)
HUDRING    = $28FC                 ; HUDRingSprPtrs: the ring icon's 4 frames, 6 apart
HUDCOLON   = $02D2                 ; Spr_000A_02D2: ':'
HUDLIFE    = $2898                 ; Spr_0197_2898: Sonic's life icon
hud_load:   ld hl, 8                        ; slot 0: the HUD's; slot 1: the zero rings' red (DoHUD_Main:
            xor a                           ;   its parent's palette $20, +0D -> +46)
            call o_pal
            ld hl, $20
            ld a, 1
            call o_pal
            ld e, $18
            ld a, $14
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       ld a, $27                       ; the time: M:SS at (15, 15)
            call og8
            ld [hud_pal], a
            ld a, 15
            ld [o_sy], a
            xor a
            ld [o_sy + 1], a
            ld a, [lvl_time]
            ld l, a
            ld a, [lvl_time + 1]
            ld h, a
            ld c, 30
            call div16                      ; HL = seconds
            ld c, 60
            call div16                      ; HL = minutes, A = seconds
            push af
            ld a, l
            cp 10
            jr c, .m
            ld a, 9
.m:         ld c, 15
            call hud_hex
            ld de, HUDCOLON
            ld c, 23
            call hud_spr
            pop af
            ld l, a
            ld h, 0
            ld c, 10
            call div16
            push af
            ld a, l
            ld c, 31
            call hud_hex
            pop af
            ld c, 39
            call hud_hex
            ld a, 31                        ; the rings: icon at (15, 31), 3 digits from 23
            ld [o_sy], a
            ld a, [fc_tick]
            and $0C
            srl a
            srl a
            ld c, a
            add a, a
            add a, c
            add a, a                        ; 6 x frame
            ld e, a
            ld d, 0
            ld hl, HUDRING
            add hl, de
            ld d, h
            ld e, l
            ld c, 15
            call hud_spr
            ld a, [rings]
            ld l, a
            ld a, [rings + 1]
            ld h, a
            or l
            jr nz, .rn
            ld a, [fc_tick]                 ; none: the counter flashes red (HUDNumbers, palette +0D)
            bit 4, a
            jr z, .rn
            ld a, 1
            ld [hud_red], a
            push hl
            ld a, $28
            call og8
            ld [hud_pal], a
            pop hl
.rn:        ld c, 100
            call div16
            push af
            ld a, l
            ld c, 23
            call hud_dig
            pop af
            ld l, a
            ld h, 0
            ld c, 10
            call div16
            push af
            ld a, l
            ld c, 31
            call hud_dig
            pop af
            ld c, 39
            call hud_dig
            xor a
            ld [hud_red], a
            ld [hud_pal], a                 ; the lives: icon (15, 140), the count at 27; palette id 0
                                            ;   (Sonic's part 1: GBC OBJ palette 0)
            ld a, 140
            ld [o_sy], a
            ld de, HUDLIFE
            ld c, 15
            call hud_spr
            ld a, [lives]
            bit 7, a
            jr z, .l
            xor a
.l:         cp 10
            jr c, .l9
            ld a, 9
.l9:        ld c, 27
            jp hud_hex
; digit A at x C (red HUDNumbers when hud_red)
hud_dig:    ld b, a
            ld a, [hud_red]
            and a
            ld a, b
            jr z, hud_hex
            ld hl, HUDNUM & $FFFF
            ld b, HUDNUM >> 16
            push bc
            call o_ptr4
            pop bc
            ld d, h
            ld e, l
            jr hud_spr
; hex digit A (HexNumSprites) at x C
hud_hex:    ld hl, HEXNUM & $FFFF
            ld b, HEXNUM >> 16
            push bc
            call o_ptr4
            pop bc
            ld d, h
            ld e, l
; sprite DE at (C, o_sy), the HUD's flags and palette
hud_spr:    ld a, c
            ld [o_sx], a
            xor a
            ld [o_sx + 1], a
            ld a, [hud_pal]
            ld c, a
            ld a, $18
            jp o_putspr
; HL / C -> HL, A = the rest
div16:      xor a
            ld b, 16
.d:         add hl, hl
            rla
            jr c, .s
            cp c
            jr c, .n
.s:         sub c
            inc l
.n:         dec b
            jr nz, .d
            ret

; ---- Obj14-17: ramps / pipes (Obj14_Load): touched, the player follows the entry's path (+6, 3
; bytes; +9: the direction to enter by); the structure's +10-12 ORed: +0D for the path (0: the
; ramps, which need the player on the ground at speed 5 or more); then 60 steps off
ngp_39FB34: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3E
            call os8
            ld a, [t_ent + 7]
            ld e, a
            ld a, $3F
            call os8
            ld a, [t_ent + 8]
            ld e, a
            ld a, $40
            call os8
            ld a, [t_ent + 9]
            ld e, a
            ld a, $45
            call os8
            call o_st
            ld a, [t_st + 10]
            ld b, a
            ld a, [t_st + 11]
            or b
            ld b, a
            ld a, [t_st + 12]
            or b
            ld e, a
            ld a, $44
            call os8
            ld de, 0
            ld a, $42
            call os16
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            ld a, $42
            call og16
            ld a, h
            or l
            jr z, .t
            dec hl
            ld d, h
            ld e, l
            ld a, $42
            call os16
            jr .draw
.t:         ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .draw
            call o_touch
            jr nc, .draw
            ld a, $45
            call og8
            ld [pa_dir], a
            ld a, $44
            call og8
            ld [pa_d], a
            and $7F
            ld a, 1
            jr z, .r
            xor a
.r:         ld [pa_run], a
            ld a, $3E
            call ozf
            ld a, [hl+]
            ld [pa_p], a
            ld a, [hl+]
            ld [pa_p + 1], a
            ld a, [hl]
            ld [pa_p + 2], a
            ld hl, plr_path
            ld a, 1
            call far_call
            jr nc, .draw
            ld de, 60
            ld a, $42
            call os16
.draw:      jp o_anim

objs_end:

; ---- Obj1C: breakable wall (Obj1C_Load). Entry +6: the blocks (0: 1), +7: the direction of the next
; (0 right, 1 up, 2 left, 3 down; 32 px). Solid at the sides unless the player is small (rolling):
; then a hit removes the 32 x 32 block from plane 1 and throws its four pieces; on to the next block
WALLBDY    = $3CFB62               ; HbBdy_3CFB62: -16, -16, 32, 32
WALLPIECE  = $2A34                 ; Spr_01B7_2A34
ngp_3CFB78: call o_ent
            ld a, [t_ent + 6]
            and a
            jr nz, .c
            inc a
.c:         ld e, a
            ld a, $3E
            call os8
            ld a, [t_ent + 7]
            ld e, a
            ld a, $10
            call os8
            ld hl, WALLBDY & $FFFF
            ld b, WALLBDY >> 16
            ld a, $2E
            call o_set3
.blk:       call w_pos                      ; this block removed already: the next
            call wall_chk
            jr nz, .next
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.run:       call obj_offkill
            ld a, [P_FL]
            bit 2, a
            jr nz, .atk
            ld a, $0C                       ; its sides solid
            jp pb_add
.atk:       call o_atkby
            ret nc
            ld hl, $8F                      ; (S_012)
            call snd_play
            call w_pos
            call wall_rm
            ld a, $3E
            call og8
            dec a
            jr z, .last
            ld hl, w_debris                 ; the pieces (at this block)
            call o_new
            jr c, .next
            push de
            call w_pos
            pop bc
            push hl
            ld hl, $12
            add hl, bc
            pop bc
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            inc hl
            inc hl
            ld [hl], e
            inc hl
            ld [hl], d
.next:      ld a, $3E
            call ozf
            dec [hl]
            jr z, .end
            ld a, $10                       ; one block on
            call og8
            and 3
            add a, a
            add a, a
            ld hl, w_step
            add a, l
            ld l, a
            jr nc, .s
            inc h
.s:         ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            push hl
            ld a, $12
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            pop hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, $16
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $16
            call os16
            jr .blk
.end:       call obj_deact
            jp obj_kill
.last:      call obj_deact_gone                ; (SomeObjDestruct) the last one: it becomes the pieces
            ld a, $2E
            call ozf
            xor a
            ld b, 8
.z:         ld [hl+], a
            dec b
            jr nz, .z
            jr w_dinit
w_step:     dw 32, 0, 0, 32, -32, 0, 0, -32
; the object's position -> HL = X, DE = Y
w_pos:      ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $12
            jp og16

; sub_3CFCDD: four pieces from the block's corners (+/-8), thrown the way the player moves (X speed 1,
; Y 2.5, each +/- RNG & $7F - $28), falling ($10 / -$50 a step) for 20 steps. Piece at +40 + 10 i:
; X (8.16: fraction, word), Y (same), X speed, Y speed
w_debris:
w_dinit:    ld hl, $81
            xor a
            call o_pal
            ld e, $18
            ld a, $14
            call os8
            ld a, $40
            ld bc, 8
            ld de, 8
            call .p
            ld a, $4A
            ld bc, -8
            ld de, -8
            call .p
            ld a, $54
            ld bc, -8
            ld de, 8
            call .p
            ld a, $5E
            ld bc, 8
            ld de, -8
            call .p
            ld e, 20
            ld a, $0D
            call os8
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
.p:         push af                         ; sub_3CFC50: piece A at the position + (BC, DE)
            push de
            ld a, $12
            call og16
            add hl, bc
            ld b, h
            ld c, l
            pop de
            ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            pop af
            call ozf
            xor a
            ld [hl+], a
            ld [hl], c
            inc hl
            ld [hl], b
            inc hl
            ld [hl+], a
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            push hl
            call rng_next                   ; X speed: $100 (- when the player goes left) + rnd
            ld a, l
            and $7F
            sub $28
            ld c, a
            sbc a, a
            ld b, a
            ld hl, $100
            ld a, [P_XSP + 1]
            bit 7, a
            jr z, .r
            ld hl, -$100
.r:         add hl, bc
            ld d, h
            ld e, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            push hl
            call rng_next                   ; Y speed: $280 + rnd
            ld a, l
            and $7F
            sub $28
            ld c, a
            sbc a, a
            ld b, a
            ld hl, $280
            add hl, bc
            ld d, h
            ld e, l
            pop hl
            ld [hl], e
            inc hl
            ld [hl], d
            ret
.run:       ld a, $40
            call .m
            ld a, $4A
            call .m
            ld a, $54
            call .m
            ld a, $5E
            call .m
            ld a, $0D
            call ozf
            dec [hl]
            ret nz
            jp obj_kill
.m:         call ozf                        ; sub_3CFC92: speeds, then the position, drawn
            push hl
            ld de, 6
            add hl, de
            ld a, [hl]                      ; X speed + $10
            add a, $10
            ld [hl+], a
            ld c, a
            ld a, [hl]
            adc a, 0
            ld [hl+], a
            ld b, a
            ld a, [hl]                      ; Y speed - $50
            sub $50
            ld [hl+], a
            ld e, a
            ld a, [hl]
            sbc 0
            ld [hl], a
            ld d, a
            pop hl
            push de
            call add_83                     ; X (8.16) += BC
            inc hl
            pop bc
            call add_83                     ; Y += Y speed
            ld d, [hl]                      ; the position -> +12, +16 for the sprite
            dec hl
            ld e, [hl]
            dec hl
            dec hl
            ld b, [hl]
            dec hl
            ld c, [hl]
            ld a, $16
            call os16
            ld d, b
            ld e, c
            ld a, $12
            call os16
            call o_scr
            ld a, $27
            call og8
            ld c, a
            ld de, WALLPIECE
            ld a, $18
            jp o_putspr

section wram, $C300
hud_pal:    ds 1
hud_red:    ds 1
