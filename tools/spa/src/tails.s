section bank OBJ2B, knux_end
; ---- Sky Chase: Tails's plane (zone_sky_chase.c: TlsPln_SCInit .. TlsPln_FlyOff), our own code from what the
; original's does. The plane's tile map (the NGPC's scroll plane 1) is drawn into the background by the boss
; compositor (boss.s, bow.s: the level's whole map is its arena, colour 0 follows the sky under it), its
; propeller as the map's frames 0-2 (bw_flip bits 1-2); Tails is a sprite. +3C the dip, +3E its target (the
; original's unk_3C / unk_3E); +3A the compositor's "shown" byte (bo_cam), +3B set until the compositor starts.

TP_BOX     = $3DDC9E                ; HbBdy_3DDC9E: the plane's body box
TP_SPR     = $610C                  ; Spr_03BD_610C: Tails in his seat
TP_PAL     = $20D

tsetp:      ld a, OBJ2B
            jp obj_setprg
; the object's word at A -> HL; DE kept
tg16:       push de
            call og16
            pop de
            ret
; the object's word at A = HL
ts16:       ld d, h
            ld e, l
            jp os16

; ---- TlsPln_SCInit: Tails's palette, the sprite's flags, Y under the player's feet
tp_init:    ld hl, TP_PAL
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld a, [PL + $0A]                ; (the player's depth: both made by the game object on the NGPC,
            ld e, a                         ;   so the player stands on it moved a pixel a step, plr.s ride_move)
            ld a, $0A
            call os8
            ld a, [P_HH]
            ld c, a
            ld a, [P_Y]
            sub c
            ld e, a
            ld a, [P_Y + 1]
            sbc 0
            ld d, a
            ld a, $16
            call os16
            ld hl, tp_wait
            call tsetp
; TlsPln_SCWait: the plane and the player held 24 px left of the screen until the level's state is 1 (the card
; gone); then the box, the dip, the compositor (its palettes: SetPaletteList), the player's place, shown
tp_wait:    ld a, [cam_x]                   ; (GetCameraPos: the step before's camera, a pixel left of this one in
            sub $19                         ;   Sky Chase; the port's is held behind the card: card.py SC_CAM)
            ld e, a
            ld a, [cam_x + 1]
            sbc 0
            ld d, a
            ld a, $12
            call os16
            ld a, e
            ld [P_X], a
            ld a, d
            ld [P_X + 1], a
            ld a, [lvl_state]               ; (the port's 0: the play; 2 while the card shows)
            and a
            ret nz
            ld hl, TP_BOX & $FFFF
            ld b, TP_BOX >> 16
            ld a, $2E
            call cc_set3
            ld de, 0
            ld a, $3C
            call os16
            ld de, 0
            ld a, $3E
            call os16
            ld e, $20
            ld a, $3A
            call os8
            ld e, 1                         ; (the compositor started once the card's V-Blank routine has
            ld a, $3B                       ;   given the level's interrupts back: tp_show)
            call os8
            call tp_ppos
            call tp_show
            ld hl, tp_fly
            jp tsetp
; the player's position -> +12, +16
tp_ppos:    ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $12
            call os16
tp_py:      ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, $16
            jp os16
; the player's X -> +12
tp_px:      ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $12
            jp os16

; ---- TlsPln_FlyIn (after TlsPln_LoadTls): in from the left with the player on it, 3 px a step, until 48 px into
; the screen; then the chase (byte_6714 set)
tp_fly:     call tp_lim
            ld de, 3
            ld a, $12
            call kadd16
            ld a, e
            ld [P_X], a
            ld l, a
            ld a, d
            ld [P_X + 1], a
            ld h, a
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
            ld de, $30
            call cps
            push af
            ld de, -20
            ld a, $3C
            call os16
            call tp_sol
            pop af
            ret c
            ld a, 1
            ld [b6714], a
            ld hl, tp_chase
            jp tsetp

; ---- TlsPln_Chase: the plane follows the player across, keeps near below him, dips under him and is flown
; up and down while he stands; at X $E00 the chase's end
tp_chase:   ld de, 0
            ld a, $3E
            call os16
            call tp_px
            call tp_near
            call tp_lim
            ld a, [P_FL]
            bit 1, a
            call z, tp_steer
            call tp_dip
            call tp_sol
            ld a, $12
            call tg16
            ld de, $E00
            call cps
            ret c
            ld hl, tp_chk
            jp tsetp
; TlsPln_ChkStand: once the player has landed, his standing state on the plane (Plr_PlnStand)
tp_chk:     ld a, [P_FL]
            bit 1, a
            jr nz, tp_end
            ld hl, p_plnstd
            ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ld hl, tp_end
            call tsetp
; TlsPln_ToEnd: carried to the height $E8 a pixel a step; at X $EC0 the camera's Y held where it is (its Y
; limits both at the camera's Y, the X limits kept) and the player jumps off (Plr_PlnJumpOff)
tp_end:     call tp_px
            call tp_lim
            ld a, $16
            call tg16
            ld de, $E8
            call cps
            ld de, 0
            jr z, .s
            ld de, 1
            jr c, .s
            ld de, -1
.s:         ld a, $16
            call kadd16
            call tp_dip
            call tp_sol
            ld a, $12
            call tg16
            ld de, $EC0
            call cps
            ret c
            call cam_ny
            ld a, l
            ld [lim_y0], a
            ld [lim_y1], a
            ld a, h
            ld [lim_y0 + 1], a
            ld [lim_y1 + 1], a
            ld hl, lim_en
            set 1, [hl]
            ld hl, p_plnjmp
            ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ld hl, tp_off
            jp tsetp
; TlsPln_FlyOff: off to the right at 5 px a step; once 208 px into the screen the map and its palettes gone
tp_off:     ld de, $500
            ld a, $1A
            call os16
            call obj_addx
            call tp_lim
            call tp_dip
            call o_scr
            ld a, [o_sx]
            ld l, a
            ld a, [o_sx + 1]
            ld h, a
            ld de, $D0
            call cps
            ret c
            ld hl, bo_off
            ld a, BOSSB
            call far_call
            jp obj_kill

; ---- TlsPln_Dip: the dip eased toward its target by at most 2 px a step, the plane moved with it
tp_dip:     ld a, $3C
            call tg16
            ld d, h
            ld e, l
            ld a, $3E
            call tg16
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc d
            ld d, a                         ; DE = target - dip
            ld h, d
            ld l, e
            push de
            ld de, -2
            call cps
            pop de
            jr nc, .a
            ld de, -2
.a:         ld h, d
            ld l, e
            push de
            ld de, 3
            call cps
            pop de
            jr c, .b
            ld de, 2
.b:         push de
            ld a, $3C
            call kadd16
            pop de
            ld a, $16
            jp kadd16
; TlsPln_KeepNear: raised when the player is more than 100 px above it
tp_near:    ld a, $16
            call tg16
            ld a, [P_Y]
            sub l
            ld l, a
            ld a, [P_Y + 1]
            sbc h
            ld h, a
            push hl
            ld de, 101
            call cps
            pop hl
            ret c
            ld de, -100
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            jp kadd16
; TlsPln_Steer (the player on the ground): not on the plane, X += 1/256 (Obj_AddSpeedX); on it, the dip's
; target -20, up / down on the pad fly it up / down 2.5 px a step, no lower than $58
tp_steer:   call cc_on
            jr c, .on
            ld de, 1
            ld a, $1A
            call os16
            jp obj_addx
.on:        ld de, -20
            ld a, $3E
            call os16
            ld a, [jhold]
            ld de, $280
            bit 0, a
            jr nz, .m
            bit 1, a
            ret z
            ld de, -$280
.m:         ld a, $1C
            call os16
            ld de, 0
            ld a, $1A
            call os16
            call obj_addspd
            ld a, $16
            call tg16
            ld de, $58
            call cps
            ret nc
            ld hl, $58
            ld a, $16
            jp ts16
; DoYLimit240
tp_ylim:    ld a, $16
            call tg16
            ld de, $F1
            call cps
            ret c
            ld hl, $F0
            ld a, $16
            jp ts16
; TlsPln_Solid: within its height, solid on top for the player (its box 13 px below the position)
tp_sol:     call tp_ylim
            ld de, -13
            ld a, $16
            call kadd16
            ld a, 1
            call pb_add
            ld de, 13
            ld a, $16
            jp kadd16
; TlsPln_LimDraw: the height limit, then shown (the propeller's frame with it)
tp_lim:     call tp_ylim
; TlsPln_Show: the compositor's map at the plane (SetCameraLock A $30, C 2: the build's), the propeller's frame
; for GlobalTimer (Propl_TMapList: frames 0, 0, 1, 2), Tails's sprite
tp_show:    ld a, $3B
            call og8
            and a
            jr z, .cam
            ldh a, [bo_v]                   ; (card.s: the card's V-Blank hook goes with bo_v at 0)
            and a
            jr nz, .spr
            ld e, a
            ld a, $3B
            call os8
            ld hl, bo_init                  ; (its map placed as +3A says: bo_cam)
            ld a, BOSSB
            call far_call
            jr .frm
.cam:       ld hl, bo_cam
            ld a, BOSSB
            call far_call
.frm:
            ld a, [g_timer]
            and 3
            jr z, .f
            dec a
.f:         add a, a
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld a, [bw_flip]
            and 1
            or b
            ld [bw_flip], a
            ld a, 4
            ldh [rSVBK], a
.spr:       call o_scr
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            ld de, TP_SPR
            jp o_putspr
; ---- Sky Chase's flying badniks (badniks.c Obj65_* Nebula, Obj66_* Balkiry, DoFlyBadnikFrm, SetObjScrX) and its
; ring (zone_sky_chase.c Obj67_*). +40 / +41 the margins off the screen (Obj_ChkOffScrn), +3E the screen X
; (SetObjScrX), +42 the Nebula's bomb dropped / the Balkiry's speed-up (word), +44 the Balkiry's kind
SCRINGS    = $3E291E                ; RingSprFrmList: the ring's 4 frames
SCRINGBOX  = $3E29DE                ; HbBdy_3E29DE
BLKDIVE    = $3E2D4A                ; AniScr_3E2D4A: the Balkiry attacking
; SetObjScrX: +3E = the object's X on the screen
sc_scrx:    call o_scr
            ld a, [o_sx]
            ld e, a
            ld a, [o_sx + 1]
            ld d, a
            ld a, $3E
            jp os16
; Obj_ChkOffScrn with the margins A (x), C (y) (ChkPosOffScrn: the step before's camera): carry when off; sc_off32: 32 px both
sc_off32:   ld a, $20
            ld c, a
sc_off:     ld b, a
            push bc
            ld a, $12                       ; X - camera + margin >= 2 margin + 160 (unsigned): off
            call og16
            ld a, [ncam_x]
            ld e, a
            ld a, [ncam_x + 1]
            ld d, a
            pop bc
            push bc
            ld c, b
            call .d
            pop bc
            ret c
            ld a, $16
            call og16
            ld a, [ncam_y]
            ld e, a
            ld a, [ncam_y + 1]
            ld d, a
            ld b, $98                       ; (Y: 2 margin + 152)
            jr .d2
.d:         ld b, $A0                       ; (X: 2 margin + 160)
.d2:        ld a, l                         ; HL - DE + C (16 bits) vs 2 C + B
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
            add a, b
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            ld a, l                         ; carry: HL >= DE (unsigned)
            sub e
            ld a, h
            sbc d
            ccf
            ret
; Obj_OffScrnLeft: carry when out of the objects' range or 40 px or more left of the screen
sc_offl:    call obj_blk
            ret c
            ld a, $12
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
            ld de, $28
            add hl, de
            bit 7, h
            scf
            ret nz
            and a
            ret
; gone: its level slot, its palettes (KilledObjState)
sc_gone:    call obj_deact_gone
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            jp obj_kill
; DoFlyBadnikFrm
sc_frm:     ld a, $41
            call og8
            ld c, a
            ld a, $40
            call og8
            call sc_off
            jr c, .left
            call o_anim
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .h
            call o_atkby
            jp c, badnik_destroy
.h:         ld a, $32
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            call nz, o_hurt
.left:      call sc_offl
            ret nc
            jr sc_gone
; HL = the player's X - the object's X + DE
sc_pdx:     push de
            ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld l, a
            ld a, [P_X + 1]
            sbc h
            ld h, a
            pop de
            add hl, de
            ret

; ---- Obj65: the Nebula
ngp_3E22CA: ld hl, $89
            ld a, 1
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            ld e, 0
            ld a, $42
            call os8
            ld e, $0B
            ld a, $40
            call os8
            ld a, $41
            call os8
            ld hl, .wait
            call tsetp
.wait:      ld a, $16                       ; Obj65_WaitPlr: the player level with or above it (PosY <= the
            call og16                       ;   player's, unsigned) within 64 px across: floats up
            ld a, [P_Y]
            sub l
            ld a, [P_Y + 1]
            sbc h
            jr c, .bomb
            ld de, $41
            call sc_pdx
            ld de, -$82
            add hl, de
            jr c, .bomb
            ld de, $180
            ld a, $1C
            call os16
            ld de, 0
            ld a, $1A
            call os16
            ld hl, .float
            call tsetp
.float:     call sc_scrx                    ; Obj65_Float: rises slower each step, then sinks at up to 1.5 px
            ld de, -4
            ld a, $1C
            call kadd16
            bit 7, d                        ; (D:E < -$180: -$180)
            jr z, .f1
            ld a, e
            sub low(-$180)
            ld a, d
            sbc high(-$180)
            jr nc, .f1
            ld de, -$180
            ld a, $1C
            call os16
.f1:        call obj_addspd
.bomb:      ld a, $42                       ; Obj65_ChkBomb: once, on the screen and the player within 28 px
            call og8
            and a
            jp nz, sc_frm
            call o_scr
            ld a, [o_sy + 1]
            and a
            jp nz, sc_frm
            ld a, [o_sy]
            cp $98
            jp nc, sc_frm
            ld de, $1C
            call sc_pdx
            ld a, h
            and a
            jp nz, sc_frm
            ld a, l
            cp $38
            jp nc, sc_frm
            ld hl, nb_drop                  ; (the bomb: objs.s)
            ld a, OBJB
            call far_call
            ld e, 1
            ld a, $42
            call os8
            ld hl, $BC
            call snd_play
            jp sc_frm

; ---- Obj66: the Balkiry (entry +6: its kind)
ngp_3E2B9E: ld hl, $C1
            ld a, 1
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, $1F9C
            ld a, $0E
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld a, $42
            call os16
            ld de, -$100
            ld a, $1A
            call os16
            call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $44
            call os8
            ld e, $14
            ld a, $40
            call os8
            ld e, $0C
            ld a, $41
            call os8
            ld hl, .wait
            call tsetp
.wait:      call o_scr                      ; Obj66_WaitScr: under 180 px from the screen's left: flies (next step)
            ld a, [o_sx + 1]
            and a
            ret nz
            ld a, [o_sx]
            cp $B4
            ret nc
            ld hl, .fly
            jp tsetp
.fly:       call sc_scrx                    ; Obj66_Fly: speeding up by +42 to at most 3 px a step
            ld a, $42
            call og16
            ld d, h
            ld e, l
            ld a, $1A
            call kadd16
            bit 7, d
            jr z, .f1
            ld a, e                         ; (D:E <= -$300: -$300)
            sub low(-$2FF)
            ld a, d
            sbc high(-$2FF)
            jr nc, .f1
            ld de, -$300
            ld a, $1A
            call os16
.f1:        call obj_addspd
            ld a, $44
            call og8
            cp 4
            jp nc, sc_frm
            ld b, a
            ld a, $3E                       ; (all kinds: under 136 px from the screen's left)
            call og8
            cp $88
            jp nc, sc_frm
            ld de, $FF80
            ld a, $42
            call os16
            ld e, 4
            ld a, $44
            call os8
            ld a, b
            and a
            jp z, sc_frm                    ; Obj66_Dash
            dec a
            ld de, -$100
            jr z, .dive                     ; Obj66_DashDown
            dec a
            ld de, $100
            jr z, .dive                     ; Obj66_DashUp
            ld a, $16                       ; Obj66_DashAim: dy = the player's Y - its own
            call og16
            ld a, [P_Y]
            sub l
            ld l, a
            ld a, [P_Y + 1]
            sbc h
            ld h, a
            ld de, $18                      ; dy < -$18: down; dy <= $18: level; else up
            add hl, de
            ld de, -$100
            bit 7, h
            jr nz, .dive
            ld de, -$31
            add hl, de
            ld de, $100
            jr c, .dive
            ld de, 0
            ld a, $1C
            call os16
            jp sc_frm
.dive:      ld a, $1C
            call os16
            ld hl, BLKDIVE & $FFFF
            ld b, BLKDIVE >> 16
            call o_script
            jp sc_frm

; ---- Obj67: the Sky Chase ring
ngp_3E292E: ld e, $3C
            ld a, $3E
            call os8
            ld hl, $1B
            xor a
            call o_pal
            ld hl, 0
            ld b, 0
            ld a, $32
            call cc_set3
            ld hl, SCRINGBOX & $FFFF
            ld b, SCRINGBOX >> 16
            ld a, $2E
            call cc_set3
            ld e, $10
            ld a, $14
            call os8
            ld hl, .run
            call tsetp
; (a dozen of these at once, standing still: the tests that cannot come out otherwise left out. DE = X - the
; camera's X: from -40 to 175 inside the objects' range and not gone; from 176 on only the range to test, the
; player is not that far right; and the touch only within 64 px of the player: his body and the ring are smaller)
.run:       ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [ncam_x]
            ld c, a
            ld a, [hl+]
            ld b, a
            sub c
            ld e, a
            ld a, [ncam_x + 1]
            ld c, a
            ld a, [hl]
            sbc c
            jr z, .xp
            bit 7, a
            jr z, .xr
            inc a
            jr nz, .slow
            ld a, e
            cp 256 - 40
            jr c, .slow
            jr .xok
.xp:        ld a, e
            cp 176
            jr c, .xok
.xr:        ld a, [ob_x1]                   ; right of the screen: still in range?
            ld c, a
            ld a, b
            sub c
            ld a, [ob_x1 + 1]
            ld c, a
            ld a, [hl]
            sbc c
            ret c
            jp sc_gone
.xok:       ld a, [P_X]                     ; X - the player's + 64: below 128
            ld c, a
            ld a, b
            sub c
            ld b, a
            ld a, [P_X + 1]
            ld c, a
            ld a, [hl+]
            sbc c
            ld d, a
            ld a, b
            add a, 64
            ld b, a
            ld a, d
            adc a, 0
            jr nz, .ndr
            bit 7, b
            jr nz, .ndr
            inc hl
            inc hl
            ld a, [P_Y]
            ld c, a
            ld a, [hl+]
            sub c
            ld b, a
            ld a, [P_Y + 1]
            ld c, a
            ld a, [hl]
            sbc c
            ld d, a
            ld a, b
            add a, 64
            ld b, a
            ld a, d
            adc a, 0
            jr nz, .ndr
            bit 7, b
            jr nz, .ndr
.slow:      call sc_offl
            jp c, sc_gone
            ld a, $2E
            call ozf
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .draw
            call o_touch
            jr c, .got
.ndr:       ld a, e                         ; (left of the screen's margin of 16: not drawn)
            add a, 16
            cp 192
            ret nc
.draw:      ld a, $10
            ld c, a
            call sc_off
            ret c
            ld a, [g_timer]                 ; its frame by GlobalTimer, a new one each 4 steps
            and $0C
            rrca
            rrca
            ld hl, SCRINGS & $FFFF
            ld b, SCRINGS >> 16
            call o_ptr4
            push hl
            call o_scr
            ld a, $27
            call og8
            ld c, a
            ld a, $14
            call og8
            pop de
            jp o_putspr
.got:       ld hl, 1
            call add_rings
            ld hl, $9A
            call snd_play
            xor a
            call pal_rem
            call obj_deact_gone
            ld hl, ring_sparkle
            ld a, OBJB
            jp far_call
; ---- the scene before Sky Chase's plane (knux.s sc_main)
; TailsCutscn_Main (TlsPln_Init): Tails's palette, the sprite's flags; the compositor's map (tp_show)
sc_pln:     ld hl, TP_PAL
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld e, $20
            ld a, $3A
            call os8
            ld e, 1
            ld a, $3B
            call os8
            ld hl, sc_plw
            call tsetp
; (not shown while the screen fades in: the original's plane shows two steps after the punch, the step after the
; player's Plr_SCPunched)
sc_plw:     ld a, [P_STATE]
            cp low(p_scfall)
            ret nz
            ld a, [P_STATE + 1]
            cp high(p_scfall)
            ret nz
            ld hl, sc_fly
            jp tsetp
; TailsCut_Fly: at screen X $50, Y $4C until the scene's step 9, then at the player's place (GetPlayerPos); the
; compositor's map there (TlsPln_Show's: plane 1's camera from the place), Tails's sprite, the propeller
sc_fly:     ld bc, $50
            ld de, $4C
            ld a, [P_PRM]
            cp 9
            jr c, .p
            ld a, [sc_sx + 1]
            ld c, a
            ld a, [sc_sx + 2]
            ld b, a
            ld a, [sc_sy + 1]
            ld e, a
            ld a, [sc_sy + 2]
            ld d, a
.p:         push de
            ld a, [cam_x]                   ; X = the camera + x
            add a, c
            ld l, a
            ld a, [cam_x + 1]
            adc a, b
            ld h, a
            ld a, $12
            call ts16
            pop de
            call sc_ly
            ld a, $16
            call ts16
            jp tp_show
; HL = the level Y at screen y DE (height - 1 - cam_y - y)
sc_ly:      ld a, [lv_h]
            sub 1
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, [cam_y]
            ld c, a
            ld a, [cam_y + 1]
            ld b, a
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ret
; ---- the push boxes' checks (from oapi.s for the fixed bank's room): coll.s c_none by c_kind, plr.s pbl / pbr / pbd /
; pbu; through far_call (HL comes back in BC: pb_far, pb_*f)
pb_go:      ld a, [c_kind]
            dec a
            jp z, pb_l
            dec a
            jp z, pb_r
            dec a
            jp z, pb_d
            jp pb_u
pb_far:     call pb_go
            jr pb_hb
pb_lf:      call pb_l
            jr pb_hb
pb_rf:      call pb_r
            jr pb_hb
pb_df:      call pb_d
            jr pb_hb
pb_uf:      call pb_u
pb_hb:      ld b, h
            ld c, l
            ret
; the checks: position (pb_x, pb_y) -> HL = the push (0: none), E = the angle; carry when one;
; pb_u also gives the object stood on (pb_obj)
pb_ld:      ld a, [pb_n]                    ; -> B records, HL the first
            ld b, a
            ld hl, pb_list
            ret
pb_nx:      ld de, 11
            add hl, de
            ret
; [HL] (16 bits) -> DE; HL kept
pb_w:       push hl
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop hl
            ret
; y0 <= pb_y <= y1 for the record HL (carry: outside)
pb_yin:     push hl
            ld de, 6                        ; y0 > y: no
            add hl, de
            call pb_w
            ld a, [pb_y]
            ld l, a
            ld a, [pb_y + 1]
            ld h, a
            call cps
            pop hl
            ret c
            push hl
            inc hl
            inc hl
            inc hl
            inc hl
            call pb_w                       ; y1 < y: no
            ld h, d
            ld l, e
            ld a, [pb_y]
            ld e, a
            ld a, [pb_y + 1]
            ld d, a
            call cps
            pop hl
            ret
; x0 <= pb_x <= x1 (carry: outside)
pb_xin:     push hl
            call pb_w                       ; x0 > x: no
            ld a, [pb_x]
            ld l, a
            ld a, [pb_x + 1]
            ld h, a
            call cps
            pop hl
            ret c
            push hl
            inc hl
            inc hl
            call pb_w
            ld h, d
            ld l, e
            ld a, [pb_x]
            ld e, a
            ld a, [pb_x + 1]
            ld d, a
            call cps
            pop hl
            ret
; DE = the edge, BC = the position: carry when edge - 16 < pos <= edge (DE, BC kept)
pb_near:    push hl
            push de
            ld h, d
            ld l, e
            ld d, b
            ld e, c
            call cps                        ; edge < pos: no
            pop de
            jr c, pb_nn
            ld a, e
            sub 16
            ld l, a
            ld a, d
            sbc 0
            ld h, a
            push de
            ld d, b
            ld e, c
            call cps                        ; edge - 16 < pos
            pop de
            pop hl
            ret
pb_nn:      pop hl
            and a
            ret
; DE = the edge, BC = the position: carry when edge <= pos < edge + 16 (DE, BC kept)
pb_nearlo:  push hl
            ld h, b
            ld l, c
            call cps                        ; pos < edge: no
            jr c, pb_nn
            push de
            ld a, e
            add a, 16
            ld e, a
            ld a, d
            adc a, 0
            ld d, a
            call cps                        ; pos < edge + 16
            pop de
            pop hl
            ret
; HL = DE - BC + A (A: +1 / -1 as $01 / $FF)
pb_res:     ld l, a
            rla
            sbc a, a
            ld h, a
            add hl, de
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            ret

; sub_39BF02 (left: bit 2): HL = x0 - x - 1, E = $40
pb_l:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 2, [hl]
            pop hl
            jr z, .n
            call pb_yin
            jr c, .n
            call pb_w                       ; x0
            ld a, [pb_x]
            ld c, a
            ld a, [pb_x + 1]
            ld b, a
            push bc
            call pb_nearlo                  ; (x0 <= x < x0 + 16)
            pop bc
            jr nc, .n
            ld a, $FF
            call pb_res
            ld e, $40
            scf
            ret
.n:         call pb_nx
            jr .l
pb_no:      ld hl, 0
            and a
            ret
; sub_39BEBF (right: bit 3): HL = x1 - x + 1, E = $C0
pb_r:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 3, [hl]
            pop hl
            jr z, .n
            call pb_yin
            jr c, .n
            push hl
            inc hl
            inc hl
            call pb_w                       ; x1
            pop hl
            ld a, [pb_x]
            ld c, a
            ld a, [pb_x + 1]
            ld b, a
            push bc
            call pb_near                    ; (x1 - 16 < x <= x1)
            pop bc
            jr nc, .n
            ld a, 1
            call pb_res
            ld e, $C0
            scf
            ret
.n:         call pb_nx
            jr .l
; sub_39BF45 (down onto the bottom: bit 1): HL = y0 - y - 1, E = $80
pb_d:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 1, [hl]
            pop hl
            jr z, .n
            call pb_xin
            jr c, .n
            push hl
            ld de, 6
            add hl, de
            call pb_w                       ; y0
            pop hl
            ld a, [pb_y]
            ld c, a
            ld a, [pb_y + 1]
            ld b, a
            push bc
            call pb_nearlo                  ; (y0 <= y < y0 + 16)
            pop bc
            jr nc, .n
            ld a, $FF
            call pb_res
            ld e, $80
            scf
            ret
.n:         call pb_nx
            jr .l
; sub_39BF88 (onto the top: bit 0): HL = y1 - y + 1, E = 0, pb_obj = the object
pb_u:       call pb_ld
            ld a, b                         ; (the count in pb_k: B is used for the position)
            inc a
            ld [pb_k], a
.l:         ld a, [pb_k]
            dec a
            ld [pb_k], a
            jr z, pb_no
            push hl
            ld de, 10
            add hl, de
            bit 0, [hl]
            pop hl
            jr z, .n
            call pb_xin
            jr c, .n
            push hl
            inc hl
            inc hl
            inc hl
            inc hl
            call pb_w                       ; y1
            pop hl
            ld a, [pb_y]
            ld c, a
            ld a, [pb_y + 1]
            ld b, a
            push bc
            call pb_near                    ; (y1 - 16 < y <= y1)
            pop bc
            jr nc, .n
            push hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .o
            inc h
.o:         ld a, [hl+]
            ld [pb_obj], a
            ld a, [hl]
            ld [pb_obj + 1], a
            pop hl
            ld a, 1
            call pb_res
            ld e, 0
            scf
            ret
.n:         call pb_nx
            jr .l


; ---- CheckBGDeath (with CheckBG1, CheckBG2): walls or solid objects pushing into the player from both sides,
; or from above and below, at once: death 2 (plr.s death_chk: the death sound, dead). Not on a path. Called
; by far_call from the player's checks, before the push boxes are cleared. Above first, then the right (mostly
; free: nothing more to look at then)
bg_death:   ld a, [death]
            and a
            ret nz
            ld a, [P_STATE]
            cp low(p_pathr)
            jr nz, .c
            ld a, [P_STATE + 1]
            cp high(p_pathr)
            ret z
.c:         ld a, [pb_n]                    ; only where the terrain alone can (a bit a block, worked out by
            and a                           ;   crush.py: $7000 in the level's header bank) or by a solid object
            jr z, .t
            call .near
            jr c, .go
.t:         ld a, [lv_h]                    ; the block row: (height - 1 - Y) >> 5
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
            ret c                           ; (outside the level: no terrain)
            ld a, l
            and $E0                         ; HL = $7000 + 32 row + (X >> 8)
            ld l, a
            ld a, h
            add a, $70
            ld h, a
            ld a, [P_X + 1]
            cp 32
            ret nc
            add a, l
            ld l, a
            call rd_lvl
            and a
            ret z
            ld c, a
            ld a, [P_X]
            swap a                          ; (bit (X >> 5) & 7)
            rrca
            and 7
            ld b, a
            ld a, c
            jr z, .b0
.b:         rrca
            dec b
            jr nz, .b
.b0:        rrca
            ret nc
.go:        ld a, [P_HH]                    ; the ceiling: Y + radius + 1 down, at X +- radius
            inc a
            ld e, a
            ld d, 0
            ld a, 3
            call .pair
            jr z, .w
            push hl
            ld a, [P_HH]                    ; the floor: Y - radius - 1 up
            cpl
            ld e, a
            ld d, $FF
            ld a, 4
            call .pair
            pop de
            call nz, .two
.w:         ld a, [P_HW]                    ; the right wall: X + radius + 1 to the left, at Y +- radius
            inc a
            ld c, a
            ld b, 0
            ld a, 1
            call .pairh
            ret z
            push hl
            ld a, [P_HW]                    ; the left one
            cpl
            ld c, a
            ld b, $FF
            ld a, 2
            call .pairh
            pop de
            ret z
.two:       add hl, de                      ; (both push: dead unless they are the same)
            ld a, h
            or l
            ret z
            ld a, 2
            ld [death], a
            ret
; carry: a solid object's box within 16 pixels of the player each way
.near:      ld b, a
            ld hl, pb_list
.nl:        push bc
            push hl
            ld a, [P_X]
            ld c, a
            ld a, [P_X + 1]
            ld b, a
            call .low                       ; (x0, x1)
            call nc, .high
            jr c, .nn
            ld a, [P_Y]
            ld c, a
            ld a, [P_Y + 1]
            ld b, a
            call .high                      ; (y1, y0)
            call nc, .low
.nn:        pop hl
            pop bc
            ccf
            ret c
            ld de, 11
            add hl, de
            dec b
            jr nz, .nl
            and a
            ret
.low:       ld de, 16                       ; [HL+] a low end: carry BC + 16 < it
            jr .n1
.high:      ld de, -16                      ; [HL+] a high end: carry BC - 16 >= it
            call .n1
            ccf
            ret
.n1:        ld a, [hl+]
            ld [pt_buf], a
            ld a, [hl+]
            push hl
            push af
            ld h, d
            ld l, e
            add hl, bc
            pop af
            ld d, a
            ld a, [pt_buf]
            ld e, a
            call cps
            pop hl
            ret
; the check A (coll.s chk1-chk4, 8 pixels) at X +- radius, Y + DE (.pair) / X + BC, Y +- radius (.pairh)
; -> HL the further push (1, 3: the least, 2, 4: the greatest), Z none
.pair:      ld [pt_buf], a
            push de
            ld a, [P_HW]
            ld c, a
            ld b, 0
            call .one
            pop de
            push hl
            ld a, [P_HW]
            cpl
            inc a
            ld c, a
            ld b, $FF
            jr .sec
.pairh:     ld [pt_buf], a
            push bc
            ld a, [P_HH]
            ld e, a
            ld d, 0
            call .one
            pop bc
            push hl
            ld a, [P_HH]
            cpl
            inc a
            ld e, a
            ld d, $FF
.sec:       call .one
            pop de
            ld a, [pt_buf]
            rrca
            jr c, .min
            call cps                        ; (HL < DE: DE)
            jr nc, .z
            jr .de
.min:       call cps
            jr c, .z
.de:        ld h, d
            ld l, e
.z:         ld a, h
            or l
            ret
.one:       call cpos
            ld a, 8
            ldh [c_n], a
            ld a, [pt_buf]
            dec a
            jp z, chk1
            dec a
            jp z, chk2
            dec a
            jp z, chk3
            jp chk4

oam_init_b: ld hl, .code
            ld de, hram_dma
            ld b, .end - .code
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld hl, OAMBUF
            ld bc, 160
            call memclr
            ld a, $80                       ; OBJ palettes 0-3: Sonics (objs.s son_pals)
            ldh [rOCPS], a
            ld hl, .pal
            ld b, 32
.p:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .p
            ld a, $FF
            ld [spr_cur], a
            ld [spr_cur + 1], a
            ld a, 2                         ; (and the picture between: main.s pres_mid; after the
            ldh [rSVBK], a                  ;   palettes, which are written in the V-Blank)
            ld hl, OAMMID
            ld bc, 160
            call memclr
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [so_mid], a
            ldh [pres_f], a
            ret
.code:      ld a, high(OAMBUF)              ; (hram_dma + 2: the page in A)
            di                              ; (no interrupt while the DMA runs: ROM unreadable)
            ldh [rDMA], a
            ld a, 40
.w:         dec a
            jr nz, .w
            reti
.end:
.pal:       incbin_bytes SON_PALS

tails_end:

; the next step's part of the level drawn in this step's spare time (game.s, after pre_run: the camera is the next
; step's by then): the columns and rows it still lacks, if all of them fit before the step's V-Blank. The next
; step's scroll stage then has nothing to do. (Not during the act's results, which draw in the spare time.)
; A step that ran over its V-Blank by less than a frame (game.s game_loop): the next one begins at once on the same
; clock, so the game keeps its pace, and the V-Blank in the middle of it does the late step's V-Blank work and shows
; its picture (late_pres; in_step 2 till then): the picture between is left out instead of a frame lost. Not
; behind a level's black start, in fades, cards, results and deaths, nor with Start down (the pause). -> NZ: done
late_chk:   ld a, T_PROF + T_SAMP
            and a
            jr nz, .no
            ldh a, [vbl_last]
            add a, 2
            ld b, a
            ldh a, [vbl_cnt]
            cp b
            jr nz, .no
            ldh a, [rLY]
            sub WV_LN
            cp 138 - WV_LN
            jr nc, .no
            ldh a, [lv_dark]
            ld c, a
            ldh a, [fd_f]
            or c
            ld c, a
            ldh a, [rs_mc]
            or c
            ld hl, cd_on
            or [hl]
            ld hl, death
            or [hl]
            ld hl, pz_req
            or [hl]
            ld c, a
            ldh a, [bo_v]
            and $80
            or c
            jr nz, .no
            ldh a, [rP1]                    ; (kept: pause.s pz_pad)
            and $30
            ld e, a
            ld a, $10
            ldh [rP1], a
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ldh a, [rP1]
            ld c, a
            ld a, e
            ldh [rP1], a
            bit 3, c
            jr z, .no
            ld a, [pre_f]
            and a
            call z, pres_snap
            di
            ldh a, [vbl_cnt]
            cp b
            jr nz, .ne
            ldh [vbl_last], a
            ld a, 2
            ldh [in_step], a
            ei
            ld hl, late_n
            inc [hl]
            and a
            ret
.ne:        ei
.no:        xor a
            ret
; (main.s vbl_isr through late_v, which keeps cur_rb and the WRAM / VRAM banks) the V-Blank work of game.s game_loop. The step's
; own picture; with a boss in the background, whose map only goes up now, the picture between
late_pres:  ldh a, [cur_rbh]
            push af
            ldh a, [hbank]
            push af
            ld a, OBJ2B
            ldh [hbank], a
            ldh [cur_rb], a
            xor a
            ldh [cur_rbh], a
            ld a, 1
            ldh [rSVBK], a
            xor a
            ldh [in_step], a
            ldh [pres_f], a
            call hd_pause
            call spr_lat                    ; (Sonic's tiles; held: the picture stays)
            jr nz, .h
            ld de, ps_sc
            ldh a, [bo_v]
            rra
            jr c, .b
            call hram_dma
            ld de, ps_sc + 2
            jr .s
.b:         ld a, 2
            ldh [rSVBK], a
            ld a, high(OAMMID)
            call hram_dma + 2
            ld a, 1
            ldh [rSVBK], a
.s:         ldh a, [bo_shk]
            ld b, a
            ld a, [de]
            ldh [rSCX], a
            inc de
            ld a, [de]
            add a, b
            ldh [rSCY], a
            ld a, [ps_sc + 2]
            ldh [full_scx], a
            ld a, [ps_sc + 3]
            add a, b
            ldh [full_scy], a
.h:         call pal_vbl
            ld a, [bgc_pend]
            and a
            call nz, bgc_go
            call fl_mid
            call hd_resume
            call map_copy
            call rw_arm
            pop af
            ldh [hbank], a
            pop af
            ldh [cur_rbh], a
            ld hl, sp + 5                   ; (the VRAM bank main.s bv_go puts back: the running map copy's, not the
            ldh a, [rVBK]                   ;   interrupted code's: the H-Blank DMA writes to the bank selected)
            ld [hl], a
            ret
SA_LN       = 64                            ; (the lines of the frame one takes, at most)
sc_ahd:     ld a, [co_st]                   ; (the player's stage made, all of it)
            and a
            ret nz
            ld a, [pre_f]
            and a
            ret z
            ldh a, [rs_mc]
            and a
            ret nz
            ld a, [cur_level]               ; (Chaotic Space's map is whole)
            cp 13 - LVL_BASE
            ret z
            call cam_cells
            ld a, [cx]
            ld hl, dc0
            call .d
            ld b, a
            ld a, [cy]
            ld hl, dr0
            call .d
            add a, b
            ret z
            ld b, a
            ldh a, [vbl_last]
            ld c, a
            ldh a, [vbl_cnt]
            sub c
            jr z, .go                       ; (its first frame)
            dec a
            ret nz
            ldh a, [rLY]
            cp 144
            jr nc, .go                      ; (the V-Blank in the middle of it)
.l:         add a, SA_LN
            ret c
            cp 143
            ret nc
            dec b
            jr nz, .l
.go:        ld hl, scroll_cells
            ld a, OBJ2B
            jp far_call
.d:         sub [hl]                        ; (|A - (HL)|: a few)
            bit 7, a
            ret z
            cpl
            inc a
            ret
