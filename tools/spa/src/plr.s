section bank 1, $4000
; (the player runs in ROM bank 1 with its tables at $7000; the bank-0 services it calls give
; the bank back: hbank)
; ---- Sonic Pocket Adventure for Game Boy Color: the player (Sonic), written from what spa.asms
; player routines do (Plr_Stop, Plr_Walking, Plr_Rolling, Plr_LookUp / Down, Plr_Spindash,
; Plr_Jumping, Plr_Floating, sub_399443, sub_399C88, Plr_CalcXYSpeed, sub_39B508, sub_39B83E,
; sub_39B9C3, Plr_IsOnGround, sub_39ABEC, PlrAirDrag, Plr_RotateTo0, the animation scripts and the
; angled frames, the camera of sub_39C9D9). The players RAM keeps the originals offsets (PL + $xx),
; positions in pixels with an 8-bit fraction, Y bottom-up, speeds 8.8, angles 0-255.
; Not yet: objects (springs, push boxes, platforms), water, hurt / death, corkscrews and paths.

; ---- the frame: the state routine, then the end-of-frame position
plr_init:   ld hl, PL
            ld bc, $50
            call memclr
            ld a, [plr_start]               ; the start (game.s copies it from the level header)
            ld [P_X], a
            ld a, [plr_start + 1]
            ld [P_X + 1], a
            ld a, [plr_start + 2]
            ld [P_Y], a
            ld a, [plr_start + 3]
            ld [P_Y + 1], a
            ld a, 1
            ld [P_PLANE], a
            ld a, 7
            ld [P_HW], a
            ld a, 13
            ld [P_HH], a
            ld hl, HB_STAND
            ld de, 0
            call hb_store
            ld a, $FF
            ld [P_ANI], a
            ld [P_ANI + 1], a
            ld hl, CK8 + 4                  ; (no cached tile: plane $FF)
            ld b, 16
.ck:        ld [hl], a
            ld de, 8
            add hl, de
            dec b
            jr nz, .ck
            ld [cb_r], a                    ; (no block: row $FF)
            ld a, $30                       ; the camera: the players screen position
            ld [scr_x], a
            ld a, 76
            ld [scr_y], a
            ld [scr_y1], a
            xor a
            ld [ow_x], a                    ; (byte_67B4 / 67B5 = 1: the camera both ways)
            ld [ow_y], a
            ld [scr_x + 1], a
            ld [scr_y + 1], a
            ld [scr_y1 + 1], a
            call plr_endpos
            call wtr_pal                    ; (FadeInLevelPal: a restart under water in the water's palette)
            ld hl, p_stop                   ; (loc_3997A3: standing, then Plr_Stop)
            jp set_state

plr_frame:  ld a, [P_X]                     ; (Game_InLevel's SavePlrPos, before the player: GetSavedPlrPos)
            ld [sv_px], a
            ld a, [P_X + 1]
            ld [sv_px + 1], a
            ld a, [P_Y]
            ldh [sv_py], a
            ld a, [P_Y + 1]
            ldh [sv_py + 1], a
            ld a, [lvl_state]               ; (Game_ClearPose: from SetClearPose on, once on the ground)
            cp 3
            jr nz, .st
            ld a, [P_FL]
            bit 1, a
            jr nz, .st
            ld hl, cp_done
            ld a, [hl]
            and a
            jr nz, .st
            inc [hl]
            ld hl, p_actclr
            call set_state
.st:        ld hl, P_STATE
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call jp_hl
            xor a                           ; (sub_39BE0E: the push boxes used)
            ld [pb_n], a
            call plr_endpos
; the camera's move this step for the picture between two steps (main.s pres_mid): half of what a thing
; standing still in the level moves on screen (hs), the scroll half way (mid_sc), what a part of a boss in
; the background adds (ha: its picture changes a V-Blank later); the step's stamp
pres_cam:   ld hl, pcam_x
            ld a, [cam_x]
            ld c, a
            ld a, [hl]
            ld [hl], c
            inc hl
            sub c
            call half8
            ld d, a
            sub b
            ld [ha_x], a
            ld a, [cam_y]
            ld c, a
            ld a, [hl]
            ld [hl], c
            inc hl
            sub c
            call half8
            ld e, a
            sub b
            ld [ha_y], a
            ld [hl], d
            inc hl
            ld [hl], e
            inc hl
            ld a, [cam_x]
            add a, d
            ld [hl+], a
            ld a, [cam_y]
            add a, e
            ld [hl], a
            ldh a, [fstep]
            ldh [fprev], a
            inc a
            jr nz, .s
            inc a
.s:         ldh [fstep], a
            ret
plr_endpos: ld a, [P_X]
            ld [P_PX], a
            ld a, [P_X + 1]
            ld [P_PX + 1], a
            ld a, [P_Y]
            ld [P_PY], a
            ld a, [P_Y + 1]
            ld [P_PY + 1], a
            ret
jp_hl:      jp hl

set_state:  ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ret

; ---- the objects' push boxes and platforms
; push-box scan position: X + BC, Y + DE
pbp:        ld a, [P_X]
            add a, c
            ld [pb_x], a
            ld a, [P_X + 1]
            adc a, b
            ld [pb_x + 1], a
            ld a, [P_Y]
            add a, e
            ld [pb_y], a
            ld a, [P_Y + 1]
            adc a, d
            ld [pb_y + 1], a
            ret
y_addnz:    ld a, h
            or l
            ret z
            ld de, P_Y
            jp addw
x_addnz:    ld a, h
            or l
            ret z
            ld de, P_X
            jp addw
; sub_39B508's fallback when no wall: the boxes on the other side at X - w86, Y -/+ w8C
wc_pb:      ldh a, [w86]
            cpl
            ld c, a
            ldh a, [w86 + 1]
            cpl
            ld b, a
            inc bc
            push bc
            call hh_m
            call pbp
            call .one
            call pk_save
            pop bc
            call hh_p
            call pbp
            call .one
            ldh a, [t_dir]
            and a
            jr nz, .mn
            call pk_max
            jr x_addnz
.mn:        call pk_min
            jr x_addnz
.one:       ldh a, [t_dir]
            and a
            jp z, pbr
            jp pbl
; sub_399438: standing (the platform's move, the collision, the platform)
stand_full: call ride_move
            call stand_coll
            jp ride_chk
; sub_399E94: on a platform (+40): moved with it since the last step
ride_move:  ld a, [P_40]
            ld l, a
            ld a, [P_40 + 1]
            ld h, a
            or l
            ret z
            ld a, 4
            ldh [rSVBK], a
            ld de, $0A
            add hl, de
            ld a, [PL + $0A]
            cp [hl]
            jr z, .y1
            ld de, $12 - $0A
            add hl, de
            ld a, [hl+]                     ; X += object X - P_42
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, 1
            ldh [rSVBK], a
            ld a, [P_42]
            ld l, a
            ld a, [P_42 + 1]
            ld h, a
            ld a, e
            sub l
            ld l, a
            ld a, d
            sbc h
            ld h, a
            push bc
            call x_addnz
            pop bc
            ld a, [P_44]                    ; Y += object Y - P_44
            ld l, a
            ld a, [P_44 + 1]
            ld h, a
            ld a, c
            sub l
            ld l, a
            ld a, b
            sbc h
            ld h, a
            jr y_addnz
.y1:        ld a, 1                         ; (an object of the player's depth, Sky Chase's plane: X + 1 a step,
            ldh [rSVBK], a                  ;   SpeedX $100 through Obj_AddSpeedX)
            ld hl, 1
            jr x_addnz
; sub_3993CE: the platform under the feet (Y - (h + 8), X +/- w): kept in +40 with its position
ride_chk:   ld a, [P_HH]
            add a, 8
            cpl
            ld e, a
            ld d, $FF
            inc de
            push de
            call hw_p
            call pbp
            call pbu
            ld a, [pb_obj]
            ld [rd_o1], a
            ld a, [pb_obj + 1]
            ld [rd_o1 + 1], a
            call pk_save
            pop de
            call hw_m
            call pbp
            call pbu                       ; HL = second, r1 = first
            ldh a, [r1_l]                   ; equal?
            cp l
            jr nz, .ne
            ldh a, [r1_h]
            cp h
            jr nz, .ne
            ld a, h
            or l
            jr z, .none
            ld a, [P_XSP]
            ld b, a
            ld a, [P_XSP + 1]
            or b
            jr z, .x0
            ld a, [P_XSP + 1]
            bit 7, a
            jr nz, .two
            jr .one
.x0:        ld a, [P_40]                    ; standing: the one it is on already, if the second
            ld b, a
            ld a, [pb_obj]
            cp b
            jr nz, .one
            ld a, [P_40 + 1]
            ld b, a
            ld a, [pb_obj + 1]
            cp b
            jr z, .two
            jr .one
.ne:        ldh a, [r1_l]                   ; second > first: the second
            ld e, a
            ldh a, [r1_h]
            ld d, a
            push hl
            ld h, d
            ld l, e
            pop de                          ; (HL = first, DE = second)
            call scmp
            jr c, .two
.one:       ld a, [rd_o1]
            ld [pb_obj], a
            ld a, [rd_o1 + 1]
            ld [pb_obj + 1], a
.two:       ld a, [pb_obj]
            ld [P_40], a
            ld l, a
            ld a, [pb_obj + 1]
            ld [P_40 + 1], a
            ld h, a
            ld a, 4
            ldh [rSVBK], a
            ld de, $12
            add hl, de
            ld a, [hl+]
            ld [P_42], a
            ld a, [hl+]
            ld [P_42 + 1], a
            inc hl
            inc hl
            ld a, [hl+]
            ld [P_44], a
            ld a, [hl]
            ld [P_44 + 1], a
            ld a, 1
            ldh [rSVBK], a
            ret
.none:      xor a
            ld [P_40], a
            ld [P_40 + 1], a
            ret

; ---- DoSpring (called by a spring object through far_call): direction sp_dir (0 left wall, 1 up-left,
; 2 up, 3 up-right, 4 right wall, 6 down), strength sp_str (0 yellow, else red); carry when launched
plr_spring: ld a, [death]
            and a
            jr nz, .no
            ld a, [sp_dir]
            and a
            jr z, .left
            dec a
            jr z, .lu
            dec a
            jr z, .up
            dec a
            jr z, .ru
            dec a
            jr z, .right
            cp 2
            jr z, .down
.no:        and a
            ret
.up:        ld a, [P_FL]                    ; up: only while in the air, coming down
            bit 1, a
            jr z, .no
            ld a, [P_YSP + 1]
            bit 7, a
            jr z, .no
            ld hl, $D00
            ld de, $F00
            call .str
            jr .ysp
.down:      ld a, [P_YSP + 1]               ; down: not while falling
            bit 7, a
            jr nz, .no
            ld hl, -$D00
            ld de, -$F00
            call .str
.ysp:       ld a, l
            ld [P_YSP], a
            ld a, h
            ld [P_YSP + 1], a
            jr .launch
.lu:        ld hl, P_SF
            res 7, [hl]
            ld hl, $931
            ld de, $A9B
            jr .diag
.ru:        ld hl, P_SF
            set 7, [hl]
            ld hl, -$931
            ld de, -$A9B
.diag:      call .str
            ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ld a, [sp_str]
            and a
            ld hl, $931
            jr z, .d2
            ld hl, $A9B
.d2:        jr .ysp
.launch:    ld hl, p_spring
            call set_state
            scf
            ret
.left:      ld a, [P_FL]                    ; walls: only on the ground
            bit 1, a
            jr nz, .no
            ld hl, P_SF
            res 7, [hl]
            jr .side
.right:     ld a, [P_FL]
            bit 1, a
            jr nz, .no
            ld hl, P_SF
            set 7, [hl]
.side:      xor a
            ld [P_ANG], a
            ld a, 7
            ld [P_HURT], a
            ld hl, p_walk
            ld de, $D00
            ld a, [P_FL]
            bit 2, a
            jr z, .w
            ld hl, p_roll
            ld de, $F00                     ; (rolling: always the fast one, as the original)
.w:         call set_state
            ld a, e
            ld [P_GSP], a
            ld a, d
            ld [P_GSP + 1], a
            scf
            ret
.str:       ld a, [sp_str]                  ; HL, or DE when red
            and a
            ret z
            ld h, d
            ld l, e
            ret
; loc_39A98A: launched by a spring: its animation, then floating
p_board:    ld hl, ANI_SPRING2              ; (loc_39A9A3: launched by AR's spring board, ar.s)
            jr p_spring.a
p_spring:   ld hl, ANI_SPRING1
.a:         call set_ani
            call hb_unroll
            call set_air
            ld hl, p_float
            call set_state
            jp p_float

; ---- path movement (o14_StartPath, PlrPathMovement, PathMove_Init / Exec types 0-3): the player
; follows a list of points (x, y words, x = 0 ends it) at +2A (an original address), forward or
; backward (+0D bit 7); type +0D & 3: 0 running up a ramp, 1 a pipe steered with up / down,
; 2 a pipe that launches up at its end, 3 the same after 45 steps of sparks (bit 6: leaves rolling)
; Called by the ramp / pipe objects through far_call with pa_dir (the entry direction), pa_d (+0D),
; pa_p (the path), pa_run (the ramps' speed rule) set; carry: on
plr_path:   ld a, [death]
            and a
            jr nz, .no
            ld a, [pa_dir]                  ; CompareMoveDir: the speed's sign on the axis
            ld b, 0
            bit 0, a
            jr nz, .yd
            ld a, [P_XSP + 1]
            jr .sg
.yd:        ld b, 1
            ld a, [P_YSP + 1]
.sg:        rla
            ld a, 0
            rla
            add a, a
            or b
            ld b, a
            ld a, [pa_dir]
            cp b
            jr nz, .no
            ld a, [pa_run]                  ; (the ramps: on the ground at 5 px a step or more)
            and a
            jr z, .go
            ld a, [P_FL]
            bit 1, a
            jr nz, .no
            ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call abs_hl
            ld a, h
            cp 5
            jr c, .no
.go:        ld a, [pa_d]
            ld [PL + $0D], a
            ld a, [pa_p]
            ld [PL + $2A], a
            ld a, [pa_p + 1]
            ld [PL + $2B], a
            ld a, [pa_p + 2]
            ld [PL + $2C], a
            ld hl, p_path
            call set_state
            scf
            ret
.no:        and a
            ret
p_path:     ld a, [PL + $0D]                ; PathMove_Init
            and 3
            jr z, .i0
            dec a
            jr z, .i1
            dec a
            jr z, .t2
            call .i2
            ld a, 45
            ld [P_INV2], a
            ld a, $0F
            ld [P_GSP + 1], a
            jr .loop
.t2:        call .i2
            jr .loop
.i2:        call pt_get                     ; types 2, 3: at the first point, $E00, rolling
            call pt_pos
            xor a
            ld [P_GSP], a
            ld a, $0E
            ld [P_GSP + 1], a
.pip:       ld hl, ANI_PIPE
            call set_ani
            ld hl, $A3                      ; (Spindash Revving)
            jp snd_play
.i0:        call pt_get                     ; type 0: at the first point, |speed|, running up
            call pt_pos
            ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call abs_hl
            ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ld hl, ANI_WALKUP
            call set_ani
            ld a, [P_SF]
            or $18
            ld [P_SF], a
            jr .loop
.i1:        call pt_get                     ; type 1: towards the first point (pt_x1), the larger speed
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            call abs_hl
            push hl
            ld a, [P_YSP]
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            call abs_hl
            pop de
            call scmp                       ; (HL = |Y|, DE = |X|: the larger)
            jr nc, .s1
            ld h, d
            ld l, e
.s1:        ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            call .pip
.loop:      ld hl, p_pathr
            call set_state
p_pathr:    ld a, [P_INV + 1]               ; SetInvulTimeMin 2
            and a
            jr nz, .iv
            ld a, [P_INV]
            cp 2
            jr nc, .iv
            ld a, 2
            ld [P_INV], a
.iv:        call pt_exec                    ; carry: the end (C: 0 standing, 1 rolling)
            push af
            push bc
            call nc, pt_asp
            call setup_ani
            pop bc
            pop af
            ret nc
            ld a, c
            and a
            jr nz, .roll
            call hb_unroll
            jr .lv
.roll:      call hb_roll
.lv:        ld a, $FF
            ld [P_ANI], a
            ld [P_ANI + 1], a
            ld hl, p_leave
            jp set_state
; PathMove_Exec by type
pt_exec:    ld a, [PL + $0D]
            and 3
            jr z, pt_x0
            dec a
            jp z, pt_x1
            dec a
            jp z, pt_x2
            ld a, [P_INV2]                  ; type 3: sparks for 45 steps (every other one)
            and a
            jp z, pt_x2
            dec a
            ld [P_INV2], a
            and a                           ; (the light on him every other step: ar.s tub_sp)
            ret
; type 0: on to the next point when within the speed; faster by $10 (at most $E00)
pt_x0:      call pt_nr
            jr nc, .mv
            call pt_next
            call pt_get
            jr z, .end
            call pt_ang
.mv:        ld hl, $10
            ld de, $E00
            call pt_acc
            call pt_move
            ld a, [P_GSP]                   ; (the animation's speed: min(speed + $10, $800) / 4)
            and a
            ret
.end:       ld a, [P_SF]
            and $E7
            or $10
            ld [P_SF], a
            xor a
            ld [P_ANG], a
            ld c, 0
            scf
            ret
; type 1: steered: down faster, up slower (backward: the other way round); below 0: back the
; other way; at most $F00
; (no direction held: as the original, what the check before left: the reach^2, or at a point the
; difference in Y to the next)
pt_x1:      call pt_nr
            jr nc, .rc
            call pt_next
.ag:        call pt_get
            jr z, .end
            call pt_ang
            call pt_d
            jr .st
.rc:        call pt_rc
            ld d, h
            ld e, l
.st:        ld a, [jhold]
            ld b, a
            ld a, [PL + $0D]
            bit 7, a
            jr nz, .bk
            bit 3, b
            jr z, .f1
            ld de, $20
.f1:        bit 2, b
            jr z, .f2
            ld de, -$20
.f2:        ld hl, $30
            jr .ad
.bk:        bit 3, b
            jr z, .b1
            ld de, -$20
.b1:        bit 2, b
            jr z, .b2
            ld de, $20
.b2:        ld hl, -$30
.ad:        add hl, de
            ld d, h
            ld e, l
            ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            add hl, de
            ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            bit 7, h
            jr z, .pl
            call neg_hl                     ; turned round
            ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ld hl, PL + $0D
            ld a, [hl]
            xor $80
            ld [hl], a
            jr .ag
.pl:        ld de, $F00
            call pt_cap
            call pt_move
            and a
            ret
.end:       ld c, 1
            scf
            ret
; types 2 / 3: at the end: type 3 stops or leaves rolling (+0D bit 6); type 2 is launched up
pt_x2:      call pt_near
            jr nc, .mv
            call pt_next
            call pt_get
            jr z, .end
            call pt_ang
.mv:        call pt_move
            and a
            ret
.end:       ld a, [PL + $0D]
            and $0F
            cp 3
            jr z, .t3
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_ANG], a
            ld [P_GSP], a
            ld [P_YSP], a
            ld a, $0A
            ld [P_GSP + 1], a
            ld [P_YSP + 1], a
            ld hl, $97                      ; (Speed Booster)
            call snd_play
            ld c, 1
            scf
            ret
.t3:        ld a, [P_ANG]                   ; facing by the last direction
            add a, $40
            ld hl, P_SF
            res 7, [hl]
            bit 7, a
            jr z, .f
            set 7, [hl]
.f:         xor a
            ld [P_ANG], a
            ld [P_XSP], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld [P_GSP], a
            ld a, [PL + $0D]
            bit 6, a
            jr nz, .rl
            xor a
            ld [P_XSP + 1], a
            ld [P_GSP + 1], a
            ld c, 0
            scf
            ret
.rl:        ld a, 8
            ld [P_GSP + 1], a
            ld [P_XSP + 1], a
            ld c, 1
            scf
            ret
; the current point -> pt_buf (x, y); Z: the end (x = 0). Backward: the 4 bytes before the pointer
pt_get:     ld a, [PL + $2A]
            ld l, a
            ld a, [PL + $2B]
            ld h, a
            ld a, [PL + $2C]
            ld b, a
            ld a, [PL + $0D]
            bit 7, a
            jr z, .f
            ld de, -4
            add hl, de
.f:         call ngp_get4
            ld a, [pt_buf]
            ld b, a
            ld a, [pt_buf + 1]
            or b
            ret
; on to the next point (sub_3A02E3)
pt_next:    ld a, [PL + $0D]
            ld de, 4
            bit 7, a
            jr z, .f
            ld de, -4
.f:         ld a, [PL + $2A]
            ld l, a
            ld a, [PL + $2B]
            ld h, a
            add hl, de
            ld a, l
            ld [PL + $2A], a
            ld a, h
            ld [PL + $2B], a
            ret
; the position at the point
pt_pos:     ld a, [pt_buf]
            ld [P_X], a
            ld a, [pt_buf + 1]
            ld [P_X + 1], a
            ld a, [pt_buf + 2]
            ld [P_Y], a
            ld a, [pt_buf + 3]
            ld [P_Y + 1], a
            ret
; the angle towards the point (pt_buf) -> P_ANG
pt_ang:     call pt_d
            ld a, l
            ld [at_x], a
            ld a, h
            ld [at_x + 1], a
            ld a, e
            ld [at_y], a
            ld a, d
            ld [at_y + 1], a
            call atan
            ld [P_ANG], a
            ret
; HL = point x - X, DE = point y - Y
pt_d:       ld a, [P_X]
            ld c, a
            ld a, [pt_buf]
            sub c
            ld l, a
            ld a, [P_X + 1]
            ld c, a
            ld a, [pt_buf + 1]
            sbc c
            ld h, a
            ld a, [P_Y]
            ld c, a
            ld a, [pt_buf + 2]
            sub c
            ld e, a
            ld a, [P_Y + 1]
            ld c, a
            ld a, [pt_buf + 3]
            sbc c
            ld d, a
            ret
; the animation's speed on the path (AniSpeed; ani_run adds $100 of it): type 0 min(speed + $10, $800) / 4,
; type 1 min(speed + 1, $800), types 2, 3 $800
pt_asp:     ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            ld de, $10
            ld a, [PL + $0D]
            and 3
            ld c, a
            jr z, .a
            ld de, 1
            dec a
            jr z, .a
            ld h, 8
.a:         add hl, de
            ld a, h
            cp 8
            jr c, .b
            ld hl, $800
.b:         ld a, c
            and a
            jr nz, .c
            srl h
            rr l
            srl h
            rr l
.c:         dec h
            ld a, [P_ANT]
            add a, l
            ld [P_ANT], a
            ld a, [P_ANT + 1]
            adc a, h
            ld [P_ANT + 1], a
            ret
; types 0, 1: the direction to the point anew at every step; then pt_near
pt_nr:      call pt_get
            call pt_ang
; carry: within reach of the point (dx^2 + dy^2 <= speed^2 >> 16); then at it
pt_near:    call pt_get
            call pt_d
            call abs_hl
            ld a, h
            and a
            jr nz, .no
            ld a, l
            cp 16
            jr nc, .no
            ld b, l                         ; |dx|
            ld h, d
            ld l, e
            call abs_hl
            ld a, h
            and a
            jr nz, .no
            ld a, l
            cp 16
            jr nc, .no
            ld c, l                         ; |dy|
            ld a, b                         ; dx^2 + dy^2 (<= 450)
            ld e, b
            call mul8
            push hl
            ld a, c
            ld e, c
            call mul8
            pop de
            add hl, de
            push hl
            call pt_rc
            pop de                          ; DE = the distance^2
            ld a, l                         ; DE <= HL: reached
            sub e
            ld a, h
            sbc d
            ccf
            ret nc
            call pt_pos
            scf
            ret
.no:        and a
            ret
pt_rc:      ld a, [P_GSP + 1]               ; speed^2 >> 16 = h^2 + (512 h l + l^2) >> 16
            ld e, a
            call mul8                       ; HL = h^2
            push hl
            ld a, [P_GSP + 1]
            ld e, a
            ld a, [P_GSP]
            call mul8                       ; HL = h l
            add hl, hl                      ; (2 h l: the >> 8 of 512 h l)
            push hl
            ld a, [P_GSP]
            ld e, a
            call mul8                       ; HL = l^2
            ld l, h                         ; (l^2 >> 8)
            ld h, 0
            pop de
            add hl, de                      ; 2 h l + l^2 / 256 (>> 8 next)
            ld l, h
            ld h, 0
            pop de
            add hl, de                      ; HL = the reach^2
            ret
; speed += HL, at most DE
pt_acc:     ld a, [P_GSP]
            add a, l
            ld [P_GSP], a
            ld a, [P_GSP + 1]
            adc a, h
            ld [P_GSP + 1], a
pt_cap:     ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call scmp
            ret c
            ld a, e
            ld [P_GSP], a
            ld a, d
            ld [P_GSP + 1], a
            ret
; the move along the angle at the speed (X / Y speeds from the sine table, then added)
pt_move:    ld a, [P_GSP]
            ld [sn_f], a
            ld a, [P_GSP + 1]
            ld [sn_f + 1], a
            ld a, [P_ANG]
            call sine_lk
            ld a, [sn_c]
            ld [P_XSP], a
            ld a, [sn_c + 1]
            ld [P_XSP + 1], a
            ld a, [sn_s]
            ld [P_YSP], a
            ld a, [sn_s + 1]
            ld [P_YSP + 1], a
            jp add_speed
; A x E -> HL (unsigned)
mul8:       ld hl, 0
            ld d, 0
            ld b, 8
.m:         add hl, hl
            rla
            jr nc, .n
            add hl, de
.n:         dec b
            jr nz, .m
            ret

; ---- corkscrews (Plr_CScrewStart, Plr_CScrewRight / Left, Plr_CScrewYPos, Plr_CScrewSetX,
; Plr_CScrewFall): from a corkscrew trigger (Obj22) at 7 px a step or more on the ground; X goes on
; at the X speed (slowing by $20 a step unless held forward, $10 rolling), Y follows a sine bump of
; 48 px over each 240 px from the start (+2A, +2C); the frame from the corkscrew tables; below
; 7 px a step, or pressing against it, the player falls off
CORKR_T    = $39A075               ; word_39A075 / word_39A136: the frames by 16 px
CORKL_T    = $39A136
plr_cork:   ld a, [death]                   ; (far_call: cs_x, cs_y the trigger's position)
            and a
            ret nz
            ld a, [P_FL]
            bit 1, a
            ret nz
            ld a, [P_XSP + 1]
            ld h, a
            ld a, [P_XSP]
            ld l, a
            ld b, h
            call abs_hl
            ld a, h
            cp 7
            ret c
            ld hl, p_corkr
            bit 7, b
            jr z, .r
            ld hl, p_corkl
.r:         call set_state
            ld a, [cs_x]
            ld [PL + $2A], a
            ld a, [cs_x + 1]
            ld [PL + $2B], a
            ld a, [cs_y]
            ld [PL + $2C], a
            ld a, [cs_y + 1]
            ld [PL + $2D], a
            xor a                           ; (PathSwap_Plane0)
            ld [P_PLANE], a
            ret
; loc_39CD46: off the corkscrew's end: walking (rolling), ground speed |X speed|
plr_corkend:
            ld a, [death]
            and a
            ret nz
            ld hl, p_walk
            ld a, [P_FL]
            bit 2, a
            jr z, .w
            ld hl, p_roll
.w:         call set_state
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            call abs_hl
            ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ret

p_corkr:    call cork_init
            ld hl, p_corkr_l
            call set_state
p_corkr_l:  call cork_y
            ld a, [P_FL]
            bit 2, a
            ld hl, -$10
            jr nz, .ad
            ld a, [jhold]
            bit 3, a
            jr nz, .k
            bit 2, a
            call nz, cork_skid
            ld hl, -$20
.ad:        ld de, P_XSP
            call addw
.k:         call cork_mv
            ld a, [P_FL]
            bit 2, a
            jr nz, .rl
            ld hl, CORKR_T & $FFFF
            ld b, CORKR_T >> 16
            call cork_frame
            jr .dr
.rl:        call ani_angled
.dr:        call cam_follow
            call plr_tail
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld de, $700
            call scmp
            ret nc
            ld hl, ANI_CORKR
            jr cork_fall

p_corkl:    call cork_init
            ld hl, p_corkl_l
            call set_state
p_corkl_l:  call cork_y
            ld a, [P_FL]
            bit 2, a
            ld hl, $10
            jr nz, .ad
            ld a, [jhold]
            bit 2, a
            jr nz, .k
            bit 3, a
            call nz, cork_skid
            ld hl, $20
.ad:        ld de, P_XSP
            call addw
.k:         call cork_mv
            ld a, [P_FL]
            bit 2, a
            jr nz, .rl
            ld hl, CORKL_T & $FFFF
            ld b, CORKL_T >> 16
            call cork_frame
            ld a, [plr_spr + 1]
            or $C0
            ld [plr_spr + 1], a
            jr .dr
.rl:        call ani_angled
.dr:        call cam_follow
            call plr_tail
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld de, -$6FF                    ; (X speed > -$700: falls)
            call scmp
            ret c
            ld hl, ANI_CORKL
; Plr_CScrewFall: (not rolling: the corkscrew frames on from where it was) into the air
cork_fall:  ld a, [P_FL]
            bit 2, a
            jr nz, cork_off
            ld a, [P_FRT]                   ; script + 5 x the frame
            ld c, a
            add a, a
            add a, a
            add a, c
            add a, l
            ld l, a
            jr nc, .s
            inc h
.s:         call set_ani
cork_off:   xor a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld hl, P_PLANE                  ; (PathSwap_Plane1)
            set 0, [hl]
            ld hl, p_leave
            jp set_state
; loc_39A20B: pressing against it: skidding, off
cork_skid:  ld hl, ANI_SKID
            call set_ani
            jr cork_off
cork_init:  call def_ani                    ; Plr_DefaultAni, Y speed 0, angle 0
            xor a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld [P_ANG], a
            ret
; the keys (down: rolling; A / B: a jump off), Y + the half height, X + the X speed
cork_mv:    ld a, [jpress]
            bit 1, a
            call nz, hb_roll
            ld a, [jpress]
            and $30
            jr z, .m
            ld hl, P_PLANE
            set 0, [hl]
            ld hl, p_jump
            call set_state
.m:         ld a, [P_HH]
            ld l, a
            ld h, 0
            call y_addhl
            ld a, [P_XSP + 1]                   ; (Obj_AddSpeedX: X 8.8 + X speed)
            ld c, a
            rla                             ; (the sign first: rla would lose the fraction's carry)
            sbc a, a
            ld b, a
            ld a, [P_XSP]
            ld hl, P_XS
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ret
; |X - start| mod 240 -> HL
cork_dx:    ld a, [PL + $2A]
            ld e, a
            ld a, [PL + $2B]
            ld d, a
            ld a, [P_X]
            sub e
            ld l, a
            ld a, [P_X + 1]
            sbc d
            ld h, a
            call abs_hl
            ld de, -240
.m:         ld a, h
            and a
            jr nz, .s
            ld a, l
            cp 240
            ret c
.s:         add hl, de
            jr .m
; Plr_CScrewYPos: Y = start + 48 sin(...) over 16..223 of each 240 px; the sine as Y speed
cork_y:     ld a, [PL + $2C]
            ld [P_Y], a
            ld a, [PL + $2D]
            ld [P_Y + 1], a
            call cork_dx
            ld a, l
            cp $10
            ret c
            cp $E0
            ret nc
            sub $10                         ; (L - 16) x $9D >> 8
            ld e, $9D
            call mul8
            ld a, h
            ld hl, $100
            ld b, a
            ld a, l
            ld [sn_f], a
            ld a, h
            ld [sn_f + 1], a
            ld a, b
            call sine_lk
            ld a, [sn_s]
            ld l, a
            ld [P_YSP], a
            ld a, [sn_s + 1]
            ld h, a
            ld [P_YSP + 1], a
            add hl, hl                      ; x 48 >> 8: (x 16 + x 32)
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld l, h
            ld h, 0
            jp y_addhl
; Plr_CScrewSetX: the frame of table B:HL by |X - start| mod 240 / 16 (+4B) -> plr_spr
cork_frame: push hl
            push bc
            call cork_dx
            ld a, l
            swap a
            and $0F
            ld [P_FRT], a
            pop bc
            pop hl
            call o_word2
            ld a, l
            ld [plr_spr], a
            ld a, h
            ld [plr_spr + 1], a
            ret

; ---- helpers
; carry if HL < DE (signed); A only
scmp:       ld a, h
            xor d
            bit 7, a
            jr nz, .diff
            ld a, l
            sub e
            ld a, h
            sbc d
            ret
.diff:      ld a, h
            rla
            ret
; carry if HL <= DE (signed); A only
sle:        ld a, h
            xor d
            bit 7, a
            jr nz, .diff
            ld a, e
            sub l
            ld a, d
            sbc h
            ccf
            ret
.diff:      ld a, h
            rla
            ret
neg_hl:     xor a
            sub l
            ld l, a
            ld a, 0
            sbc h
            ld h, a
            ret
abs_hl:     bit 7, h
            ret z
            jr neg_hl
neg_de:     xor a
            sub e
            ld e, a
            ld a, 0
            sbc d
            ld d, a
            ret
; HL = [DE] (word)
ldw:        ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            dec de
            ret
; [DE] = HL
stw:        ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            dec de
            ret
; [DE] += HL
addw:       ld a, [de]
            add a, l
            ld [de], a
            inc de
            ld a, [de]
            adc a, h
            ld [de], a
            dec de
            ret
; BC = +/- half width, DE = +/- half height (and with 8 more: hw8 / hh8)
hw_p:       ld a, [P_HW]
            ld c, a
            ld b, 0
            ret
hw_m:       ld a, [P_HW]
            cpl
            ld c, a
            ld b, $FF
            inc bc
            ret
hh_p:       ld a, [P_HH]
            ld e, a
            ld d, 0
            ret
hh_m:       ld a, [P_HH]
            cpl
            ld e, a
            ld d, $FF
            inc de
            ret
; the first of two scans kept (r1 = HL, E)
pk_save:    ld a, l
            ldh [r1_l], a
            ld a, h
            ldh [r1_h], a
            ld a, e
            ldh [r1_e], a
            ret
pk_take:    ldh a, [r1_l]
            ld l, a
            ldh a, [r1_h]
            ld h, a
            ldh a, [r1_e]
            ld e, a
            ret
pk_r1de:    ld a, e
            ldh [t_e], a
            ldh a, [r1_l]
            ld e, a
            ldh a, [r1_h]
            ld d, a
            ret
pk_e:       ldh a, [t_e]
            ld e, a
            ret
; max (ties: the second), min (ties: the second), max (ties: the first), min (ties: the first)
pk_max:     call pk_r1de                    ; HL < r1: r1
            call scmp
            jr c, pk_take
            jr pk_e
pk_min:     call pk_r1de                    ; HL > r1: r1
            push hl
            ld h, d
            ld l, e
            pop de                          ; (HL = r1, DE = second)
            call scmp                       ; r1 < second: r1
            jr c, pk_take
            ld h, d
            ld l, e
            jr pk_e
pk_max1:    call pk_r1de                    ; HL <= r1: r1
            call sle
            jr c, pk_take
            jr pk_e
pk_min1:    call pk_r1de                    ; HL >= r1: r1
            push hl
            ld h, d
            ld l, e
            pop de
            call sle                        ; r1 <= second: r1
            jr c, pk_take
            ld h, d
            ld l, e
            jr pk_e
; |X - prev X| + 1 -> mv_x, |Y - prev Y| + 1 -> mv_y (bytes: CalcPlrMoveSpd)
calc_mv:    ld a, [P_X]
            ld hl, P_PX
            sub [hl]
            bit 7, a                        ; (the low bytes absolute value, as the originals A)
            jr z, .x
            cpl
            inc a
.x:         inc a
            ld [mv_x], a
            ld a, [P_Y]
            ld hl, P_PY
            sub [hl]
            bit 7, a
            jr z, .y
            cpl
            inc a
.y:         inc a
            ld [mv_y], a
            ret
; X += HL and its fraction 0; Y += HL
x_addhl:    xor a                           ; (sub_39B508's walls: the fraction cleared too)
            ld [P_XS], a
x_add:      push de                         ; (the others keep it)
            ld de, P_X
            call addw
            pop de
            ret
y_addhl:    push de
            ld de, P_Y
            call addw
            pop de
            ret
set_ang_e:  ld a, e
            ld [P_ANG], a
            ret

; ---- the joypad in the NGPCs order (bit 0 up, 1 down, 2 left, 3 right, 4 A, 5 B)
pad_ngp:    ld a, [dm_on]                   ; (the demo: its recorded keys, bgc.s dm_keys)
            and a
            jr nz, .dm
            ld a, [cd_on]                   ; (none while the title card shows: the original's player takes the
            dec a                           ;   keys from Game_StartPlay's step on: 2, card.s gc_play's)
            jr z, .no
            ldh a, [pad]
            call .cv
            ld [jhold], a
            ldh a, [pad_new]
            call .cv
            ld [jpress], a
            ret
.no:        xor a
            ld [jhold], a
            ld [jpress], a
            ret
.dm:        ld hl, dm_keys
            ld a, 2
            call far_call
            ld b, a
            ld a, [cd_on]
            and a
            jr nz, .no
            ld a, [jhold]                   ; (SetJoypadMask: pressed = held now, not before)
            cpl
            and b
            ld [jpress], a
            ld a, b
            ld [jhold], a
            ret
.cv:        ld c, a
            ld b, 0
            bit 2, c
            jr z, .q1
            set 0, b
.q1:         bit 3, c
            jr z, .q2
            set 1, b
.q2:         bit 1, c
            jr z, .q3
            set 2, b
.q3:         bit 0, c
            jr z, .q4
            set 3, b
.q4:         ld a, c
            and $30
            or b
            ret

; ---- sine: A = angle, sn_f = factor -> sn_c = (cos * f) >> 8, sn_s = (sin * f) >> 8 (DoSineLookup)
sine_far:   ld a, [sn_ang]                  ; (for the objects, through far_call)
sine_lk:    ld l, a
            ld h, 0
            add hl, hl
            ld de, T_SINE
            add hl, de
            push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call smul
            ld a, l
            ld [sn_s], a
            ld a, h
            ld [sn_s + 1], a
            pop hl
            ld de, $80
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call smul
            ld a, l
            ld [sn_c], a
            ld a, h
            ld [sn_c + 1], a
            ret
; ---- arc tangent (sub_2915B7): at_x, at_y -> A (0-255)
atan:       xor a
            ldh [t_fx], a
            ldh [t_fy], a
            ld a, 1
            ldh [t_sw], a
            ld a, [at_x]
            ld l, a
            ld a, [at_x + 1]
            ld h, a
            bit 7, h
            jr z, .x
            call neg_hl
            ld a, 1
            ldh [t_fx], a
.x:         ld a, [at_y]
            ld e, a
            ld a, [at_y + 1]
            ld d, a
            bit 7, d
            jr z, .y
            call neg_de
            ld a, 1
            ldh [t_fy], a
.y:         ld a, e                         ; x > y (unsigned): swap
            sub l
            ld a, d
            sbc h
            jr nc, .ns
            push hl
            ld h, d
            ld l, e
            pop de
            xor a
            ldh [t_sw], a
.ns:        ld a, d                         ; y = 0: 0
            or e
            ret z
            ld a, l                         ; x = y: 256
            cp e
            jr nz, .dv
            ld a, h
            cp d
            jr nz, .dv
            ld bc, 256
            jr .lu
.dv:        ld c, 0                         ; q = x * 256 / y (x < y): 8 steps
            ld b, 8
.dl:        add hl, hl
            jr c, .sub
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .no
.sub:       ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            scf
            rl c
            jr .nx
.no:        sla c
.nx:        dec b
            jr nz, .dl
            ld b, 0
.lu:        ld hl, T_ATAN
            add hl, bc
            ld b, [hl]
            ldh a, [t_sw]                   ; |x| <= |y|: $40 - A
            and a
            jr z, .a1
            ld a, $40
            sub b
            ld b, a
.a1:        ldh a, [t_fx]
            and a
            jr z, .a2
            ld a, $80
            sub b
            ld b, a
.a2:        ldh a, [t_fy]
            and a
            ld a, b
            ret z
            cpl
            inc a
            ret

; ---- animation: set a script (SetAniScriptObj), run it (DoAnimScript)
set_ani:    ld a, l
            ld [P_ANI], a
            ld a, h
            ld [P_ANI + 1], a
            xor a
            ld [P_ANT], a
            ld [P_ANT + 1], a
            ret
ani_off:    ld a, $FF
            ld [P_ANI], a
            ld [P_ANI + 1], a
            ret
; carry when the script ended
ani_run:    xor a
            ldh [t_drew], a
            ld hl, P_ANT + 1
            inc [hl]
            ld a, [P_ANI]
            ld l, a
            ld a, [P_ANI + 1]
            ld h, a
.nx:        ld a, [hl]
            and a
            jr z, .end
            dec a
            jr z, .spr
            dec a
            jr z, .wait
            dec a
            jr z, .wb
            dec a
            jr z, .ww
            dec a
            jr z, .jmp
            inc hl                          ; 6: PL + o op value -> jump
            ld a, [hl+]
            ld e, a
            ld d, high(PL)
            ld a, [de]
            ld e, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld d, a
            ld a, c
            push hl
            call cmp_op
            pop hl
            jr c, .jmp1
            inc hl
            inc hl
            jr .nx
.jmp:       inc hl                          ; 5: jump
.jmp1:      ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, T_SCRIPT
            add hl, de
            call .store
            jr .nx
.end:       scf
            ret
.spr:       inc hl
            ldh a, [t_drew]
            and a
            jr nz, .sk
            ld a, [hl+]
            ld [plr_spr], a
            ld a, [P_SF]
            and $C0
            xor [hl]
            ld [plr_spr + 1], a
            inc hl
            jr .nx
.sk:        inc hl
            inc hl
            jr .nx
.wb:        inc hl                          ; byte to PL + o
            ld a, [hl+]
            ld e, a
            ld d, high(PL)
            ld a, [hl+]
            ld [de], a
            call .store
            jr .nx
.ww:        inc hl
            ld a, [hl+]
            ld e, a
            ld d, high(PL)
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            call .store
            jr .nx
.wait:      ld a, 1
            ldh [t_drew], a
            inc hl
            ld a, [hl]
            and a
            ret z                           ; (0: for ever; carry clear)
            ld b, a
            ld a, [P_ANT + 1]
            cp b
            jr c, .ny                       ; not yet
            sub b
            ld [P_ANT + 1], a
            inc hl
            call .store
            ld a, [P_ANT + 1]
            and a
            jr nz, .nx                      ; (more frames than the wait: on)
            ld a, [hl]
            and a
            ret nz
            scf
            ret
.ny:        and a
            ret
.store:     ld a, l
            ld [P_ANI], a
            ld a, h
            ld [P_ANI + 1], a
            ret

; the angled frames (sub_399C04) -> plr_spr
ani_angled: ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call abs_hl
            ld b, 1
            ld a, [P_FL]
            bit 2, a
            jr z, .r
            inc b
.r:         ld a, h                         ; >= $300: x 2; >= $800: x 2 again
            cp 3
            jr c, .t
            sla b
            cp 8
            jr c, .t
            sla b
.t:         ld a, [P_FRT]
            sub b
            jr z, .adv
            bit 7, a
            jr z, .keep
.adv:       ld a, 4
            ld [P_FRT], a
            ld a, [P_FRM]
            inc a
            and 7
            ld [P_FRM], a
            jr .tb
.keep:      ld [P_FRT], a
.tb:        ld c, 0                         ; table: 0 rolling, 2 walking, 4 running; + 1 left
            ld a, [P_FL]
            bit 2, a
            jr nz, .lf
            ld c, 2
            ld a, h
            cp 8
            jr c, .lf
            ld c, 4
.lf:        ld a, [P_SF]
            bit 7, a
            jr z, .ad
            inc c
.ad:        ld a, [P_ANG]                   ; row (angle + 8) >> 4, 16 bytes a row
            add a, 8
            and $F0
            ld l, a
            ld a, [P_FRM]
            add a, a
            add a, l
            ld l, a
            ld a, c
            add a, high(T_ANGLED)
            ld h, a
            ld a, [hl+]
            ld [plr_spr], a
            ld a, [hl]
            ld [plr_spr + 1], a
            ret

; SetupObjAni: the script, or the angled frames; then the camera
setup_ani:  ld a, [P_ANI + 1]
            cp $FF
            jr nz, .scr
            ld a, [P_ANI]
            cp $FF
            jr nz, .scr
            call ani_angled
            call cam_follow
            jr plr_tail
.scr:       call ani_run
            jr nc, .c
            call ani_off
.c:         call cam_follow
; the step's end (DoPlrMainAction's tail): CheckInvinc (+3E down; at 0 invincibility ends), the
; hurt timer +48 down
plr_tail:   call sup_step                   ; (Super Sonic: palettes, rings, the attack box)
            ld hl, P_FL                     ; (a rebound not taken up in this step: gone)
            res 3, [hl]
            ld hl, bgm_cnt                  ; CheckBGMRestart
            ld a, [hl]
            and a
            jr z, .i
            dec [hl]
            call z, restore_bgm
.i:         ld hl, P_INV
            ld a, [hl+]
            or [hl]
            jr z, .h
            dec hl
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl-], a
            or [hl]
            jr nz, .ib
            ld a, [SUP_ON]                  ; (Super Sonic stays invincible)
            and a
            jr nz, .h
            ld hl, P_FL                     ; (ran out: invincibility off, its attack box too
            bit 6, [hl]                     ;   unless rolling)
            jr z, .h
            res 6, [hl]
            call restore_bgm
            ld a, [P_BOX]
            cp 1
            jr z, .h
            cp 2
            jr z, .h
            ld hl, P_ATK
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            jr .h
.ib:        ld hl, P_FL                     ; (while it lasts, invincible: the invincibility attack box
            bit 6, [hl]                     ;   when there is none, HbAtk_39C206)
            call nz, inv_box
.h:         ld a, [P_SHOES]                 ; SpeedUpTimeout: a step every 16 frames (GlobalTimer)
            and a
            jr z, .u
            ld a, [g_timer]
            and $0F
            jr nz, .u
            ld hl, P_SHOES
            dec [hl]
            jr nz, .u
            ld hl, 2                        ; (tempo 100 %)
            call snd_play
.u:         ld hl, bg_death                 ; CheckBGDeath (tails.s)
            ld a, OBJ2B
            call far_call
            ld a, [wtr_lvl]                 ; CheckWater (ar.s), not on a path (Plr_PathMoving)
            and a
            call nz, w_tail
            ld hl, P_HURT
            ld a, [hl]
            and a
            jr z, .bk
            dec [hl]
.bk:        dec hl                          ; (sub_39C3FD) P_BLK: counted down, its bit 0 into the sprite flags' bit 1:
            ld a, [hl]                      ;   not shown (spr.s spr_build)
            and a
            jr z, .b0
            dec a
            ld [hl], a
.b0:        ld hl, P_SF
            res 1, [hl]
            rrca
            ret nc
            set 1, [hl]
            ret

w_tail:     ld a, [P_STATE]
            cp low(p_pathr)
            jr nz, .c
            ld a, [P_STATE + 1]
            cp high(p_pathr)
            ret z
.c:         ld hl, wtr_chk
            ld a, OBJ3B
            jp far_call
; DoPlrPal_Normal (wtr_pal), DoPlrPal_SpDsh (plr_pal with A 1): Sonic's palettes, under the water its own (the
; sets of bank 2's SUP_PALS); Super Sonic keeps his (BC kept)
wtr_pal:    xor a
plr_pal:    push bc
            ld c, a
            ld a, [SUP_ON]
            and a
            jr nz, .x
            call in_wtr
            sbc a, a
            ld b, a
            ld a, c
            and a
            jr z, .n
            ld a, 6                         ; the spin dash's: 6, 7
            sub b
            jr .s
.n:         ld a, b                         ; 0, 5
            and 5
.s:         call sup_pal
.x:         pop bc
            ret
; GetAirBubble (the state ar.s sets as a bubble is breathed), Plr_BubbleWait: until the script's end, then off the ground, still
plr_bub:    call hb_unroll
            ld hl, $9F
            call snd_play
            ld hl, ANI_BUBBLE
            call set_ani
            ld hl, .run
            call set_state
.run:       call setup_ani                  ; (its carry is not the script's: the script gone, ani_off)
            ld a, [P_ANI + 1]
            inc a
            ret nz
            ld hl, P_XSP
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld hl, p_leave
            jp set_state

; ---- hit boxes
hb_unroll:  ld a, [P_BOX]
            and a
            ret z
            call wtr_pal
hb_set0:    xor a
            ld [P_BOX], a
            ld [sup_jf], a
            ld hl, HB_STAND                 ; (body HbBdy_39939E, no attack box)
            ld de, 0
            call hb_store
            ld a, 7
            ld [P_HW], a
            ld a, 13
            ld [P_HH], a
            ld hl, 3
            call y_addhl
            ld hl, P_FL
            res 2, [hl]
            ret
hb_roll:    ld b, 1
            jr hb_small
hb_spdash:  ld b, 2
            jr hb_small
hb_crouch:  ld b, 3
hb_small:   xor a
            ld [sup_jf], a
            ld a, [P_BOX]
            cp b
            ret z
            ld a, b
            ld [P_BOX], a
            sub 2                           ; (DoPlrPal_SpDsh for the spin dash, else DoPlrPal_Normal)
            sub 1
            sbc a, a
            call plr_pal
            ld a, b
            ld hl, HB_ROLL                  ; rolling: body = attack HbBdy_3993A4; spindash
            ld de, HB_ROLL                  ;   HbBdy_3993AA / HbAtk_3993B0; crouching HbBdy_3993B6
            dec a
            jr z, .s
            ld hl, HB_SPDASH
            ld de, HB_SPATK
            dec a
            jr z, .s
            ld hl, HB_CROUCH
            ld de, 0
.s:         call hb_store
            ld hl, P_FL
            set 2, [hl]
            ld a, 7
            ld [P_HW], a
            ld a, [P_HH]
            cp 10
            ret z
            ld a, 10
            ld [P_HH], a
            ld hl, -3
            jp y_addhl

; P_BODY = $39:HL, P_ATK = $39:DE (DE 0: none)
hb_store:   ld a, l
            ld [P_BODY], a
            ld a, h
            ld [P_BODY + 1], a
            ld a, $39
            ld [P_BODY + 2], a
            ld a, e
            ld [P_ATK], a
            ld a, d
            ld [P_ATK + 1], a
            or e
            jr z, .z
            ld a, $39
.z:         ld [P_ATK + 2], a
            ret

; ---- Plr_Hurt: thrown back (2 against the facing, 6 up), no control until the ground (+48 60)
p_hurt:     ld hl, ANI_HURT
            call set_ani
            ld a, 5
            ld [P_MOVE], a
            ld hl, -$200
            ld a, [P_SF]
            bit 7, a
            jr z, .s
            ld hl, $200
.s:         ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            xor a
            ld [P_YSP], a
            call in_wtr
            ld a, 6
            jr nc, .nw
            ld a, 3
.nw:        ld [P_YSP + 1], a
            call hb_unroll
            ld a, 60
            ld [P_HURT], a
            jp p_leave

; ---- Plr_DefaultAni
def_ani:    xor a
            ld [P_MOVE], a
            ld [P_FRM], a
            ld [P_FRT], a
            call ani_off
            ld hl, P_FL
            res 1, [hl]
            res 4, [hl]
            ret

; ---- the states
; ---- Cosmic Casino's holds (Plr_ChrgSpGrab, Plr_FlipperGrab, Plr_CCPtsGrab; objcc.s sets them): curled up and
; still (ground speed $200 for the angled frames); in the flipper's its speeds still move it (Plr_FlipperHeld)
p_chgrab:   call cc_grab
            ld hl, p_chheld
            call set_state
p_chheld:   jp setup_ani
p_ptgrab:   call cc_grab
            ld hl, p_ptheld
            call set_state
p_ptheld:   jp setup_ani
p_flgrab:   call cc_grab
            ld hl, p_flheld
            call set_state
p_flheld:   call add_speed
            jp setup_ani
cc_grab:    ld a, $FF
            ld [P_ANI], a
            ld [P_ANI + 1], a
            xor a
            ld [P_GSP], a
            ld a, 2
            ld [P_GSP + 1], a
            call hb_roll
            xor a
            ld hl, P_XSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ret
p_far:      ld hl, ps_run                   ; (Aerobase's states: ar.s)
            ld a, OBJ3B
            jp far_call
p_card:     ret                             ; (the title card: the player not run yet, card.s)
p_stop:     xor a
            ld hl, P_GSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld hl, P_FL
            res 1, [hl]
            call hb_unroll
            ld hl, ANI_WAITING
            ld de, p_stop_l
            call ani_state
p_stop_l:   ld a, [jhold]
            and $0C
            jr z, .a
            ld hl, p_walk
            call set_state
.a:         call stand_full
            call balance
            call ground_chk
            call setup_ani
            ld a, [jhold]
            bit 1, a
            jr z, .u
            ld a, [P_MOVE]
            cp 2
            jr z, .u
            cp 3
            jr z, .u
            ld hl, p_lookdn
            call set_state
.u:         ld a, [jhold]
            bit 0, a
            jr z, .j
            ld a, [P_MOVE]
            cp 2
            jr z, .j
            cp 3
            jr z, .j
            ld hl, p_lookup
            call set_state
.j:         jp check_jump

; sub_3999E2: no ground under the player: leave it
ground_chk: call no_ground
            ret nc
            call ani_off
            ld hl, p_leave
            jp set_state

; the look up / down camera shift after 30 frames (sub_399A85 + sub_39C34D): A = +6 / -6
look_cam:   ld b, a
            ld a, [P_3C]
            cp $1E
            jr z, .go
            inc a
            ld [P_3C], a
            cp $1E
            ret nz
.go:        ld a, [ow_y]                    ; (one way: no looking up, Plr_MoveScrPosY)
            and a
            jr z, .g2
            bit 7, b
            ret nz
.g2:        ld a, [scr_y]
            add a, b
            cp 8
            jr c, .lo
            cp $89
            jr c, .s
            ld a, $88
            jr .s
.lo:        ld a, 8
.s:         ld [scr_y], a
            ret

p_lookup:   ld hl, ANI_LOOKUP
            call set_ani
            xor a
            ld [P_3C], a
            ld hl, p_lookup_l
            call set_state
p_lookup_l: ld a, 6
            call look_cam
            call stand_full
            call ground_chk
            call setup_ani
            ld a, [jhold]
            and $0C
            jr z, .a
            ld hl, p_walk
            call set_state
.a:         ld a, [jhold]
            bit 0, a
            jr nz, .j
            ld hl, p_stop
            call set_state
.j:         jp check_jump

p_lookdn:   call hb_crouch
            ld hl, ANI_LOOKDN
            call set_ani
            xor a
            ld [P_3C], a
            ld hl, p_lookdn_l
            call set_state
p_lookdn_l: ld a, -6
            call look_cam
            call stand_full
            call ground_chk
            call setup_ani
            ld a, [jhold]
            and $0C
            jr z, .a
            ld hl, p_walk
            call set_state
.a:         ld a, [jhold]
            bit 1, a
            jr nz, .s
            ld hl, p_stop
            call set_state
.s:         ld a, [jpress]
            and $30
            ret z
            ld hl, p_spdash
            jp set_state

p_spdash:   ld hl, $A3                      ; (Spindash Revving)
            call snd_play
            ld hl, ANI_SPINDASH
            call set_ani
            xor a
            ld [P_3C], a
            ld [P_3C + 1], a
            call hb_spdash
            ld hl, p_spdash_l
            call set_state
p_spdash_l: ld a, [P_3C]                    ; Plr_SpdshCharge: the charge decays by 1/32 a frame
            ld l, a
            ld a, [P_3C + 1]
            ld h, a
            or l
            jr z, .c
            ld d, h
            ld e, l
            srl d
            rr e
            srl d
            rr e
            srl d
            rr e
            srl d
            rr e
            srl d
            rr e
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            jr nc, .st
            ld hl, 0
.st:        ld a, l
            ld [P_3C], a
            ld a, h
            ld [P_3C + 1], a
.c:         ld a, [jpress]                  ; A / B: + $200, at most $800
            and $30
            jr z, .r
            ld a, [P_3C]
            ld l, a
            ld a, [P_3C + 1]
            add a, 2
            ld h, a
            ld de, $800
            ld a, e
            sub l
            ld a, d
            sbc h
            jr nc, .sn
            ld h, d
            ld l, e
            jr .s2
.sn:        push hl
            ld hl, $A3                      ; (Spindash Revving: not at the most)
            call snd_play
            pop hl
.s2:        ld a, l
            ld [P_3C], a
            ld a, h
            ld [P_3C + 1], a
.r:         call stand_full
            call ground_chk
            call setup_ani
            ld a, [jhold]
            bit 1, a
            ret nz
            ld hl, $A2                      ; (Spindash Release)
            call snd_play
            ld a, [P_3C + 1]                ; release: the speed from SpindashSpeed[high byte]
            add a, a
            ld l, a
            ld h, 0
            ld de, T_SPDASH
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call in_wtr                     ; (in the water: s / 2 + s / 4)
            jr nc, .nw
            srl h
            rr l
            ld d, h
            ld e, l
            srl d
            rr e
            add hl, de
.nw:        ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ld hl, p_roll
            jp set_state

; Plr_CheckJump
check_jump: ld a, [jpress]
            and $30
            ret z
            ld hl, p_jump
            jp set_state

p_walk:     call hb_unroll
            call def_ani
            ld hl, p_walk_l
            call set_state
p_walk_l:   ld hl, $30
            call slope
            ld hl, $800                     ; top speed, acceleration (speed shoes: $F00, $40)
            ld de, $20
            ld a, [P_SHOES]
            and a
            jr z, .s
            ld hl, $F00
            ld de, $40
.s:         ld bc, -$120
            call sup_acc                    ; (Super Sonic's)
            call accel
            call check_roll
            call calc_xy
            call walk_coll
            call ride_chk
            call check_stop
            jr nc, .g
            ld hl, p_stop
            call set_state
.g:         call check_nogr
            call check_push
            call check_jump
            jp setup_ani

p_roll:     call hb_roll
            call def_ani
            ld hl, p_roll_l
            call set_state
p_roll_l:   ld hl, $90
            call slope
            ld hl, $F00
            ld de, $10
            ld bc, -$10
            call accel
            call calc_xy
            call walk_coll
            call ride_chk
            ld a, [P_FL]
            bit 4, a
            jr z, .s
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
.s:         call check_stop
            jr nc, .g
            ld hl, p_stop
            call set_state
.g:         call check_nogr
            call check_jump
            jp setup_ani

; IsPlayerInWater: carry when the player's Y + 8 is not above the water's level (wtr_lvl, 0: none; all but A, flags kept)
in_wtr:     ld a, [wtr_lvl]                 ; (no level's low byte is 0)
            and a
            ret z
            push hl
            push bc
            ld hl, P_Y
            ld a, [hl+]
            add a, 7
            ld c, a
            ld a, [hl]
            adc a, 0
            ld b, a
            ld hl, wtr_lvl
            ld a, c
            sub [hl]
            inc hl
            ld a, b
            sbc a, [hl]
            pop bc
            pop hl
            ret

; Plr_CheckStop: carry when slow enough to stand
check_stop: ld a, [P_FL]
            bit 2, a
            jr nz, .t
            ld a, [jhold]
            and $0C
            jr nz, .no
.t:         ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call abs_hl
            ld a, h
            and a
            jr nz, .no
            scf
            ret
.no:        and a
            ret

; Plr_CheckRoll
check_roll: ld a, [P_FL]
            bit 2, a
            ret nz
            ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            ld de, $80
            call scmp
            ret c
            ld a, [jhold]
            and $0C
            ret nz
            ld a, [jhold]
            bit 1, a
            ret z
            ld a, [P_ANG]
            add a, $40
            cp $81
            ret nc
            call hb_roll
            ld hl, p_roll
            jp set_state

; Plr_CheckPush
check_push: ld hl, P_FL
            bit 4, [hl]
            jr z, .n
            res 4, [hl]
            call hb_unroll
            xor a
            ld [P_GSP], a
            inc a
            ld [P_GSP + 1], a
            ld a, [P_MOVE]
            cp 4
            ret z
            ld hl, ANI_PUSH
            jp set_ani
.n:         ld a, [P_MOVE]
            cp 4
            ret nz
            call ani_off
            xor a
            ld [P_MOVE], a
            ret

; Plr_CheckNoGrnd
check_nogr: call no_ground
            jr nc, .w
            ld hl, p_leave
            call set_state
.w:         ld a, [P_ANG]                   ; on a wall / ceiling below speed 1: fall (sub_39ABAC)
            sub $40
            cp $81
            ret nc
            ld a, [P_GSP]
            ld l, a
            ld a, [P_GSP + 1]
            ld h, a
            call abs_hl
            ld a, h
            and a
            ret nz
            ld hl, p_leave
            jp set_state

; sub_399C88 / sub_399CB1: gravity along the slope, factor HL ($30 walking, $90 rolling)
slope:      ld a, [P_ANG]
            add a, $40
            cp $81
            ret nc
            ld a, l
            ld [sn_f], a
            ld a, h
            ld [sn_f + 1], a
            ld a, [P_SF]
            ld b, a
            ld a, [P_ANG]
            bit 7, b
            jr z, .f
            add a, $80
.f:         ld l, a                         ; BC = sin(A) (the tables value)
            ld h, 0
            add hl, hl
            ld de, T_SINE
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld h, d                         ; >= $B5: + half
            ld l, e
            push de
            ld de, $B5
            call scmp
            pop de
            jr c, .m
            ld h, d
            ld l, e
            sra h
            rr l
            add hl, de
            ld d, h
            ld e, l
.m:         call smul                       ; (BC * factor) >> 8
            call in_wtr
            jr nc, .nw
            sra h
            rr l
.nw:
            ld a, [P_FL]
            bit 2, a
            jr z, .sub
            ld a, [P_GSP + 1]               ; rolling: the push down the slope a quarter when it
            bit 7, a                        ;   works against the speed
            jr nz, .neg
            bit 7, h
            jr nz, .sub
            jr .q
.neg:       bit 7, h
            jr z, .sub
.q:         sra h
            rr l
            sra h
            rr l
.sub:       ld a, [P_GSP]
            sub l
            ld l, a
            ld a, [P_GSP + 1]
            sbc h
            ld h, a
            ; clamp to +/- $F00
            ld de, $F00
            call sle
            jr c, .c2
            ld hl, $F00
.c2:        ld de, -$F00
            call scmp
            jr nc, .c3
            ld hl, -$F00
.c3:        ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ret

; sub_399443: HL = top speed, DE = acceleration, BC = deceleration (negative)
accel:      call in_wtr                     ; (in the water: all three halved)
            jr nc, .nw
            sra h
            rr l
            sra d
            rr e
            sra b
            rr c
.nw:        ld a, l
            ld [ac_top], a
            ld a, h
            ld [ac_top + 1], a
            ld a, e
            ld [ac_acc], a
            ld a, d
            ld [ac_acc + 1], a
            ld a, c
            ld [ac_dec], a
            ld a, b
            ld [ac_dec + 1], a
            ld a, [jhold]
            ld e, a
            ld a, [P_FL]
            bit 2, a
            jr z, .k
            ld a, [P_SF]                    ; rolling: no push in the facing direction
            bit 7, a
            jr nz, .rl
            res 3, e
            jr .k
.rl:        res 2, e
.k:         ld a, [P_HURT]
            and a
            jp nz, ac_fric
            bit 2, e
            jr nz, ac_left
            bit 3, e
            jp nz, ac_right
            jp ac_fric
ac_gsp:     ld a, [P_GSP]
            ld c, a
            ld a, [P_GSP + 1]
            ld b, a
            ret
ac_left:    call ac_gsp                     ; BC = speed
            ld hl, ac_acc
            ld a, [P_SF]
            bit 7, a
            jr nz, .fl
            ld hl, ac_dec                   ; facing right
            ld a, b
            bit 7, a
            jr nz, .turn
            or c
            jr z, .turn
            call skid_chk
            jr ac_l518
.turn:      ld a, [P_SF]
            set 7, a
            ld [P_SF], a
            call neg_bc
            ld hl, ac_acc
            jr ac_l518
.fl:        bit 7, b                        ; facing left
            jr z, ac_l518
            push hl
            call skid_chk
            pop hl
            jr nc, ac_l518
            call neg_bc
            ld hl, ac_dec
            ld a, [P_SF]
            res 7, a
            ld [P_SF], a
ac_l518:    ld a, 1                         ; (decelerating turns to the left)
            ldh [t_lr], a
            jr ac_add
ac_right:   call ac_gsp
            ld hl, ac_acc
            ld a, [P_SF]
            bit 7, a
            jr z, .fr
            ld hl, ac_dec                   ; facing left
            ld a, b
            bit 7, a
            jr nz, .turn
            or c
            jr z, .turn
            call skid_chk
            jr ac_l583
.turn:      ld a, [P_SF]
            res 7, a
            ld [P_SF], a
            call neg_bc
            ld hl, ac_acc
            jr ac_l583
.fr:        bit 7, b
            jr z, ac_l583
            push hl
            call skid_chk
            pop hl
            jr nc, ac_l583
            call neg_bc
            ld hl, ac_dec
            ld a, [P_SF]
            set 7, a
            ld [P_SF], a
ac_l583:    xor a
            ldh [t_lr], a
; BC = speed + [HL] (the step); above the top speed: no gain (kept if it was above already)
ac_add:     ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, c
            add a, e
            ld l, a
            ld a, b
            adc a, d
            ld h, a                         ; HL = new speed, DE = step
            bit 7, d
            jr nz, .st
            push de
            ld a, [ac_top]
            ld e, a
            ld a, [ac_top + 1]
            ld d, a
            call sle                        ; new <= top: fine
            pop de
            jr c, .st
            ld a, l                         ; back to the old speed; below top: top
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            push de
            ld a, [ac_top]
            ld e, a
            ld a, [ac_top + 1]
            ld d, a
            call scmp
            jr nc, .ok
            ld h, d
            ld l, e
.ok:        pop de
.st:        ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            bit 7, d                        ; decelerating through 0: turn round
            jr z, .an
            bit 7, h
            jr nz, .tn
            ld a, h
            or l
            ret nz
.tn:        call neg_hl
            ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ld a, [P_SF]
            res 7, a
            ld b, a
            ldh a, [t_lr]
            rrca
            or b
            ld [P_SF], a
.an:        ld a, [P_MOVE]
            cp 6
            ret nz
            jp ani_off
neg_bc:     xor a
            sub c
            ld c, a
            ld a, 0
            sbc b
            ld b, a
            ret
; sub_3994A2: skidding (BC = speed) when fast on flat ground: carry
skid_chk:   ld a, [P_FL]
            bit 2, a
            jr nz, .no
            push hl
            ld h, b
            ld l, c
            ld de, $400
            call scmp
            jr nc, .y                       ; >= $400
            ld de, -$300 + 1
            call scmp
            jr c, .y                        ; <= -$300
            pop hl
.no:        and a
            ret
.y:         pop hl
            ld a, [P_ANG]
            add a, $20
            cp $41
            jr nc, .no
            push bc
            push hl
            ld hl, skd_new                  ; (the dust: knux.s)
            ld a, OBJ2B
            call far_call
            ld hl, $A1                      ; (Skidding)
            call snd_play
            ld hl, ANI_SKID
            call set_ani
            call hb_unroll
            pop hl
            pop bc
            scf
            ret
; friction (no direction): the acceleration against the speed, stopping at 0; at most +/- $F00
ac_fric:    call ac_gsp
            ld a, [ac_acc]
            ld e, a
            ld a, [ac_acc + 1]
            ld d, a
            bit 7, b
            jr nz, .p
            call neg_de
.p:         ld a, c
            add a, e
            ld l, a
            ld a, b
            adc a, d
            ld h, a
            xor b
            bit 7, a
            jr z, .cl
            ld hl, 0
.cl:        ld de, $F00
            call sle
            jr c, .c2
            ld hl, $F00
.c2:        ld de, -$F00
            call scmp
            jr nc, .c3
            ld hl, -$F00
.c3:        ld a, l
            ld [P_GSP], a
            ld a, h
            ld [P_GSP + 1], a
            ret

; Plr_CalcXYSpeed: the X / Y speeds from the ground speed along the angle; moved
calc_xy:    ld a, [P_GSP]
            ld [sn_f], a
            ld a, [P_GSP + 1]
            ld [sn_f + 1], a
            ld a, [P_SF]
            ld b, a
            ld a, [P_ANG]
            bit 7, b
            jr z, .f
            add a, $80
.f:         call sine_lk
            ld a, [sn_c]
            ld [P_XSP], a
            ld a, [sn_c + 1]
            ld [P_XSP + 1], a
            ld a, [sn_s]
            ld [P_YSP], a
            ld a, [sn_s + 1]
            ld [P_YSP + 1], a
            ld a, [P_FL]
            bit 7, a
            call z, add_speed
            jp ride_move
; Obj_AddSpeedXY: Y += Y speed, X += X speed (8.8)
add_speed:  ld a, [P_YSP + 1]
            ld c, a
            rla                             ; (the sign first: rla would lose the fraction's carry)
            sbc a, a
            ld b, a
            ld a, [P_YSP]
            ld hl, P_YS
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
add_spx:    ld a, [P_XSP + 1]                ; (Obj_AddSpeedX)
            ld c, a
            rla                             ; (the sign first: rla would lose the fraction's carry)
            sbc a, a
            ld b, a
            ld a, [P_XSP]
            ld hl, P_XS
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ret

; ---- ground movement collision (sub_39B508)
walk_coll:  call calc_mv
            ld a, [P_ANG]
            ldh [t_a], a
            ld e, a
            ld a, [P_SF]
            bit 7, a
            jr z, .q1
            ld a, e
            add a, $80
            ld e, a
.q1:         ld a, [P_GSP + 1]
            bit 7, a
            jr z, .q2
            ld a, e
            add a, $80
            ld e, a
.q2:         ld a, e
            add a, $20
            and $C0
            ldh [t_q], a
            jp z, wc_l69d
            cp $40
            jp z, wc_l59a
            cp $80
            jp z, wc_l76b
            ; $C0: on a wall, moving up it (left side)
            call hh_p
            ldh a, [t_a]
            add a, $40
            cp $81
            call c, neg_de
            jr wc_side
wc_l59a:    call hh_p
            ldh a, [t_a]
            sub $40
            cp $81
            call nc, neg_de
wc_side:    ld a, e                         ; w88 = DE
            ldh [w88], a
            ld a, d
            ldh [w88 + 1], a
            call hw_m                       ; Chk2 at X - w8A, then Chk1 at X + w8A
            call cpos
            call chk2_10
            ld a, h
            or l
            jr nz, .hit
            call hw_p
            call w88_de
            call cpos
            call chk1_10
            ld a, h
            or l
            jr z, .y
.hit:       call x_addhl
            jp set_ang_e
.y:         ldh a, [t_q]                    ; ($C0: sub_39B99A; $40: two Chk3 at X -/+ w8A)
            cp $40
            jr z, .y40
            call w88_de                     ; $C0: sub_39B99A
            call chk4_pair
            ld a, h
            or l
            ret z
            call y_addhl
            jp set_ang_e
.y40:       call hw_m
            call w88_de
            call cpos
            call chk3_10
            call pk_save
            call hw_p
            call w88_de
            call cpos
            call chk3_10
            call pk_min
            ld a, h
            or l
            ret z
            push de
            call y_addhl
            pop de
            ld a, e
            cp $80
            jp nz, set_ang_e
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            ret
w88_de:     ldh a, [w88]
            ld e, a
            ldh a, [w88 + 1]
            ld d, a
            ret
; sub_39B99A: Chk4_10 at (X + w8A, Y + DE) and (X - w8A, Y + DE): the larger
chk4_pair:  push de
            call hw_p
            call cpos
            call chk4_10
            call pk_save
            pop de
            call hw_m
            call cpos
            call chk4_10
            jp pk_max

; floor / ceiling then the wall ahead, moving right ($00) or left ($80) on the ground
wc_l69d:    call hw_p                       ; w86 = w8A, negative when the angle > $80
            ldh a, [t_a]
            cp $81
            jr c, .s
            call neg_bc
.s:         xor a
            jr wc_flr
wc_l76b:    call hw_p                       ; w86 = -w8A at angle 0 or >= $80
            ldh a, [t_a]
            and a
            jr z, .n
            bit 7, a
            jr z, .s
.n:         call neg_bc
.s:         ld a, 1
wc_flr:     ldh [t_dir], a
            ld a, c
            ldh [w86], a
            ld a, b
            ldh [w86 + 1], a
            ld a, 9
            ldh [t_len], a
            call sub_b62b                   ; r1: up (floor)
            ld a, l
            ldh [f1_l], a
            ld a, h
            ldh [f1_h], a
            ld a, e
            ldh [f1_e], a
            ld a, 9
            ldh [t_len], a
            call sub_b664                   ; r2: down (ceiling)
            ld a, h                         ; exactly one found: follow it if its angle is near
            or l
            ld b, a
            ldh a, [f1_l]
            ld c, a
            ldh a, [f1_h]
            or c
            jr z, .z1
            ld a, 1
.z1:        ld c, a
            ld a, b
            and a
            jr z, .z2
            ld a, 1
.z2:        xor c
            jr z, wc_wall
            ld a, h
            or l
            jr nz, .e
            ldh a, [f1_l]
            ld l, a
            ldh a, [f1_h]
            ld h, a
            ldh a, [f1_e]
            ld e, a
.e:         ld a, e
            and a
            jr z, wc_wall
            ld a, [P_ANG]
            ld b, a
            ld a, e
            sub b
            bit 7, a
            jr z, .p
            cpl
            inc a
.p:         cp $40
            jr nc, wc_wall
            push de
            call y_addhl
            pop de
            jp set_ang_e
wc_wall:    ldh a, [w86]                    ; the wall at X + w86, Y -/+ w8C (mv_x pixels)
            ld c, a
            ldh a, [w86 + 1]
            ld b, a
            push bc
            call hh_m
            call cpos
            ld a, [mv_x]
            ldh [c_n], a
            ldh a, [t_dir]
            and a
            jr nz, .r1
            call chk1
            jr .s1
.r1:        call chk2
.s1:        call pk_save
            pop bc
            call hh_p
            call cpos
            ld a, [mv_x]
            ldh [c_n], a
            ldh a, [t_dir]
            and a
            jr nz, .r2
            call chk1
            call pk_min
            ld d, $40
            jr .ap
.r2:        call chk2
            call pk_max
            ld d, $C0
.ap:        ld a, h
            or l
            jp z, wc_pb
            push de
            call x_addhl
            pop de
            ld a, e
            cp d
            jp nz, set_ang_e
            ld hl, P_FL
            set 4, [hl]
            ret

; sub_39B62B: Chk4 (t_len) at (X + w8A, Y - w8C) and (X - w8A, Y - w8C): the larger
sub_b62b:   call hw_p
            call hh_m
            call cpos
            ldh a, [t_len]
            ldh [c_n], a
            call chk4
            call pk_save
            call hw_m
            call hh_m
            call cpos
            ldh a, [t_len]
            ldh [c_n], a
            call chk4
            jp pk_max
; sub_39B664: Chk3 (t_len) at (X + w8A, Y + w8C) and (X - w8A, Y + w8C): the smaller
sub_b664:   call hw_p
            call hh_p
            call cpos
            ldh a, [t_len]
            ldh [c_n], a
            call chk3
            call pk_save
            call hw_m
            call hh_p
            call cpos
            ldh a, [t_len]
            ldh [c_n], a
            call chk3
            jp pk_min

; ---- sub_39B83E: the ground under the player (by angle); carry: none (leave the ground)
no_ground:  ld a, [P_ANG]
            add a, $20
            cp $41
            jp c, ng_floor
            cp $81
            jr c, ng_right
            cp $C1
            jr c, ng_ceil
            call hw_m                       ; left wall: Chk2_10 at X - w8A - 8
            ld a, c
            sub 8
            ld c, a
            jr nc, .b
            dec b
.b:         push bc
            call hh_p
            call cpos
            call chk2_10
            call pk_save
            pop bc
            call hh_m
            call cpos
            call chk2_10
            call pk_max
            ld a, h
            or l
            jr z, ng_none
            ld bc, -8
            add hl, bc
            push de
            call x_add  
            pop de
            call set_ang_e
            and a
            ret
ng_none:    scf
            ret
ng_right:   call hw_p
            ld a, c
            add a, 8
            ld c, a
            push bc
            call hh_p
            call cpos
            call chk1_10
            call pk_save
            pop bc
            call hh_m
            call cpos
            call chk1_10
            call pk_min
            ld a, h
            or l
            jr z, ng_none
            ld bc, 8
            add hl, bc
            push de
            call x_add  
            pop de
            call set_ang_e
            and a
            ret
ng_ceil:    call hh_p
            ld a, e
            add a, 8
            ld e, a
            push de
            call hw_p
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk3
            call pk_save
            pop de
            call hw_m
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk3
            call pk_min
            ld a, h
            or l
            jr z, ng_none
            ld bc, 8
            add hl, bc
            push de
            call y_addhl
            pop de
            call set_ang_e
            and a
            ret
ng_floor:   call hh_m                       ; Chk4 (8) at (X + w8A, Y - w8C - 8), (X - w8A, ...)
            ld a, e
            sub 8
            ld e, a
            jr nc, .b
            dec d
.b:         push de
            call hw_p
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk4
            call pk_save
            pop de
            push de
            call hw_m
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk4
            pop bc                          ; (the Y offset, kept)
            push bc
            ; the second if larger, or equal with the current angle; else the first
            call pk_r1de
            call scmp                       ; second < first: first
            jr c, .first
            ld a, h
            cp d
            jr nz, .keep
            ld a, l
            cp e
            jr nz, .keep
            ldh a, [t_e]
            ld b, a
            ld a, [P_ANG]
            cp b
            jr z, .keep
.first:     call pk_take
            jr .got
.keep:      call pk_e
.got:       pop bc
            ld a, h
            or l
            jr nz, .hit
            push bc                         ; none: Chk4 (8) at (X, Y - w8C - 8)
            ld d, b
            ld e, c
            ld bc, 0
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk4
            pop bc
            ld a, h
            or l
            jr z, ng_none
.hit:       ld bc, -8
            add hl, bc
            push de
            call y_addhl
            pop de
            call set_ang_e
            and a
            ret

; ---- sub_39B9C3: standing still: walls beside, then floor / ceiling (sub_39B9CF, sub_39BA49)
stand_coll: call hw_m                       ; Chk2 (1) at X - w8A, Y + w8C and Y - w8C: larger (t1)
            push bc
            call hh_p
            call cpos
            ld a, 1
            ldh [c_n], a
            call chk2
            call pk_save
            pop bc
            call hh_m
            call cpos
            ld a, 1
            ldh [c_n], a
            call chk2
            call pk_max1
            ld a, h
            or l
            jr z, .r
            ld de, 4                        ; > 4: no
            call sle
            jr nc, .fl
            call x_add  
            jr .fl
.r:         call hw_p                       ; Chk1 (1) at X + w8A: smaller (t1)
            push bc
            call hh_p
            call cpos
            ld a, 1
            ldh [c_n], a
            call chk1
            call pk_save
            pop bc
            call hh_m
            call cpos
            ld a, 1
            ldh [c_n], a
            call chk1
            call pk_min1
            ld a, h
            or l
            jr z, .fl
            ld de, -4                       ; < -4: no
            call scmp
            jr c, .fl
            call x_add  
.fl:        call hh_m                       ; floor: Chk4 (8) at Y - w8C - 1: larger (t1)
            dec de
            push de
            call hw_p
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk4
            call pk_save
            pop de
            call hw_m
            call cpos
            ld a, 8
            ldh [c_n], a
            call chk4
            call pk_max1
            ld a, l
            ldh [f1_l], a
            ld a, h
            ldh [f1_h], a
            ld a, e
            ldh [f1_e], a
            call hw_p                       ; ceiling: Chk3_10 at Y + w8C: smaller (t1)
            push bc
            call hh_p
            call cpos
            call chk3_10
            call pk_save
            pop bc
            call hw_m
            call hh_p
            call cpos
            call chk3_10
            call pk_min1
            ldh a, [f1_l]
            ld c, a
            ldh a, [f1_h]
            ld b, a
            ld a, h
            or l
            jr z, .nc
            ld a, b                         ; a ceiling: only without a floor
            or c
            ret nz
            jp y_addhl
.nc:        ld h, b                         ; floor > 1: down to it, its angle
            ld l, c
            ld de, 1
            call sle
            ret c
            dec hl
            call y_addhl
            ldh a, [f1_e]
            ld [P_ANG], a
            ret

; sub_3995E7: balancing at an edge, or the standing script
balance:    ld a, [P_ANG]
            and a
            jr nz, .wait
            ld a, [jhold]
            and $0C
            jr nz, .wait
            ld bc, 0                        ; ground right under: no
            ld de, -$17
            call cpos
            call chk4_10
            ld a, h
            or l
            jr nz, .wait
            ld bc, 7
            ld a, [P_SF]
            bit 7, a
            jr z, .f
            ld bc, -7
.f:         push bc
            ld de, -$17
            call cpos
            call chk4_10
            pop bc
            ld a, h
            or l
            jr z, .b2
            call neg_bc
            ld de, -$17
            call cpos
            call chk4_10
            ld a, h
            or l
            jr nz, .wait
            ld a, [P_MOVE]
            cp 3
            ret z
            ld hl, ANI_BAL1
            jp set_ani
.b2:        ld a, [P_MOVE]
            cp 2
            ret z
            ld hl, ANI_BAL2
            jp set_ani
.wait:      ld a, [P_MOVE]
            cp 1
            ret z
            ld hl, ANI_WAITING
            jp set_ani

; ---- in the air
p_jump:     call ride_move                  ; (Plr_MoveWithObj: a moving platform's last step too)
            ld hl, $85                      ; (Jump)
            call snd_play
            ld a, $00                       ; jump: + $900 along the grounds normal
            ld [sn_f], a
            ld a, $09
            ld [sn_f + 1], a
            ld a, [SUP_ON]                  ; (Super Sonic: $B10, S2's $800 for $680)
            cp 2
            jr nz, .j
            ld a, $10
            ld [sn_f], a
            ld a, $0B
            ld [sn_f + 1], a
.j:         call in_wtr                     ; (in the water: $490)
            jr nc, .nw
            ld a, $90
            ld [sn_f], a
            ld a, $04
            ld [sn_f + 1], a
.nw:        ld a, [P_ANG]
            add a, $40
            call sine_lk
            ld a, [sn_c]
            ld l, a
            ld a, [sn_c + 1]
            ld h, a
            ld de, P_XSP
            call addw
            ld a, [sn_s]
            ld l, a
            ld a, [sn_s + 1]
            ld h, a
            ld de, P_YSP
            call addw
            ld hl, ANI_JUMP
            call set_ani
            call hb_roll
            call set_air
            ld a, 2                         ; (jumping: Super Sonic may turn from the next step)
            ld [sup_jf], a
            ld hl, p_jump_l
            call set_state
p_jump_l:   ld a, [jhold]                   ; Plr_Jump_Up: released: Y speed at most 4
            and $30
            jr nz, p_float
            ld a, [P_YSP]
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            ld de, $400
            call in_wtr                     ; (in the water: $2E0)
            jr nc, .nw
            ld de, $2E0
.nw:        call sle
            jr c, .s
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
.s:         ld hl, p_float
            call set_state
            jr p_float

set_air:    ld hl, P_FL
            set 1, [hl]
            res 7, [hl]
            xor a
            ld [P_40], a
            ld [P_40 + 1], a
            ret

p_leave:    call set_air
            ld hl, p_float
            call set_state
            ld a, [P_MOVE]
            cp 4
            jr nz, p_float
            xor a
            ld [P_MOVE], a
            call ani_off
p_float:    call sup_chk                    ; (Super Sonic: the jump pressed again)
            jp c, p_sup
            ld hl, P_FL                     ; Plr_Rebound (bit 3, from a badnik): up at $6C0
            bit 3, [hl]
            jr z, .nr
            ld hl, p_float
            call set_state
            xor a
            ld [P_YSP], a
            ld de, $6C0
            call in_wtr
            jr nc, .rw
            ld de, $370
.rw:        ld a, d
            ld [P_YSP + 1], a
            ld a, e
            ld [P_YSP], a
.nr:        call air_drag
            ld e, $80
            call in_wtr
            jr nc, .gw
            ld e, $20
.gw:        ld a, [P_YSP]                   ; gravity $80 ($20 in the water), at most -$F00
            sub e
            ld [P_YSP], a
            ld l, a
            ld a, [P_YSP + 1]
            sbc 0
            ld [P_YSP + 1], a
            ld h, a
            ld de, -$F00
            call scmp
            jr nc, .g
            xor a
            ld [P_YSP], a
            ld a, high(-$F00)
            ld [P_YSP + 1], a
.g:         call on_ground
            jr nc, .air
            ld a, [P_MOVE]                  ; landing hurt: control back, 60 frames invulnerable
            cp 5
            jr nz, .nh
            xor a
            ld [P_HURT], a
            ld [P_MOVE], a
            ld hl, P_XSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, [P_INV + 1]
            and a
            jr nz, .iv
            ld a, [P_INV]
            cp 60
            jr nc, .iv
            ld a, 60
            ld [P_INV], a
.iv:        ld a, [P_INV]
            ld [P_BLK], a
.nh:        call land_speed
            call ride_chk
            ld hl, p_walk
            call set_state
            ld a, [jhold]
            bit 1, a
            jr z, .air
            ld a, [P_XSP]
            ld b, a
            ld a, [P_XSP + 1]
            or b
            jr z, .air
            ld hl, p_roll
            call set_state
.air:       call rotate0
            jp setup_ani

; PlrAirDrag
air_drag:   ld a, [P_HURT]
            and a
            jr nz, .drag
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld bc, $40                      ; (Super Sonic: $100, $D55)
            ld de, $800
            ld a, [SUP_ON]
            cp 2
            jr nz, .n
            ld bc, $100
            ld de, $D55
.n:         call in_wtr                     ; (in the water: half the top speed)
            jr nc, .nw
            srl d
            rr e
.nw:        ld a, [jhold]
            bit 3, a
            jr z, .left
            ld a, [P_SF]
            res 7, a
            ld [P_SF], a
            add hl, bc
            call sle
            jr c, .st
            call hl_bc
            call sle
            jr nc, .st
            ld h, d
            ld l, e
            jr .st
.left:      bit 2, a
            jr z, .drag
            ld a, [P_SF]
            set 7, a
            ld [P_SF], a
            call neg_de
            call hl_bc
            call scmp
            jr nc, .st
            add hl, bc
            call scmp
            jr c, .st
            ld h, d
            ld l, e
.st:        ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
.drag:      ld a, [P_YSP]                   ; near the top of a jump (Y speed < 4): X speed - 1/32
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            ld de, $400
            call scmp
            ret nc
            ld a, [P_XSP]
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            ld d, h
            ld e, l
            sra d
            rr e
            sra d
            rr e
            sra d
            rr e
            sra d
            rr e
            sra d
            rr e
            ld a, d
            or e
            ret z
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, d
            jr nz, .neg
            bit 7, h
            jr z, .s2
            ld hl, 0
            jr .s2
.neg:       bit 7, h
            jr nz, .s2
            ld hl, 0
.s2:        ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ret

; Plr_RotateTo0: the angle back towards 0 by 4 a frame
rotate0:    ld a, [P_ANG]
            and a
            ret z
            ld e, a
            cpl
            inc a                           ; C = -E
            ld c, a
            ld b, 0
            bit 7, a
            jr nz, .m
            inc b                           ; positive: up
.m:         cp $80
            jr nz, .d
            ld a, [P_SF]
            bit 7, a
            jr nz, .d
            ld b, 1
.d:         ld a, b
            and a
            ld a, -4
            jr z, .s
            ld a, 4
.s:         add a, e
            ld [P_ANG], a
            ret

; Plr_IsOnGround: the push boxes (sub_39BB7A, sub_39BBA8, sub_39BB1E, sub_39BB4C), moved; ceiling or
; floor by the Y speed, the wall by the X speed; carry: landed
on_ground:  call hw_p                       ; boxes' bottoms above: Y + w8C at X +/- w8A, the smaller
            call hh_p
            call pbp
            call pbd
            call pk_save
            call hw_m
            call hh_p
            call pbp
            call pbd
            call pk_min
            call y_addnz
            ld a, [P_YSP + 1]               ; falling: boxes' tops below, the larger
            bit 7, a
            jr z, .bw
            call hw_p
            call hh_m
            call pbp
            call pbu
            call pk_save
            call hw_m
            call hh_m
            call pbp
            call pbu
            call pk_max
            call y_addnz
.bw:        call hw_p                       ; boxes' left sides: X + w8A, the smaller
            call hh_p
            call pbp
            call pbl
            call pk_save
            call hw_p
            call hh_m
            call pbp
            call pbl
            call pk_min
            call x_addnz
            call hw_m                       ; right sides: X - w8A, the larger
            call hh_p
            call pbp
            call pbr
            call pk_save
            call hw_m
            call hh_m
            call pbp
            call pbr
            call pk_max
            call x_addnz
            call add_speed
            call calc_mv
            ld a, [P_YSP + 1]
            bit 7, a
            jr nz, .fall
            call air_ceil
            and a
            jr .w
.fall:      call air_floor
.w:         push af
            ld a, [P_XSP + 1]
            bit 7, a
            jr nz, .l
            call air_wall_r
            jr .x
.l:         call air_wall_l
            ld a, 1
            ld [mv_x], a
.x:         pop af
            ret
; sub_39BC22: the floor while falling: Chk4 (mv_y) at Y - w8C: the larger; carry when found
air_floor:  call hw_p
            call hh_m
            call cpos
            ld a, [mv_y]
            ldh [c_n], a
            call chk4
            call pk_save
            call hw_m
            call hh_m
            call cpos
            ld a, [mv_y]
            ldh [c_n], a
            call chk4
            call pk_max
            ld a, h
            or l
            ret z                           ; (carry clear)
            push de
            call y_addhl
            pop de
            call set_ang_e
            scf
            ret
; sub_39BC6A: the ceiling while rising: Chk3_10 at Y + w8C: the smaller; not when the squeeze
; finds a floor below
air_ceil:   call hw_p
            call hh_p
            call cpos
            call chk3_10
            call pk_save
            call hw_m
            call hh_p
            call cpos
            call chk3_10
            call pk_min
            ld a, h
            or l
            ret z
            ld a, l
            ldh [f1_l], a
            ld a, h
            ldh [f1_h], a
            ld a, [P_Y]
            ld c, a
            ld a, [P_Y + 1]
            ld b, a
            push bc
            call y_addhl
            ldh a, [f1_l]
            cpl
            inc a
            ldh [t_len], a                  ; (the scan length: -HLs low byte)
            call sub_b62b
            pop bc
            ld a, c
            ld [P_Y], a
            ld a, b
            ld [P_Y + 1], a
            ld a, h
            or l
            ret nz
            ldh a, [f1_l]
            ld l, a
            ldh a, [f1_h]
            ld h, a
            call y_addhl
            xor a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ret
; sub_39BCB7: the wall on the right: Chk1 (16) at X + w8A: the smaller
air_wall_r: call hw_p
            call hh_p
            call cpos
            ld a, 16
            ldh [c_n], a
            call chk1
            call pk_save
            call hw_p
            call hh_m
            call cpos
            ld a, 16
            ldh [c_n], a
            call chk1
            call pk_min
            jr air_wall
; sub_39BCF4: the wall on the left: Chk2 (16) at X - w8A: the larger
air_wall_l: call hw_m
            call hh_p
            call cpos
            ld a, 16
            ldh [c_n], a
            call chk2
            call pk_save
            call hw_m
            call hh_m
            call cpos
            ld a, 16
            ldh [c_n], a
            call chk2
            call pk_max
air_wall:   ld a, h
            or l
            ret z
            call x_add  
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ret

; sub_39ABEC: landing: the ground speed from the X / Y speeds and the angle
land_speed: ld a, [P_XSP]
            ld [at_x], a
            ld a, [P_XSP + 1]
            ld [at_x + 1], a
            ld a, [P_YSP]
            ld [at_y], a
            ld a, [P_YSP + 1]
            ld [at_y + 1], a
            call atan
            ldh [t_at], a
            ld a, [P_XSP]                   ; speed = |X speed|
            ld l, a
            ld a, [P_XSP + 1]
            ld h, a
            call abs_hl
            ld d, h
            ld e, l
            ld a, [P_ANG]                   ; steep: the larger of |X|, |Y|, halved near the
            add a, $10                      ;   grounds direction
            cp $20
            jr c, .sg
            ld a, [P_YSP]
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            call abs_hl
            ld a, e
            sub l
            ld a, d
            sbc h
            jr nc, .k
            ld d, h
            ld e, l
.k:         ld a, [P_ANG]
            sub $40
            ld b, a
            ldh a, [t_at]
            ld c, a
            ld a, b
            sub c
            jr z, .zero
            bit 7, a
            jr nz, .ng
            cp $20
            jr nc, .sg
            jr .half
.ng:        cp $E1
            jr c, .sg
.half:      sra d
            rr e
.sg:        ld a, [P_ANG]                   ; direction: >= 0 -> negative
            sub $40
            ld b, a
            ldh a, [t_at]
            ld c, a
            ld a, b
            sub c
            bit 7, a
            jr nz, .f
            call neg_de
.f:         ld a, [P_SF]
            bit 7, a
            jr z, .st
            call neg_de
.st:        ld a, e
            ld [P_GSP], a
            ld a, d
            ld [P_GSP + 1], a
            ret
.zero:      xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            ret

; the camera: SetCameraLimits' limits (else the level's), then inside the level: 0 .. size * 32 - 160 / - 144 (last:
; a camera outside the level would make scroll_cells redraw thousands of lines)
cam_clamp:  call cam_lim
            ld a, [lim_en]                  ; (B: the object's limits; none: the level's, InitCamera:
            ld b, a                         ;   X 64 .. size * 32 - 224, Y 64 .. size * 32 - 216, the
            ld hl, 0                        ;   NGPC never shows a level's outer 64 px; then always
            ld de, -160                     ;   inside the level, 0 .. size * 32 - 160 / - 144)
            bit 0, b
            jr nz, .x0
            ld l, 64
            ld de, -224
.x0:        push de
            ld de, cam_x
            call clamp_lo
            ld a, [lv_sx]
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            pop de
            add hl, de
            ld de, cam_x
            call clamp_hi
            ld hl, 0
            ld de, -144
            bit 1, b
            jr nz, .y0
            ld l, 64
            ld de, -216
.y0:        push de
            ld de, cam_y
            call clamp_lo
            ld a, [lv_sy]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            pop de
            add hl, de
            ld de, cam_y
            jp clamp_hi
clamp_hi:   ld a, [de]
            sub l
            inc de
            ld a, [de]
            sbc h
            dec de
            ret c
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            ret
; [DE] (16 bits, signed) at least HL
clamp_lo:   ld a, [de]
            sub l
            inc de
            ld a, [de]
            sbc h
            dec de
            bit 7, a
            ret z
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            ret

; ---- Plr_TakeHit (obj2.s plr_hit calls it): carry when hurt
plr_hit_b:  ld a, [death]
            and a
            ret nz
            ld a, [P_INV]
            ld b, a
            ld a, [P_INV + 1]
            or b
            ret nz
            ld hl, P_FL
            bit 6, [hl]
            ret nz
            bit 5, [hl]
            jr z, .r
            res 5, [hl]
            ld hl, $87                      ; (Plr_LoseShield)
            call snd_play
            jr .hurt
.r:         ld a, [rings]
            ld b, a
            ld a, [rings + 1]
            or b
            jr nz, .lose
            ld a, [gmode]                   ; (the ring duel: hurt all the same)
            cp 7
            jr z, .hurt
            ld hl, $87                      ; (Plr_Death)
            call snd_play
            ld a, 1                         ; (DoDeath 1)
            ld [death], a
            call p_death
            and a
            ret
.lose:      push bc                         ; (the caller's registers and WRAM bank kept)
            push de
            ldh a, [rSVBK]
            push af
            ld hl, ls_scatter               ; (ScatterRings: the rings flying out, Ring Loss; objcc.s)
            ld a, OBJ2B
            call far_call
            pop af
            ldh [rSVBK], a
            pop de
            pop bc
.hurt:      ld hl, p_hurt
            ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ld a, 150
            ld [P_INV], a
            xor a
            ld [P_INV + 1], a
            scf
            ret

; the OAM DMA routine, copied to HRAM


; SetCameraLimits' limits (the original's coordinates: X as cam_x, Y as the screen bottom's level Y
; - 1, ncam_y)
cam_lim:    ld a, [lim_en]
            bit 0, a
            jr z, .y
            ld a, [cam_x]
            ld l, a
            ld a, [cam_x + 1]
            ld h, a
            ld a, [lim_x1]
            ld e, a
            ld a, [lim_x1 + 1]
            ld d, a
            call cps                        ; x < end, else end
            jr c, .x0
            ld h, d
            ld l, e
.x0:        ld a, [lim_x0]
            ld e, a
            ld a, [lim_x0 + 1]
            ld d, a
            call cps                        ; x >= start, else start
            jr nc, .xs
            ld h, d
            ld l, e
.xs:        ld a, l
            ld [cam_x], a
            ld a, h
            ld [cam_x + 1], a
.y:         ld a, [lim_en]
            bit 1, a
            ret z
            call cam_ny                     ; HL = ncam_y
            ld a, [lim_y1]
            ld e, a
            ld a, [lim_y1 + 1]
            ld d, a
            call cps
            jr c, .y0
            ld h, d
            ld l, e
.y0:        ld a, [lim_y0]
            ld e, a
            ld a, [lim_y0 + 1]
            ld d, a
            call cps
            jr nc, .ys
            ld h, d
            ld l, e
.ys:        ld d, h                         ; cam_y = height - 152 - ncam_y
            ld e, l
            ld a, [lv_h]
            sub 152
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub e
            ld [cam_y], a
            ld a, h
            sbc d
            ld [cam_y + 1], a
            ret

; ---- Death_Normal: up at 8, falling (gravity $80, at most $F00), in front of everything, no
; game.s's step. CheckDeathPit: below Y 64 the player dies (DoDeath 1: Death_Normal); once dead, when the player
; has fallen off the screen (sub_39C218: screen Y >= $B8) a life is lost and the player waits (carry that step)
death_chk:  ld hl, SUP_PS                   ; (Super Sonic: the palette set asked for, sup_pal, shown with this
            ld a, [hl]                      ;   step's picture, bgc.s fd_vbl: the player's stage may run a step
            swap a                          ;   ahead of it, game.s pre_run)
            xor [hl]
            and $0F
            jr z, .ps
            xor [hl]
            ld [hl], a
            ldh a, [fd_f]
            or $40
            ldh [fd_f], a
.ps:        ld a, [death]
            and a
            jr nz, .dead
            ld a, [P_Y + 1]
            bit 7, a
            jr nz, .die
            and a
            ret nz
            ld a, [P_Y]
            cp 64
            ret nc
.die:       ld hl, $87                      ; (CheckDeathPit: Death)
            call snd_play
            ld a, 1
            ld [death], a
            jp p_death
.dead:      cp 2                            ; (crushed this step: tails.s bg_death)
            jr z, .die
            ld a, [dth_lost]                ; (Death_WaitState: the life lost, the player waits)
            and a
            ret nz
            ld a, [lv_h]                    ; screen y = (height - 1 - Y) - cam_y
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            dec hl
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            bit 7, h
            ret nz                          ; (above the screen)
            ld de, $B8                      ; (the NGPC's line: the GBC shows its screen's top 144 lines)
            ld a, l
            sub e
            ld a, h
            sbc d
            ret c
            ld a, 1                         ; off the screen: Death_LoseLife, then Death_WaitState
            ld [dth_lost], a
            ld hl, lives
            dec [hl]
            ld hl, p_dwait
            call set_state
            scf
            ret
p_dwait:    ret
; CheckTimeOver's kill (bgc.s dth_step): DoDeath 2 (Death_Normal) with the death sound
p_tmo:      ld hl, $87
            call snd_play
            ld a, 2
            ld [death], a
            call p_death
            and a
            ret

; collision; the camera stays (sub_39C9D9 returns while DeathMode is set)
p_death:    call sup_die                    ; (Super Sonic: Sonic's palettes again, Death_SuperOut)
            xor a                           ; (DoDeath: no body / attack box, no shield or invincibility,
            ld hl, P_BODY                   ;  its timer 200)
            ld b, 8
.cb:        ld [hl+], a
            dec b
            jr nz, .cb
            ld [P_INV + 1], a
            ld a, 200
            ld [P_INV], a
            ld hl, P_FL
            res 6, [hl]
            res 5, [hl]
            call set_air
            ld hl, ANI_DYING
            call set_ani
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_YSP], a
            call in_wtr                     ; (in the water: 4)
            ld a, 8
            jr nc, .nw
            ld a, 4
.nw:        ld [P_YSP + 1], a
            xor a                           ; (sprite flags $18: no mirroring, in front)
            ld [P_SF], a
            ldh a, [rLCDC]                  ; (BG priority off: the player over the foreground)
            res 0, a
            ldh [rLCDC], a
            ld hl, p_death_l
            jp set_state
p_death_l:  ld a, [P_YSP]
            sub $80
            ld [P_YSP], a
            ld l, a
            ld a, [P_YSP + 1]
            sbc 0
            ld [P_YSP + 1], a
            ld h, a
            ld de, -$F00
            call scmp
            jr nc, .g
            xor a
            ld [P_YSP], a
            ld a, high(-$F00)
            ld [P_YSP + 1], a
.g:         call add_speed
            jp setup_ani

; DoDeath 3 (ar.s): Death_Drown, Death_DrownSink: still, then sinking ($40 a step, at most $780)
p_drown:    call p_death
            xor a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld hl, ANI_DROWN
            call set_ani
            ld hl, .run
            jp set_state
.run:       ld a, [P_YSP]
            sub $40
            ld l, a
            ld a, [P_YSP + 1]
            sbc 0
            ld h, a
            ld de, -$780
            call scmp
            jr nc, .g
            ld h, d
            ld l, e
.g:         ld a, l
            ld [P_YSP], a
            ld a, h
            ld [P_YSP + 1], a
            call add_speed
            jp setup_ani

; Plr_KnuxHold (Knux_Intro, once the player lands): its waiting script, the standing box, facing right, its
; signal (byte_6714) off; Plr_KnuxWait: the main action until Knux_LockCam's signal, then Plr_Stop (unless dying)
p_kxhold:   ld hl, ANI_WAITSTART
            call set_ani
            call hb_unroll
            ld hl, P_SF
            res 7, [hl]
            xor a
            ld [b6714], a
            ld hl, p_kxwait
            call set_state
p_kxwait:   call setup_ani
            ld a, [b6714]
            and a
            ret z
            ld a, [death]
            and a
            ret nz
            ld hl, p_stop
            jp set_state

; Plr_ScnRunInit / ScnRunRight (Silver Sonic gone: silver.s, the speeds there): off to the right
p_ssrun:    call hb_unroll
            call def_ani
            ld hl, p_ssrr
            call set_state
p_ssrr:     call add_spx
            jp setup_ani

; ---- Sky Chase's start (Plr_InitRout on level 8, Plr_WaitReady; card.s sets it): the waiting script, held in the
; air (Tails's plane places him: tails.s) until byte_6714 (the plane in: the player's Signal), then Plr_Stop
p_scwt0:    ld hl, ANI_WAITSTART
            call set_ani
            ld hl, p_scwt
            call set_state
p_scwt:     ld a, [b6714]
            and a
            jp z, setup_ani
            ld hl, p_stop
            call set_state
            jp p_stop

; ---- Sky Chase's end (player_scenes.c; tails.s sets them): Plr_PlnStand once the chase is over and the player
; is on the plane: its waiting script, the standing box, on the ground facing right; Plr_PlnMoveToX: a pixel a
; step toward screen X $20, standing on the plane (Plr_StandColl, Plr_ProbeGround, DoPlrMainAction)
p_plnstd:   ld hl, ANI_WAITSTART
            call set_ani
            call hb_unroll
            ld hl, P_FL
            res 1, [hl]
            ld hl, P_SF
            res 7, [hl]
            ld hl, p_plnmv
            call set_state
p_plnmv:    ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld c, a
            ld a, [cam_x + 1]
            ld b, a
            ld a, [P_X + 1]
            sbc b
            jr nz, .hi
            ld a, c
            cp $20
            jr z, .m0
            jr c, .p
.n:         ld de, -1
            jr .m
.hi:        bit 7, a
            jr z, .n
.p:         ld de, 1
.m:         ld hl, P_X
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
.m0:        call stand_full
            call no_ground
            jp setup_ani
; Plr_PlnJumpOff (at the plane's end height): high into the air with the jump sound, the pad locked 25 steps
p_plnjmp:   ld hl, $85
            call snd_play
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_YSP], a
            ld a, $09
            ld [P_YSP + 1], a
            ld hl, ANI_JUMP
            call set_ani
            ld a, $19
            ld [P_HURT], a
            jp p_leave

; Plr_ActClear (Game_ClearPose, from plr_frame): the Act Clear pose, facing left when more than $50 px from
; the screen's left edge; then Plr_ActClrIdle: only DoPlrMainAction (the animation, the camera)
p_actclr:   call hb_unroll
            ld hl, rs_n50                   ; (ADVANCED, fewer than 50 rings: his arms crossed)
            ld a, CARDB
            call far_call
            ld hl, ANI_ACTCLR
            jr nc, .an
            ld hl, ANI_ACTNEED
.an:        call set_ani
            ld hl, P_SF
            res 7, [hl]
            ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld c, a
            ld a, [cam_x + 1]
            ld b, a
            ld a, [P_X + 1]
            sbc b
            bit 7, a                        ; (signed: > $50)
            jr nz, .s
            and a
            jr nz, .l
            ld a, c
            cp $51
            jr c, .s
.l:         set 7, [hl]
.s:         ld hl, p_actidle
            call set_state
p_actidle:  jp setup_ani

; ---- the Knuckles cutscene (player_scenes.c Plr_AR*): knux.s k3_stcut sets p_arwalk; the cutscene's steps are
; counted in Param (PL + $0D, byte_6715: written by these scripts and the cutscene's objects)
P_PRM      = PL + $0D
; DoPlrMainAction with the script's end in carry
ar_main:    call ani_run
            push af
            jr nc, .c
            call ani_off
.c:         call cam_follow
            call plr_tail
            pop af
            ret
; Plr_ARWalkEmer: facing right, walking with the emerald
p_arwalk:   ld hl, P_SF
            res 7, [hl]
            ld hl, ANI_ARWALK
            call set_ani
            call p_x0
            ld hl, p_arwlk
            call set_state
; Plr_ARWalking: to the script's end, then thrown back up by the earthquake (step 3)
p_arwlk:    call add_spx
            call ar_main
            ret nc
            ld hl, ANI_ARRECOIL
            call set_ani
            ld a, 3
            ld [P_PRM], a
            ld a, low(-$380)
            ld [P_XSP], a
            ld a, high(-$380)
            ld [P_XSP + 1], a
            ld a, low($600)
            ld [P_YSP], a
            ld a, high($600)
            ld [P_YSP + 1], a
            ld hl, p_arrec
            jp set_state
; Plr_ARRecoil: falling to Y $2B5, then lying down
p_arrec:    ld hl, P_YSP
            ld a, [hl]
            sub $80
            ld [hl+], a
            jr nc, .s
            dec [hl]
.s:         call add_speed
            ld a, [P_Y]
            sub low($2B5)
            ld a, [P_Y + 1]
            sbc high($2B5)
            bit 7, a                        ; (signed: Y < $2B5)
            jr z, .m
            ld a, low($2B5)
            ld [P_Y], a
            ld a, high($2B5)
            ld [P_Y + 1], a
            ld hl, p_arlie
            call set_state
.m:         jp ar_main
; Plr_ARLieDown / Plr_ARLying: lying until step 4
p_arlie:    ld hl, ANI_ARLIE
            call set_ani
            ld hl, p_arlyg
            call set_state
p_arlyg:    ld a, [P_PRM]
            cp 4
            jp nz, ar_main
            ld hl, ANI_ARSTAND
            ld de, p_arstd
            call ani_state
; Plr_ARStandUp: standing up until step 5, then looking up
p_arstd:    ld a, [P_PRM]
            cp 5
            jp nz, ar_main
            ld hl, ANI_ARLOOK
            ld de, p_arlk
            call ani_state
; Plr_ARLookUp: until step 6, then walking toward Knuckles
p_arlk:     call ar_main
            ld a, [P_PRM]
            cp 6
            ret nz
            ld hl, ANI_ARWALKK
            call set_ani
            call p_x0
            ld hl, p_arwk
            jp set_state
; Plr_ARWalkKnux: to X $1943, then punched
p_arwk:     call add_spx
            call ar_main
            ld a, [P_X]
            sub low($1943)
            ld a, [P_X + 1]
            sbc high($1943)
            bit 7, a
            ret nz
            ld hl, ANI_ARPUNCH
            call set_ani
            call p_x0
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld hl, p_arpun
            jp set_state
; Plr_ARPunched: thrown up to Y $37F (the script's speeds), then step 8; Plr_ARDone
p_arpun:    call add_speed
            call ar_main
            ld a, [P_Y]
            sub low($37F)
            ld a, [P_Y + 1]
            sbc high($37F)
            bit 7, a
            ret nz
            ld a, 8
            ld [P_PRM], a
            ld hl, p_ardone
            jp set_state
p_ardone:   ret
; script HL, then state DE
ani_state:  push de
            call set_ani
            pop hl
            jp set_state
p_x0:       xor a                           ; (A = 0 after it)
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ret

; ---- the scene before Sky Chase (player_scenes.c Plr_SCPunched / SCFallToPln / SCOnPlane; knux.s sc_main): the player at
; a screen place (SprFlags $18): sc_sx / sc_sy (fraction, word), its level place made for the camera at the step's end
; (a pixel right of this one: Boss3_SCScroll); the speeds and Param from the scripts
sc_sx      = PL + $40                       ; (the platform's bytes: no platforms in the scene)
sc_sy      = PL + $43
; Plr_SCPunched: at screen X $50, Y $A8 (below the screen), thrown up at 12 px a step
p_scpun:    ld hl, sc_sx
            xor a
            ld [hl+], a
            ld [hl], $50
            inc hl
            ld [hl+], a
            ld [hl+], a
            ld [hl], $A8
            inc hl
            ld [hl], a
            ld hl, P_SF
            res 7, [hl]
            call p_x0
            ld a, low(-$C00)
            ld [P_YSP], a
            ld a, high(-$C00)
            ld [P_YSP + 1], a
            ld hl, ANI_SCPUNCH
            ld de, p_scfall
            call ani_state
; Plr_SCFallToPln: slowed by $80 a step; once falling at screen Y $4C or below: there, Param 9, the landing sounds, on
; the plane
p_scfall:   ld hl, P_YSP
            ld a, [hl]
            add a, $80
            ld [hl+], a
            jr nc, .s
            inc [hl]
.s:         call sc_move
            ld a, [P_YSP + 1]
            bit 7, a
            jr nz, p_scani
            ld a, [sc_sy + 1]               ; (signed: Y < $4C)
            sub $4C
            ld a, [sc_sy + 2]
            sbc 0
            bit 7, a
            jr nz, p_scani
            ld a, $4C
            ld [sc_sy + 1], a
            xor a
            ld [sc_sy + 2], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld a, 9
            ld [P_PRM], a
            ld hl, 0
            call snd_play
            ld hl, $B4
            call snd_play
            ld hl, ANI_SCPLANE
            ld de, p_scpln
            call ani_state
; Plr_SCOnPlane: moved by the speeds, the script (it moves him right and sets Param 10)
p_scpln:    call sc_move
p_scani:    call ani_run
; the level place: X = the camera + 1 + x, Y = height - 1 - cam_y - y
            ld a, [sc_sx + 1]
            ld l, a
            ld a, [sc_sx + 2]
            ld h, a
            inc hl
            ld a, [cam_x]
            ld e, a
            ld a, [cam_x + 1]
            ld d, a
            add hl, de
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
            ld a, [lv_h]
            sub 1
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, [cam_y]
            ld e, a
            ld a, [cam_y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, [sc_sy + 1]
            ld e, a
            ld a, [sc_sy + 2]
            ld d, a
            ld a, l
            sub e
            ld [P_Y], a
            ld a, h
            sbc d
            ld [P_Y + 1], a
            ret
; Obj_AddSpeedXY on the screen place
sc_move:    ld hl, sc_sx
            ld a, [P_XSP]
            ld e, a
            ld a, [P_XSP + 1]
            ld d, a
            call .add
            ld hl, sc_sy
            ld a, [P_YSP]
            ld e, a
            ld a, [P_YSP + 1]
            ld d, a
.add:       ld a, d
            rla
            sbc a, a
            ld c, a
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl+], a
            ld a, [hl]
            adc a, c
            ld [hl], a
            ret

; ---- the camera (sub_39C9D9): the players screen X moves to $30 (facing right) / $70 (left) by
; 2 a frame, his screen Y back to 76 by 4; the camera keeps him there, inside the level
cam_follow: ld a, [death]
            ld hl, cd_on                    ; (and not while the title card shows: card.s)
            or [hl]
            ret nz
            call plr_lock
            ld a, [cur_level]               ; (Sky Chase: the camera a pixel right a step, CamFollowPlrX)
            add a, LVL_BASE
            cp 8
            jr nz, cam_fol0
            ld hl, cam_x
            inc [hl]
            jr nz, cam_fol0
            inc hl
            inc [hl]
cam_fol0:                                   ; (the level's start: the camera placed, no lock yet)
            ld a, [cam_x]                   ; (the camera before: one way, CamFollowPlrX / Y)
            ld [ow_cx], a
            ld a, [cam_x + 1]
            ld [ow_cx + 1], a
            ld a, [cam_y]
            ld [ow_cy], a
            ld a, [cam_y + 1]
            ld [ow_cy + 1], a
            ld a, [cur_level]               ; (Sky Chase: the camera moved above, the player's X left alone;
            add a, LVL_BASE                 ;   then the Y as everywhere: CamFollowPlrX)
            cp 8
            jr nz, .nsc
            ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            jr .cy
.nsc:       ld b, $30
            ld a, [P_SF]
            bit 7, a
            jr z, .t
            ld b, $70
.t:         ld hl, scr_x + 1                ; (SetPlrScrPosX: a place asked for this step, angel.s)
            ld a, [hl]
            and a
            jr z, .t0
            ld b, a
            ld [hl], 0
.t0:        ld a, [scr_x]
            ld c, a
            ld a, b
            sub c                           ; d = target - x, clamped to +/- 2
            jr z, .cx
            bit 7, a
            jr nz, .n
            cp 3
            jr c, .ax
            ld a, 2
            jr .ax
.n:         cp -2
            jr nc, .ax
            ld a, -2
.ax:        add a, c
            ld [scr_x], a
.cx:        ld a, [scr_x]                   ; cam_x = X - screen x
            ld c, a
            ld a, [P_X]
            sub c
            ld [cam_x], a
            ld a, [P_X + 1]
            sbc 0
            ld [cam_x + 1], a
.cy:        ld a, [lv_h]                    ; cam_y = (height - 1 - Y) - (3 when small) - screen y
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            dec hl
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld a, [P_FL]
            bit 2, a
            jr z, .s
            ld de, -3
            add hl, de
.s:         ld a, [scr_y]
            ld e, a
            ld d, 0
            ld a, l
            sub e
            ld [cam_y], a
            ld a, h
            sbc d
            ld [cam_y + 1], a
            call cam_clamp
            call cam_ow
            ld a, [lvl_state]               ; (a boss act cleared: to the results' pictures' height)
            cp 2
            jr c, .np
            ld hl, rs_pull
            ld a, CARDB
            call far_call
.np:
            ld a, [scr_y1]                  ; then the screen y back towards scr_y1 by 4
            ld b, a
            ld a, [scr_y]
            ld c, a
            ld a, b
            sub c
            ret z
            bit 7, a
            jr nz, .n2
            cp 5
            jr c, .ay
            ld a, 4
            jr .ay
.n2:        cp -4
            jr nc, .ay
            ld a, -4
.ay:        add a, c
            ld [scr_y], a
            ret

; the one-way camera (byte_67B5 clear: X never back left, after limits; byte_67B4 clear: Y never up
; while the player's screen y is at or below scr_y1)
cam_ow:     ld a, [ow_x]
            and a
            jr z, .y
            ld hl, cam_x
            ld a, [ow_cx]
            sub [hl]
            inc hl
            ld a, [ow_cx + 1]
            sbc [hl]
            jr c, .y                        ; (new > old: on)
            bit 7, a                        ; (signed: new < old -> old)
            jr nz, .y
            ld a, [ow_cx]
            ld [cam_x], a
            ld a, [ow_cx + 1]
            ld [cam_x + 1], a
.y:         ld a, [ow_y]
            and a
            ret z
            ld a, [scr_y1]
            ld b, a
            ld a, [scr_y]
            cp b
            ret c
            ld hl, cam_y                    ; (the screen y target is top-down: CamFollowPlrY's
            ld a, [hl+]                     ;   blocked move is the camera's up, cam_y less)
            ld b, [hl]
            ld hl, ow_cy
            sub [hl]
            inc hl
            ld a, b
            sbc [hl]
            ret nc                          ; (new >= old: on)
            ld a, [ow_cy]
            ld [cam_y], a
            ld a, [ow_cy + 1]
            ld [cam_y + 1], a
            ret

; Plr_LockScrX (byte_6714: every level but Sky Chase and Last Utopia, Game_StartPlay; not Chaotic Space):
; the player kept 12 .. 148 px from the screen's left edge, stopped there (ground and X speed 0)
plr_lock:   ld a, [b6714]                   ; (card.s cd_6714)
            and a
            ret z
            ld a, [P_X]
            ld hl, cam_x
            sub [hl]
            ld e, a
            ld a, [P_X + 1]
            inc hl
            sbc [hl]
            ld d, a
            bit 7, d
            jr nz, .lo
            and a
            jr nz, .hi
            ld a, e
            cp 12
            jr c, .lo
            cp 149
            ret c
.hi:        ld c, 148
            jr .set
.lo:        ld c, 12
.set:       ld a, [cam_x]
            add a, c
            ld [P_X], a
            ld a, [cam_x + 1]
            adc 0
            ld [P_X + 1], a
            xor a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ret

; ---- Super Sonic: Sonic 2's rules (Sonic_CheckGoSuper, Sonic_Super, Sonic_RevertToNormal) on this game's own turning
; Super (SonicTurnSuper / Boss6_SupRise: the palette pattern Boss6_SupBits / SupRisePals, the sound $AC; Chaotic
; Space's music, group $1D song $3F, and Plr_CSFrame's flicker of palettes $110 / $111 with $112). All six Chaos
; Emeralds (ss_emr) and 50 rings or more: in a jump (sup_jf), rising at most 4 (S2's -$400) or falling, the jump
; pressed again: held in the air, invincible, while the NGPC's pattern runs (31 steps, about a second); then Super:
; top speed x 5/3, acceleration x 4, deceleration x 2 (S2's $A00 / $30 / $100 for $600 / $C / $80), the air's
; likewise, the jump $B10 (S2's $800 for $680); invincible (the invincibility attack box); a ring off every 30 steps
; (a second); at 0 rings Sonic again at once (his palettes, the level music); also at the act's end and on a death.
; carry: turning Super now (p_float goes to p_sup)
sup_chk:    ld hl, sup_jf
            ld a, [hl]
            cp 1
            jr z, .j
            jr c, .no
            dec [hl]                        ; (2: the jump's first step: from the next)
.no:        and a
            ret
.j:         ld a, [jpress]
            and $30
            jr z, .no
            ld a, [SUP_ON]
            ld hl, dm_on                    ; (not in the demo, not in a trial)
            or [hl]
            ld hl, gmode
            or [hl]
            ld hl, death
            or [hl]
            jr nz, .no
            ld a, [lvl_state]
            cp 2
            jr nc, .no
            ld a, [ss_emr]
            cpl
            and $3F
            jr nz, .no
            ld a, [rings + 1]
            and a
            jr nz, .r
            ld a, [rings]
            cp 50
            jr c, .no
.r:         ld a, [P_YSP]
            ld l, a
            ld a, [P_YSP + 1]
            ld h, a
            ld de, $400
            call sle
            ret nc
            xor a                           ; turning Super: held where it is
            ld [sup_jf], a
            ld [SUP_T], a
            ld hl, P_XSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld [P_GSP], a
            ld [P_GSP + 1], a
            inc a
            ld [SUP_ON], a
            ld hl, P_FL
            set 6, [hl]
            call hb_unroll                  ; (upright: the spring's pose, sprite $4A)
            call inv_box
            ld hl, ANI_SPRING1
            call set_ani
            ld a, [bgm_lock]                ; (the music: not in a boss fight)
            and a
            jr nz, .s
            ld [bgm_cnt], a
            ld a, $1D
            call snd_group
            ld hl, $3F
            call snd_play
.s:         ld hl, $AC
            call snd_play
            ld hl, p_sup
            call set_state
            scf
            ret
; turning Super: the owner's sprite sheet's own sequence (Extrachaos97: curled, arms out, the white flash, Super with
; arms out; frames $85-$88, supsheet.py EXTRA), held in the air for 32 steps (about a second) with the sound $AC:
; steps 0-3 curled and 4-15 arms out in Sonic's colours, 16-17 and 19 white, 18 and 20-31 Super. (The NGPC's own
; turning, Boss6_SupRise's palette pattern, flickers blue / yellow / white every step: not used in the levels.)
p_sup:      xor a
            ld hl, P_XSP
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ld a, [SUP_T]
            cp 32
            jr nc, .end
            call sup_seq
            ld a, b
            call sup_pal
            ld hl, SUP_T
            inc [hl]
            jp setup_ani
.end:       call sup_now
            ld hl, ANI_JUMP
            call set_ani
            call hb_roll
            ld hl, p_float
            call set_state
            jp p_float
; the sequence's step A -> C its frame, B its palette set
sup_seq:    ld c, $85
            ld b, 0
            cp 4
            ret c
            inc c
            cp 16
            ret c
            inc b
            inc c
            cp 18
            ret c
            cp 19
            ret z
            inc c
            ret
sup_now:    ld a, 2
            ld [SUP_ON], a
            ld a, 30
            ld [SUP_T], a
            ret
sup_glow:   db 1, 1, 1, 3, 4, 4, 3, 1
; A the palette set (0 Sonic's, 1 Super's, 2 Super's white, 3 / 4 Super's a quarter / half paler) for the next
; V-Blank (bgc.s fd_vbl, fd_f bit 6)
sup_pal:    swap a                          ; (asked for in the high nibble: shown from the step's death_chk on;
            ld b, a                         ;   this stage may run a step ahead of the picture)
            ld hl, SUP_PS
            ld a, [hl]
            and $0F
            or b
            ld [hl], a
            ret
; each step (plr_tail)
sup_step:   ld a, [SUP_ON]
            and a
            ret z
            ld a, [lvl_state]               ; (the act's end: Sonic again; its music is the act's)
            cp 2
            jr nc, sup_norm
            ld a, [SUP_ON]
            dec a
            jr nz, .s
            ld hl, P_STATE                  ; (turning, taken out of it by an object: Super now)
            ld a, [hl+]
            cp low(p_sup)
            jr nz, .now
            ld a, [hl]
            cp high(p_sup)
            jr nz, .now
            ld a, [SUP_T]                   ; (the sequence's frame over the animation's: p_sup's step, counted
            dec a                           ;   on already)
            call sup_seq
            ld a, c
            ld [plr_spr], a
            ld a, [P_SF]                    ; (the sheet's figures upright, mirrored when he faces left: not the
            and $80                         ;   ball's turning flips the jump's script left there)
            ld [plr_spr + 1], a
            ret
.now:       ld a, 1
            call sup_pal
            jr sup_now
.s:         ld a, [g_timer]                 ; (Super's yellow, glowing paler and back every 16 steps: sets 1, 3, 4;
            rrca                            ;   not Plr_CSFrame's flicker of $110 / $111 every step, which shows
            and 7                           ;   a white Sonic every other picture)
            add a, low(sup_glow)
            ld l, a
            ld a, high(sup_glow)
            adc 0
            ld h, a
            ld a, [hl]
            call sup_pal
            call inv_box
            ld hl, SUP_T                    ; a ring off a second
            dec [hl]
            ret nz
            ld [hl], 30
            ld hl, rings
            ld a, [hl+]
            or [hl]
            jr z, sup_off
            dec hl
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl-], a
            or [hl]
            ret nz
; Sonic again (Sonic_RevertToNormal): his palettes, the invincibility's off (unless a monitor's time is left), the
; level music
sup_off:    call sup_norm
            jp restore_bgm
sup_norm:   ld a, [SUP_ON]
            and a
            ret z
            call sup_die
            ld a, [P_INV]
            ld b, a
            ld a, [P_INV + 1]
            or b
            ret nz
            ld hl, P_FL
            res 6, [hl]
            ld a, [P_ATK]                   ; (the invincibility attack box off)
            cp $06
            ret nz
            ld a, [P_ATK + 1]
            cp $C2
            ret nz
            ld hl, P_ATK
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            ret
sup_die:    xor a
            ld [SUP_ON], a
            jp wtr_pal                      ; (Sonic's, under the water its own)
; the ground's speeds for Super Sonic (p_walk_l: HL top, DE acceleration, BC deceleration; speed shoes: DE $40)
sup_acc:    ld a, [SUP_ON]
            cp 2
            ret nz
            ld bc, -$240
            ld a, e
            cp $40
            ld hl, $D55
            ld de, $80
            ret nz
            ld hl, $F00
            ld de, $C0
            ret
; CheckInvinc: invincible with no attack box: the invincibility one (HbAtk_39C206)
inv_box:    ld a, [P_ATK + 2]
            and a
            ret nz
            ld a, $06
            ld [P_ATK], a
            ld a, $C2
            ld [P_ATK + 1], a
            ld a, $39
            ld [P_ATK + 2], a
            ret
hl_bc:      ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ret

; ---- the push boxes' checks (tails.s, bank OBJ2B, for the fixed bank's room): HL the push, E the angle, carry
pbl:        ld hl, pb_lf
            jr pb_fx
pbr:        ld hl, pb_rf
            jr pb_fx
pbd:        ld hl, pb_df
            jr pb_fx
pbu:        ld hl, pb_uf
pb_fx:      ld a, OBJ2B
            call far_call
            ld h, b
            ld l, c
            ret

plr_end:

section wram, $C450
rd_o1:      ds 2
pa_dir:     ds 1
pa_d:       ds 1
pa_p:       ds 3
pa_run:     ds 1
sp_dir:     ds 1
sp_str:     ds 1
jhold:      ds 1
jpress:     ds 1
plr_spr:    ds 2
cs_x:       ds 2
cs_y:       ds 2
scr_x:      ds 2
scr_y:      ds 2
scr_y1:     ds 2
mv_x:       ds 1
mv_y:       ds 1
ac_top:     ds 2
ac_acc:     ds 2
ac_dec:     ds 2
sn_f:       ds 2
sn_s:       ds 2
sn_c:       ds 2
at_x:       ds 2
at_y:       ds 2
ow_cx:      ds 2                            ; (the camera before this step's follow: cam_ow; ends
ow_cy:      ds 2                            ;   at $C47E, coll.s's from $C480)

section bank 1, $7D00                       ; (after the tables: build.py)
; HL = bits 8-23 of DE (|DE| < 512) x sn_f (signed)
smul:       ld a, [sn_f + 1]
            xor d
            ldh [t_sg], a
            bit 7, d
            call nz, neg_de
            ld a, d
            ldh [t_s9], a                   ; (bit 8 of |s|)
            ld a, [sn_f]
            ld l, a
            ld a, [sn_f + 1]
            ld h, a
            call abs_hl
            ld a, h                         ; P = (|s| & 255) x |f| (-> C:H:L), DE = |f| after it
            and a
            jr z, .fs
            ld a, l
            and a
            jr z, .fw
            ld b, e                         ; (8 x 16)
            ld d, h
            ld e, l
            ld hl, 0
            ld c, l
            add hl, hl
            rl c
            sla b
            jr nc, .g0
            add hl, de
            jr nc, .g0
            inc c
.g0:
            add hl, hl
            rl c
            sla b
            jr nc, .g1
            add hl, de
            jr nc, .g1
            inc c
.g1:
            add hl, hl
            rl c
            sla b
            jr nc, .g2
            add hl, de
            jr nc, .g2
            inc c
.g2:
            add hl, hl
            rl c
            sla b
            jr nc, .g3
            add hl, de
            jr nc, .g3
            inc c
.g3:
            add hl, hl
            rl c
            sla b
            jr nc, .g4
            add hl, de
            jr nc, .g4
            inc c
.g4:
            add hl, hl
            rl c
            sla b
            jr nc, .g5
            add hl, de
            jr nc, .g5
            inc c
.g5:
            add hl, hl
            rl c
            sla b
            jr nc, .g6
            add hl, de
            jr nc, .g6
            inc c
.g6:
            add hl, hl
            rl c
            sla b
            jr nc, .g7
            add hl, de
            jr nc, .g7
            inc c
.g7:
            jr .sn
.fs:        ld h, e                         ; (|f| below 256: 8 x 8)
            ld e, l
            ld d, a
            ld l, a
            add hl, hl
            jr nc, .a0
            add hl, de
.a0:
            add hl, hl
            jr nc, .a1
            add hl, de
.a1:
            add hl, hl
            jr nc, .a2
            add hl, de
.a2:
            add hl, hl
            jr nc, .a3
            add hl, de
.a3:
            add hl, hl
            jr nc, .a4
            add hl, de
.a4:
            add hl, hl
            jr nc, .a5
            add hl, de
.a5:
            add hl, hl
            jr nc, .a6
            add hl, de
.a6:
            add hl, hl
            jr nc, .a7
            add hl, de
.a7:
            ld c, 0
            jr .sn
.fw:        ld a, h                         ; (|f| whole: 8 x 8, a byte up)
            ld h, e
            ld e, a
            ld d, 0
            add hl, hl
            jr nc, .b0
            add hl, de
.b0:
            add hl, hl
            jr nc, .b1
            add hl, de
.b1:
            add hl, hl
            jr nc, .b2
            add hl, de
.b2:
            add hl, hl
            jr nc, .b3
            add hl, de
.b3:
            add hl, hl
            jr nc, .b4
            add hl, de
.b4:
            add hl, hl
            jr nc, .b5
            add hl, de
.b5:
            add hl, hl
            jr nc, .b6
            add hl, de
.b6:
            add hl, hl
            jr nc, .b7
            add hl, de
.b7:
            ld c, h
            ld h, l
            ld l, 0
            ld d, e
            ld e, l
.sn:
            ldh a, [t_s9]                   ; + |f| << 8
            and a
            jr z, .s
            ld a, h
            add a, e
            ld h, a
            ld a, c
            adc a, d
            ld c, a
.s:         ldh a, [t_sg]                   ; negative: P = -P (24 bits)
            bit 7, a
            jr z, .r
            ld a, l
            cpl
            add a, 1
            ld l, a
            ld a, h
            cpl
            adc a, 0
            ld h, a
            ld a, c
            cpl
            adc a, 0
            ld c, a
.r:         ld l, h                         ; bits 8-23
            ld h, c
            ret

section hram, $FFA0
r1_l:       ds 1
r1_h:       ds 1
r1_e:       ds 1
t_e:        ds 1
t_sg:       ds 1
t_fx:       ds 1
t_fy:       ds 1
t_sw:       ds 1
t_drew:     ds 1
t_lr:       ds 1
t_a:        ds 1
t_q:        ds 1
t_dir:      ds 1
t_len:      ds 1
t_at:       ds 1
t_s9:       ds 1
w88:        ds 2
w86:        ds 2
f1_l:       ds 1
f1_h:       ds 1
f1_e:       ds 1

section wram, $C47E
sv_px:      ds 2                            ; GetSavedPlrPos's X (sv_py: HRAM)
