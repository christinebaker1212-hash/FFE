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

objs_end:
