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
            call obj_setprg             ; (and on into it, as the original)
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
            call obj_setprg             ; (and on into it, as the original)
.run:       call obj_offkill
            call o_idle
            ret c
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
            call obj_setprg             ; (and on into it, as the original)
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
            jr z, .no                       ; (on the ground: no; carry cleared, as sub_39CE44's RCF)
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
            call ngp_byte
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
            call obj_setprg             ; (and on into it, as the original)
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
            call obj_setprg             ; (and on into it, as the original)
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
            ld hl, P_FL                     ; shield (its object: the Shield sound)
            set 5, [hl]
            jp pw_new
.inv:       ld a, low(600)                  ; invincible 600 frames (its stars: the theme)
            ld [P_INV], a
            ld a, high(600)
            ld [P_INV + 1], a
            ld hl, P_FL
            set 6, [hl]
            call pw_new
            jp play_inv
.shoe:      ld a, 40
            ld [P_SHOES], a
            jp shoe_snd                     ; (tempo 150 %)
.ring:      ld hl, 10
            jp add_rings

; the shield's / stars' object (objcc.s pw_main), once (the NGPC's stands beside the pool and waits)
pw_new:     xor a                           ; (the item's icon takes the power-up's palette in its own one's place for its
            call pal_rem                    ;   last 30 steps: with all four taken the power-up has its colours at once,
            ld a, 1                         ;   sharing them)
            call pal_rem
            ld hl, $9B
            ld a, 1
            call o_pal
            ld hl, $9B
            xor a
            call o_pal
            ld a, [pw_on]
            and a
            ret nz
            ld hl, pw_main
            ld a, OBJ2B
            call obj_new
            ret c
            ld a, 1
            ld [pw_on], a
            ret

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
            call obj_setprg             ; (and on into it, as the original)
.run:       call obj_offkill
            call o_idle
            ret c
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

; an object not in the Trial Room's acts (GetGameMode in Obj0D, 0E, 11): gone, its loader left
tr_gone:    ld a, [gmode]
            and a
            ret z
            pop af
            jp obj_kill
; ---- Obj0E: star post (Obj0E_Load). Entry +6: its number, +7: the camera side on a restart; the
; top spins round once when touched (8 px about the post, steps of $20), then blinks
POSTSCR    = $3D938D               ; AniScr_3D938D: the post
POSTTOP    = $2A1C                 ; Spr_01B5_2A1C: the top
ngp_3D9278: call tr_gone
            ld hl, $85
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
            call obj_setprg             ; (and on into it, as the original)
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
            jr z, .w0
            ld a, [hl]                      ; (the results' copies made ahead: res.s rs_prep)
            cp 20
            jr nz, .draw
            ld hl, rs_prep
            ld a, CARDB
            call far_call
            jr .draw
.w0:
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
            ld hl, results                  ; StartActClear (sub_3CE4FD): the results (the limits it clears are the front
                                            ;   plane's, not the level camera's)
            call o_new
            ld hl, .rest
            ld a, OBJB
            call obj_setprg
.rest:      call obj_offkill                ; (once the results' first picture shows, the sign is in the pictures:
            ld a, 2                         ;   results.py; RS_PIC cleared by rs_prep)
            ldh [rSVBK], a
            ld a, [RS_PIC]
            ld b, a
            ld a, 4
            ldh [rSVBK], a
            ld a, b
            cp 2
            ret nc
            jp o_anim
.draw:      call obj_offkill
            jp o_anim
; sub_39E9BF: the end of an act: the camera's left limit set to its right one (the level's end:
; the camera settles there), the time stops
sign_end:   ld a, [lim_en]
            bit 0, a
            jr nz, .l
            ld a, [lv_w]                    ; (no limits yet: the level's, InitCamera's: width - 224)
            sub 224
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

; ---- the act's results (LoadTitleCard: res.s)
results:    ld hl, rs_load                  ; (card.s / res.s)
            ld a, CARDB
            call obj_setprg
            ld hl, rs_load
            ld a, CARDB
            jp far_call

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
            call obj_setprg             ; (and on into it, as the original)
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
            call bad_coll
            ret

; ---- the HUD (DoHUD_Main, story mode: ShowHUD_Time, ShowHUD_Rings, ShowHUDLifes): sprites at fixed
; screen places; the lives at the screen's bottom (NGPC y 148: 8 lines higher on the GBC's 144)
HEXNUM     = $39D4A4               ; HexNumSprites: 0-F
HUDNUM     = $39D890               ; HUDNumbers: 0-9 (the zero rings' flash)
HUDRING    = $28FC                 ; HUDRingSprPtrs: the ring icon's 4 frames, 6 apart
HUDCOLON   = $02D2                 ; Spr_000A_02D2: ':'
HUDCOLR    = $03D0                 ; Spr_002B_03D0: ':' with HUDNumbers (the time's red)
HUDLIFE    = $2898                 ; Spr_0197_2898: Sonic's life icon
hud_load:   ld hl, 8                        ; slot 0: the HUD's; slot 1: the zero rings' red (DoHUD_Main:
            xor a                           ;   its parent's palette $20, +0D -> +46)
            call o_pal
            ld e, $18
            ld a, $14
            call os8
            xor a                           ; (no creator: its slot goes to another object, and a boss that lands
            call ozf                        ;   there would take the HUD away with its own: boss.s bo_kids)
            ld a, l
            or 8
            ld l, a
            xor a
            ld [hl+], a
            ld [hl], a
            call hud_reset
            ld hl, .run
            ld a, OBJB
            jp obj_setprg
; (the digits' sprites are worked out only when the values change: hud_dt time, hud_dr rings, hud_dl
; lives; the requests go to HUDQ, ospr.s hud_go shows them)
.run:       ld a, [hud_gone]                ; (DoHUD_Frame: RemoveHUD asked: its palettes freed, its OAM entries
            and a                           ;   left to the next sprite build, the object gone)
            jr z, .on
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            xor a
            ld [hud_on], a
            jp obj_kill
.on:        xor a                           ; (nothing changed: the requests as they are)
            ld [hud_chg], a
            ld a, $27
            call og8
            ld hl, hud_kp
            cp [hl]
            jr z, .k1
            ld [hl], a
            ld hl, hud_chg
            inc [hl]
.k1:        call hud_trd
            ld a, [hud_fr]
            push af
            call hud_tm
            pop bc
            ld a, [gmode]                   ; (a trial's: the hundredths too, new each step)
            and a
            jr z, .k3
            ld a, [hud_fr]
            cp b
            jr z, .k3
            ld a, 1
            ld [hud_chg], a
.k3:        ld a, [g_timer]                 ; (GlobalTimerLo: ShowHUDRingIcon, the zero rings flash)
            and $0C
            ld hl, hud_kf
            cp [hl]
            jr z, .k2
            ld [hl], a
            ld hl, hud_chg
            inc [hl]
.k2:        xor a                           ; none: the counter flashes red (HUDNumbers, palette +0D)
            ld [hud_red], a
            ld a, [rings]
            ld l, a
            ld a, [rings + 1]
            ld h, a
            or l
            jr nz, .rf
            push hl
            ld hl, $20                      ; (its palette only while the rings are 0: the four
            ld a, 1                         ;   object palettes are few)
            call o_pal
            pop hl
            ld a, [g_timer]
            bit 4, a
            jr z, .rn
            ld a, 1
            ld [hud_red], a
            jr .rn
.rf:        ld a, [gmode]                   ; (ADVANCED: with 50 rings OK! in turn with the count)
            cp 2
            jr nz, .r5
            ld a, h
            and a
            jr nz, .ok
            ld a, l
            cp 50
            jr c, .r5
.ok:        ld a, [g_timer]
            and $10
            jr z, .r5
            ld a, 2
            ld [hud_red], a
.r5:        ldh a, [hud_tp]                 ; (the time's red from 9:00 needs it too)
            and a
            jr z, .rr
            push hl
            ld hl, $20
            ld a, 1
            call o_pal
            pop hl
            jr .rn
.rr:        push hl
            ld a, 1
            call pal_rem
            pop hl
.rn:        call hud_rg
            call hud_lv
            ld a, [hud_chg]
            and a
            jp z, hud_go
            ldh a, [hud_tr]                 ; the time: M:SS at (15, 15)
            and a
            ld a, $27
            jr z, .tp
            inc a                           ; (red: the zero rings' palette)
.tp:        call og8
            ld [hud_pal], a
            xor a
            ld [hud_qn], a
            ld [o_sy + 1], a
            ld a, 15
            ld [o_sy], a
            ld hl, hud_dt
            ld c, 15
            call hud_q
            ldh a, [hud_tr]
            and a
            ld a, [gmode]                   ; (a trial's: both ':' in one)
            jr nz, .tr
            and a
            ld de, HUDCOLON
            jr z, .tc
            ld de, SPR_COL2
            jr .tc
.tr:        and a
            ld de, HUDCOLR
            jr z, .tc
            ld de, SPR_COL2R
.tc:        ld c, 23
            call hq_put
            ld hl, hud_dt + 2
            ld c, 31
            call hud_q
            ld hl, hud_dt + 4
            ld c, 39
            call hud_q
            ld a, [gmode]
            and a
            call nz, hud_hh
            ld a, $27                       ; the rings: icon at (15, 31), 3 digits from 23 (the HUD's
            call og8                        ;   palette again after the time's red)
            ld [hud_pal], a
            ld a, 31
            ld [o_sy], a
            ld a, [hud_kf]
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
            call hq_put
            ld a, [hud_red]
            dec a
            jr nz, .nr
            ld a, $28
            call og8
            ld [hud_pal], a
.nr:        ld hl, hud_dr
            ld c, 23
            call hud_q
            ld hl, hud_dr + 2
            ld c, 31
            call hud_q
            ld hl, hud_dr + 4
            ld c, 39
            call hud_q
            ld a, [gmode]                   ; (no lives in a trial)
            and a
            jp nz, hud_go
            ld [hud_pal], a                 ; the lives: icon (15, 140), the count at 27; palette id 0
            ld a, 140                       ;   (Sonic's part 1: GBC OBJ palette 0)
            ld [o_sy], a
            ld de, HUDLIFE
            ld c, 15
            call hq_put
            ld hl, hud_dl
            ld c, 27
            call hud_q
            jp hud_go
; a trial's hundredths (ShowHUD_TimeMS; FramesToTimeBCD: the step in the second x 3), at 55 and 63; at 10 minutes 99
hud_hh:     ld a, [lvl_time]
            sub low(18000)
            ld a, [lvl_time + 1]
            sbc high(18000)
            ld l, 99
            jr nc, .h
            ld a, [hud_fr]
            ld l, a
            add a, a
            add a, l
            ld l, a
.h:         ld h, 0
            ld c, 10
            call div16
            push af
            ld a, l
            call hud_tdp
            ld c, 55
            call hq_put
            pop af
            call hud_tdp
            ld c, 63
            jp hq_put
; the request for the sprite at [HL] at x C
hud_q:      ld a, [hl+]
            ld e, a
            ld d, [hl]
            jp hq_put
; the time's digits when the time changed (one step on: only the frame of the second counts on)
hud_tm:     ld a, [lvl_time]
            ld l, a
            ld a, [lvl_time + 1]
            ld h, a
            ld a, [hud_lt]
            ld e, a
            ld a, [hud_lt + 1]
            ld d, a
            ld a, l
            ld [hud_lt], a
            ld a, h
            ld [hud_lt + 1], a
            ld a, l
            cp e
            jr nz, .n
            ld a, h
            cp d
            ret z
.n:         inc de
            ld a, l
            cp e
            jr nz, .f
            ld a, h
            cp d
            jr nz, .f
            ld a, [hud_fr]
            inc a
            ld [hud_fr], a
            cp 30
            ret c
.f:         ld a, 1
            ld [hud_chg], a
            ld c, 30
            call div16                      ; HL = seconds, A = the step in the second
            ld [hud_fr], a
            ld c, 60
            call div16                      ; HL = minutes, A = seconds
            push af
            ld a, l
            cp 10
            jr c, .m
            ld a, [gmode]                   ; (a trial's time over: 9:59:99)
            and a
            jr z, .m9
            pop af
            ld a, 59
            push af
.m9:        ld a, 9
.m:         call hud_tdp
            ld hl, hud_dt
            call hud_st
            pop af
            ld l, a
            ld h, 0
            ld c, 10
            call div16
            push af
            ld a, l
            call hud_tdp
            ld hl, hud_dt + 2
            call hud_st
            pop af
            call hud_tdp
            ld hl, hud_dt + 4
hud_st:     ld [hl], e
            inc hl
            ld [hl], d
            ret
; the rings' digits when the count or the red changed (HL = the count)
hud_rg:     ld a, [hud_red]
            ld b, a
            ld a, [hud_rr]
            cp b
            jr nz, .c
            ld a, [hud_rk]
            cp l
            jr nz, .c
            ld a, [hud_rk + 1]
            cp h
            ret z
.c:         ld a, 1
            ld [hud_chg], a
            ld a, b
            ld [hud_rr], a
            ld a, l
            ld [hud_rk], a
            ld a, h
            ld [hud_rk + 1], a
            ld a, b
            cp 2
            jr z, .ok
            ld c, 100
            call div16
            push af
            ld a, l
            call hud_dgp
            ld hl, hud_dr
            call hud_st
            pop af
            ld l, a
            ld h, 0
            ld c, 10
            call div16
            push af
            ld a, l
            call hud_dgp
            ld hl, hud_dr + 2
            call hud_st
            pop af
            call hud_dgp
            ld hl, hud_dr + 4
            jr hud_st
.ok:        ld de, SPR_OK                   ; (OK!: its pieces)
            ld hl, hud_dr
            call hud_st
            inc hl
            inc de
            inc de
            call hud_st
            inc hl
            inc de
            inc de
            jr hud_st
; the lives' digit when they changed
hud_lv:     ld a, [lives]
            ld hl, hud_lk
            cp [hl]
            ret z
            ld [hl], a
            ld hl, hud_chg
            ld [hl], 1
            bit 7, a
            jr z, .l
            xor a
.l:         cp 10
            jr c, .l9
            ld a, 9
.l9:        call hud_hexp
            ld hl, hud_dl
            jr hud_st
; the time's red (DoHUD_Main): from 9:00 (16200 steps) with Time Over on, while GlobalTimer's bit 4 is set,
; HUDNumbers and Spr_002B_03D0 in the zero rings' palette (hud_tp: past 9:00, hud_tr: red now; a change: the
; digits again, hud_tm made to take a time two apart)
hud_trd:    ld b, 0
            ld a, [opt_tmo]
            and a
            jr z, .s
            ld a, [lvl_time]
            sub low(16200)
            ld a, [lvl_time + 1]
            sbc high(16200)
            jr c, .s
            inc b
.s:         ld a, b
            ldh [hud_tp], a
            and a
            jr z, .t
            ld a, [g_timer]
            and $10
            jr z, .t
            ld a, 1
.t:         ld c, a
            ldh a, [hud_tr]
            cp c
            ret z
            ld a, c
            ldh [hud_tr], a
            ld a, 1
            ld [hud_chg], a
            ld a, [lvl_time]
            add a, 2
            ld [hud_lt], a
            ld a, [lvl_time + 1]
            adc a, 0
            ld [hud_lt + 1], a
            ret
; the time's digit A -> DE: HUDNumbers when red, else HexNumSprites
hud_tdp:    ld b, a
            ldh a, [hud_tr]
            jr hud_dg
; digit A -> DE: HUDNumbers when red, else HexNumSprites
hud_dgp:    ld b, a
            ld a, [hud_red]
hud_dg:     and a
            ld a, b
            jr z, hud_hexp
            ld hl, HUDNUM & $FFFF
            ld b, HUDNUM >> 16
            jr hud_p
hud_hexp:   ld hl, HEXNUM & $FFFF
            ld b, HEXNUM >> 16
hud_p:      call o_ptr4
            ld d, h
            ld e, l
            ret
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
            call obj_setprg             ; (and on into it, as the original)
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

; ---- more than 10 sprites on a line (the Color shows the first 10 by OAM order; the NGPC has no such limit):
; the entries after the HUD's in units (Sonic's; then runs of the objects' entries with the same attribute bit 4,
; their object's number's parity: an object's layers stay together and in order) rotated, a unit further each
; picture: the picture between (OAMMID, shown first) starts with unit k, the step's own (the shadow) with k + 1,
; the next step's with k + 2 and k + 3, so what a line drops changes every frame (flicker, as Game Boy games do
; it) instead of losing the same sprites.
; Line counts by a difference array (WRAM 6 SPL_CNT: +1 at y, -1 at y + 16, summed down the lines). Only with
; 11 or more entries after the HUD's (fewer cannot fill a line but on the HUD's rows). sp_se, sp_end: Sonic's
; entries' end, the shadow's end (spr.s spr_build). Run in the spare time after the step (game.s): skipped when
; the step left too little of it (that step's pictures keep the order). DE kept; leaves WRAM 1.
SPL_CNT    = $D400                          ; (WRAM 6, 256 bytes: zero between calls)
SPL_U      = $D500                          ; (WRAM 6) the units' first entries
sp_ovf:     ld a, [cd_on]                   ; (not under the title card: card.s cd_rot orders the entries)
            and a
            ret nz
            ldh a, [vbl_last]               ; (in the spare time after the step: none when it is late or
            ld c, a                         ;   too near the V-Blank that shows the picture between)
            ldh a, [vbl_cnt]
            sub c
            cp 2
            ret nc
            ldh a, [rLY]                    ; (the count: up to 10 lines; the rotation up to 14: double speed)
            cp 132
            ret nc
            ld a, [hud_on]
            ld c, a
            ld a, [sp_end]
            ld b, a                         ; B = the end
            sub c
            cp 11 * 4
            ret c
            push de
            ld a, 6
            ldh [rSVBK], a
            ; first, quickly: the sprites by their y's 16 lines (the page's last bytes); a line shows those of
            ; two bands at most: none with more than 10 in two neighbours, no line with more
            ld hl, OAMBUF
            ld d, high(SPL_CNT)
.q:         ld a, [hl]
            swap a
            or $F0
            ld e, a
            ld a, [de]
            inc a
            ld [de], a
            ld a, l
            add a, 4
            ld l, a
            cp b
            jr c, .q
            ld h, d
            ld l, $F0
            ld de, $0A00                    ; (10 bands; E: over)
            ld c, 0
.qb:        ld a, [hl]                      ; (this band and the one before, C)
            ld [hl], 0
            inc l
            push af
            add a, c
            cp 11
            jr c, .qn
            inc e
.qn:        pop af
            ld c, a
            dec d
            jr nz, .qb
            ld a, e
            and a
            jp z, .x
            ld hl, OAMBUF
            ld d, high(SPL_CNT)
.c:         ld e, [hl]                      ; y (1-159; 0 hidden: counted on lines above the screen)
            ld a, [de]
            inc a
            ld [de], a
            ld a, e
            add a, 16
            ld e, a
            ld a, [de]
            dec a
            ld [de], a
            ld a, l
            add a, 4
            ld l, a
            cp b
            jr c, .c
            ld h, d                         ; the lines: 16 above the screen, 144 on it, 16 below (cleared)
            ld l, 0
            ld c, l
            xor a
            ld e, 16
.p0:        add a, [hl]
            ld [hl], c
            inc l
            dec e
            jr nz, .p0
            ld e, 144 / 4
.p1:        add a, [hl]
            ld [hl], c
            inc l
            cp 11
            jr nc, .ov
            add a, [hl]
            ld [hl], c
            inc l
            cp 11
            jr nc, .ov
            add a, [hl]
            ld [hl], c
            inc l
            cp 11
            jr nc, .ov
            add a, [hl]
            ld [hl], c
            inc l
            cp 11
            jr nc, .ov
            dec e
            jr nz, .p1
            ld e, 16
.p2:        ld [hl], c
            inc l
            dec e
            jr nz, .p2
            jr .x
.ov:        ld [hl], c                      ; a line over 10: the rest cleared
            inc l
            ld a, l
            cp 176
            jr c, .ov
            ldh a, [rLY]
            cp 130
            jr nc, .x
            ld a, [P_3C]                    ; (Chaotic Space: Sonic is an object there, the first: his entries, in the
            cp K6P_CS                       ;   palettes 1 and 2, stay first too)
            jr c, .ns
            ld h, high(OAMBUF)
            ld a, [sp_se]
            or 3
            ld l, a
            ld a, [pb_list + 61]            ; (chaos.s ce_md: the results' numbers, or the emeralds in front, before
            and a                           ;   him: they stay; in the results he takes turns with himself)
            jr z, .s1
            ld c, a
.s0:        bit 4, [hl]
            jr nz, .s2
            ld a, l
            add a, 4
            ld l, a
            cp b
            jr c, .s0
            jr .se
.s2:        dec c
            jr z, .se
.s1:        ld c, [hl]
.so:        ld a, [hl]
            and 7
            dec a
            cp 2
            jr nc, .se
            ld a, [hl]
            xor c
            and $10
            jr nz, .se
            ld a, l
            add a, 4
            ld l, a
            cp b
            jr c, .so
.se:        ld a, l
            and $FC
            ld [sp_se], a
.ns:        ld de, SPL_U                    ; the units: the objects' runs (Sonic's entries stay first, after
            ld a, [sp_se]                   ;   the HUD's: the NGPC has no line limit, so he is never the one cut)
            ld l, a
            ld h, high(OAMBUF)
.un:        ld a, l
            cp b
            jr nc, .ue
            ld [de], a                      ; an object run starts
            inc e
            or 3
            ld l, a
            ld a, [hl]
            and $10
            ld c, a
.ur:        ld a, l
            add a, 4
            ld l, a
            sub 3
            cp b
            jr nc, .ue
            dec e                           ; (10 entries at most: a wider object, Gigantic Angel's long platforms,
            ld a, [de]                      ;   takes turns with itself)
            inc e
            add a, 43
            cp l
            jr z, .us
            ld a, [hl]
            and $10
            cp c
            jr z, .ur
.us:        ld a, l
            and $FC
            ld l, a
            jr .un
.ue:        ld a, e                         ; the count (SPL_U is page-aligned)
            cp 2
            jr nc, .u2
            dec a                           ; (one object alone, with Sonic beside it: its second half a unit too, so
            jr nz, .x                       ;   its own entries take turns: the signpost)
            ld a, [SPL_U]
            add a, b
            rra
            and $FC
            ld [de], a
            ld a, 2
.u2:
            ld c, a
            ld a, [sp_rc]
.m:         cp c
            jr c, .mk
            sub c
            jr .m
.mk:        ld h, high(SPL_U)               ; k: the picture between's (shown first), k + 1 the step's,
            ld l, a                         ;   k + 2 the next step's (mod the count)
            ld d, [hl]
            inc a
            cp c
            jr c, .m2
            xor a
.m2:        ld l, a
            ld e, [hl]
            inc a
            cp c
            jr c, .m3
            xor a
.m3:        ld [sp_rc], a
            push de
            ld a, [sp_se]
            ld l, a
            ld a, e
            cp l
            jr z, .r2
            ld b, a
            ld a, [sp_end]
            ld c, a
            ld h, high(OAMBUF)
            call sp_rot
.r2:        pop de
            ld a, 2
            ldh [rSVBK], a
            ld a, [sp_se]
            ld l, a
            ld a, d
            cp l
            jr z, .x
            ld b, a
            ld a, [sp_end]
            ld c, a
            ld h, high(OAMMID)
            call sp_rot
.x:         ld a, 1
            ldh [rSVBK], a
            pop de
            ret

; entries [L, C) of page H rotated so the one at B comes first (L < B < C): three reversals
sp_rot:     push hl
            push bc
            ld d, h
            ld a, b
            sub 4
            ld e, a
            call sp_rev
            pop bc
            pop hl
            push hl
            push bc
            ld l, b
            ld d, h
            ld a, c
            sub 4
            ld e, a
            call sp_rev
            pop bc
            pop hl
            ld d, h
            ld a, c
            sub 4
            ld e, a
; entries L to E of page H (D = H) reversed in place
sp_rev:     ld a, l
            cp e
            ret nc
            ld b, 4
.b:         ld c, [hl]
            ld a, [de]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc e
            dec b
            jr nz, .b
            ld a, e
            sub 8
            ld e, a
            jr sp_rev

; the HUD's request (as o_putspr): sprite DE at (C, o_sy), flags $18, palette hud_pal -> HUDQ; a request
; unlike the last step's marks it (hud_pd) for ospr.s hud_go
hq_put:     ld a, [hud_qn]
            cp HUD_N
            ret nc
            ld b, a
            inc a
            ld [hud_qn], a
            ld a, b
            add a, a
            add a, a
            add a, a
            add a, low(HUDQ)
            ld l, a
            ld h, high(HUDQ)
            ld a, e
            cp [hl]
            jr nz, .d0
            inc l
            ld a, d
            cp [hl]
            jr nz, .d1
            inc l
            ld a, c
            cp [hl]
            jr nz, .d2
            inc l
            inc l
            ld a, [o_sy]
            cp [hl]
            jr nz, .d4
            inc l
            inc l
            inc l
            ld a, [hud_pal]                 ; (bits 3-7: no object, ospr.s FCU)
            or $F0
            cp [hl]
            ret z
            ld [hl], a
            jr .m
.d0:        ld [hl], e
            inc l
.d1:        ld [hl], d
            inc l
.d2:        ld [hl], c
            inc l
            ld [hl], 0
            inc l
.d4:        ld a, [o_sy]
            ld [hl+], a
            ld a, [o_sy + 1]
            ld [hl+], a
            ld [hl], $18
            inc l
            ld a, [hud_pal]
            or $F0
            ld [hl], a
.m:         ld a, b
            add a, low(hud_pd)
            ld l, a
            ld h, high(hud_pd)
            ld [hl], 1
            ret

; ---- the HUD's sprites (in this bank: the fixed bank is full; hud_load fills HUDQ with hud_qn requests; hq_put marks the changed ones
; in hud_pd): a request's frame shows once it is ready (until then the one before it: no blank digit
; while a new one uploads); the shown frames are kept (stamped) every step; their OAM entries (HUDOAM,
; hud_on bytes; per request hud_off, hud_len) are rebuilt only for a changed request
hud_go:     ld a, 6
            ldh [rSVBK], a
            ld a, 1                         ; (the upload queue: not in the V-Blank meanwhile, ospr.s fl_mid)
            ld [FC_BZ], a
            ld de, hud_fn                   ; the shown frames kept (ospr.s fc_ent: FC + 8 x frame, its step at + 4)
            ldh a, [fc_tick]
            ld c, a
            ld b, HUD_N
.st:        ld a, [de]
            inc e
            cp FC_N
            jr nc, .sn
            add a, a
            add a, a
            or 2
            ld l, a
            ld h, high(FC) >> 1
            add hl, hl
            ld [hl], c
.sn:        dec b
            jr nz, .st
            ld hl, hud_pd                   ; (no request marked: most steps)
            xor a
            ld b, HUD_N
.any:       or [hl]
            inc l
            dec b
            jr nz, .any
            and a
            jr z, .x
            ld a, [hud_on]                  ; (none shown yet: all at once, as the original's, once every frame is
            and a                           ;   ready; their uploads asked for meanwhile)
            jr nz, .go
            ld de, HUDQ
            ld b, HUD_N
.pc:        push bc
            push de
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            cp $FF
            jr z, .pn
            ld d, a
            ld e, c
            call fc_get_r
.pn:        pop de
            pop bc
            jr c, .x
            ld a, e
            add a, 8
            ld e, a
            dec b
            jr nz, .pc
            ld a, [b6714]                   ; (hidden while byte_6714 = 0: the title card, Sky Chase, Last Utopia;
            and a                           ;   and a step after Game_StartPlay)
            jr z, .x
            ld hl, cd_hud
            ld a, [hl]
            and a
            jr z, .sh
            dec [hl]
            jr .x
.sh:            ld a, 6
            ldh [rSVBK], a
.go:        xor a
            ld [hud_i], a
            ld [hud_rb], a
.l:         ld a, [hud_i]                   ; the marked requests
            ld c, a
            add a, low(hud_pd)
            ld l, a
            ld h, high(hud_pd)
            ld a, [hl]
            and a
            jr z, .nx
            ld a, c
            add a, a
            add a, a
            add a, a
            ld c, a
            add a, low(HUDQ)
            ld e, a
            ld d, high(HUDQ)                ; DE = wanted
            ld a, c
            add a, low(HUDB)
            ld l, a
            ld h, high(HUDB)                ; HL = shown
            ld a, [de]
            cp [hl]
            jr nz, .new
            inc e
            inc l
            ld a, [de]
            cp [hl]
            dec e
            dec l
            jr z, .take
.new:       push de                         ; another sprite: once ready
            push hl
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld d, a
            ld e, c
            call fc_get_r
            pop hl
            pop de
            jr c, .nx                       ; (not ready: the shown one kept, still marked)
            ld b, a
            push hl
            ld a, [hud_i]
            add a, low(hud_fn)
            ld l, a
            ld h, high(hud_fn)
            ld [hl], b
            pop hl
.take:      ld a, 1
            ld [hud_md], a
            ld b, 8                         ; into HUDB, unmarked, its OAM entries rebuilt
.cp:        ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .cp
            ld a, [hud_i]
            ld c, a
            add a, low(hud_pd)
            ld l, a
            ld h, high(hud_pd)
            ld [hl], 0
            ld a, [hud_on]                  ; (none built yet: all of them, once after the loop)
            and a
            jr z, .rb
            ld a, c                         ; this one in place: the same length, or all again
            add a, low(hud_off)
            ld l, a
            ld h, high(hud_off)
            ld a, [hl]
            add a, low(HUDOAM)
            ld e, a
            ld d, high(HUDOAM)
            push de
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, low(HUDB)
            ld l, a
            ld h, high(HUDB)
            ld a, 1
            call spr_q_r
            ld a, 6
            ldh [rSVBK], a
            pop bc
            ld a, e
            sub c
            ld b, a
            ld a, [hud_i]
            add a, low(hud_len)
            ld l, a
            ld h, high(hud_len)
            ld a, [hl]
            cp b
            jr nz, .rb
.nx:        ld hl, hud_i
            inc [hl]
            ld a, [hl]
            cp HUD_N
            jr nz, .l
            ld a, [hud_rb]
            and a
            jr nz, .all
.x:         ld a, 6
            ldh [rSVBK], a
            xor a
            ld [FC_BZ], a
            ld a, 4
            ldh [rSVBK], a
            jp rbank
.rb:        ld a, 1
            ld [hud_rb], a
            jr .nx
.all:       ld a, 6                         ; every request again, each one's place and length kept; the
            ldh [rSVBK], a                  ;   entries after them (Sonic's, shown by the V-Blank in the step's
            ld a, [hud_on]                  ;   middle) set aside and put back after the new length
            ld l, a
            ld h, high(OAMBUF)
            ld de, HUD_TMP
.sv:        ld a, l
            cp 160
            jr nc, .sd
            ld a, [hl+]
            ld [de], a
            inc e
            jr .sv
.sd:        ld a, e
            ld [HUD_TMP + $A0], a
            ld de, HUDOAM
            xor a
            ld [hud_j], a
.a:         ld a, [hud_j]
            ld c, a
            add a, low(hud_off)
            ld l, a
            ld h, high(hud_off)
            ld a, e
            sub low(HUDOAM)
            ld [hl], a
            push de
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, low(HUDB)
            ld l, a
            ld h, high(HUDB)
            ld a, 1
            call spr_q_r
            pop bc
            ld a, e
            sub c
            ld b, a
            ld a, [hud_j]
            add a, low(hud_len)
            ld l, a
            ld h, high(hud_len)
            ld [hl], b
            ld hl, hud_j
            inc [hl]
            ld a, [hl]
            cp HUD_N
            jr nz, .a
            ld a, e
            sub low(HUDOAM)
            ld [hud_on], a
            ld a, 6
            ldh [rSVBK], a
            ld hl, HUD_TMP + $A0
            ld b, [hl]
            ld l, low(HUD_TMP)
.rs:        ld a, e
            cp 160
            jr nc, .x
            ld a, b
            and a
            jr z, .rz
            ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr .rs
.rz:        xor a
            ld [de], a
            inc e
            jr .rs
; the HUD's state at a level's start: nothing shown
hud_reset:  ld hl, HUDB
            ld b, HUD_N * 8
            ld a, $FF
.b:         ld [hl+], a
            dec b
            jr nz, .b
            ld hl, hud_fn
            ld b, HUD_N
.f:         ld [hl+], a
            dec b
            jr nz, .f
            ld hl, HUDQ
            ld b, HUD_N * 8
.q:         ld [hl+], a
            dec b
            jr nz, .q
            ld [hud_lt], a
            ld [hud_lt + 1], a
            ldh [hud_tr], a
            ld [hud_kp], a
            ld [hud_kf], a
            ld [hud_rk], a
            ld [hud_rk + 1], a
            ld [hud_lk], a
            ld a, 29
            ld [hud_fr], a
            xor a
            ld [hud_on], a
            jp rbank

; ---- obj2.s code_find's search: the original address cf_a -> DE our routine, A its bank (carry: none). NGP_CODE
; (build.py): NGP_N entries of 6 bytes sorted by address: address (3), routine (2), bank
code_find_b:                                ; (by halves: linear, it was up to 20 lines when an object loads)
            ld bc, NGP_N                    ; B = the first, C = past the last still possible
.s:         ld a, b
            cp c
            ccf
            ret c                           ; (none)
            add a, c
            rra
            ld e, a                         ; E = the middle one: HL = its address' high byte
            ld l, a
            ld h, 0
            ld d, h
            add hl, hl
            add hl, de
            add hl, hl
            ld a, e
            ld de, ngp_code + 2
            add hl, de
            ld e, a
            ld a, [cf_a + 2]
            cp [hl]
            jr c, .lo
            jr nz, .hi
            dec hl
            ld a, [cf_a + 1]
            cp [hl]
            jr c, .lo
            jr nz, .hi
            dec hl
            ld a, [cf_a]
            cp [hl]
            jr c, .lo
            jr nz, .hi
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            and a
            ret
.lo:        ld c, e
            jr .s
.hi:        ld b, e
            inc b
            jr .s

; obj2.s an_keep: the step kept: B = the kind; the place: an_k
an_keep_b:  ld a, b
            ld [an_kt], a
            ld a, [an_k]
            ld c, a
            ld a, [an_k + 1]
            ld b, a
            call an_ent
            ld a, [an_kt]
            bit 7, a
            jr z, .p
            ld a, l                         ; (the wait just over: the other of the pair)
            xor $80
            ld l, a
.p:         ld a, c                         ; (obj2.s do_anim .slow: only a step that may be kept comes here)
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [an_k + 2]
            ld [hl+], a
            ld a, [an_gf]
            ld b, a
            ld a, [an_kt]
            or b
            ld [hl+], a
            ld c, a                         ; C = the kind
            ld a, [AN_CMD + 1]              ; (the wait: both commands have it there)
            ld [hl+], a
            ldh a, [oz]                     ; the script pointer as the step leaves it
            or $1E
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            inc e
            ld a, [de]
            ld [hl+], a
            ld a, [an_g]                    ; the condition, the writes' number
            ld [hl+], a
            ld a, [an_wn]
            swap a
            ld b, a
            ld a, [an_g + 1]
            and $0F
            or b
            ld [hl+], a
            ld a, [an_g + 2]
            ld [hl+], a
            push hl                         ; (+11: the reach, below)
            inc l
            inc l
            inc l
            inc l
            xor a
            ld [an_rx], a
            ld [an_ry], a
            ld a, c
            and 7
            cp 4
            jr z, .spr
            ld b, a
            ld de, an_rb
.pc:        ld a, [de]                      ; a sprite command noted (cmd, ff, the sprite, the offsets) -> 5 bytes
            inc e
            cp 4
            jr z, .p4
            ld a, [de]
            inc e
            or 2                            ; (0E: no offsets)
            ld [hl+], a
            call .two
            inc e
            inc e
            xor a
            ld [hl+], a
            ld [hl+], a
            jr .pn
.p4:        ld a, [de]
            inc e
            and $FD
            ld [hl+], a
            call .two
            ld a, [de]
            inc e
            ld [hl+], a
            push hl
            ld hl, an_rx
            call .max
            pop hl
            ld a, [de]
            inc e
            ld [hl+], a
            push hl
            ld hl, an_ry
            call .max
            pop hl
.pn:        dec b
            jr nz, .pc
            jr .wr
.spr:       xor a                           ; (01: the sprite, at the object's place)
            ld [hl+], a
            ld a, [AN_CMD + 2]
            ld [hl+], a
            ld a, [AN_CMD + 3]
            ld [hl+], a
.wr:        pop hl                          ; the reach (+11)
            ld a, [an_rx]
            ld d, a
            ld a, [an_ry]
            ld e, a
            ld a, d
            cp 112
            jr nc, .none
            ld a, e
            cp 120
            jr nc, .none
            ld a, d
            add a, 64
            ld [hl+], a
            ld a, d
            add a, a
            add a, 32
            ld [hl+], a
            ld a, e
            add a, 64
            ld [hl+], a
            ld a, e
            add a, a
            add a, 16
            ld [hl+], a
            jr .w0
.none:      xor a
            ld [hl+], a
            inc l
            inc l
            inc l
.w0:        ld a, [an_wd]                   ; the writes (+30)
            and a
            ret z
            ld b, a
            ld a, l
            add a, 15
            ld l, a
            ld de, an_wb
.w:         ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .w
            ret
.two:       ld a, [de]
            inc e
            ld [hl+], a
            ld a, [de]
            inc e
            ld [hl+], a
            ret
.max:       bit 7, a                        ; [HL] = max([HL], |A|)
            jr z, .m1
            cpl
            inc a
.m1:        cp [hl]
            ret c
            ld [hl], a
            ret
; obj2.s an_cond: the condition (AN_CMD; B = $FF true, 0 not) noted for an_keep: one a step, on nothing the
; step's writes so far changed
an_gnote_b: ld a, [an_gf]
            and a
            jr nz, .bad
            ld a, [AN_CMD + 1]
            ld c, a                         ; C = oo
            ld a, [an_wn]
            and a
            jr z, .ok
            ld d, a
            ld hl, an_wb
.l:         ld a, [hl+]                     ; (a write's offset .. offset + length - 1)
            ld e, a
            ld a, c
            sub e
            ld e, [hl]
            jr c, .n
            cp e
            jr c, .bad
.n:         ld a, e
            add a, l
            ld l, a
            inc l
            dec d
            jr nz, .l
.ok:        ld a, b
            and $10
            or $20
            ld [an_gf], a
            ld hl, an_g
            ld a, c
            ld [hl+], a
            ld a, [AN_CMD + 2]
            ld [hl+], a
            ld a, [AN_CMD + 3]
            ld [hl], a
            ret
.bad:       ld a, $FF
            ld [an_rec], a
            ret
; obj2.s an_cp: a write to the object (B bytes) noted for an_keep: up to two, before any sprite
an_note_b:  ld a, [an_rec]
            and a
            jr nz, .bad
            ld hl, an_wn
            ld a, [hl]
            cp 2
            jr nc, .bad
            inc [hl]
            ld hl, an_wd
            ld e, [hl]
            ld a, b
            add a, 2
            add a, e
            ld [hl], a
            ld a, e
            add a, low(an_wb)
            ld l, a
            ld h, high(an_wb)
            ld a, [AN_CMD + 1]
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld de, AN_CMD + 2
.rc:        ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .rc
            ret
.bad:       ld a, $FF
            ld [an_rec], a
            ret

; ---- pal_near's search (obj2.s; here for the fixed bank's room): the wanted palette's colours in pn_c -> A =
; the loaded palette nearest in colour (4-7)
; ---- pal_mkf: palette id DE for the current object, with every shared slot taken (the results' ACT and
; digits, which the NGPC shows in their colours at once): a slot whose owners are far off the view or the HUD's,
; else the one another loaded palette matches best (not the object's own; the last of equals) is handed over: its
; owners take the loaded palette nearest to it, borrowed (bit 7, as pal_add's), and its count goes to 0, so pal_add
; loads the id there
pal_mkf:    ld h, d
            ld l, e
            call pal_son
            ret c
            ld d, h                         ; (the id of its colours)
            ld e, l
            ld b, 4
            ld hl, pal_ids
.f:         ld a, [hl+]
            cp e
            jr nz, .n1
            ld a, [hl]
            cp d
            ret z                           ; (loaded)
.n1:        inc hl
            ld a, [hl+]
            and a
            ret z                           ; (a free one)
            dec b
            jr nz, .f
            ld a, 4
            ldh [rSVBK], a
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld d, a
            ld e, [hl]                      ; (D, E: the object's own)
            ld a, 1                         ; first a slot whose owners are far off the view or in screen
            ld [ps_hud], a                  ;   places (the HUD: nearest colours do least harm there)
            ld c, 4
.pk:        ld a, c
            cp d
            jr z, .pn
            cp e
            jr z, .pn
            push de
            call pal_steal.chk
            pop de
            jr c, .pf
.pn:        inc c
            ld a, c
            cp 8
            jr nz, .pk
            xor a
            ld [ps_hud], a
            ld bc, $FFFF                    ; else the slot whose colours another loaded palette comes nearest
            xor a                           ;   (B: that error, C: the slot)
            ld [ps_k], a
.v:         ld a, [ps_k]
            add a, 4
            cp d
            jr z, .vn
            cp e
            jr z, .vn
            push de
            push bc
            ld a, [ps_k]
            ld c, a
            call pm_err
            pop bc
            pop de
            cp b
            jr z, .t
            jr nc, .vn
.t:         ld b, a
            ld a, [ps_k]
            ld c, a
.vn:        ld a, [ps_k]
            inc a
            ld [ps_k], a
            cp 4
            jr nz, .v
            ld a, c
            cp 4
            ret nc                          ; (all the object's own)
            jr .hd
.pf:        xor a
            ld [ps_hud], a
            ld a, c
            sub 4
            ld c, a
.hd:        add a, 4                        ; (its owners' id kept for pq_tune: they get it back when a slot is free)
            ld [pa_slot], a
            push bc
            ld hl, pq_rec
            ld a, OBJ3B
            call far_call
            pop bc
            ld a, c
            add a, a                        ; its colours -> pn_c
            add a, a
            add a, a
            add a, low(pal_buf) + 2
            ld l, a
            ld a, high(pal_buf)
            adc 0
            ld h, a
            ld de, pn_c
            ld b, 6
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, c
            inc a
            ld [pn_x], a
            push bc
            call pal_near2
            pop bc
            or $80
            ld e, a                         ; E: the owners' new palette
            xor a
            ld [pn_x], a
            ld a, c
            add a, 4
            ld d, a                         ; D: the slot's GBC palette
            ld hl, OBJS + $26
            ld b, NOBJ
.o:         ld a, [hl]
            and $3F
            cp d
            jr nz, .o1
            ld [hl], e
.o1:        inc l
            ld a, [hl]
            and $3F
            cp d
            jr nz, .o2
            ld [hl], e
            call .oc
.o2:        inc l
            ld a, [hl]
            and $3F
            cp d
            jr nz, .o3
            ld [hl], e
            call .oc
.o3:        ld a, l
            add a, $80 - 2
            ld l, a
            jr nc, .o4
            inc h
.o4:        dec b
            jr nz, .o
            ld a, c                         ; its count 0
            add a, a
            add a, c
            add a, low(pal_ids) + 2
            ld l, a
            ld a, high(pal_ids)
            adc 0
            ld h, a
            ld [hl], 0
            ret
.oc:        push de                         ; (a moved reference counted in its new slot E)
            ld a, e
            call pal_cnt
            pop de
            ret

; (pal_mkf) .chk: palette C's owners all far off the view? carry: yes (none: no)
pal_steal:
.chk:       ld hl, OBJS
            ld b, NOBJ
            ld e, 0                         ; (owners found)
.l:         ld a, [hl+]
            or [hl]
            dec hl
            jr z, .n
            ld a, l
            or $27
            ld l, a
            ld a, [hl+]
            cp c
            jr z, .ow
            ld a, [hl]
            cp c
            jr nz, .nr
.ow:        ld a, l
            and $80
            ld l, a
            push de
            call ps_off
            pop de
            ret nc                          ; (an owner near the view: carry clear)
            inc e
.nr:        ld a, l
            and $80
            ld l, a
.n:         ld a, l
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            ld a, e
            and a
            ret z
            scf
            ret
; object HL far off the view? (carry; X under 256: an object in screen places, only with ps_hud set)
ps_off:     push bc
            push hl
            ld a, l
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, d
            and a
            jr nz, .w
            ld a, [ps_hud]
            and a
            jr nz, .off
            jr .on
.w:         ld a, [cam_x]
            ld c, a
            ld a, [cam_x + 1]
            ld b, a
            call .rel                       ; X - camera + 64: off from 288 (64 past the right edge)
            cp 2
            jr nc, .off
            dec a
            jr nz, .y
            ld a, e
            cp $20
            jr nc, .off
.y:         pop hl
            push hl
            ld a, l
            or $16
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [scam_y]                  ; (object Ys count upwards: the camera's so, too)
            ld c, a
            ld a, [scam_y + 1]
            ld b, a
            call .rel                       ; Y: off from 280
            cp 2
            jr nc, .off
            dec a
            jr nz, .on
            ld a, e
            cp $18
            jr nc, .off
.on:        pop hl
            pop bc
            and a
            ret
.off:       pop hl
            pop bc
            scf
            ret
.rel:       ld a, e                         ; DE - BC + 64 -> DE, A = D
            sub c
            ld e, a
            ld a, d
            sbc a, b
            ld d, a
            ld a, e
            add a, 64
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            ret

; pal_near (obj2.s): the nearest palette to pa_id, kept for the same id while the loaded palettes' ids (pal_ids)
; are the same (a script switching palettes each few steps, as the Secret Plant boss's shots, searched once)
pal_nearc:  ld a, [pa_id]                   ; (the rings' colours: a palette lent, objcc.s ln_get;
            cp $1B                          ;   and the power-up's, $9B)
            jr z, .ln
            cp $9B
            jr nz, .nl
.ln:        ld a, [pa_id + 1]
            and a
            jr nz, .nl
            ldh a, [bo_v]                   ; (not with Gigantic Angel: its bombs' greys need the slot)
            bit 4, a
            jr nz, .lh
            ld hl, ln_get
            ld a, OBJ2B
            call far_call
            ret c
.lh:        ld a, [pa_id]                   ; none to lend: the rings as the HUD's ring, when its palette (8: white,
            cp $1B                          ;   yellow and black for their brown) is loaded
            jr nz, .nl
            ld hl, pal_ids
            ld c, 4
.hu:        ld a, [hl+]
            cp 8
            ld a, [hl+]
            jr nz, .hn
            and a
            jr nz, .hn
            ld a, [hl]
            and a
            ld a, c
            ret nz
.hn:        inc hl
            inc c
            ld a, c
            cp 8
            jr nz, .hu
.nl:        ld hl, pal_ids                  ; the loaded ids as when the answer was kept?
            ld de, pnc_ids
            ld b, 4
.k:         ld a, [de]
            cp [hl]
            jr nz, .new
            inc hl
            inc de
            ld a, [de]
            cp [hl]
            jr nz, .new
            inc hl
            inc hl
            inc de
            dec b
            jr nz, .k
            ld hl, pnc_tab                  ; the same id?
            ld a, [pa_id]
            cp [hl]
            jr nz, .miss
            inc hl
            ld a, [pa_id + 1]
            cp [hl]
            jr nz, .miss
            inc hl
            ld a, [hl]
            bit 7, a
            jr z, .miss
            and $7F
            ret
.new:       ld hl, pal_ids                  ; (no: the ids taken)
            ld de, pnc_ids
            ld b, 4
.c:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            inc hl
            dec b
            jr nz, .c
.miss:      call pal_ncol
            call pal_near2
            ld hl, pnc_tab
            ld c, a
            ld a, [pa_id]
            ld [hl+], a
            ld a, [pa_id + 1]
            ld [hl+], a
            ld a, c
            or $80
            ld [hl], a
            ld a, c
            ret
; (pal_mkf) slot C (0-3): the error of the loaded palette nearest to its colours, itself left out -> A
pm_err:
            push bc
            ld a, c
            add a, a
            add a, a
            add a, a
            add a, low(pal_buf) + 2
            ld l, a
            ld a, high(pal_buf)
            adc 0
            ld h, a
            ld de, pn_c
            ld b, 6
.ec:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .ec
            ld a, c
            inc a
            ld [pn_x], a
            call pal_near2
            xor a
            ld [pn_x], a
            ld a, [pn_best]
            pop bc
            ret
son_pals:   incbin_bytes SON_PALS           ; (plr.s T_OBJPAL's copy: pal_near2)
pal_near2:
            ld a, $FF
            ld [pn_best], a
            ld a, 4
            ld [pn_s], a
            ld b, 0                         ; B: the slot (0-3)
.s:         ld a, [pn_x]                    ; (pal_mkf: one left out, its number + 1)
            dec a
            cp b
            jr z, .n
            ld a, b                         ; (the explosions' darker colours, $15D: not Sonic's 1, its green)
            cp 5
            jr nz, .g
            ld a, [pa_id]
            cp $5D
            jr z, .n
.g:         ld a, b
            add a, a
            add a, a
            add a, a
            bit 5, a
            jr nz, .sn
            add a, low(pal_buf) + 2
            ld l, a
            ld a, high(pal_buf)
            adc 0
            ld h, a
            jr .sh
.sn:        add a, low(son_pals - 32 + 2)   ; (4-7: Sonic's GBC palettes 0-3)
            ld l, a
            ld a, high(son_pals - 32 + 2)
            adc 0
            ld h, a
.sh:        ld de, pn_c
            ld c, 0                         ; C: the error (saturating at 255)
.k:         push bc
            ld a, [de]                      ; wanted: E:D-like word in (pn_c), loaded at (HL)
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            inc de
            push de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, b                         ; (black for a colour, or a colour for black: 4 x, the
            or c                            ;   sprites' outlines are black)
            jr z, .z1
            ld a, d
            or e
.z1:        push af
            call .diff                      ; A = |dr| + |dg| + |db|
            ld l, a
            pop af
            ld a, l
            jr nz, .d0
            cp 64
            jr c, .d5
            ld a, 63
.d5:        add a, a
            add a, a
.d0:        pop hl
            pop de
            pop bc
            add a, c
            jr nc, .ok
            ld a, $FF
.ok:        ld c, a
            ld a, e
            sub low(pn_c) + 6
            jr nz, .k
            ld a, [pn_best]
            cp c
            jr c, .n
            jr z, .n
            ld a, c
            ld [pn_best], a
            ld a, b
            xor 4
            ld [pn_s], a
.n:         inc b
            ld a, [pn_x]                    ; (a borrower may take one of Sonic's too; pal_mkf hands
            and a                           ;   over one of the 4 shared only)
            ld a, b
            jr nz, .n4
            cp 4                            ; (not while Super Sonic's flicker)
            jr nz, .n8
            ld a, [SUP_ON]
            and a
            ld a, b
            jr nz, .n4
.n8:        cp 8
            jr nz, .s
            ld a, [pn_s]
            ret
.n4:        cp 4
            jr nz, .s
            ld a, [pn_s]
            ret
; BC, DE two RGB555 colours -> A = the sum of their components' differences
.diff:      ld a, c                         ; red: bits 0-4
            and 31
            ld h, a
            ld a, e
            and 31
            call .ad
            ld l, a
            ld a, b                         ; green: bits 5-9 (C bits 5-7, B bits 0-1)
            and 3
            ld h, a
            ld a, c
            and $E0
            or h
            rlca
            rlca
            rlca
            ld h, a
            ld a, d
            and 3
            ld c, a
            ld a, e
            and $E0
            or c
            rlca
            rlca
            rlca
            call .ad
            add a, l
            ld l, a
            ld a, b                         ; blue: bits 10-14 (B bits 2-6)
            rrca
            rrca
            and 31
            ld h, a
            ld a, d
            rrca
            rrca
            and 31
            call .ad
            add a, l
            ret
.ad:        sub h                           ; |A - H|
            ret nc
            cpl
            inc a
            ret
; (moved from oapi.s: only the objects call them)
; CheckPuzzlePart A -> Z: not found yet (object service: WRAM 4 after)
puz_chk:    ld l, a
            ld h, high(PUZMEM)
            ld a, 7
            ldh [rSVBK], a
            ld a, [hl]
            cp $FF
            push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            ret
; SetPuzzlePart A
puz_set:    ld l, a
            ld h, high(PUZMEM)
            ld a, 7
            ldh [rSVBK], a
            ld a, [hl]
            cp $FF
            jr nz, .x
            ld [hl], $FE
.x:         ld a, 4
            ldh [rSVBK], a
            ret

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
            call obj_setprg             ; (and on into it, as the original)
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

; ---- Obj0D: a puzzle part (Obj0D_Load; story mode). Entry +6: its number; gone when found already
ngp_3D70D4: call tr_gone
            call o_ent
            ld a, [t_ent + 6]
            call puz_chk
            jr z, .new
            call obj_deact_gone
            jp obj_kill
.new:       ld hl, $89                      ; (the base's palette)
            ld a, 1
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg             ; (and on into it, as the original)
.run:       call obj_offkill
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .draw
            call o_touch
            jr nc, .draw
            ld hl, $A4                      ; (puzzle part collected)
            call snd_play
            call o_ent
            ld a, [t_ent + 6]
            call puz_set
            call obj_deact_gone
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            jp ring_sparkle
.draw:      jp o_anim

; RingSparkles: the sparkle (AniScr_39C1C8, palette $1B), then gone
SPARKLE    = $39C1C8
ring_sparkle:
            ld e, $10
            ld a, $14
            call os8
            xor a
            call pal_rem
            ld hl, $1B
            xor a
            call o_pal
            ld hl, SPARKLE & $FFFF
            ld b, SPARKLE >> 16
            call o_script
            ld hl, .run
            ld a, OBJB
            call obj_setprg             ; (and on into it, as the original)
.run:       call o_anim
            ret nc
            jp obj_kill

; ---- Obj11: the Special Stage ring (Obj11_Load .. Obj11_ChkOffScr). Under 50 rings hidden (CanShowSSRing);
; with 50 its palette ($1B), drawn and touchable (WaitClear); from the act's clear on (GetClearTime: the signpost's
; DoActClear, lvl_state 2) 30 steps more (Show), then 30 steps shown by the bits of +3E shifted out (Flicker),
; then gone for good. Touched (DoSSRingWarp): the special stage's sound ($A5), the ring's sparkles
ngp_3DB098: call tr_gone
            ld de, $9AA4                    ; (+3E: the flicker's bits $E3999AA4)
            ld a, $3E
            call os16
            ld de, $E399
            ld a, $40
            call os16
            ld e, $10
            ld a, $14
            call os8
            ld hl, .chk
            ld a, OBJB
            call obj_setprg             ; (and on into it, as the original)
.chk:       call .few                       ; Obj11_ChkRings
            jp c, obj_offkill
            ld hl, $1B
            xor a
            call o_pal
            ld hl, .wait
            ld a, OBJB
            call obj_setprg
.wait:      ld e, 30                        ; Obj11_WaitClear
            ld a, $42
            call os8
            ld a, [lvl_state]
            cp 2
            jr c, .show
            ld hl, .show
            ld a, OBJB
            call obj_setprg
.show:      call .few                       ; Obj11_Show
            jr nc, .on
            xor a
            call pal_rem
            ld hl, .chk
            ld a, OBJB
            call obj_setprg
            jp obj_offkill
.on:        call .warp
            ret c
            ld a, $42
            call ozf
            dec [hl]
            jr nz, .draw
            ld [hl], 30
            ld hl, .flk
            ld a, OBJB
            call obj_setprg
            jr .flk
.draw:      call o_anim
            jp obj_offkill
.flk:       ld a, $42                       ; Obj11_Flicker
            call ozf
            dec [hl]
            jr z, .gone
            call .warp
            ret c
            ld a, $3E                       ; the bits shifted up: shown ($10) when the top one goes out
            call ozf
            sla [hl]
            inc hl
            rl [hl]
            inc hl
            rl [hl]
            inc hl
            rl [hl]
            ld a, 0
            jr nc, .f
            ld a, $10
.f:         ld e, a
            ld a, $14
            call os8
            jp o_anim
.gone:      call obj_deact_gone             ; Obj11_Remove
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            jp obj_kill
; carry: fewer than 50 rings
.few:       ld a, [rings + 1]
            and a
            ret nz
            ld a, [rings]
            cp 50
            ret
; DoSSRingWarp: touched -> carry, the sparkles
.warp:      ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            ret z
            call o_touch
            ret nc
            ld hl, $A5                      ; (the special stage's warp: SetSpcStageWarp)
            call snd_play
            ld a, 1
            ld [ss_go], a
            call obj_deact_gone
            xor a
            call pal_rem
            call ring_sparkle
            scf
            ret

; ---- a thrown object (the parent's AddObjToGblList, then sub_3D3AF5 / sub_3D3B56 / sub_3D3AF9 on the
; child; its program loc_3D3AC6). HL = a parameter block (this bank): palette id (2), X / Y offset (2 + 2;
; mirrored with the parent), priority (2), steps to live (2; $FFFF for ever), flags XOR (1; with the
; parent's mirror bits), X / Y speed (2 + 2), gravity (2), lowest Y speed (2; 0 none), script (3).
; Carry: no free slot. Child: +38 / +3A palettes, +3C lowest speed, +3E life, +40 the script
shoot:      ld b, h
            ld c, l
            ld hl, proj
            push bc
            call o_new
            pop bc
            ret c
            ld a, e
            ld [sh_c], a
            ld a, d
            ld [sh_c + 1], a
            ld a, $38                       ; palettes
            call chf
            call cpw
            inc hl
            ld a, $FF
            ld [hl+], a
            ld [hl], a
            ld a, [bc]                      ; X: the parent's + the offset (- when mirrored)
            inc bc
            ld e, a
            ld a, [bc]
            inc bc
            ld d, a
            ld a, $14
            call og8
            bit 7, a
            call nz, negde
            ld a, $12
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call chf
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, [bc]                      ; Y (- when flipped)
            inc bc
            ld e, a
            ld a, [bc]
            inc bc
            ld d, a
            ld a, $14
            call og8
            bit 6, a
            call nz, negde
            ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call chf
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, $0E                       ; priority, life
            call chf
            call cpw
            ld a, $3E
            call chf
            call cpw
            ld a, $14                       ; flags
            call og8
            and $C0
            ld e, a
            ld a, [bc]
            inc bc
            xor e
            ld e, a
            ld a, $14
            call chf
            ld [hl], e
            ld a, $1A                       ; speeds, gravity, the lowest speed, the script
            call chf
            call cpw
            ld a, $1C
            call chf
            call cpw
            ld a, $18
            call chf
            call cpw
            ld a, $3C
            call chf
            call cpw
            ld a, $40
            call chf
            call cpw
            inc hl
            ld a, [bc]
            ld [hl], a
            and a
            ret
; the child's field A -> HL
chf:        ld l, a
            ld a, [sh_c]
            or l
            ld l, a
            ld a, [sh_c + 1]
            ld h, a
            ret
; [HL] <- word [BC], BC += 2 (HL at its second byte)
cpw:        ld a, [bc]
            inc bc
            ld [hl+], a
            ld a, [bc]
            inc bc
            ld [hl], a
            ret
; loc_3D3A56: launched at angle +10, speed +18 (DoSineLookup; mirrored / flipped with its flags)
; (proj_spd: the speeds only)
proj_spd:   ld a, $18
            call og16
            ld d, h
            ld e, l
            ld a, $10
            call og8
            call o_sine
            push hl
            ld a, $14
            call og8
            pop hl
            ld b, a
            bit 7, b
            jr z, .x
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.x:         bit 6, b
            call nz, negde
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            call os16
            ld de, 0
            ld a, $18
            call os16
            ld a, $3C
            jp os16
proj_ang:   call proj_spd
            jr proj.p
proj:       ld a, $14                       ; mirrored: X speed the other way
            call og8
            bit 7, a
            jr z, .p
            ld a, $1A
            call ozf
            xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc [hl]
            ld [hl], a
.p:         ld a, $3A                       ; (sub_3D3B39) the palettes
            call og16
            ld a, h
            and l
            inc a
            jr z, .p0
            ld a, 1
            call o_pal
.p0:        ld a, $38
            call og16
            xor a
            call o_pal
            ld a, $40
            call ozf
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld h, d
            ld l, e
            call o_script
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, $18                       ; Y speed + gravity, not below the lowest
            call og16
            ld b, h
            ld c, l
            ld a, $1C
            call og16
            add hl, bc
            push hl
            ld a, $3C
            call og16
            ld d, h
            ld e, l
            pop hl
            ld a, d
            or e
            jr z, .st
            call cps
            jr nc, .st
            ld h, d
            ld l, e
.st:        ld d, h
            ld e, l
            ld a, $1C
            call os16
            call obj_addspd
            call o_anim
            ld a, $3E                       ; its life
            call og16
            ld a, h
            and l
            inc a
            jr z, .hit
            dec hl
            ld a, h
            or l
            jp z, obj_kill
            ld d, h
            ld e, l
            ld a, $3E
            call os16
.hit:       ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .on
            call o_hurt
            jr nc, .on
            ld a, 8                         ; (the parent's +0C: $80)
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], $80
.on:        call is_on_screen
            ret nc
            jp obj_kill

; ---- Obj1D: Coconuts (Obj1D_Load). Climbs up and down its tree (sub_3D3331: a run of 12 x
; byte_3D31B0[n] steps each way), turns to the player after 30 steps, and in its throwing pattern
; (entry +6: 0-2, +7 bit 0) throws a coconut at a player within 96 x 100 px
COCOSTEPS  = $3D31B0
COCOTHROW  = $3D33F8               ; AniScr_3D33F8
ngp_3D31C2: ld e, 0
            ld a, $3E
            call os8
            ld a, $3F
            call os8
            ld a, $42
            call os8
            ld a, $44
            call os8
            ld a, $45
            call os8
            ld e, $0C
            ld a, $43
            call os8
            ld e, $1E
            ld a, $46
            call os8
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $40
            call os8
            ld a, [t_ent + 7]
            and 1
            ld e, a
            ld a, $41
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call bad_coll
            call coco_turn
            ld a, $45                       ; turning: 30 steps after the player went past
            call og8
            and a
            jr nz, .f1
            ld a, $46
            call ozf
            dec [hl]
            jr nz, .f2
            ld a, $14
            call ozf
            res 7, [hl]
            jr .f2
.f1:        dec a
            jr nz, .f2
            ld a, $46
            call ozf
            dec [hl]
            jr nz, .f2
            ld a, $14
            call ozf
            set 7, [hl]
.f2:        ld a, $12                       ; the player's side
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call cps
            sbc a, a                        ; (C = $FF: the player on the left)
            ld c, a
            ld a, $45
            call ozf
            inc c
            jr z, .lft
            ld a, [hl]
            and a
            jr nz, .r1
            ld a, $46
            call ozf
            ld [hl], 30
            ld a, $45
            call ozf
.r1:        ld [hl], 1
            jr .climb
.lft:       ld a, [hl]
            dec a
            jr nz, .l1
            ld a, $46
            call ozf
            ld [hl], 30
            ld a, $45
            call ozf
.l1:        ld [hl], 0
.climb:     ld a, $42                       ; climbing unless throwing
            call ozf
            ld a, [hl]
            and a
            jr z, .cl
            dec [hl]
            jr .thr
.cl:        ld a, $3E
            call og8
            ld de, 1
            and a
            jr z, .up
            ld de, -1
.up:        ld a, $16
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $43
            call ozf
            dec [hl]
.thr:       ld a, $12                       ; |player - X| < $60, |player - Y| < 100, +42 = $0F
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call absdiff
            ld de, $60
            call cps
            jr nc, .draw
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, [P_Y]
            ld l, a
            ld a, [P_Y + 1]
            ld h, a
            call absdiff
            ld de, 100
            call cps
            jr nc, .draw
            ld a, $42
            call og8
            cp $0F
            jr nz, .draw
            ld hl, coco_nut
            call shoot
            ld hl, COCOTHROW & $FFFF
            ld b, COCOTHROW >> 16
            call o_script
.draw:      jp o_anim
coco_nut:   dw $84, -4, -2, $2200, $FFFF
            db $18
            dw -$180, $100, -$50, -$700
            dw $340C
            db $3D
; HL - DE -> |HL| (signed)
absdiff:    ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            ret z
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
            ret
; sub_3D3331: a run done: the next (12 x byte_3D31B0[+3F]), the other way; +44 counts 1-6 and the
; pattern (+40, +41) picks the runs that end in a throw (+42 = $14)
coco_turn:  ld a, $43
            call og8
            and a
            ret nz
            ld a, $3F
            call og8
            ld l, a
            ld h, 0
            ld de, COCOSTEPS & $FFFF
            add hl, de
            ld b, COCOSTEPS >> 16
            call ngp_get4
            ld a, [pt_buf]
            ld b, a                         ; x 12
            add a, a
            add a, b
            add a, a
            add a, a
            ld e, a
            ld a, $43
            call os8
            ld a, $3E
            call ozf
            ld a, [hl]
            and 1
            xor 1
            ld [hl], a
            ld a, $44
            call ozf
            ld a, [hl]
            cp 6
            jr nz, .i
            xor a
.i:         inc a
            ld [hl], a
            ld a, $3F
            call ozf
            ld a, [hl]
            inc a
            cp 18
            jr nz, .j
            xor a
.j:         ld [hl], a
            ld a, $44
            call og8
            ld c, a                         ; C = +44
            ld a, $41
            call og8
            ld b, a                         ; B = +41
            ld a, $40
            call og8
            cp 1
            jr z, .m1
            cp 2
            jr z, .m2
            ld a, c                         ; mode 0: +44 mod 6 = +41
            cp 6
            jr nz, .m0
            xor a
.m0:        cp b
            ret nz
            jr .throw
.m1:        ld a, b                         ; mode 1: +41 = 0 even, 1 odd; then not when
            and a                           ;   +44 mod 6 + +41 = 4
            ld a, c
            jr nz, .o1
            bit 0, a
            ret nz
            jr .d1
.o1:        bit 0, a
            ret z
.d1:        cp 6
            jr nz, .d2
            xor a
.d2:        add a, b
            cp 4
            ret z
            jr .throw
.m2:        ld a, b                         ; mode 2: +41 = 0 even, 1 odd
            and a
            ld a, c
            jr nz, .o2
            bit 0, a
            ret nz
            jr .throw
.o2:        bit 0, a
            ret z
.throw:     ld e, $14
            ld a, $42
            jp os8

; ---- Obj21: Buzzer (Obj21_Load). Flies at 1.5 px a step for 2/3 x entry +6 steps, turns (10 + 10),
; and back; when the player is at its firing angle (atan $AB, mirrored $D5, +/- 8) it stops,
; and after 10 steps fires a bullet (2 px a step at angle $A0), waits 18 and flies on
BUZFLY     = $3D3595               ; AniScr_3D3595
BUZTURN    = $3D35AD
BUZAIM     = $3D35CD
ngp_3D3432: ld e, $10
            ld a, $14
            call os8
            call o_ent
            ld a, [t_ent + 6]               ; 256 x +6 / $180 = 2/3 x +6
            ld h, a
            ld l, 0
            ld de, $180
            call div_hd
            ld e, l
            ld a, $41
            call os8
            srl e
            ld a, $3F
            call os8
            ld de, -$180
            ld a, $1A
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld e, 0
            ld a, $3E
            call os8
            jr buz_fly.set
buz_tail:   call o_anim                     ; (loc_3D314C)
            call bad_coll
            ret
buz_flip:   ld e, 0                         ; loc_3D3462: the other way
            ld a, $3E
            call os8
            call negx
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld e, $0A
            ld a, $3F
            call os8
            ld hl, .w
            ld a, OBJB
            call obj_setprg
.w:         ld a, $3F
            call ozf
            dec [hl]
            jr nz, buz_tail
            ld a, $41
            call og8
            ld e, a
            ld a, $3F
            call os8
            ld hl, BUZFLY & $FFFF
            ld b, BUZFLY >> 16
            call o_script
buz_fly:
.set:       ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, $3E                       ; (fired: on to the turn)
            call og8
            dec a
            jr z, .mv
            ld a, $12                       ; the player at the firing angle?
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            sub e
            ld c, a
            ld a, [P_X + 1]
            sbc d
            ld b, a
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, [P_Y]
            add a, $0A
            ld l, a
            ld a, [P_Y + 1]
            adc a, 0
            ld h, a
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a
            ld h, b
            ld l, c
            call o_atan
            ld c, a
            ld a, $14
            call og8
            ld b, $AB
            bit 7, a
            jr z, .an
            ld b, $D5
.an:        ld a, c
            sub b
            add a, 8
            cp $10
            jr c, buz_aim
.mv:        call obj_addspd
            ld a, $3F
            call ozf
            dec [hl]
            jr nz, buz_tail
            ld hl, BUZTURN & $FFFF
            ld b, BUZTURN >> 16
            call o_script
            ld e, $0A
            ld a, $3F
            call os8
            ld hl, .tw
            ld a, OBJB
            call obj_setprg
.tw:        ld a, $3F
            call ozf
            dec [hl]
            jr nz, buz_tail
            ld hl, buz_flip
            ld a, OBJB
            call obj_setprg
            jr buz_tail
buz_aim:    ld e, 1                         ; loc_3D34FC: aims 10 steps, fires
            ld a, $3E
            call os8
            ld hl, BUZAIM & $FFFF
            ld b, BUZAIM >> 16
            call o_script
            ld e, $0A
            ld a, $40
            call os8
            ld hl, .w
            ld a, OBJB
            call obj_setprg
.w:         ld a, $40
            call ozf
            dec [hl]
            jr nz, buz_tail
            ld hl, buz_shot
            call shoot
            jr c, .n
            ld a, $18                       ; (sub_3D3B63: speed 2, angle $A0; launched by angle)
            call chf
            ld [hl], $00
            inc hl
            ld [hl], $02
            ld a, $10
            call chf
            ld [hl], $A0
            xor a
            call chf
            ld [hl], low(proj_ang)
            inc hl
            ld [hl], high(proj_ang)
.n:         ld e, $12
            ld a, $40
            call os8
            ld hl, .w2
            ld a, OBJB
            call obj_setprg
.w2:        ld a, $40
            call ozf
            dec [hl]
            jr nz, buz_tail
            ld hl, BUZFLY & $FFFF
            ld b, BUZFLY >> 16
            call o_script
            ld hl, buz_fly.run
            ld a, OBJB
            call obj_setprg
            jr buz_tail
buz_shot:   dw $84, $0A, -$0A, $2200, $FFFF
            db $18
            dw 0, 0, 0, 0
            dw $35BD
            db $3D
; the Secret Plant boss's shot (Boss1_Main: loc_3D3A56, sub_3D3B63, sub_3D3AF9, AniScr_3A1FD5): angle B,
; speed DE (boss.s, through far_call)
b1_fire:    push bc
            push de
            ld hl, b1_shot
            call shoot
            pop de
            pop bc
            ret c
            ld a, $18
            call chf
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, $10
            call chf
            ld [hl], b
            xor a
            call chf
            ld [hl], low(b1_sang)
            inc hl
            ld [hl], high(b1_sang)
            ret
; its flight as proj_ang / proj.run with its script (AniScr_3A1FD5) done here: the attack box HbAtk_3A1FF5, then
; 2 steps each Spr_030C_4CB6 in palette $18A and Spr_030D_4CBC in palette $12F, round. Both palettes are taken
; at once (slots 0 and 1), not swapped each 2 steps (the swap through the script interpreter and the palette
; search cost ~13 lines a step a shot: lag with 3 shots out)
B1_SHOTBOX = $3A1FF5
b1_sang:    call proj_spd
            ld hl, $18A
            xor a
            call o_pal
            ld hl, $12F
            ld a, 1
            call o_pal
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld de, B1_SHOTBOX & $FFFF
            ld a, $32
            call os16
            ld de, B1_SHOTBOX >> 16
            ld a, $34
            call os16
            ld e, 0                         ; +44: the steps into the round of 4
            ld a, $44
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_addspd                 ; (no gravity, no lowest speed, no life: proj.run's)
            ld a, $44
            call og8
            inc a
            and 3
            ld e, a
            ld a, $44
            call os8
            call o_scr
            ld a, $44                       ; (0, 1 after the step's add: 1, 2 the first sprite)
            call og8
            dec a
            cp 2
            ld de, $4CB6
            ld a, $27
            jr c, .s
            ld de, $4CBC
            ld a, $28
.s:         push de
            call og8
            ld c, a
            ld a, $14
            call og8
            pop de
            call o_putspr
            ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .on
            call o_hurt
            jr nc, .on
            ld a, 8                         ; (the parent's +0C: $80)
            call og16
            ld a, l
            or $0C
            ld l, a
            ld [hl], $80
.on:        call is_on_screen
            ret nc
            jp obj_kill
b1_shot:    dw $18A, 0, 0, $2200, $FFFF
            db $18
            dw 0, 0, 0, 0
            dw $1FD5
            db $3A
; HL / DE (16-bit, unsigned) -> HL
div_hd:     ld b, h
            ld c, l
            ld hl, 0
            ld a, 16
.d:         sla c
            rl b
            rl l
            rl h
            push af
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            jr nc, .s
            add hl, de
            pop af
            jr .n
.s:         pop af
            inc c
.n:         dec a
            jr nz, .d
            ld h, b
            ld l, c
            ret

; ---- Obj22: a corkscrew trigger (Obj22_Load): a 16 px line; the player crossing it between its Y and
; Y + 15, moving the way he faces: on path 1 going in (entry +6: 0 to the right, else to the left)
; the corkscrew starts; on path 0 the path toggles and he walks / rolls on (the corkscrew's end)
CORKBDY    = $3D4FEC
ngp_3D4FF2: ld hl, CORKBDY & $FFFF
            ld b, CORKBDY >> 16
            ld a, $2E
            call o_set3
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $3E
            call os16
            call o_ent
            ld e, 0
            ld a, [t_ent + 6]
            and a
            jr z, .d
            dec e
.d:         ld a, $42
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_offkill
            ld a, $3E                       ; the player's X: last step's, now
            call og16
            ld b, h
            ld c, l
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $3E
            call os16
            ld a, $12                       ; crossed: (X - now) and (X - before) of other signs
            call og16
            ld a, l
            sub e
            ld a, h
            sbc d
            ld d, a
            ld a, l
            sub c
            ld a, h
            sbc b
            xor d
            bit 7, a
            ret z
            ld a, $16                       ; Y < the player's Y <= Y + 15
            call og16
            ld d, h
            ld e, l
            ld a, [P_Y]
            ld l, a
            ld a, [P_Y + 1]
            ld h, a
            call cps                        ; (player < Y: out)
            ret c
            ld a, l
            cp e
            jr nz, .y1
            ld a, h
            cp d
            ret z
.y1:        push hl
            ld hl, 15
            add hl, de
            pop de
            call cps                        ; (Y + 15 < player: out)
            ret c
            ld a, [P_SF]                    ; moving the way he faces
            rla
            sbc a, a
            ld b, a
            ld a, [P_XSP + 1]
            xor b
            bit 7, a
            ret nz
            ld a, $12                       ; which way through
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            sub e
            ld a, [P_X + 1]
            sbc d
            ld b, a
            ld a, $42
            call og8
            xor b
            bit 7, a
            ld a, [P_PLANE]
            jr nz, .back
            bit 0, a
            jr z, .tog
            ld a, $12                       ; in: the corkscrew from here
            call og16
            ld a, l
            ld [cs_x], a
            ld a, h
            ld [cs_x + 1], a
            ld a, $16
            call og16
            ld a, l
            ld [cs_y], a
            ld a, h
            ld [cs_y + 1], a
            ld hl, plr_cork
            ld a, 1
            jp far_call
.back:      bit 0, a
            ret nz
.tog:       xor 1
            ld [P_PLANE], a
            ld hl, plr_corkend
            ld a, 1
            jp far_call

; ---- Obj37: Secret Plant pipe cap (Obj37_Load): solid (sides and top, $0D) unless an attacking player
; is in the air; broken by an attack: the player rebounds, the lid flies off in two halves, and the
; object becomes the pipe entrance (Obj14's program, path type 2 from its structure)
PIPEOPEN   = $39FE29               ; AniScr_39FE29
ngp_39FBB2: ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_offkill
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .solid
            call o_atkby
            jr nc, .solid
            ld hl, P_FL                     ; (PlrSetRebound)
            set 3, [hl]
            ld hl, pipe_lid
            call o_new
            ld a, $16
            call og16
            ld de, -$10
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, PIPEOPEN & $FFFF
            ld b, PIPEOPEN >> 16
            call o_script
            jp ngp_39FB34
.solid:     call o_anim
            call plr_atk                    ; (IsPlrAttacking, in the air: not solid)
            jr nc, .s
            ld a, [P_FL]
            bit 1, a
            ret nz
.s:         ld a, $0D
            jp pb_add
; IsPlrAttacking: an attack box other than the invincibility one -> carry
plr_atk:    ld a, [P_ATK]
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
; loc_39FC1D: the lid's halves (Spr_01C4 / Spr_01C5) fly apart from the cap: +18 the centre, +12 the
; half-distance; X speed 2.5, Y speed 4 with gravity $80; gone below the screen
PIPEL      = $2B8A
PIPER      = $2B9C
pipe_lid:   ld a, 8
            call og16
            ld bc, $12
            add hl, bc
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl-]
            ld b, a
            dec hl
            dec hl
            ld a, [hl]                      ; (the parent's flags)
            push af
            push bc
            ld a, $18
            call os16
            ld de, 0
            ld a, $12
            call os16
            pop de
            ld a, $16
            call os16
            pop af
            ld e, a
            ld a, $14
            call os8
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $89
            xor a
            call o_pal
            ld hl, $98                      ; (pipe obstacle destroyed)
            call snd_play
            ld de, $280
            ld a, $1A
            call os16
            ld de, $400
            ld a, $1C
            call os16
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, $16                       ; below the screen: gone
            call og16
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, $10
            add hl, de
            ld a, h
            and a
            jp nz, obj_kill
            ld a, l
            cp $B8
            jp nc, obj_kill
            call obj_addspd
            ld a, $1C
            call og16
            ld de, -$80
            add hl, de
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $12                       ; centre - offset, centre + offset
            call og16
            push hl
            xor a
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            ld a, $18
            call og16
            add hl, de
            ld de, PIPEL
            call .half
            pop de
            ld a, $18
            call og16
            add hl, de
            ld de, PIPER
.half:      push de                         ; sprite DE at X = HL, the object's Y
            push hl
            call o_scr
            pop hl
            ld a, [scam_x]
            ld e, a
            ld a, [scam_x + 1]
            ld d, a
            ld a, l
            sub e
            ld [o_sx], a
            ld a, h
            sbc d
            ld [o_sx + 1], a
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            pop de
            jp o_putspr

; ---- Obj38: Secret Plant pipe end (Obj38_Load). Entry +6 = 1: a tube spring (an attack from the
; player springs him up); touched: its opening animation; solid with HbBdy_39FE53 ($0D, the spring $0C)
PIPEEBDY   = $39FE53
PIPESPR    = $39FE74               ; AniScr_39FE74 / 39FE9F / 39FE84 / 39FE59
PIPESPRG   = $39FE9F
PIPEOPS    = $39FE84
PIPEOPN    = $39FE59
ngp_39FCC0: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $45
            call os8
            and a
            jr z, .n
            ld hl, PIPESPR & $FFFF
            ld b, PIPESPR >> 16
            call o_script
.n:         ld e, 0
            ld a, $46
            call os8
            ld hl, PIPEEBDY & $FFFF         ; (its solid box at +49; +3C is its level slot)
            ld b, PIPEEBDY >> 16
            ld a, $49
            call o_set3
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_offkill
            ld a, $46
            call og8
            and a
            jp nz, o_anim
            ld a, $45
            call og8
            and a
            jr z, .t
            call o_atkplr
            jr nc, .t
            ld a, 2
            ld [sp_dir], a
            ld a, 1
            ld [sp_str], a
            ld hl, plr_spring
            ld a, 1
            call far_call
            jr nc, .t
            ld e, 2
            ld a, $46
            call os8
            ld hl, PIPESPRG & $FFFF
            ld b, PIPESPRG >> 16
            call o_script
            ld hl, $95                      ; (Spring)
            call snd_play
.t:         ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .s
            call o_touch
            jr nc, .s
            ld e, 1
            ld a, $46
            call os8
            ld a, $45
            call og8
            and a
            ld hl, PIPEOPN & $FFFF
            ld b, PIPEOPN >> 16
            jr z, .o
            ld hl, PIPEOPS & $FFFF
            ld b, PIPEOPS >> 16
.o:         call o_script
.s:         ld a, $45
            call og8
            and a
            ld a, $0D
            jr z, .f
            ld a, $0C
.f:         ld b, $49
            call pb_add2
            jp o_anim

; ---- Obj6C-70: platforms swinging to and fro on a counter (loc_3E2FD8 / loc_3E30CD / loc_3E30F4):
; period 2P from word_3E311A[+10] (P, speed), a triangle wave about the start: offset = (t mod 2P,
; folded at P) - P / 2, times the speed (negative with entry +6; on Y when the structure's +0B is set);
; solid with the structure's +0A flags; unloaded by its start position
OSCTAB     = $3E311A
ngp_3E2FD8: call o_ent                      ; (6C / 6D: GlobalTimer, period from entry +7)
            ld a, [t_ent + 7]
            ld hl, g_timer
            jr osc_go
ngp_3E30CD: call o_ent                      ; (6E / 6F: entry +7 = 0: GlobalTimer, period 0; else
            ld a, [t_ent + 7]               ;   word_6932, period 4)
            and a
            ld hl, g_timer
            jr z, osc_go
            ld a, 4
            ld hl, ctr_b
            jr osc_go
ngp_3E30F4: call o_ent                      ; (70: word_6930, period 5)
            ld a, 5
            ld hl, ctr_a
osc_go:     ld e, a
            push hl
            ld a, $10
            call os8
            pop de
            ld a, $3E
            call os16
            ld e, $10
            ld a, $14
            call os8
            ld de, $1F00
            ld a, $0E
            call os16
            ld a, $12
            call og16
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $44
            call os16
            call o_st
            ld a, [t_st + 10]
            ld e, a
            ld a, $46
            call os8
            ld a, $10                       ; (P, speed)
            call og8
            ld hl, OSCTAB & $FFFF
            ld b, OSCTAB >> 16
            add a, a
            add a, l
            ld l, a
            jr nc, .t
            inc h
.t:         call ngp_get4
            ld a, [pt_buf]
            ld e, a
            ld a, $47
            call os8
            ld a, [pt_buf + 1]
            ld c, a
            ld a, [t_ent + 6]
            and a
            jr z, .p
            xor a
            sub c
            ld c, a
.p:         ld a, [t_st + 11]
            and a
            ld e, c
            ld d, 0
            jr z, .h
            ld d, c
            ld e, 0
.h:         ld a, $1A                       ; (X factor at +1A, Y at +1C: bytes)
            push de
            call os8
            pop de
            ld e, d
            ld a, $1C
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call o_anim
            ld a, $3E                       ; t = counter mod 2P
            call og16
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, $47
            call og8
            pop hl
            ld e, a
            add a, a
            ld c, a                         ; (2P = 256: the low byte)
            jr z, .lo
            push bc
            push de
            call div16                      ; A = HL mod 2P
            pop de
            pop bc
            ld l, a
            jr .md
.lo:        ld c, 0
.md:        ld a, l                         ; t >= P: 2P - 1 - t
            cp e
            jr c, .f
            ld a, c
            dec a
            sub l
            ld l, a
.f:         ld a, e                         ; - P / 2
            srl a
            ld d, a
            ld a, l
            sub d
            ld [osc_t], a                   ; (signed, -64 .. 64)
            ld a, $1A
            call og8
            ld c, a
            ld a, $42
            call osc_ax
            ld a, $12
            call os16
            ld a, $1C
            call og8
            ld c, a
            ld a, $44
            call osc_ax
            ld a, $16
            call os16
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .k
            ld a, $46
            call og8
            call pb_add
.k:         ld a, $12                       ; unloaded by its start position
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            ld a, $42
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $44
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call obj_blk
            pop de
            push af
            ld a, $16
            call os16
            pop af
            pop de
            push af
            ld a, $12
            call os16
            pop af
            ret nc
            call obj_deact
            jp obj_kill
; the base word at A + osc_t x C (C a small signed factor) -> DE
osc_ax:     call og16
            ld a, c
            and a
            jr z, .d
            ld a, [osc_t]
            ld e, a
            rla
            sbc a, a
            ld d, a
            bit 7, c
            jr z, .p
            xor a                           ; (negative factor: - t)
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ld a, c
            cpl
            inc a
            ld c, a
.p:         add hl, de
            dec c
            jr nz, .p
.d:         ld d, h
            ld e, l
            ret

; ---- Obj2A: speed booster (Obj2A_Load): touched on the ground: PlrSpeedBoost (ground speed 15, angle
; 0, the controls locked 7 steps, walking if standing; to the right, or left with entry +6)
ngp_3DB1B4: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $3E
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call obj_offkill
            ld a, [P_FL]
            bit 1, a
            jr nz, .d
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .d
            call o_touch
            jr nc, .d
            ld hl, $97                      ; (speed boost)
            call snd_play
            ld a, [death]
            and a
            jr nz, .d
            ld a, [P_GSP]
            ld b, a
            ld a, [P_GSP + 1]
            or b
            jr nz, .w
            ld a, low(p_walk)
            ld [P_STATE], a
            ld a, high(p_walk)
            ld [P_STATE + 1], a
.w:         ld a, 7
            ld [P_HURT], a
            xor a
            ld [P_ANG], a
            ld [P_GSP], a
            ld a, $0F
            ld [P_GSP + 1], a
            ld hl, P_SF
            res 7, [hl]
            ld a, $3E
            call og8
            and a
            jr z, .d
            ld hl, P_SF
            set 7, [hl]
.d:         jp o_anim

; ---- Obj26: Secret Plant block pair (Obj26_Load): two blocks on opposite corners of a 48 x 56 px loop
; round the start, by word_6930 + 62 x entry +8 (mod $F8; entry +6: the other way round), eight
; segments (byte_3DA439: wait, move); solid ($0F) and drawn only near the screen (24 / 28 px)
BLK26SEG   = $3DA439
BLK26SCR   = $3DA470
ngp_3DA208: ld a, $12
            call og16
            ld de, -4
            add hl, de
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
            ld e, $10
            ld a, $14
            call os8
            ld de, $2000
            ld a, $0E
            call os16
            ld hl, blk26_b
            call o_new
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $48
            call os8
            ld a, [t_ent + 8]               ; x 62 (low byte)
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl                      ; x 64
            ld a, l
            sub e
            sub e
            ld e, a
            ld a, $47
            call os8
            call blk26_seg
            call blk26_pos
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call blk26_vis
            call nc, o_anim
            call blk26_seg
            call blk26_pos
            call blk26_vis
            jr c, .k
            ld a, $0F
            call pb_add
.k:         jp obj_offkill
; the second block: the loop's other side
blk26_b:    ld e, $10
            ld a, $14
            call os8
            ld de, $2000
            ld a, $0E
            call os16
            ld hl, BLK26SCR & $FFFF
            ld b, BLK26SCR >> 16
            call o_script
            ld hl, $89
            xor a
            call o_pal
            call .pos
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, 8                         ; (the parent gone: gone too)
            call og16
            ld a, [hl+]
            or [hl]
            jp z, obj_kill
            call blk26_vis
            call nc, o_anim
            call .pos
            call blk26_vis
            ret c
            ld a, $0F
            jp pb_add
.pos:       ld a, 8                         ; (sub_3DA3EA) parent's base - its offset
            call og16
            push hl
            ld de, $3E
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            pop hl
            push hl
            ld bc, $42
            add hl, bc
            ld c, [hl]
            inc hl
            ld b, [hl]
            call negbc
            ld a, $11
            call blk26_set
            pop hl
            ld de, $40
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            inc hl
            inc hl
            inc hl
            ld c, [hl]                      ; (+44)
            inc hl
            ld b, [hl]
            call negbc
            ld a, $15
            jp blk26_set
negbc:      xor a
            sub c
            ld c, a
            ld a, 0
            sbc b
            ld b, a
            ret
; (sub_3DA3AB) position = base (+3E, +40) + offset (+42, +44, 8.8)
blk26_pos:  ld a, $3E
            call og16
            push hl
            ld a, $42
            call og16
            ld b, h
            ld c, l
            pop de
            ld a, $11
            call blk26_set
            ld a, $40
            call og16
            push hl
            ld a, $44
            call og16
            ld b, h
            ld c, l
            pop de
            ld a, $15
; the 24-bit position at field A (fraction, word) = DE (whole) + BC (8.8, signed)
blk26_set:  call ozf
            ld [hl], c
            inc hl
            ld a, b
            rla
            sbc a, a                        ; (the offset's sign)
            ld c, a
            ld a, e
            add a, b
            ld [hl+], a
            ld a, d
            adc a, c
            ld [hl], a
            ret
; carry: not near the screen (sub_39D858 with 24 / 28 px)
blk26_vis:  ld a, $12
            call og16
            ld a, [ncam_x]
            ld e, a
            ld a, [ncam_x + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, 24
            add hl, de
            ld de, -(48 + 160)
            add hl, de
            ret c
            ld a, $16
            call og16
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, 28
            add hl, de
            ld de, -(56 + 152)
            add hl, de
            ret
; (sub_3DA2F8) the counter -> the segment -> the offsets (+42, +44)
blk26_seg:  ld a, $47
            call og8
            ld c, a
            ld a, [ctr_a]
            ld l, a
            ld a, [ctr_a + 1]
            ld h, a
            ld b, 0
            add hl, bc
            ld de, -$F8
            ld a, h
            and a
            jr nz, .w
            ld a, l
            cp $F8
            jr c, .n
.w:         add hl, de
.n:         push hl
            ld a, $48
            call og8
            pop hl
            and a
            ld a, l
            jr z, .f
            cpl
            add a, $F8                      ; (- A + $F7)
.f:         push af
            ld hl, BLK26SEG & $FFFF
            ld b, BLK26SEG >> 16
            call ngp_get4
            ld hl, pt_buf
            ld de, blk_seg
            ld c, 4
.c1:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .c1
            ld hl, (BLK26SEG + 4) & $FFFF
            ld b, (BLK26SEG + 4) >> 16
            call ngp_get4
            ld hl, pt_buf
            ld de, blk_seg + 4
            ld c, 4
.c2:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .c2
            pop af
            ld hl, blk_seg                  ; segment C: the first threshold above A; D = A - the last
            ld c, 0
            ld e, 0
.s:         ld d, e
            ld e, [hl]
            inc hl
            cp e
            jr c, .g
            inc c
            ld b, a
            ld a, c
            cp 8
            ld a, b
            jr c, .s
            ret
.g:         sub d
            ld d, a                         ; D: steps into the segment
            ld a, c
            add a, a
            ld hl, .tab
            add a, l
            ld l, a
            jr nc, .t
            inc h
.t:         ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
.tab:       dw .s0, .s1, .s2, .s3, .s4, .s5, .s6, .s7
.s0:        ld bc, $1800
            ld de, $1C00
            jr .st
.s1:        ld a, 27                        ; Y from 27 down
            sub d
            ld d, a
            ld e, 0
            dec de
            ld bc, $1800
            jr .st
.s2:        ld bc, $1800
            ld de, $E401
            jr .st
.s3:        ld a, 23                        ; X from 23 down
            sub d
            ld b, a
            ld c, 0
            dec bc
            ld de, $E401
            jr .st
.s4:        ld bc, $E801
            ld de, $E401
            jr .st
.s5:        ld a, d                         ; Y from -28 up
            sub 28
            ld d, a
            ld e, 0
            ld bc, $E801
            jr .st
.s6:        ld bc, $E801
            ld de, $1C00
            jr .st
.s7:        ld a, d                         ; X from -24 up
            sub 24
            ld b, a
            ld c, 0
            ld de, $1C00
.st:        push de
            ld d, b
            ld e, c
            ld a, $42
            call os16
            pop de
            ld a, $44
            jp os16

; ---- Obj28: Secret Plant small blocks (Obj28_Load): four in a row 16 px apart (to the left with entry
; +6); stood on, 10 steps later they sink, block n by 16 (n + 1) px over 53 steps (-$4C 8.8 a step), a
; staircase; solid ($0F, $09 once moving)
BLK28SCR   = $3DAAAF
ngp_3DA896: ld e, $10
            ld a, $14
            call os8
            ld de, $2000
            ld a, $0E
            call os16
            call o_ent
            ld de, $10
            ld a, [t_ent + 6]
            and a
            jr z, .p
            ld de, -$10
.p:         ld a, $18
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld a, $1A
            call os16
            ld a, $3E
            call os16
            ld c, 1
.ch:        push bc
            ld hl, blk28_c
            call o_new
            pop bc
            jr c, .nc
            ld hl, $10
            add hl, de
            ld [hl], c
.nc:        inc c
            ld a, c
            cp 4
            jr nz, .ch
            ld e, 0
            ld a, $0C
            call os8
            ld a, $43
            call os8
            ld a, $44
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $40
            call os16
            ld hl, .a
            ld a, OBJB
            call obj_setprg
.a:         call o_anim                     ; waiting to be stood on
            ld a, $43
            call og8
            dec a
            jr z, .go
            call plr_on
            jr nc, blk28_tail
.go:        ld e, 10
            ld a, $42
            call os8
            ld e, 1
            ld a, $44
            call os8
            ld hl, .b
            ld a, OBJB
            call obj_setprg
            jr blk28_tail
.b:         call o_anim
            ld a, $42
            call ozf
            dec [hl]
            jr nz, blk28_tail
            ld e, 1
            ld a, $0C
            call os8
            ld de, -$4C
            ld a, $1C
            call os16
            ld e, $35
            ld a, $42
            call os8
            ld hl, .c
            ld a, OBJB
            call obj_setprg
            jr blk28_tail
.c:         ld e, 0                         ; (sinking: +0C 1 for one step at each change)
            ld a, $0C
            call os8
            ld hl, .d
            ld a, OBJB
            call obj_setprg
.d:         call o_anim
            ld a, $1C
            call og16
            ld b, h
            ld c, l
            ld a, $3E
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld b, d
            ld c, e
            ld a, $40
            call og16
            ld d, h
            ld e, l
            ld a, $15
            call blk26_set
            ld a, $42
            call ozf
            dec [hl]
            jr nz, blk28_tail
            ld e, 1
            ld a, $0C
            call os8
            ld de, $F000
            ld a, $3E
            call os16
            ld a, $40
            call og16
            ld de, -$10
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, .e
            ld a, OBJB
            call obj_setprg
            jr blk28_tail
.e:         ld e, 0
            ld a, $0C
            call os8
            ld hl, .f
            ld a, OBJB
            call obj_setprg
.f:         call o_anim
blk28_tail: call blk28_pb
            jp obj_offkill
blk28_pb:   ld a, $44                       ; (sub_3DAA8A)
            call og8
            and a
            ld a, $0F
            jr z, .f
            ld a, $09
.f:         jp pb_add
; the player stands on this object (word_6748 = IZ) -> carry
plr_on:     ld a, [P_40]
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
; the other three (+10 = n): X = the parent's + n x 16
blk28_c:    ld e, $10
            ld a, $14
            call os8
            ld de, $2000
            ld a, $0E
            call os16
            ld hl, BLK28SCR & $FFFF
            ld b, BLK28SCR >> 16
            call o_script
            ld hl, $9F
            xor a
            call o_pal
            call blk28_par
            ld de, $16
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            ld a, $16
            call os16
            ld a, $10                       ; X = parent X + parent +18 x n
            call og8
            ld c, a
            call blk28_par
            ld de, $18
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            call blk28_par
            push de
            ld de, $12
            add hl, de
            pop de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.m:         add hl, de
            dec c
            jr nz, .m
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld e, 0
            ld a, $44
            call os8
            ld hl, .a
            ld a, OBJB
            call obj_setprg
.a:         call blk28_live
            call o_anim
            call plr_on
            jr nc, .k
            call blk28_par
            ld de, $43
            add hl, de
            ld [hl], 1
.k:         call blk28_par
            ld de, $0C
            add hl, de
            ld a, [hl]
            and a
            jr z, blk28_pb
            ld e, 1
            ld a, $44
            call os8
            ld hl, .b
            ld a, OBJB
            call obj_setprg
            jr blk28_pb
.b:         call blk28_live
            call o_anim
            call blk28_par                  ; Y = parent base + parent +3E x (n + 1)
            ld de, $3E
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            ld a, $10
            call og8
            inc a
            ld c, a
            ld hl, 0
.m2:        add hl, de
            dec c
            jr nz, .m2
            ld b, h
            ld c, l
            push bc
            call blk28_par
            ld de, $40
            add hl, de
            ld e, [hl]
            inc hl
            ld d, [hl]
            pop bc
            ld a, $15
            call blk26_set
            call blk28_par
            ld de, $0C
            add hl, de
            ld a, [hl]
            and a
            jr z, blk28_pb
            ld hl, .c
            ld a, OBJB
            call obj_setprg
            jr blk28_pb
.c:         call blk28_live
            call o_anim
            jr blk28_pb
blk28_par:  ld a, 8                         ; the parent -> HL
            jp og16
blk28_live: call blk28_par                  ; (the parent gone: gone too)
            ld a, [hl+]
            or [hl]
            ret nz
            pop hl
            jp obj_kill

; ---- Obj25: a platform going round a circle (Obj25_Load, sub_3D9E2F / sub_3D9E53 / sub_3D9F8B):
; centre at its place, radius entry +7, start angle +8, a step of angle a step (backwards when entry
; +6 = 0); solid on top; unloaded by the centre
ngp_3D9D3A: ld e, 0
            ld a, $46
            call os8
            ld de, $1F00
            ld a, $0E
            call os16
            call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $10
            call os8
            ld e, 1
            ld a, [t_ent + 6]
            and a
            jr nz, .d
            ld e, -1
.d:         ld a, $18
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld a, $12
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
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       call circ_step
            jp circ_kill
; sub_3D9E53 (no chain): drawn, the angle on, the position, solid on top
circ_step:  call o_anim
            ld a, $18
            call og8
            ld b, a
            ld a, $10
            call ozf
            ld a, [hl]
            add a, b
            ld [hl], a
            call circ_pos
            ld a, 1
            jp pb_add
; sub_3D9F8B: position = centre + (cos, sin) x radius at the angle
circ_pos:   ld a, $44
            call og16
            ld d, h
            ld e, l
            ld a, $10
            call og8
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
            jp os16
; Obj_OffScrnKill at the centre (+3E, +40), the position kept
circ_kill:  ld a, $12
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $40
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call obj_blk
            pop de
            push af
            ld a, $16
            call os16
            pop af
            pop de
            push af
            ld a, $12
            call os16
            pop af
            ret nc
            call obj_deact
            jp obj_kill

; ---- Obj2B: Secret Plant shutter (Obj2B_Load): entry +6 px over +7 steps, then +8 steps' wait, the
; other way; solid ($0F) when near the screen (4 / 32 px)
ngp_3DB73E: ld e, $10
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $41
            call os8
            ld a, [t_ent + 6]
            ld e, a
            ld a, $42
            call os8
            ld h, e                         ; speed = (+6 << 8) / +7
            ld l, 0
            ld a, [t_ent + 7]
            ld e, a
            ld d, 0
            call div_hd
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            call negde
            ld a, $1C
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld hl, $12A
            ld a, 1
            call o_pal
.wset:      ld a, $41
            call og8
            ld e, a
            ld a, $40
            call os8
            ld hl, .wt
            ld a, OBJB
            call obj_setprg
            call o_anim
            jr .tail
.wt:        call o_anim
            ld a, $40
            call ozf
            dec [hl]
            jr nz, .tail
            ld a, $1C
            call og16
            ld d, h
            ld e, l
            call negde
            ld a, $1C
            call os16
            ld de, 0
            ld a, $18
            call os16
            ld hl, .mv
            ld a, OBJB
            call obj_setprg
            jr .tail
.mv:        call o_anim
            call obj_addspd
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $18
            call og16
            add hl, de
            ld d, h
            ld e, l
            ld a, $18
            call os16
            ld a, $42
            call og8
            ld e, a
            ld a, d
            cp e
            jr c, .tail
            ld hl, .wset
            ld a, OBJB
            call obj_setprg
.tail:      ld bc, $0420                    ; (sub_3DB87D: 4 / 32 px)
            call vis_m
            jr c, .k
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .k
            ld a, $0F
            call pb_add
.k:         jp obj_offkill

; sub_39D858: carry when not within B (x) / C (y) px of the screen
vis_m:      ld a, $12
            call og16
            ld a, [ncam_x]
            ld e, a
            ld a, [ncam_x + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld e, b
            ld d, 0
            add hl, de
            ld a, b                         ; - (2 B + 160)
            add a, a
            ld e, a
            ld a, 0
            adc a, 0
            ld d, a
            ld a, e
            add a, 160
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            call negde
            add hl, de
            ret c
            ld a, $16
            call og16
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld e, c
            ld d, 0
            add hl, de
            ld a, c
            add a, a
            ld e, a
            ld a, 0
            adc a, 0
            ld d, a
            ld a, e
            add a, 152
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            call negde
            add hl, de
            ret

; ---- Obj2D: Secret Plant bullet train (Obj2D_Load): after entry +9 steps it runs along its tube at
; entry +6 (8.8; down unless entry +8), growing a bullet each $600 of travel (up to 6, 6 px apart, the
; attack box from o2D / o2E_HitboxList), jumps $2A on at the tube's end ($60) and shrinks the same way;
; then back to its start after 60 steps
O2DHB      = $3DAAC6               ; o2D_HitboxList / o2E_HitboxList
O2EHB      = $3DAAE2
O2DEND1    = $3DAF5E               ; HbAtk_3DAF5E / HbAtk_3DAF64
O2DEND2    = $3DAF64
O2DSPR     = $2A2E                 ; Spr_01B6_2A2E
ngp_3DAB6C: ld hl, $129
            xor a
            call o_pal
            call o_ent
            ld a, [t_ent + 8]
            ld e, a
            ld a, $46
            call os8
            ld e, $10
            ld a, $14
            call os8
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $42
            call os16
            ld de, $600
            ld a, $44
            call os16
            ld e, 0
            ld a, $48
            call os8
            ld de, 0
            ld a, $1A
            call os16
            ld a, [t_ent + 9]
            ld e, a
            ld a, $49
            call os8
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld bc, $60
            ld a, $46
            call og8
            and a
            jr nz, .u
            call negde
            ld bc, -$60
.u:         ld a, $1C
            call os16
            ld a, $42
            call og16
            add hl, bc
            ld d, h
            ld e, l
            ld a, $3E
            call os16
b2d_go:     call b2d_noatk
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, $49
            call ozf
            ld a, [hl]
            and a
            jr z, .g
            dec [hl]
            ret
.g:         call b2d_travel                 ; growing
            jr nc, b2d_grow
            ld a, $48
            call ozf
            ld a, [hl]
            cp 6
            jr z, b2d_grow
            inc [hl]
b2d_grow:   ld a, $46
            call og8
            and a
            ld hl, O2EHB & $FFFF
            jr z, .l
            ld hl, O2DHB & $FFFF
.l:         call b2d_box
            ld c, 6                         ; drawn: above when going down, below when up
            call b2d_draw
            ld a, $16                       ; the tube's end
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call og16
            ld a, $46
            push hl
            call og8
            pop hl
            and a
            jr nz, .up
            call cps                        ; (down: end >= Y)
            jr c, b2d_tail
            ld hl, $2A
            ld bc, O2DEND1 & $FFFF
            jr .j
.up:        ld a, l                         ; (up: end <= Y)
            sub e
            ld a, h
            sbc d
            jr z, .up2
            jr nc, b2d_tail
.up2:       ld hl, -$2A
            ld bc, O2DEND2 & $FFFF
.j:         add hl, de
            ld d, h
            ld e, l
            push bc
            ld a, $16
            call os16
            call b2d_noatk
            ld hl, b2d_back
            ld a, OBJB
            call obj_setprg
            pop hl
            ld a, $48
            call og8
            and a
            jr z, b2d_tail
            ld b, $3D
            ld a, $32
            call o_set3
b2d_tail:   call obj_offkill
            ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            call nz, o_hurt
            jp obj_addspd
b2d_back:   call b2d_travel                 ; shrinking
            jr nc, .h
            ld a, $48
            call ozf
            ld a, [hl]
            and a
            jr z, b2d_grow
            dec [hl]
.h:         ld a, $46
            call og8
            and a
            ld hl, O2DHB & $FFFF
            jr z, .l
            ld hl, O2EHB & $FFFF
.l:         call b2d_box
            ld c, -6
            call b2d_draw
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call og16
            ld a, $46
            push hl
            call og8
            pop hl
            and a
            jr nz, .up
            call cps
            jr c, b2d_tail
            jr .rs
.up:        ld a, l
            sub e
            ld a, h
            sbc d
            jr z, .rs
            jr nc, b2d_tail
.rs:        ld a, $42                       ; back to the start, 60 steps
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, $3C
            ld a, $49
            call os8
            call b2d_go
            jr b2d_tail
; +44 -= |speed|; carry when it ran out (+$600 again)
b2d_travel: ld a, $1C
            call og16
            bit 7, h
            jr z, .p
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
.p:         ld d, h
            ld e, l
            ld a, $44
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            jr c, .o
            or l
            jr z, .o
            ld d, h
            ld e, l
            ld a, $44
            call os16
            and a
            ret
.o:         ld de, $600
            add hl, de
            ld d, h
            ld e, l
            ld a, $44
            call os16
            scf
            ret
; the attack box: list HL (bank $3D) [+48], none at 0
b2d_box:    ld a, $48
            push hl
            call og8
            pop hl
            and a
            jr z, b2d_noatk
            ld b, $3D
            call o_ptr4
            ld a, $32
            jp o_set3
b2d_noatk:  ld a, $32
            call ozf
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ret
; +48 bullets from Y, C px apart (the other way when going up)
b2d_draw:   ld a, $46
            call og8
            and a
            ld a, c
            jr z, .d
            cpl
            inc a
.d:         ld [p29_t], a                   ; (the step)
            ld a, $48
            call og8
            and a
            ret z
            ld [p29_n], a
            call o_scr
.b:         ld a, [p29_t]
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [o_sy]                    ; (screen Y: up the screen = - )
            sub c
            ld [o_sy], a
            ld a, [o_sy + 1]
            sbc b
            ld [o_sy + 1], a
            ld a, $27
            call og8
            ld c, a
            ld de, O2DSPR
            ld a, $10
            call o_putspr
            ld hl, p29_n
            dec [hl]
            jr nz, .b
            ret

; ---- Obj1E / 1F: Spiny (Obj1E_Load / Obj1F_Load): patrols +-entry +6 px from its start at 0.5 px a
; step (1E across, 1F up and down; entry +8 bit 0: on a ceiling / facing the other way); with the
; player within 48 px (1F: 64, on its facing side) it shoots every 80 steps (1F: first after 10) and
; rests 30 steps: 1E lobs a spike his way (on a ceiling: fires one at angle $58 / $28), 1F fires one
SPINYSHT   = $3D8251               ; AniScr_3D8251: the spike
SPINYHPOSE = $3D8229
SPINYVPOSE = $3D823D
ngp_3D7DBE: ld c, $12                       ; (1E: X)
            ld b, $50
            jr spiny_init
ngp_3D800D: ld c, $16                       ; (1F: Y)
            ld b, $0A
spiny_init: push bc
            ld a, c
            ld [p29_t], a
            ld e, c
            ld a, $47                       ; +47: the axis
            call os8
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, [t_ent + 7]
            ld d, a
            ld a, $40
            call os16
            ld a, [t_ent + 8]
            and 1
            ld e, a
            ld a, $42
            call os8
            pop bc
            ld e, b
            ld a, $43
            call os8
            ld a, c
            call og16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld e, 0
            ld a, $44
            call os8
            ld a, $46
            call os8
            ld a, $47
            call og8
            cp $12
            ld e, $1E
            jr z, .h
            ld e, 0
.h:         ld a, $45
            call os8
            ld hl, .run
            ld a, OBJB
            call obj_setprg
.run:       ld a, $42                       ; (on a ceiling / the other way)
            call og8
            dec a
            jr nz, .nf
            ld a, $47
            call og8
            cp $12
            ld a, $14
            call ozf
            jr nz, .fv
            set 6, [hl]
            jr .nf
.fv:        set 7, [hl]
.nf:        ld a, $45                       ; resting?
            call ozf
            ld a, [hl]
            and a
            jr z, .pt
            dec [hl]
            jr nz, .pd
.pt:        call spiny_patrol
.pd:        call obj_offkill
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .hu
            call o_atkby
            jp c, badnik_destroy
.hu:        ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            call nz, o_hurt
            ld a, $47
            call og8
            cp $12
            jp z, spiny_h
            jp spiny_v
; patrol: to its range's end, then back (+44 the way: 0 down / left)
spiny_patrol:
            ld a, $47
            call og8
            ld c, a
            call og16                       ; HL = position
            push hl
            ld a, $3E
            call og16
            ld d, h
            ld e, l                         ; DE = start
            pop hl
            ld a, $44
            push hl
            call og8
            pop hl
            and a
            jr nz, .up
            ld a, e                         ; start - pos > range: turn
            sub l
            ld l, a
            ld a, d
            sbc h
            ld h, a
            ld de, -$80
            jr .c
.up:        ld a, l                         ; pos - start > range: turn
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, $80
.c:         push de
            ld d, h
            ld e, l
            ld a, $40
            call og16
            call cps                        ; (range < distance: turn)
            pop de
            jr c, .turn
            ld a, c                         ; the speed on the axis, the other 0
            cp $12
            push de
            ld de, 0
            ld a, $1C
            jr z, .x
            ld a, $1A
.x:         call os16
            pop de
            ld a, c
            cp $12
            ld a, $1A
            jr z, .y
            ld a, $1C
.y:         call os16
            jp obj_addspd
.turn:      ld a, $44
            call ozf
            ld a, [hl]
            xor 1
            ld [hl], a
            ret
spiny_side: ld a, $12                       ; |player X - X| -> HL; carry: the player on the left
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call cps
            push af
            call absdiff
            pop af
            ret
spiny_h:    call spiny_side
            ld a, 0
            jr c, .l
            inc a
.l:         ld e, a
            push hl
            ld a, $46
            call os8
            pop hl
            ld de, $30
            call cps
            jr nc, .draw
            ld a, $43
            call ozf
            dec [hl]
            jr nz, .draw
            ld e, $1E
            ld a, $45
            call os8
            ld a, $42
            call og8
            and a
            jr nz, .ceil
            ld a, $46
            call og8
            and a
            ld hl, spiny_l
            jr z, .s
            ld hl, spiny_r
.s:         call shoot
            jr .pose
.ceil:      ld hl, spiny_a
            call shoot
            jr c, .pose
            ld a, $46
            call og8
            and a
            ld e, $58
            jr z, .an
            ld e, $28
.an:        ld a, $10
            call chf
            ld [hl], e
            ld a, $18
            call chf
            ld [hl], $00
            inc hl
            ld [hl], $03
            xor a
            call chf
            ld [hl], low(proj_ang)
            inc hl
            ld [hl], high(proj_ang)
.pose:      ld hl, SPINYHPOSE & $FFFF
            ld b, SPINYHPOSE >> 16
            call o_script
            ld e, $50
            ld a, $43
            call os8
.draw:      jp o_anim
spiny_v:    call spiny_side                 ; on its facing side: 0, else 2
            sbc a, a
            ld b, a
            ld a, $42
            push hl
            call og8
            pop hl
            inc b
            jr z, .l
            dec a                           ; (player right: 0 when it faces right)
            jr .s0
.l:         and a                           ; (player left: 0 when it faces left)
.s0:        ld e, 0
            jr z, .s1
            ld e, 2
.s1:        push hl
            ld a, $46
            call os8
            pop hl
            ld de, $40
            call cps
            jr nc, .draw
            ld a, $43
            call ozf
            dec [hl]
            jr nz, .draw
            ld a, $46
            call og8
            and a
            jr nz, .draw
            ld hl, spiny_vs
            call shoot
            ld hl, SPINYVPOSE & $FFFF
            ld b, SPINYVPOSE >> 16
            call o_script
            ld e, $50
            ld a, $43
            call os8
            ld e, $1E
            ld a, $45
            call os8
.draw:      jp o_anim
spiny_l:    dw $84, 0, $0F, $2200, $FFFF
            db $18
            dw -$180, $500, -$50, -$700
            dw SPINYSHT & $FFFF
            db SPINYSHT >> 16
spiny_r:    dw $84, 0, $0F, $2200, $FFFF
            db $18
            dw $180, $500, -$50, -$700
            dw SPINYSHT & $FFFF
            db SPINYSHT >> 16
spiny_a:    dw $84, 0, $0F, $2200, $FFFF
            db $18
            dw 0, 0, 0, 0
            dw SPINYSHT & $FFFF
            db SPINYSHT >> 16
spiny_vs:   dw $84, 0, 0, $2200, $FFFF
            db $18
            dw -$400, 0, -$30, -$700
            dw SPINYSHT & $FFFF
            db SPINYSHT >> 16

; ---- BadnikDestroy: the player bounces when coming down onto it; then the explosion
bd_go:
            ld a, [P_FL]                    ; in the air and above it: rebound
            bit 1, a
            jr z, .x
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [P_Y]
            sub e
            ld a, [P_Y + 1]
            sbc d
            jr c, .x
            ld hl, P_FL
            set 3, [hl]
.x:         ld a, 1
            call pal_rem
            xor a
            call pal_rem
            ldh a, [oz]
            or $2E                          ; (no more hits)
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld b, 8
.z:         ld [hl+], a
            dec b
            jr nz, .z
            call st_read_r                  ; the structure's +8 -> +0D (bit 2: an animal inside)
            ld a, [t_st + 8]
            ld e, a
            ldh a, [oz]
            or $0D
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            bit 2, e
            jr z, .ex
            ld hl, 100                      ; (sub_39CCEB: 100 points)
            call add_score
            call rng_next                   ; a Flicky: FlickyPals / FlickySprs [RNG & 3]
            ld a, l
            and 3
            add a, a
            push af
            ld hl, FLICKYPAL & $FFFF
            ld b, FLICKYPAL >> 16
            call ngp_get_w_r
            ld h, d                         ; (the word read: DE)
            ld l, e
            ld a, 1
            call o_pal
            pop af
            add a, a
            ld hl, FLICKYSPR & $FFFF
            ld b, FLICKYSPR >> 16
            call ngp_get_w_r
            ldh a, [oz]
            or $3A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            ldh a, [oz]
            or $18
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a                     ; (+1A)
            ld [hl+], a
            ld a, $80                       ; (+1C: up at $480)
            ld [hl+], a
            ld [hl], $04
.ex:        ld hl, EXPLODE & $FFFF          ; the explosion's script (AniScr_39F768), palette $89
            ld b, EXPLODE >> 16
            call o_script
            ld hl, $89
            xor a
            call o_pal
            ld hl, $99                      ; (object destroyed)
            call snd_play
            ld hl, .run
            ld a, OBJB
            call obj_setprg             ; (and on into it, as the original)
.run:       call .fl
            call o_anim
            ret nc
            ldh a, [oz]
            or $0D
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            bit 2, [hl]
            jr z, .end
            ldh a, [oz]
            or $10                          ; the animal 20 steps more
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 20
            ld hl, .fly
            ld a, OBJB
            call obj_setprg             ; (and on into it, as the original)
.fly:       call .fl
            ldh a, [oz]
            or $10
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            dec [hl]
            ret nz
.end:       call obj_deact_gone
            jp obj_kill
.fl:        ldh a, [oz]
        or $0D                              ; the animal: +18 (8.8 height) += +1C, +1C - $40
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            bit 2, [hl]
            ret z
            ldh a, [oz]
            or $1C
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ldh a, [oz]
            or $18
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ld e, a                         ; (the height's whole part, unsigned)
            ldh a, [oz]
            or $1C
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            sub $40
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl], a
            push de
            call o_scr
            pop de
            ld a, [o_sy]                    ; (up: the screen Y - height)
            sub e
            ld [o_sy], a
            ld a, [o_sy + 1]
            sbc 0
            ld [o_sy + 1], a
            ldh a, [oz]
            or $28
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld c, [hl]
            ldh a, [oz]
            or $3A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            inc hl
            ld d, [hl]
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            jp o_putspr

; the Nebula's bomb (Obj65_ChkBomb: loc_3D3AC6 with its speeds, gravity and lowest speed, AniScr_3E2413); for
; tails.s, through far_call
nb_drop:    ld hl, nb_bomb
            jp shoot
nb_bomb:    dw $C3, 0, -10, $2200, $FFFF
            db $18
            dw 0, -$300, -$30, -$300
            dw $2413
            db $3E

; (the last thing in this bank: build.py makes the table from the routines' addresses, and its length changes)
ngp_code:   incbin_bytes NGPCODE

; carry: the object is off the screen (IsOnScreen) and 128 px or more from the player, either way: nothing of it
; shows and the player cannot touch it. For objects that only wait for the player (springs, spikes ...): the rest
; of their step is skipped then, as nothing in it would happen (here, not in the fixed bank: obj.s is_on_screen)
o_idle:     call is_on_screen
            ret nc
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld de, P_X
            call .d
            ret c
            ld a, l
            add a, 3
            ld l, a
            ld de, P_Y
.d:         ld a, [de]                      ; carry: |[HL] - [DE]| >= 128 (16 bits)
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            ld a, [hl+]
            sub c
            ld c, a
            ld a, [hl]
            sbc b
            ld b, a
            ld a, c
            add a, 128
            ld a, b
            adc a, 0
            jr z, .near
            scf
            ret
.near:      and a
            ret

section wram, $C37F                 ; (after res.s rs_t7)
ps_hud:     ds 1                            ; (pal_mkf: ps_off counts the HUD's screen places as off the view)

section wram, $C4BF
ps_k:       ds 1                            ; (pal_mkf: the slot looked at; ar.s pq_*: the margin round the view, + 1: the asker in it)

section wram, $C300
sh_c:       ds 2
osc_t:      ds 1
blk_seg:    ds 8
t29:        ds 56
p29_t:      ds 1
drn:        ds 1                            ; (ar.s) the drowning's jingle: 1 on, 2 its end
air_on:     ds 1                            ; (ar.s) the air object's slot + 1, 0 none
            ds 1
wtr_lvl:    ds 2                            ; curWaterLevel (0: none)
hud_pal:    ds 1
hud_red:    ds 1
hud_lt:     ds 2
hud_fr:     ds 1
hud_dt:     ds 6
hud_rk:     ds 2
hud_rr:     ds 1
hud_dr:     ds 6
hud_lk:     ds 1
hud_chg:    ds 1
hud_kp:     ds 1
hud_kf:     ds 1
hud_dl:     ds 2
