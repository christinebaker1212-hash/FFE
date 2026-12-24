section bank CHAOSB, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: Chaotic Space (level 13), our own code from what the original's
; LvlCS_*, b7_*, Plr_CS* and CS_* do (zone_chaotic_space.c, boss_chaotic_space.c, player_scenes.c). The level is a
; space map on the NGPC's scroll plane 2 that repeats, the boss's mech a map on plane 1, everything else objects. Here
; (chaos.py) the space's 32 x 32 cells stay in the background map (only SCX / SCY move: nothing is drawn), and the mech
; is drawn over it cell by cell each step, its tiles from ROM; two of the space's palettes are reloaded in line
; interrupts as its colour bands come. WRAM 0 (the push boxes' list, which this level has none of):
CSV        = pb_list
cs_vx      = CSV + 0                ; (2) word_67DC: the view's X (objects are placed with it: scam_x)
cs_vt      = CSV + 2                ; (2) word_67DE: its left limit
cs_ve      = CSV + 4                ; (2) word_67E0: its right limit, drawn on by the boss
cs_cf      = CSV + 6                ; the space's X fraction (the space moves 1/2 px a step more than the view)
cs_act     = CSV + 7                ; PlayerAction
cs_st      = CSV + 8                ; the player's state (cp_tab)
cs_fol     = CSV + 9                ; the view follows the player
cs_an      = CSV + 10               ; the player's new animation (cp_anis' number + 1; 0 none)
cs_bx      = CSV + 11               ; (2, 2) the boss's X, Y
cs_by      = CSV + 13
cs_bsp     = CSV + 15               ; the boss's X speed is not 0 (word_676E)
cs_hits    = CSV + 16               ; byte_6792: the hits left
cs_h42     = CSV + 17               ; byte_6796: the hit's flashing
cs_h43     = CSV + 18               ; byte_6797: it cannot be hit
cs_h3f     = CSV + 19               ; the boss is not flashing (0: the gun and the launcher start over)
cs_clr     = CSV + 20               ; the act cleared (byte_67D3)
cs_pf      = CSV + 21               ; the player's sprite flags ($18, $10 behind); cs_hid: not shown this step
cs_hid     = CSV + 22
cs_on      = CSV + 23               ; the mech's palettes and the line interrupts on (cs_build)
cs_req     = CSV + 24               ; the mech shown
cs_np      = CSV + 25               ; its runs of cells in the mirror (CS_SV)
cs_fl      = CSV + 26               ; the fade's level the band colours have
cs_cy      = CSV + 27               ; the cycled palette
cs_pch     = CSV + 28               ; the mech's palettes changed (cb_pal)
cs_ylo     = CSV + 29               ; the camera's low limit (Y)
cs_ovx     = CSV + 30               ; the view's X (low) a step ago
cs_sx      = CSV + 31               ; (2, 2) the mech's place on the screen
cs_sy      = CSV + 33
cs_lt      = CSV + 35               ; (2) the last picture's place against the space (cs_build)
cs_goal    = CSV + 37               ; (2) the boss's +3C: the limit's goal
cs_tgt     = CSV + 39               ; (2) its +3A
cs_t       = CSV + 41               ; scratch (16)
cs_ls      = CSV + 57               ; the level object's state's timer (2)
cs_bob     = CSV + 59               ; the boss object; at the end the results' (csend.s)
ce_md      = CSV + 61               ; what cs_build draws: 0 the mech, 1 the results' words, 3 Tails's plane
ce_em      = CSV + 62               ; the emeralds called (cp_e10)
; WRAM 7: BOW + $20 the routines called with it mapped (cs_ram), the line interrupts' records (a page's first half: 8
; of 16 bytes: n, n x (BCPS, the colour), .., +15 the lines to the next), the colours they are made of (CS_EVD), the
; object palettes 1-3 to load
CS_EVT     = $DD80
CS_OBP     = $DDD8
CS_OBD     = $DDF0                  ; (CS_OBP to be loaded)
; WRAM 1 (the cells' tile cache elsewhere: this level has no cells): the mech's runs in the mirror (address, count), the
; map without it (with the fight's two background palettes)
CS_SV      = $D000
CS_MAPT    = $D800                  ; (the mirror's address with bit 4 of the high byte set)
CS_MAPA    = $DC00
CS_ATT     = $D400                  ; (its attributes as they are in the level)

; the player's states (cp_tab)
CP_WAIT    = 0
CP_IN      = 1
CP_FLY0    = 2
CP_FLY     = 3
CP_DASH0   = 4
CP_DASH    = 5
CP_HURT0   = 6
CP_HURT    = 7
CP_KNK0    = 8
CP_KNK     = 9
CP_END0    = 10
CP_OUT     = 23

; ---- helpers (as silver.s's, bend.s's, for this bank)
c_prg:      ld a, CHAOSB
            jp obj_setprg
c_new:      ld a, CHAOSB                    ; a new object after this one -> DE
            jp obj_newa
c_kbb:      ld a, BOSSB
            jp far_call
; the bytes after the call (offset, value ... $FF) into this object's record
c_set:      ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            pop hl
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
c_tim:      ld a, $3D                       ; the timer E; counted down -> Z at 0
            jp os8
c_tdn:      ld a, $3D
            call ozf
            dec [hl]
            ret
c_w:        ld a, [hl+]                     ; HL = the word at HL
            ld h, [hl]
            ld l, a
            ret
c_gde:      call og16                       ; this object's word A -> DE
            ld d, h
            ld e, l
            ret
c_cre:      ld a, $08                       ; its maker's record -> HL
            call og16
            ld a, l
            and $80
            ld l, a
            ret
; Obj_CopySpeed: at the maker's place
c_at:       call c_cre
            ld a, l
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            push bc
            ld a, $12
            call os16
            pop de
            ld a, $16
            jp os16
; the field A (word) + DE
c_addw:     call ozf
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ret
; the speed: angle A, DE its size
c_spd:      call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            jp os16
; the palettes: HL the id in slot A (the flames' and the explosions': the fixed OBJ palette 3, cs_opal; bit 7: not the
; objects' own)
c_pal:      jp o_pal
c_fix1:     ld b, $83
c_fix:      ld d, $27                       ; the fixed OBJ palette B & 3 for slot 0 / 1
c_fixd:     ld hl, pq_fix
            ld a, OBJ3B
            jp far_call
c_fix2:     ld bc, $8300
            ld d, $28
            jr c_fixd
; GetRandom (HL below 256): HL x the generator's next >> 16 -> A
c_rnd:      push hl
            call rng_next
            ld d, h
            ld e, l
            pop bc                          ; C the count: C x DE >> 16
            ld hl, 0
            ld b, 8
            xor a                           ; (A:HL the product)
.l:         add hl, hl
            adc a, a
            sla c
            jr nc, .n
            add hl, de
            adc a, 0
.n:         dec b
            jr nz, .l
            ret
; DoAnimScript
c_anim:     ld hl, do_anim
            jp b0_call
; the script HL (bank $3D)
c_scr:      ld b, $3D
            jp o_script

; ---- the level's load (card.s cd_setup, for cd_draw): the space's map in the mirror and its tiles in VRAM (the display
; is off, bgc.s lv_white; else in the H-Blanks), the map without the mech in WRAM 1
cs_draw:    call cam_cells
            ld hl, cx
            ld de, dc0
            ld bc, 4
            call memcpy
            ld a, 1
            ldh [rSVBK], a
            ld hl, CS_ROWS                  ; 32 rows of (tile, attribute): 64 at a time
            ld de, MAPT
            ld b, 128
            call cs_rows
            jr cs_drt
; the end's rows 32-41 over the first ones (LvlCS_CopyMap)
cs_rw2:     ldh a, [rSVBK]
            push af
            call bw_wait
            ld a, 1
            ldh [rSVBK], a
            ld hl, CS_ROWS + 64 * 32
            ld de, MAPT
            ld b, 40
            call cs_rows
            ld a, 1
            ld [map_dirty], a
            pop af
            ldh [rSVBK], a
            ret
; B x 8 cells from the level's bank at HL to the mirror at DE and the maps kept
cs_rows:
.r:         push bc
            push de
            ld a, [lvl_bank]
            ld de, cs_t
            ld bc, 16
            push hl
            call bo_bcopy
            pop hl
            ld bc, 16
            add hl, bc
            pop de
            push hl
            ld hl, cs_t
            ld b, 8
.c:         ld a, [hl+]                     ; the tile: both
            ld [de], a
            set 4, d
            ld [de], a
            res 4, d
            set 2, d
            ld a, d                         ; the attribute: as it is, twice; palettes 2, 4 -> 0, 3 -> 1
            xor $18
            ld d, a
            ld a, [hl]
            ld [de], a
            ld a, d
            xor $18
            ld d, a
            ld a, [hl+]
            ld [de], a
            ld c, a
            and 7
            cp 2
            jr c, .k
            ld a, c
            and $F8
            bit 0, c
            jr z, .m
            inc a
.m:         ld c, a
.k:         ld a, c
            set 4, d
            ld [de], a
            res 4, d
            res 2, d
            inc de
            dec b
            jr nz, .c
            pop hl
            pop bc
            dec b
            jr nz, .r
            ret
cs_drt:     ld hl, CS_TILES                 ; the tiles 0-: VRAM bank 0, $9000 (from 128 on $8800)
            ld b, 0
.t:         push bc
            push hl
            ld a, [lvl_bank]
            ld de, cs_t
            ld bc, 16
            call bo_bcopy
            pop hl
            ld bc, 16
            add hl, bc
            pop bc
            push hl
            ld l, b
            ld h, 0
            bit 7, b
            jr z, .p
            dec h
.p:         add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9000
            add hl, de
            xor a
            ldh [rVBK], a
            ld de, cs_t
            ld c, 16
.b:         ldh a, [rLCDC]
            rla
            jr nc, .g
.w:         di
            ldh a, [rSTAT]
            and 2
            jr z, .g
            ei
            jr .w
.g:         ld a, [de]
            ld [hl+], a
            ei
            inc de
            dec c
            jr nz, .b
            pop hl
            inc b
            ld a, b
            cp CS_NTILE
            jr nz, .t
            ld a, 2
            ldh [rSVBK], a
            ret

; ---- the card lets the level go (card.s gc_wait1, in the level's object): LoadLevelCS's rest, LvlCS_StartPlay
cs_load:    ld a, [cam_x]
            ld [cs_ovx], a
            ld a, $A0
            ld [cs_ve], a
            ld [cs_goal], a
            ld a, 1
            ld [cs_fol], a
            ld [cs_bsp], a
            ld a, $50
            ld [cs_ylo], a
            ld a, $80                       ; (the space's first half pixel shown at once, as the original's)
            ld [cs_cf], a
            ld a, $18
            ld [cs_pf], a
            ld a, 50                        ; Plr_CSInit: 50 rings
            ld [rings], a
            xor a
            ld [rings + 1], a
            ld [P_INV], a
            ld [P_INV + 1], a
            ld [P_FL], a
            ld [P_HURT], a
            ld [P_XS], a
            ld [P_YS], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld [P_XSP], a
            ld a, 4                         ; 4 px a step
            ld [P_XSP + 1], a
            ld hl, cs_pbox
            ld de, P_BODY
            ld bc, 8
            call memcpy
            ld a, low(-$32)                 ; left of the view
            ld [P_X], a
            ld a, $FF
            ld [P_X + 1], a
            ld a, $CC
            ld [P_Y], a
            xor a
            ld [P_Y + 1], a
            ld hl, P_SF                     ; (drawn by cs_pobj)
            set 1, [hl]
            ld hl, P_STATE
            ld a, low(p_far)
            ld [hl+], a
            ld [hl], high(p_far)
            ld a, K6P_CS
            ld [P_3C], a
            ld a, 1                         ; (cp_anis: flying)
            ld [cs_an], a
            ld hl, cs_pobj
            ld a, CHAOSB
            call obj_new
            ld hl, cs_rcnt                  ; the ring countdown
            ld a, CHAOSB
            call obj_new
            ld hl, cb_load                  ; the boss, 48 px left of the view
            ld a, CHAOSB
            jp obj_new
cs_pbox:    db $AE, $AE, $39, 0, $B4, $AE, $39, 0
; the view, for the objects (each step first: card.s gc_wait2 / gc_play, then cs_lobj): they stand on it, not on the
; space; between two steps half of its move
cs_view:    ld a, [cs_ovx]
            ld hl, cs_vx
            sub [hl]
            call half8
            ld [hs_x], a
            ld a, [hl+]
            ld [cs_ovx], a
            ld [scam_x], a
            ld a, [hl]
            ld [scam_x + 1], a
            ret
; the level's own object from the play's start on
cs_lobj:    call cs_view
            ld hl, ce_lobj                  ; (csend.s)
            ld a, MOVB
            jp far_call

; ---- CSRingCntdown: from the HUD on, a ring every 45 steps; none left: death 4 (Death_SuperOut)
cs_rcnt:    ld a, [b6714]
            and a
            ret z
            ld hl, .on
            call c_prg
.on:        ld a, [cs_clr]
            and a
            jp nz, obj_kill
            ld a, $0D
            call ozf
            inc [hl]
            ld a, [hl]
            cp $2D
            ret c
            ld [hl], 0
            ld a, [rings]
            ld l, a
            ld a, [rings + 1]
            ld h, a
            or l
            jr z, .z
            dec hl
            ld a, l
            ld [rings], a
            ld a, h
            ld [rings + 1], a
            or l
            ret nz
.z:         ld a, [death]
            and a
            jr nz, .k
            ld a, 4
            ld [death], a
            ld a, CP_OUT
            ld [cs_st], a
            xor a                           ; (DoDeath: no boxes)
            ld [P_BODY + 2], a
            ld [P_ATK + 2], a
            ld a, 200
            ld [P_INV], a
.k:         jp obj_kill

; ---- the player (plr_frame: p_far, ar.s ps_run, P_3C K6P_CS), after LvlCS_Scroll's part
cs_plr:     ld a, [death]
            and a
            jr nz, .st
            ld a, [cs_act]
            and a
            call z, cs_scroll
.st:        ld a, [cs_st]
            add a, a
            add a, low(cp_tab)
            ld l, a
            ld a, high(cp_tab)
            adc a, 0
            ld h, a
            call c_w
            jp hl
cp_tab:     dw cp_wait, cp_in, cp_fly0, cp_fly, cp_dash0, cp_dash, cp_hurt0, cp_hurt, cp_knk0, cp_knk
            dw cp_e0, cp_e1, cp_e2, cp_e3, cp_e4, cp_e5, cp_e6, cp_e7, cp_e8, cp_e9, cp_e10, cp_e11, cp_e12
            dw cp_out, cp_drop, cp_fall, cp_nop
cp_nop:     ret
; LvlCS_Scroll: the left limit on to the right one, up to 12 a step, the player pushed along; then as far as the player
cs_scroll:  ld hl, cs_ve                    ; BC = the right limit - $A0
            call c_w
            ld de, -$A0
            add hl, de
            ld b, h
            ld c, l
            ld hl, cs_vt
            call c_w
            ld a, c                         ; DE = what is left
            sub l
            ld e, a
            ld a, b
            sbc h
            ld d, a
            bit 7, a
            ret nz
            or e
            ret z
            ld a, d
            and a
            jr nz, .c
            ld a, e
            cp 13
            jr c, .s
.c:         ld de, 12
.s:         add hl, de
            ld a, l
            ld [cs_vt], a
            ld a, h
            ld [cs_vt + 1], a
            push bc
            push de
            ld bc, $28                      ; the player at least 40 px in: moved along
            add hl, bc
            ld d, h
            ld e, l
            ld hl, P_X
            call c_w
            call cps
            pop de
            jr nc, .np
            add hl, de
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
.np:        pop bc
            ld de, -$28                     ; the limit up to his place - 40
            add hl, de
            ld d, b
            ld e, c
            call cps
            jr c, .m
            ld h, b
            ld l, c
.m:         ld d, h
            ld e, l
            ld hl, cs_vt
            call c_w
            call cps                        ; (carry: it is further on)
            ret nc
            ld a, e
            ld [cs_vt], a
            ld a, d
            ld [cs_vt + 1], a
            ret
; his speeds on his place
cp_add:     ld de, P_YSP
            ld hl, P_YS
            call cp_add1
cp_addx:    ld de, P_XSP
            ld hl, P_XS
cp_add1:    ld a, [de]
            inc de
            ld c, a
            ld a, [de]
            ld b, a
            rla
            sbc a, a
            ld e, a
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl+], a
            ld a, [hl]
            adc a, e
            ld [hl], a
            ret
; Plr_CSMove: and kept inside: the view's left limit + 14 to the right one + 146, heights $5C-$142
cp_move:    call cp_add
            ld hl, cs_vt
            call c_w
            ld de, 14
            add hl, de
            ld d, h
            ld e, l
            ld hl, P_X
            call c_w
            call cps
            jr nc, .r
            ld a, e
            ld [P_X], a
            ld a, d
            ld [P_X + 1], a
            ld h, d
            ld l, e
.r:         push hl
            ld hl, cs_ve
            call c_w
            ld de, $92
            add hl, de
            pop de
            call cps
            jr nc, .y
            ld a, l
            ld [P_X], a
            ld a, h
            ld [P_X + 1], a
.y:         ld hl, P_Y
            call c_w
            ld de, $5C
            call cps
            jr c, .sy
            ld de, $142
            call cps
            ret c
.sy:        ld a, e
            ld [P_Y], a
            ld a, d
            ld [P_Y + 1], a
            ret
; the held direction -> A (0 right, 1 up right ...; $FF none)
cp_dir:     ld a, [jhold]
            and $0F
            add a, low(.t)
            ld l, a
            ld a, high(.t)
            adc a, 0
            ld h, a
            ld a, [hl]
            ret
.t:         db $FF, 2, 6, $FF, 4, 3, 5, $FF, 0, 1, 7, $FF, $FF, $FF, $FF, $FF
; his speed: angle A, size DE
cp_spd:     call o_sine
            ld a, l
            ld [P_XSP], a
            ld a, h
            ld [P_XSP + 1], a
            ld a, e
            ld [P_YSP], a
            ld a, d
            ld [P_YSP + 1], a
            ret
; Plr_CSWaitBoss, CSFlyIn
cp_wait:    call cp_frame
            ld a, [cs_bsp]
            and a
            ret nz
            jr cp_next
cp_in:      call cp_add
            call cp_frame
            ld hl, P_X
            call c_w
            ld de, $28
            call cps
            ret c
            ld a, 1                         ; (his Signal: the HUD shown, the fight on)
            ld [b6714], a
cp_next:    ld hl, cs_st
            inc [hl]
            ret
; Plr_CSFlyInit, CSFly: the Control Pad moves him; A / B: the dash the held way (none: right), 5 steps after the last
cp_fly0:    ld a, 1
            ld [cs_an], a
            ld a, CP_FLY
            ld [cs_st], a
cp_fly:     call cp_dir
            cp $FF
            jr z, .f
            swap a
            add a, a
            ld de, $500
            call cp_spd
            call cp_move
.f:         call cp_frame
            ld a, [P_HURT]
            and a
            jr z, .d
            dec a
            ld [P_HURT], a
            ret nz
.d:         ld a, [jpress]
            and $30
            ret z
            call cp_dir
            cp $FF
            jr nz, .a
            xor a
.a:         swap a
            add a, a
            ld [P_ANG], a
            jr cp_next
; Plr_CSDashInit, CSDash: $B00 for 5 steps
cp_dash0:   ld a, [P_ANG]
            ld de, $B00
            call cp_spd
            ld a, 5
            ld [P_FRM], a
            call cp_next
cp_dash:    call cp_move
            call cp_frame
            ld hl, P_FRM
            dec [hl]
            ret nz
            ld a, 5
            ld [P_HURT], a
cp_free:    ld a, CP_FLY0
            ld [cs_st], a
            ret
; Plr_CSHurtInit, CSHurt: 31 steps
cp_hurt0:   ld a, 3
            ld [cs_an], a
            ld a, $1F
            ld [P_SHOES], a
            call cp_next
cp_hurt:    call cp_frame
            ld hl, P_SHOES
            dec [hl]
            ret nz
            jr cp_free
; Plr_CSKnockInit, CSKnocked: thrown left at 8, 8 steps at least, up to 160 px or near the left limit
cp_knk0:    ld hl, P_X
            call c_w
            ld de, -$A0
            add hl, de
            ld a, l
            ld [P_42], a
            ld a, h
            ld [P_42 + 1], a
            xor a
            ld [P_SHOES], a
            ld [P_HURT], a
            ld [P_XSP], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld a, -8
            ld [P_XSP + 1], a
            ld a, 2
            ld [cs_an], a
            call cp_next
cp_knk:     call cp_move
            call cp_frame
            ld hl, P_SHOES
            inc [hl]
            ld a, [hl]
            cp 8
            ret c
            ld hl, cs_vt
            call c_w
            ld de, $41
            add hl, de
            ld d, h
            ld e, l
            ld hl, P_X
            call c_w
            call cps
            jr c, cp_free
            ld d, h
            ld e, l
            ld hl, P_42
            call c_w
            call cps
            ret c
            jr cp_free
; Plr_CSFrame: the hit's blinking
cp_frame:   ld hl, P_INV
            ld a, [hl+]
            or [hl]
            jr z, .b
            dec hl
            ld a, [hl]
            sub 1
            ld [hl+], a
            jr nc, .b0
            dec [hl]
.b0:        dec hl
            ld a, [hl]
            and 1
.b:         ld [cs_hid], a
; Plr_CSDrawAni: back 2 px a step when over 80 px from the left limit; the view and the space after him (Plr_CSCamFollow)
cp_draw:    ld a, [cs_act]
            and a
            jr nz, .v
            ld hl, P_X
            call c_w
            ld d, h
            ld e, l
            ld hl, cs_vt
            call c_w
            ld bc, $50
            add hl, bc
            call cps
            jr nc, .v
            dec de
            dec de
            ld a, e
            ld [P_X], a
            ld a, d
            ld [P_X + 1], a
.v:         ld bc, 0                        ; BC = the view's move
            ld a, [cs_fol]
            and a
            jr z, .m
            ld hl, P_X
            call c_w
            ld de, -$28
            add hl, de
            push hl
            ld hl, cs_vt
            call c_w
            ld d, h
            ld e, l
            pop hl
            call cps
            jr nc, .v1
            ld h, d
            ld l, e
.v1:        push hl
            ld hl, cs_ve
            call c_w
            pop de
            call cps
            jr nc, .v2
            ld d, h
            ld e, l
.v2:        ld hl, cs_vx
            ld a, e
            sub [hl]
            ld c, a
            ld [hl], e
            inc hl
            ld a, d
            sbc [hl]
            ld b, a
            ld [hl], d
.m:         ld hl, cs_cf                    ; the space: the move and 1/2 px
            ld a, [hl]
            add a, $80
            ld [hl], a
            ld hl, cam_x
            ld a, [hl]
            adc a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ld hl, P_Y                      ; its Y: his height - 75, $50 ($00) to $B8 (cam_y top-down: $B8 - Y)
            call c_w
            ld de, -$4B
            add hl, de
            ld a, [cs_ylo]
            ld e, a
            ld d, 0
            call cps
            jr c, .y
            ld de, $B8
            call cps
            jr nc, .y
            ld d, h
            ld e, l
.y:         ld a, $B8
            sub e
            ld [cam_y], a
            xor a
            ld [cam_y + 1], a
            ret
; ---- his end (Plr_CSEnd*): to his place beside the boss (FlyTo), the mech's fall waited for, a second, through the pod
; (Dash), back to the middle (Drift), the results, down to the clouds (Sink), the plane, on it as Sonic (Land), the
; emeralds
cp_e0:      ld a, 1
            ld [cs_an], a
            call cp_nx
cp_e1:      call .d
            call o_atan
            ld de, $200
            call cp_spd
            call cp_add
            call cp_frame
            call .d
            call .a
            ret nz
            ld h, d
            ld l, e
            call .a
            ret nz
            ld a, 2
            ld [cs_act], a
            jr cp_nx
; HL, DE = the way to (the boss's X - $40, its Y + 4)
.d:         ld hl, P_Y
            call c_w
            ld a, $D0
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            ld a, [cs_tgt]
            ld hl, P_X
            sub [hl]
            ld c, a
            inc hl
            ld a, [cs_tgt + 1]
            sbc [hl]
            ld h, a
            ld l, c
            ld bc, -$40
            add hl, bc
            ret
.a:         inc hl                          ; -2 <= HL <= 2 -> Z
            inc hl
            ld a, h
            and a
            ret nz
            ld a, l
            cp 5
            jr nc, .a1
            xor a
            ret
.a1:        or 1
            ret
cp_e2:      call cp_frame
            ld a, 3
            call cp_act
            ret nz
            ld a, $3C
            ld [P_FRM], a
            jr cp_nx
cp_e3:      call cp_frame
            ld hl, P_FRM
            dec [hl]
            ret nz
            xor a
            ld [cs_fol], a
            ld [P_XSP], a
            ld a, $0A
            ld [P_XSP + 1], a
cp_nx:      ld hl, cs_st
            inc [hl]
            ret
cp_act:     ld hl, cs_act
            cp [hl]
            ret
cp_e4:      call cp_addx
            call cp_frame
            ld hl, cs_tgt
            call c_w
            ld de, $20
            add hl, de
            ld d, h
            ld e, l
            ld hl, P_X
            call c_w
            call cps
            ret c
            ld a, $10
            ld [cs_pf], a
            ld a, 4
            ld [cs_act], a
            ld a, $80
            ld [P_XSP], a
            ld a, $FF
            ld [P_XSP + 1], a
            jr cp_nx
cp_e5:      call cp_addx
            call cp_frame
            ld a, [P_X]
            ld hl, cs_vx
            sub [hl]
            cp $51
            ret nc
            jr cp_nx
cp_e6:      call cp_frame
            ld a, 6
            call cp_act
            ret nz
            xor a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld a, -$50
            ld [P_YSP], a
            ld a, $FF
            ld [P_YSP + 1], a
            jr cp_nx
cp_e7:      call cp_add
            call cp_frame
            ld a, [P_Y + 1]
            and a
            ret nz
            ld a, [P_Y]
            cp $4D
            ret nc
            jr cp_nx
cp_e8:      call cp_frame
            ld a, 7
            call cp_act
            ret nz
            jr cp_nx
cp_e9:      ld a, 1                         ; Plr_NormalPal
            call cs_opal
            ld hl, $B4
            call snd_play
            ld a, 8
            ld [cs_act], a
            xor a
            ld [cs_hid], a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld a, 5
            ld [cs_an], a
            ld a, $14
            ld [P_FRM], a
            call cp_nx
cp_e10:     call cp_draw
            call cp_add
            ld hl, P_FRM
            dec [hl]
            ret nz
            ld hl, $2B3
            call snd_play
            ld hl, $26
            call snd_play
            ld a, 1
            ld [ce_em], a
            jr cp_nx
cp_e11:     call cp_draw
            ld a, 9
            call cp_act
            ret nz
            ld a, 7
            ld [cs_an], a
            jp cp_nx
cp_e12:     jp cp_draw
; Death_SuperOut, SuperDrop, SuperFall: Sonic's colours, falling faster and faster; past the screen a life is lost, he
; is thrown up and falls again (game.s: death_chk leaves him alone once dth_lost is set; dth_step's wait and fade)
cp_out:     xor a
            ld [cs_hid], a
            ld [P_XSP], a
            ld [P_XSP + 1], a
            ld [P_YSP], a
            ld [P_YSP + 1], a
            ld a, 6
            ld [cs_an], a
            ld a, 1
            call cs_opal
            call cp_next
cp_drop:    call .g
            ld a, [cam_y]                   ; the screen's y: $B8 - cam_y + $97 - Y > $A0
            ld l, a
            ld h, 0
            ld de, P_Y
            ld a, [de]
            add a, l
            ld l, a
            inc de
            ld a, [de]
            adc a, h
            ld h, a
            ld de, $B8 + $97 - $A0
            call cps
            ret nc
            ld a, 1
            ld [dth_lost], a
            ld hl, lives
            dec [hl]
            ld hl, $87
            call snd_play
            ld a, 4
            ld [cs_an], a
            xor a
            ld [P_YSP], a
            ld a, 8
            ld [P_YSP + 1], a
            jp cp_next
.g:         ld hl, P_YSP
            ld a, [hl]
            sub $80
            ld [hl+], a
            jr nc, .g1
            dec [hl]
.g1:        jp cp_add
cp_fall:    jr cp_drop.g
; the object palettes 1-3: Super Sonic's two and the flames' (A 0), or Sonic's own second (A 1)
cs_opal:    ld c, a
            ldh a, [rSVBK]
            push af
            ld a, 7
            ldh [rSVBK], a
            ld hl, cs_obp
            ld de, CS_OBP
            ld b, 24
            ld a, c
            and a
            jr z, .c
            ld hl, cs_obp + 24
.c:         ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .c
            ld hl, CS_OBD
            set 0, [hl]
            pop af
            ldh [rSVBK], a
            ret
cs_obp:     incbin_bytes CS_OBPALS

; ---- his sprites: an object at his place running his animation script
cs_pobj:    call c_set
            db $0E, $2C, $0F, $01, $FF
            ld b, $81
            call c_fix
            ld b, $82
            ld d, $28
            call c_fixd
            ld hl, .run
            call c_prg
.run:       ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $12
            call os16
            ld a, [P_Y]
            ld e, a
            ld a, [P_Y + 1]
            ld d, a
            ld a, $16
            call os16
            ld a, [cs_hid]
            and a
            ld e, 0
            jr nz, .h
            ld a, [cs_pf]
            ld e, a
.h:         ld a, $14
            call os8
            ld hl, cs_an
            ld a, [hl]
            and a
            jr z, c_anim_j
            ld [hl], 0
            dec a
            add a, a
            add a, low(cp_anis)
            ld l, a
            ld a, high(cp_anis)
            adc a, 0
            ld h, a
            call c_w
            ld b, $39
            call o_script
c_anim_j:   jp o_anim
cp_anis:    dw $AD42, $AD5A, $AD86, $ADBA, $ADC4, $AE5A, $AE1E

; ---- the rings: the spawner's script writes its height and calls ngp_3D2F24 (CS_RingRow)
; (the original runs an object's makings right after it, the last made first: here the slots' order; so the spawner is
; made with the boss's other parts, the last of them first, and waits for the fight)
cs_rsp:     call c_cre
            ld a, [hl+]
            cp low(cb_main)
            ret nz
            ld a, [hl]
            cp high(cb_main)
            ret nz
            ld hl, $2FE4
            call c_scr
            ld hl, c_anim
            jp c_prg
ngp_3D2F24: ld bc, $C0
            call .one
            ld bc, $D0
            call .one
            ld bc, $E0
.one:       push bc
            ld hl, cs_ring
            call c_new
            pop bc
            ret c
            ld a, [cs_vx]
            add a, c
            ld c, a
            ld a, [cs_vx + 1]
            adc a, 0
            ld b, a
            ld a, e
            or $12
            ld l, a
            ld h, d
            ld a, c
            ld [hl+], a
            ld [hl], b
            inc hl
            inc hl
            inc hl
            push hl
            ld a, $16
            call c_gde
            pop hl
            ld a, e
            ld [hl+], a
            ld [hl], d
            ret
cs_ring:    ld hl, $1B
            xor a
            call c_pal
            ld hl, $DF0F
            ld b, $3C
            call o_script
            call c_set
            db $14, $18, $0E, $22, $0F, $01, $2E, $F8, $2F, $25, $30, $3D, $1A, 0, $1B, -6, $FF
            ld hl, .run
            call c_prg
.run:       call obj_addx
            ld hl, cs_vt
            call c_w
            ld de, -$10
            add hl, de
            ld d, h
            ld e, l
            ld a, $12
            call og16
            call cps
            jp c, obj_kill
            call o_touch
            jp nc, o_anim
            ld hl, $9A
            call snd_play
            ld hl, 1
            call add_rings
            ld hl, ring_sparkle
            ld a, OBJB
            jp obj_setprg

; ---- the boss (b7_*)
cb_load:    call c_set
            db $12, low(-$30), $13, $FF, $1B, 8, $2E, $FE, $2F, $25, $30, $3D, $32, $FE, $33, $25, $34, $3D
            db $3D, 30, $FF
            ld a, [opt_diff]                ; (Opts_BossHitCnt)
            and a
            ld a, 6
            jr z, .h
            ld a, 8
.h:         ld [cs_hits], a
            ldh a, [oz]
            ld [cs_bob], a
            ldh a, [oz + 1]
            ld [cs_bob + 1], a
            ld hl, cb_init
            call c_prg
cb_init:    call c_tdn                      ; 30 steps
            ret nz
            ld a, [cd_on]                   ; (the card's palettes and interrupts given back first)
            and a
            jr z, .on
            ld [hl], 1
            ret
.on:        call c_set
            db $16, $CC, $17, 0, $FF
            call cs_init
            call cb_place
            ld hl, .app
            jp c_prg
.app:       ld hl, cs_rsp                   ; b7_Appear: the palette cycle, the gun, the launcher
            call c_new
            ld hl, cb_lnch
            call c_new
            ld hl, cb_gun
            call c_new
            ld hl, cb_cyc
            call c_new
            ld hl, $D0
            call snd_play
            call c_set
            db $1C, 0, $1D, 2, $FF
            ld hl, .in
            call c_prg
.in:        call obj_addx                   ; in from the left, past the view's right part
            call cb_place
            ld a, $12
            call og16
            ld de, $CD
            call cps
            ret c
            call cb_stop
            ld hl, .ws
            jp c_prg
.ws:        ld a, [b6714]
            and a
            ret z
            ld de, -$200
            call cb_spx
            ld hl, .adv
            jp c_prg
.adv:       call obj_addx                   ; back to its place
            ld a, $12
            call og16
            ld de, $B1
            call cps
            jp nc, cb_place
            ld de, $B0
            ld a, $12
            call os16
            call cb_stop
            ld hl, cb_main
            call c_prg
; b7_Main
cb_main:    ld a, [cs_hits]
            and a
            jr z, .dead
            bit 7, a
            jr z, .f
.dead:      ld a, 1
            ld [hud_gone], a
            xor a
            ld [cs_h42], a
            inc a
            ld [cs_pch], a
            ld [cs_clr], a                  ; (no more rings counted down)
            ld hl, cf_snap                  ; (the palettes read for the flash)
            ld a, 2
            call far_call
            ld hl, cb_beat
            jp c_prg
.f:         call cb_drag
            ld a, [cs_h42]
            and a
            ld a, 1
            jr z, .nf
            xor a
.nf:        ld [cs_h3f], a
            call cb_bob
            call cb_hurt
            call cb_place
            ld hl, cs_h42
            ld a, [hl]
            and a
            ret z
            dec [hl]
            ld a, 1
            ld [cs_pch], a
            ld a, [hl]
            and a
            ret nz
            xor a
            ld [cs_h3f], a
            ld hl, .ah
            jp c_prg
.ah:        ld hl, cs_goal                  ; b7_FlyAhead: a screen on, the limit's goal too
            call cb_p160
            ld a, $12
            call c_gde
            ld a, e
            ld [cs_tgt], a
            ld a, d
            ld [cs_tgt + 1], a
            ld hl, cs_tgt
            call cb_p160
            ld de, $800
            call cb_spx
            ld hl, .fl
            call c_prg
.fl:        call obj_addx
            ld hl, cs_tgt
            call c_w
            push hl
            ld a, $12
            call c_gde
            pop hl
            ld a, e                         ; target <= X
            sub l
            ld a, d
            sbc h
            jr c, .go
            ld d, h
            ld e, l
            ld a, $12
            call os16
            call cb_stop
            xor a
            ld [cs_h43], a
            ld hl, cb_main
            call c_prg
.go:        jp cb_place
cb_p160:    ld a, [hl]
            add a, $A0
            ld [hl+], a
            ret nc
            inc [hl]
            ret
; b7_Beaten: to its height, up to 4 px a step
cb_beat:    ldh a, [fd_f]
            and a
            jr z, .k
            xor a
            ldh [fd_f], a
            ld hl, cf_keep
            ld a, 2
            call far_call
.k:         ld a, $16
            call og16
            ld a, $CC
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            bit 7, a
            jr nz, .n
            and a
            jr nz, .p4
            ld a, e
            cp 5
            jr c, .m
.p4:        ld de, 4
            jr .m
.n:         ld a, e
            cp low(-4)
            jr nc, .m
            ld e, low(-4)
.m:         add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call cb_place
            ld a, [cs_by]
            cp $CC
            ret nz
            ld hl, .st
            jp c_prg
; b7_EndStart: a white step; its children gone; the player on his way
.st:        ld a, $2F
            ld [cs_t], a
            ld hl, ce_flash
            ld a, MOVB
            call far_call
            call cb_place
            ld hl, cs_bx
            call c_w
            ld a, l
            ld [cs_tgt], a
            ld a, h
            ld [cs_tgt + 1], a
            call ce_kidsf
            ld a, CP_END0
            ld [cs_st], a
            ld a, 1
            ld [cs_act], a
            ld hl, .in
            jp c_prg
; b7_EndInit: the mech's plane alone (cb_body), Eggman's pod (this object), its part
.in:        xor a                           ; (its flames' fixed palettes)
            call pal_rem
            ld a, 1
            call pal_rem
            ld bc, $0000                    ; (the palettes back)
            ld d, 4
            ld hl, cf_lvl
            ld a, 2
            call far_call
            xor a
            call cs_opal
            ld hl, ce_red
            ld a, MOVB
            call far_call
            ld a, 1
            ld [cs_pch], a
            ld hl, cb_part
            call c_new
            ld hl, cb_body
            call c_new
            ld hl, cb_cyc
            call c_new
            call c_set
            db $14, 0, $38, 0, $39, 0, $FF
            ld hl, $1D3
            xor a
            call c_pal
            ld hl, $1D2
            ld a, 1
            call c_pal
            ld hl, $25B2
            call c_scr
            ld hl, .wt
            call c_prg
.wt:        call cb_drag                    ; b7_EndWait
            call ce_vis
            call o_anim
            ld a, [cs_act]
            cp 4
            ret nz
            ld hl, $25CA
            call c_scr
            ld de, $180
            ld a, $A0
            call c_spd
            ld hl, ce_exp
            call c_new
            ld hl, .fl
            jp c_prg
.fl:        call obj_addspd                 ; b7_EndFall: shaken by a pixel
            ld a, $12
            call og16
            push hl
            ld a, $16
            call og16
            push hl
            ld bc, $3812
            call .sh
            ld bc, $3916
            call .sh
            call o_anim
            pop de
            push de
            ld a, $16
            call os16
            pop hl
            pop de
            push hl
            ld a, $12
            call os16
            pop hl
            ld a, h
            and a
            ret nz
            ld a, l
            cp $50
            ret nc
            ld a, 5
            ld [cs_act], a
            call ce_kidsf
            jp obj_kill
; the field B = -1 .. 1, the word C + it
.sh:        push bc
            ld hl, 3
            call c_rnd
            dec a
            ld e, a
            pop bc
            push bc
            ld a, b
            call os8
            pop bc
            ld a, e
            rla
            sbc a, a
            ld d, a
            ld a, c
            jp c_addw
; b7_EndPart: with the pod, one behind it
cb_part:    ld hl, $1ED
            xor a
            call c_pal
            ld hl, $1E7
            ld a, 1
            call c_pal
            call c_set
            db $14, 0, $0E, 1, $FF
            ld hl, $25A8
            call c_scr
            ld hl, .run
            call c_prg
.run:       call c_at
            call c_cre
            ld a, l
            or $38
            ld l, a
            ld a, [hl+]
            ld c, [hl]
            push bc
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $12
            call c_addw
            pop bc
            ld a, c
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, $16
            call c_addw
            call ce_vis
            jp o_anim
; the pod behind the mech: not drawn before it has fallen a way (then ce_prio, csend.s)
ce_vis:     ld a, [cs_by]
            cp 188
            ret nc
            ld e, $10
            ld a, $14
            jp os8
; b7_Body*: the mech's place; from the second action on it falls, exploding
cb_body:    call c_at
            ld hl, .wt
            call c_prg
.wt:        call cb_place
            ld a, [cs_act]
            cp 2
            ret nz
            ld hl, .f
            jp c_prg
.f:         ld hl, ce_exp
            call c_new
            ld de, $200
            ld a, $A0
            call c_spd
            ld hl, .fl
            call c_prg
.fl:        call obj_addspd
            ld a, $16
            call og16
            ld de, $4D
            call cps
            jp nc, cb_place
            xor a
            ld [cs_req], a
            ld a, 3
            ld [cs_act], a
            call ce_kidsf
            jp obj_kill
; b7_Expl: every 8 steps an explosion at its maker's place (boss.s bo_expl's, in the flames' palette)
ce_exp:     call c_set
            db $0D, 1, $10, 1, $FF
            ld hl, .run
            call c_prg
.run:       ld a, $10
            call ozf
            dec [hl]
            ret nz
            ld [hl], 8
            call c_at
            ld hl, ce_ex1
            call c_new
            ret c
            ld a, $12
            call ozf
            ld a, e
            or $12
            ld e, a
            ld b, 6
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, $0D
            call ozf
            ld a, e
            and $80
            or $0D
            ld e, a
            ld a, [hl]
            ld [de], a
            ld [hl], 4
            ret
ce_ex1:     ld a, $12
            call .r
            ld a, $16
            call .r
            call c_set
            db $14, $18, $0E, $64, $0F, $10, $FF
            call c_fix1
            ld hl, $0BCE                    ; (AniScr_3A0BCE)
            ld b, $3A
            call o_script
            ld a, $0D
            call og8
            cp 1
            jr z, .snd
            call rng_next
            ld a, l
            and $22
            jr nz, .s
.snd:       ld hl, $8A
            call snd_play
.s:         ld hl, .run
            call c_prg
.run:       call o_anim
            ret nc
            jp obj_kill
.r:         push af                         ; the word A + -16 .. 15
            ld hl, 32
            call c_rnd
            sub $10
            ld e, a
            rla
            sbc a, a
            ld d, a
            pop af
            jp c_addw
; KillChildObjs: the objects this one made and theirs
ce_kidsf:   ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
ce_kids:    ld hl, OBJS
            ld b, NOBJ
.l:         ld a, [hl+]
            or [hl]
            dec hl
            jr z, .n
            push hl
            ld a, l
            or $08
            ld l, a
            ld a, [hl+]
            and $80
            cp e
            ld a, [hl]
            pop hl
            jr nz, .n
            cp d
            jr nz, .n
            ld a, l                         ; (not itself)
            cp e
            jr nz, .k
            ld a, h
            cp d
            jr z, .n
.k:         push bc
            push de
            push hl
            ld d, h
            ld e, l
            call ce_kids
            pop hl
            push hl
            ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            push de
            ld a, l
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            pop de
            ld a, e
            ldh [oz], a
            ld a, d
            ldh [oz + 1], a
            pop hl
            xor a
            ld [hl+], a
            ld [hl-], a
            pop de
            pop bc
.n:         ld a, l
            add a, $80
            ld l, a
            jr nc, .h
            inc h
.h:         dec b
            jr nz, .l
            ret
; its X speed DE (0: cb_stop)
cb_stop:    ld de, 0
cb_spx:     ld a, d
            or e
            ld [cs_bsp], a
            ld a, $1A
            jp os16
; Coll_AtkPlrHurt with the player's hit here (Plr_TakeHit's Chaotic Space part: no rings lost): the attacker a rocket
; (A 1): Plr_CSHurt, else thrown back; carry when it hit
cb_hurt:    call o_atkplr
            ret nc
            xor a
cs_hit:     ld b, a
            ld a, [death]
            and a
            ret nz
            ld hl, P_INV
            ld a, [hl+]
            or [hl]
            ret nz
            dec hl
            ld [hl], $2D
            ld a, CP_KNK0
            dec b
            jr nz, .s
            ld a, CP_HURT0
.s:         ld [cs_st], a
            scf
            ret
; b7_DragScroll: the view's right limit to the goal, 2 px a step
cb_drag:    ld hl, cs_ve
            ld a, [cs_goal]
            sub [hl]
            ld e, a
            inc hl
            ld a, [cs_goal + 1]
            sbc [hl]
            ld d, a
            or e
            ret z
            bit 7, d
            jr nz, .a
            ld a, d
            and a
            jr nz, .t
            ld a, e
            cp 3
            jr c, .a
.t:         ld de, 2
.a:         ld hl, cs_ve
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ret
; b7_Bob: 40 px up and down round $CC, a new speed at each turn
cb_bob:     ld de, 0
            call cb_spx
            call obj_addspd
            ld a, $16
            call og16
            ld de, $CC + $29
            call cps
            jr nc, .hi
            ld de, $CC - $28
            call cps
            ret nc
            ld de, $CC - $28
            ld a, $16
            call os16
            call .r
            jr .s
.hi:        ld de, $CC + $28
            ld a, $16
            call os16
            call .r
            ld a, e
            cpl
            ld e, a
            ld a, d
            cpl
            ld d, a
            inc de
.s:         ld a, $1C
            jp os16
.r:         call rng_next                   ; $100 + GetRandom($200) (its high 9 bits)
            ld a, l
            rlca
            ld a, h
            adc a, a
            ld e, a
            ld a, 1
            adc a, 0
            ld d, a
            ret
; b7_PlacePlane: the mech on the screen at (X - the view - $2C, ..), X at most the view + $CC
cb_place:   ld a, $16
            call og16
            ld a, l
            ld [cs_by], a
            ld a, h
            ld [cs_by + 1], a
            ld a, [cam_y]                   ; y: ($B8 - cam_y) + $97 - Y - $30
            ld c, a
            ld a, low($B8 + $97 - $30)
            sub l
            ld e, a
            ld a, high($B8 + $97 - $30)
            sbc h
            ld d, a
            ld a, e
            sub c
            ld [cs_sy], a
            ld a, d
            sbc 0
            ld [cs_sy + 1], a
            ld a, $12
            call og16
            ld a, l
            ld [cs_bx], a
            ld a, h
            ld [cs_bx + 1], a
            ld a, [cs_vx]
            ld e, a
            ld a, [cs_vx + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, $CC
            call cps
            jr c, .x
            ld h, d
            ld l, e
.x:         ld de, -$2C
            add hl, de
            ld a, l
            ld [cs_sx], a
            ld a, h
            ld [cs_sx + 1], a
            ld a, 1
            ld [cs_req], a
            ret
; b7_PalCycTick: every other step the next of its three palettes
cb_cyc:     ld a, [g_timer]
            rra
            ret nc
ngp_3D2A8D: ld hl, cs_cy
            inc [hl]
            ld a, [hl]
            cp 3
            jr c, .p
            ld [hl], 0
.p:         ld a, 1
            ld [cs_pch], a
            ret

; ---- the gun (b7_Gun*): on the boss, aimed one of three ways; its script turns it and fires
cb_gun:     ld hl, $114
            xor a
            call c_pal
            call c_set
            db $14, $18, $0E, $C8, $0F, 0, $41, 1, $10, $80, $7F, 1, $FF
            ld hl, $24EE
            call c_scr
            ld hl, .run
            jp c_prg
.run:       ld a, [cs_h3f]
            and a
            ld hl, $24EE
            call z, c_scr
            ld a, [P_X]                     ; (only with the player within $B0)
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            ld a, $12
            call og16
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            ld de, $B1
            call cps
            call c, c_anim
            call c_at
            ld a, $41
            call og8
            add a, a
            add a, low(.spr)
            ld l, a
            ld a, high(.spr)
            adc a, 0
            ld h, a
            call c_w
            ld a, $27
; the sprite HL here, in the palette of slot A ($27 / $28)
c_show:     push hl
            call og8
            ld c, a
            push bc
            call o_scr
            pop bc
            ld a, $14
            call og8
            pop de
            jp o_putspr
cb_gun.spr: dw $75C6, $75A4, $75EC
; b7_AimGun: one of the aims next to this one, or it
ngp_3D2EF4: ld hl, 3
            call c_rnd
            ld b, a
            ld a, $41
            call og8
            add a, b
            add a, a
            add a, low(.t)
            ld l, a
            ld a, high(.t)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            push de
            ld a, $41
            call os8
            pop de
            ld e, d
            ld a, $10
            jp os8
.t:         db 1, $80, 0, $60, 1, $80, 2, $A0, 1, $80
; b7_FireRocket, FireShot
ngp_3D2EEA: ld hl, cr_init
            jp c_new
ngp_3D2B70: ld hl, ch_init                  ; (its random number drawn here: before the gun's)
            call c_new
            ret c
            push de
            call rng_next
            pop de
            ld a, l
            and $3F
            sub $20
            ld h, d
            ld l, e
            set 6, l
            ld [hl], a                      ; (+40)
            ret

; ---- the shot launcher: 3 shots a turn, faster with 4 hits left
cb_lnch:    ld hl, $2520
            ld a, [cs_hits]
            cp 5
            jr nc, .s
            ld hl, $253C
.s:         call c_scr
            ld hl, .run
            jp c_prg
.run:       call c_at
            ld a, [cs_h3f]
            and a
            jr z, cb_lnch
            jp c_anim

; b7_ChkGone: past the right limit + $C0, or off the screen -> carry
cs_gone:    ld a, [cs_ve]
            add a, $C0
            ld e, a
            ld a, [cs_ve + 1]
            adc a, 0
            ld d, a
            ld a, $12
            call og16
            call cps
            ccf
            ret c
            call o_scr
            ld a, [o_sy]
            add a, $20
            ld l, a
            ld a, [o_sy + 1]
            adc a, 0
            ld h, a
            and a
            jr nz, .y
            ld a, l
            cp $D8
            ccf
            ret c
            ld a, [o_sx]
            ld l, a
            ld a, [o_sx + 1]
            ld h, a
            ld de, -$1F
            jp cps
.y:         scf
            ret
; ---- a shot at the player (b7_Shot*)
ch_init:    call c_at
            ld de, $18
            ld a, $12
            call c_addw
            ld de, $10
            ld a, $16
            call c_addw
            call c_cre
            ld a, l
            or $18
            ld l, a
            call c_w
            ld d, h
            ld e, l
            ld a, $18
            call os16
            call c_set
            db $44, 1, $14, $18, $0E, $90, $0F, 1, $32, $04, $33, $26, $34, $3D, $FF
            ld hl, $11A
            xor a
            call c_pal
            call c_fix2
            ld hl, $2558
            call c_scr
            ld a, [P_X]                     ; toward him, up to 45 degrees off
            ld c, a
            ld a, [P_X + 1]
            ld b, a
            ld a, $12
            call c_gde
            ld a, c
            sub e
            ld l, a
            ld a, b
            sbc d
            ld h, a
            push hl
            ld a, [P_Y]
            ld c, a
            ld a, [P_Y + 1]
            ld b, a
            ld a, $16
            call c_gde
            ld a, c
            sub e
            ld e, a
            ld a, b
            sbc d
            ld d, a
            pop hl
            call o_atan
            push af
            ld a, $40
            call og8
            pop bc
            add a, b
            push af
            ld a, $18
            call c_gde
            pop af
            call c_spd
            ld hl, .run
            call c_prg
            jp o_anim
.run:       call obj_addspd
            call cs_gone
            jp c, obj_kill
            call cb_hurt
            jp c, obj_kill
            jp o_anim

; ---- a rocket (b7_Rkt*); its burst is an object after it (+38 its address)
cr_init:    ld hl, $CF
            call snd_play
            call c_set
            db $44, 2, $14, $18, $0E, $64, $0F, 0, $FF
            call c_fix1
            call c_at
            call c_cre
            ld a, l
            or $10
            ld l, a
            ld e, [hl]                      ; the gun's angle, aim
            ld a, l
            add a, $31
            ld l, a
            ld a, [hl]
            push af
            ld a, $10
            call os8
            pop af
            ld e, a
            ld a, $41
            call os8
            ld hl, $2585
            call c_scr
            ld hl, .lch
            call c_prg
.lch:       call o_anim                     ; its launch
            ret nc
            ld hl, .fire
            jp c_prg
.fire:      xor a
            call pal_rem
            ld hl, $114
            xor a
            call c_pal
            ld hl, $115
            ld a, 1
            call c_pal
            ld hl, cr_brst
            call c_new
            jr c, .nb
            ld a, $38
            call os16
.nb:        ld a, [cs_hits]
            cp 5
            ld de, $500
            jr nc, .sp
            ld de, $700
.sp:        ld a, $10
            call og8
            call c_spd
            ld a, $41                       ; from the gun's mouth
            call og8
            add a, a
            add a, a
            add a, low(.ofs)
            ld l, a
            ld a, high(.ofs)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            ld a, $12
            call c_addw
            pop hl
            call c_w
            ld d, h
            ld e, l
            ld a, $16
            call c_addw
            ld hl, .fly
            call c_prg
.fly:       call obj_addspd
            call cs_gone
            jp c, cr_kill
            call cr_dir
            ld a, [cs_st]                   ; dashed into: knocked back his way
            cp CP_DASH
            jr nz, .nd
            call o_atkby
            jr nc, .nd
            ld hl, $CE
            call snd_play
            ld a, [P_ANG]
            ld de, $800
            call c_spd
            ld hl, .back
            call c_prg
.back:      ld a, $10
            call ozf
            ld a, [hl]
            sub $40
            ld [hl], a
            call obj_addspd
            call cs_gone
            jp c, cr_kill
            call cr_dir
            call cr_boss
            jr c, cr_boom
            jr cr_show
.nd:        call o_touch
            jr c, .h
            call o_atkplr
            jr nc, cr_show
            ld a, 1
            call cs_hit
            jr nc, cr_show
            jr cr_boom
.h:         ld a, 1
            call cs_hit
; b7_RktBoom
cr_boom:    call cr_nob
            ld hl, $8F
            call snd_play
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            call c_set
            db $14, $18, $FF
            call c_fix1
            ld hl, $2568
            call c_scr
            ld hl, .run
            call c_prg
.run:       call o_anim
            ret nc
            jp obj_kill
cr_init.ofs: dw -$21, $1E, -$30, 4, -$21, -$16
cr_kill:    call cr_nob
            jp obj_kill
; its burst away
cr_nob:     ld a, $38
            call og16
            ld a, h
            or l
            ret z
            xor a
            ld [hl+], a
            ld [hl], a
            ld a, $38
            call ozf
            xor a
            ld [hl+], a
            ld [hl], a
            ret
; b7_ShowRocket: two sprites, a palette each
cr_show:    call cr_pose
            add a, a
            add a, a
            ld hl, .spr
            call .t
            push hl
            call c_w
            ld a, $27
            call c_show
            pop hl
            inc hl
            inc hl
            call c_w
            ld a, $28
            jp c_show
.t:         add a, l
            ld l, a
            ret nc
            inc h
            ret
.spr:       dw $7632, $7650, $7620, $7646, $7612, $7640, $7620, $7646
; the pose: (angle + $10) >> 5, and 3
cr_pose:    ld a, $10
            call og8
            add a, $10
            swap a
            rrca
            and 3
            ret
; b7_RktFlip, RktBoxes: the mirroring and the boxes for the angle
cr_dir:     ld a, $10
            call og8
            push af
            add a, $10
            swap a
            rrca
            and 7
            ld hl, .fl
            call cr_show.t
            ld b, [hl]
            ld a, $14
            call ozf
            ld a, [hl]
            and $3F
            or b
            ld [hl], a
            pop af
            swap a
            rrca
            and 3
            add a, a
            ld hl, .bx
            call cr_show.t
            call c_w
            ld d, h
            ld e, l
            push de
            ld a, $2E
            call os16
            pop de
            ld a, $32
            call os16
            ld e, $3D
            ld a, $30
            call os8
            ld e, $3D
            ld a, $34
            jp os8
.fl:        db $80, $80, 0, 0, 0, $40, $40, 0
.bx:        dw $2618, $260A, $261E, $260A
; b7_RktHitBoss: with rings left -> carry
cr_boss:    ld a, [rings]
            ld b, a
            ld a, [rings + 1]
            or b
            ret z
            ld a, [cs_h43]
            and a
            ret nz
            ld a, $2E
            ld de, hb_a
            ld hl, hb_obj
            call b0_call
            ld hl, .box
            ld de, hb_b
            ld bc, 3
            call memcpy
            ld hl, cs_bx
            ld bc, 4
            call memcpy
            xor a
            ld [de], a
            ld hl, hb_check
            call b0_call
            ret nc
            ld hl, $8B
            call snd_play
            ld a, $14
            ld [cs_h42], a
            ld a, 1
            ld [cs_h43], a
            ld hl, cs_hits
            dec [hl]
            jr nz, .x
            ld a, 1                         ; DoActClear
            ld [cs_clr], a
.x:         scf
            ret
.box:       db $FE, $25, $3D
; b7_Burst: with the rocket, one of two sprites a step
cr_brst:    call c_fix1
            ld hl, .run
            call c_prg
.run:       call c_at
            call c_cre
            ld a, l
            or $0E
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            inc hl
            ld a, [hl]
            push af
            ld a, l
            or $14
            ld l, a
            ld a, [hl]
            push af
            ld a, $0E
            call os16
            pop af
            ld e, a
            ld a, $14
            call os8
            pop af
            ld e, a
            ld a, $10
            call os8
            call cr_pose
            add a, a
            add a, a
            ld b, a
            ld a, [g_timer]
            and 1
            add a, a
            add a, b
            ld hl, .spr
            call cr_show.t
            call c_w
            ld a, $27
            jp c_show
.spr:       dw $7656, $765C, $7662, $7668, $766E, $7674, $7662, $7668

; ---- the mech in the background. cs_init: WRAM 7 set up (as boss.s bo_init, without an arena's data)
cs_init:    ld a, 7
            ldh [rSVBK], a
            ld a, [lvl_bank]
            ld hl, $4F00
            ld de, BW_DIR
            ld bc, $F0
            call bo_bcopy
            ld hl, $4010 + 8 * CS_K         ; the level's palettes under the mech's, for the end
            ld de, BW_LP
            ld bc, 48
            ld a, [lvl_bank]
            call bo_bcopy
            ld hl, BW_V                     ; (its variables, but the palettes kept in them; no tiles of the step's own)
            ld b, $40
            xor a
.z:         ld [hl+], a
            dec b
            jr nz, .z
            ld hl, BW_MB
            ld b, 10
.z2:        ld [hl+], a
            dec b
            jr nz, .z2
            ld a, 129 - 2 * CS_NMAX
            ld [D_SLOT], a
            ld hl, D_VRAM
            ld de, $9000 + 16 * (129 - 2 * CS_NMAX)
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld hl, D_VR1
            ld de, $9000 + 16 * (129 - CS_NMAX)
            ld a, e
            ld [hl+], a
            ld [hl], d
            ld a, 2                         ; (boss.s bw_arm: cs_arm)
            ld [D_GCF], a
            ld hl, cs_ram                   ; the code
            ld de, CS_RAM
            ld bc, cs_ram_end - cs_ram
            call memcpy
            ld hl, BOW
            ld a, $C3
            ld [hl+], a
            ld a, low(CS_RAM)
            ld [hl+], a
            ld a, high(CS_RAM)
            ld [hl+], a
            ld a, $C3
            ld [hl+], a
            ld a, low(bw_vbl)
            ld [hl+], a
            ld [hl], high(bw_vbl)
            ld hl, cs_evd                   ; the bands' colours
            ld de, CS_EVT
            ld bc, 78
            call memcpy
            call cs_evb
            call cs_palc
            xor a
            call cs_opal
            ld a, 4
            ldh [rSVBK], a
            xor a
            ldh [bo_flp], a
            ld [cs_on], a
            ld a, 1
            ldh [bo_v], a
            ret
; the line interrupts' records from CS_EVT (WRAM 7)
cs_evb:     ld hl, CS_EVT + 14
            ld de, CS_EV
            ld b, CS_NEV
.e:         ld a, [hl+]                     ; the lines to the next
            push af
            ld a, [hl+]
            and a
            jr z, .m
            push af                         ; a palette's three colours
            ld a, 3
            ld [de], a
            inc e
            pop af
            ld c, 3
.c:         ld [de], a
            inc e
            push af
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            pop af
            inc a
            inc a
            dec c
            jr nz, .c
            jr .n
.m:         ld a, 4                         ; the mech's palettes 0-3's colour 0
            ld [de], a
            inc e
            ld a, $80 + 8 * CS_K
            ld c, 4
.d:         ld [de], a
            inc e
            push af
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl-]
            ld [de], a
            inc e
            pop af
            add a, 8
            dec c
            jr nz, .d
            ld a, l
            add a, 6
            ld l, a
.n:         ld a, e
            or 15
            ld e, a
            pop af
            ld [de], a
            inc e
            dec b
            jr nz, .e
            ret
; the mech's palettes in BW_PC: its own or the hit's (cs_h42 odd), the cycled one, for the next V-Blank
cs_palc:    ld hl, D_PAL
            ld a, [cs_h42]
            rra
            jr nc, .n
            ld hl, D_DEAD
.n:         ld de, BW_PC
            ld bc, 48
            call memcpy
            ld a, [cs_cy]
            ld b, a
            add a, a
            add a, b
            add a, a
            add a, low(cs_cyc)
            ld l, a
            ld a, high(cs_cyc)
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld [BW_PC + 18], a
            ld [BW_PC + 30], a
            ld a, [hl+]
            ld [BW_PC + 19], a
            ld [BW_PC + 31], a
            ld de, BW_PC + 20
            ld b, 4
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ret
cs_cyc:     incbin_bytes CS_CYC
cs_evd:     incbin_bytes CS_EVD

; the code in WRAM 7 (copied there: only relative jumps inside)
cs_ram:     ldh a, [cur_rb]                 ; (main.s bo_step's BOW_BUILD)
            push af
            ldh a, [hbank]
            push af
            ld a, CHAOSB
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call cs_build
            pop af
            ldh [hbank], a
            pop af
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
; (view.s rw_ev through res.s bw_rnx) the next record and its line
cs_rnx0:    ldh a, [rw_p]
            or 15
            ld l, a
            ld h, high(CS_EV)
            ld a, [hl+]
            and a
            jr z, .e
            ld b, a
            ld a, l
            ldh [rw_p], a
            ldh a, [rw_ln]
            add a, b
            ldh [rw_ln], a
            cp 143
            ret c
.e:         xor a
            ldh [rw_ln], a
            ret
cs_ram_end:

; the step's picture (WRAM 7 mapped): the mech's cells for its place into the map mirror, over the space's; its tiles go
; up in the next V-Blank (boss.s bw_tup)
cs_build:   ld a, [ce_md]
            and a
            call z, cs_fade
            ldh a, [bo_v]                   ; (the last step's tiles not up yet; the copy in flight shown only at the
            bit 3, a                        ;   step's V-Blank: this step's made the next)
            ret nz
            call cs_skip
            ret c
            ld a, [ce_md]
            and a
            jp nz, ce_build
            ld a, [cs_req]
            and a
            jr nz, .on
            ld a, [cs_on]                   ; not shown any more: its cells and palettes out
            and a
            ret z
            call bw_wait
            call cs_rest
            xor a
            ld [cs_on], a
            call cs_atts
            ld a, 3
            ld [bw_pal], a
            ld hl, bo_v
            set 1, [hl]
            ld a, 1
            ld [map_dirty], a
            ld [bw_set], a
            ret
.on:        ld a, [cs_pch]                  ; its palettes
            and a
            jr z, .np
            xor a
            ld [cs_pch], a
            ldh a, [fd_f]
            rla
            jr c, .np
            call cs_palc
            ldh a, [bo_v]
            bit 1, a
            jr nz, .np                      ; (due already)
            ld a, 1
            ld [bw_pal], a
            ld hl, bo_v
            set 1, [hl]
.np:        ld a, [cam_x]                   ; its place against the space's cells: the first one and the offset
            and 7
            ld e, a
            ld d, 0
            ld a, [cs_sx]
            ld l, a
            ld a, [cs_sx + 1]
            ld h, a
            add hl, de
            ld a, l
            and 7
            ld c, a                         ; C: the X offset
            call cs_d8
            ld [cs_t + 0], a                ; +0 the screen column (signed)
            ld a, [cam_y]
            and 7
            ld e, a
            ld a, [cs_sy]
            ld l, a
            ld a, [cs_sy + 1]
            ld h, a
            add hl, de
            ld a, l
            and 7
            add a, a
            add a, a
            add a, a
            or c
            ld c, a                         ; C: the offsets' number
            call cs_d8
            ld [cs_t + 1], a                ; +1 the screen row
            call cs_cell
            ld l, c                         ; CS_TAB + 5 n: the list, the tiles
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, de
            ld de, cs_tab
            add hl, de
            ld a, [hl+]
            add a, low(cs_lists)
            ld e, a
            ld a, [hl+]
            adc a, high(cs_lists)
            ld d, a
            push de
            ld a, [hl+]
            add a, CS_TB
            ld b, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push bc
            push hl
            call bw_wait                    ; (the mirror's copy done)
            call cs_rest
            pop hl
            pop bc
            ld a, b                         ; the tiles: boss.s bw_tup's
            ld [bw_tq], a
            ld a, l
            ld [bw_tq + 1], a
            ld a, h
            ld [bw_tq + 2], a
            xor a
            ld [bw_tqd], a
            ld a, [bw_set]
            xor 1
            ld [bw_set], a
            ld c, 129 - 2 * CS_NMAX         ; C: the next tile
            jr z, .s0
            ld c, (129 - CS_NMAX) & 255
.s0:        ld a, [cs_on]
            and a
            jr nz, .r
            inc a                           ; the first picture: with its palettes
            ld [cs_on], a
            push bc
            call cs_attf
            pop bc
            ld a, 4
            ld [bw_pal], a
            ld hl, bo_v
            set 1, [hl]
.r:         pop hl
            ld a, [hl+]
            ld [bw_nt], a
            ld a, 1
            ldh [rSVBK], a
            xor a
            ld [cs_t + 6], a                ; (CS_SV's end)
            call cs_runs
            ld a, [cs_act]
            cp 2
            ld hl, ce_prio
            ld a, MOVB
            call z, far_call
cs_bend:    ld a, [cs_t + 6]
            ld [cs_np], a
            ld a, 7
            ldh [rSVBK], a
            ld hl, bo_v                     ; (the tiles due: before the copy is shown)
            set 3, [hl]
            set 6, [hl]                     ; (made, not shown yet: boss.s bw_skip)
            ld a, 1
            ld [map_dirty], a
            ret
; the screen's cell of the camera: cs_t + 2, + 3
cs_cell:    ld a, [cam_x]
            rrca
            rrca
            rrca
            and 31
            ld [cs_t + 2], a                ; +2 the map's column at the screen's left, +3 the row at its top
            ld a, [cam_y]
            rrca
            rrca
            rrca
            and 31
            ld [cs_t + 3], a
            ret
; HL >> 3 -> A
cs_d8:      sra h
            rr l
            sra h
            rr l
            sra h
            rr l
            ld a, l
            ret
; the runs at HL: row, column, count, attributes; $FF. C the first tile
cs_runs:
.l:         ld a, [hl+]
            cp $FF
            ret z
            ld b, a
            ld a, [cs_t + 1]
            add a, b
            ld d, a                         ; the screen row (-1 .. 19)
            inc a
            cp 21
            jr nc, .skr
            ld a, [cs_t + 3]                ; the map's: DE = the mirror's attributes' row
            add a, d
            and 31
            ld d, 0
            add a, a
            add a, a
            add a, a
            add a, a
            rl d
            add a, a
            rl d
            ld e, a
            ld a, d
            add a, high(MAPA)
            ld d, a
            ld a, [cs_t + 0]                ; the screen column
            add a, [hl]
            inc hl
            ld b, [hl]                      ; B: the count
            inc hl
.lc:        inc a                           ; columns under -1 left out
            bit 7, a
            jr z, .in
            inc hl
            inc c
            dec b
            jr nz, .lc
            jr .l
.in:        cp 23                           ; over 21: the rest left out
            jr nc, .sk
            push hl                         ; A: the screen column + 1
            ld h, a
            ld a, 23                        ; at most 23 - A cells
            sub h
            cp b
            ld l, 0                         ; L: those left out at the end
            jr nc, .f
            ld l, a
            ld a, b
            sub l
            ld b, l
            ld l, a
.f:         ld a, l
            ld [cs_t + 4], a
            ld a, [cs_t + 2]
            add a, h
            dec a
            and 31
            pop hl
            or e
            ld e, a
; B cells from DE on, going on at the row's start past its end
.seg:       ld a, b
            ld [cs_t + 5], a
            ld a, e                         ; the cells to the map's edge
            and 31
            cpl
            add a, 33
            cp b
            jr nc, .s1
            push af                         ; (two runs)
            ld b, a
            call .run
            ld a, e                         ; (E a row on, D the same: back to this row's start)
            sub 32
            ld e, a
            pop af
            ld b, a
            ld a, [cs_t + 5]
            sub b
            ld b, a
.s1:        call .run
            ld a, [cs_t + 4]
            and a
            jr z, .l
            ld b, a
            jr .sk
.skr:       inc hl                          ; (the whole row off the screen)
            ld b, [hl]
            inc hl
.sk:        ld a, b                         ; B cells left out
            add a, c
            ld c, a
            ld a, b
            add a, l
            ld l, a
            jp nc, .l
            inc h
            jp .l
; a run: B cells at DE, attributes at HL, tiles from C on; into the list
.run:       push hl
            ld a, [cs_t + 6]
            ld l, a
            ld h, high(CS_SV)
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, l
            ld [cs_t + 6], a
            pop hl
.c:         ld a, [hl+]
            ld [de], a
            res 2, d
            ld a, c
            ld [de], a
            set 2, d
            inc c
            inc e
            dec b
            jr nz, .c
            ret
; ---- the end's pictures (ce_md): the results' words, a list a band; Tails's plane (csend.s ce_plane). Their tiles go up
; by CE_TUP's list (WRAM 7: count, bank (2), source (2), place (2), 0; count 0 the end)
ce_build:   dec a
            jr nz, .pl
            call bw_wait
            call cs_rest
            ld hl, CE_SEG
            ld a, [cs_on]
            and a
            jr nz, .r
            inc a                           ; the first picture: the palettes, the lines' colours, the numbers' tiles
            ld [cs_on], a
            call cs_attf
            ld hl, cs_xpal
            ld de, BW_PC
            ld bc, 32
            ld a, MOVB
            call bo_bcopy
            ld hl, cs_xev
            ld de, CS_EV
            ld bc, 96
            ld a, MOVB
            call bo_bcopy
            ld a, 4
            ld [bw_pal], a
            ld hl, bo_v
            set 1, [hl]
            ld a, 2
            ldh [rSVBK], a
            ld a, [RS_RB]
            ld b, a
            ld a, 7
            ldh [rSVBK], a
            ld hl, CE_SEG
            ld a, 20
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, 1
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, $44
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, $88
            ld [hl+], a
            inc l
.r:         ld a, l
            ld [cs_t + 7], a                ; +7 the list's end
            call cs_cell
            ld a, [bw_set]
            xor 1
            ld [bw_set], a
            ld c, CS_X0
            jr z, .s0
            ld c, (CS_X0 + CS_XMAX) & 255
.s0:        xor a
            ld [cs_t + 6], a
            ld [cs_t + 1], a
            ld b, 0                         ; B: the band
.b:         push bc
            ld a, b                         ; its X: -X, from 116 on 256 - X
            add a, a
            add a, a
            add a, low(RS_BAND + 3)
            ld l, a
            ld h, high(RS_BAND)
            ld a, 2
            ldh [rSVBK], a
            ld a, [hl]
            ld h, 0
            cp 116
            jr nc, .o
            and a
            jr z, .o
            dec h
.o:         cpl
            inc a
            ld l, a
            ld a, [cam_x]
            and 7
            ld e, a
            ld d, 0
            add hl, de
            ld a, l
            and 7
            ld c, a
            call cs_d8
            ld [cs_t], a
            ld a, c                         ; CS_XTAB + 5 (5 o + band)
            add a, a
            add a, a
            add a, c
            add a, b
            ld c, a
            add a, a
            add a, a
            add a, c
            add a, low(cs_xtab)
            ld l, a
            ld a, high(cs_xtab)
            adc a, 0
            ld h, a
            ld a, [hl+]
            add a, low(cs_xlst)
            ld e, a
            ld a, [hl+]
            adc a, high(cs_xlst)
            ld d, a
            pop bc
            push bc
            push de
            ld a, 7
            ldh [rSVBK], a
            ld a, [cs_t + 7]                ; its tiles
            ld e, a
            ld d, high(CE_SEG)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, CS_LB
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            inc e
            call ce_adr
            ld a, l
            ld [de], a
            inc e
            ld a, h
            ld [de], a
            inc e
            inc e
            ld a, e
            ld [cs_t + 7], a
            ld a, 1
            ldh [rSVBK], a
            pop hl
            call cs_runs
            ld a, c
            pop bc
            ld c, a
            inc b
            ld a, b
            cp 5
            jr nz, .b
.e:         ld a, 7
            ldh [rSVBK], a
            ld a, [cs_t + 7]
            ld l, a
            ld h, high(CE_SEG)
            ld [hl], 0
            ld a, low(CE_SEG)
            ld [CE_SP], a
            ld a, $FF
            ld [bw_nt], a
            jp cs_bend
.pl:        call bw_wait
            call cs_rest
            ld a, [cs_on]
            cp 2
            jr z, .p1
            ld a, 2                         ; the plane's first picture (here only clouds are left on the screen: two
            ld [cs_on], a                   ;   palettes for all of them)
            call cs_attf
            ld hl, cs_btop
            ld de, CS_EVT
            ld bc, 12
            ld a, MOVB
            call bo_bcopy
            ld hl, cs_ppal
            ld de, BW_PC
            ld bc, 48
            ld a, MOVB
            call bo_bcopy
            ld a, 4
            ld [bw_pal], a
            ld hl, bo_v
            set 1, [hl]
.p1:        call cs_cell
            ld a, [bw_set]
            xor 1
            ld [bw_set], a
            ld hl, ce_plane
            ld a, MOVB
            call far_call
            jr .e
; tile C of VRAM bank 1 -> HL its address
ce_adr:     ld a, c
            swap a
            ld l, a
            and $0F
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld a, h
            bit 3, a
            jr nz, .h
            or $10
.h:         or $80
            ld h, a
            ret
cs_xtab:    incbin_bytes CS_XTAB
cs_xlst:    incbin_bytes CS_XLST
; the mech's runs out of the mirror (the map without it: with bit 4 of the address' high byte on)
cs_rest:    ld a, 1
            ldh [rSVBK], a
            ld hl, CS_SV
.r:         ld a, [cs_np]
            cp l
            jr z, .x
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld b, a
.c:         set 4, d
            ld a, [de]
            res 4, d
            ld [de], a
            res 2, d
            set 4, d
            ld a, [de]
            res 4, d
            ld [de], a
            set 2, d
            inc e
            dec b
            jr nz, .c
            jr .r
.x:         xor a
            ld [cs_np], a
            ld a, 7
            ldh [rSVBK], a
            ret
; the mirror's attributes: the fight's; the level's
cs_attf:    ld hl, CS_MAPA
            jr cs_atts.c
cs_atts:    ld hl, CS_ATT
.c:         ld a, 1
            ldh [rSVBK], a
            ld de, MAPA
            ld bc, $400
            call memcpy
            ld a, 7
            ldh [rSVBK], a
            ret
; carry: not this step (bow.s bw_skip: the map copy in flight would be shown only at the step's V-Blank; its .on: late in
; the step's second frame the picture before stays, once, never two in a row)
cs_skip:    ld a, [hd_attr]
            ld b, a
            ld a, [hd_rem]
            ld c, a
            or b
            ld d, a
            ldh a, [map_fl]
            or d
            jr nz, .fl
            ldh a, [bo_v]                   ; (bit 6: the last one's copy still to start)
            add a, a
            add a, a
            ret c
            jr .late
.fl:
            ldh a, [vbl_last]
            ld d, a
            ldh a, [vbl_cnt]
            sub d
            jr nz, .y
            ld a, c
            and a
            jr nz, .y
            ldh a, [rHDMA5]
            bit 7, a
            ld c, 0
            jr nz, .d
            and $7F
            inc a
            ld c, a
.d:         ld a, b
            and a
            ld a, c
            jr z, .t
            add a, 64
.t:         ld c, a
            ldh a, [rLY]
            add a, c
            ret c
            cp 144
            ccf
            ret c
.late:      ldh a, [vbl_last]
            ld d, a
            ldh a, [vbl_cnt]
            sub d
            dec a
            jr nz, .n
            ldh a, [rLY]
            cp 144
            jr nc, .l
            cp BW_LATE
            jr c, .n
            jr .l
.l:         ld a, [cs_lt]
            xor 1
            ld [cs_lt], a
            rra
            ret
.n:         xor a
            ld [cs_lt], a
            ret
.y:         scf
            ret
; the bands' colours as dark as the fade has the palettes (bgc.s fd_step: from the next V-Blank on)
cs_fade:    ldh a, [fd_f]
            rla
            ld b, 0
            jr nc, .z
            ldh a, [fd_lv]
            ld b, a
.z:         ld a, [cs_fl]
            cp b
            ret z
            ld a, b
            ld [cs_fl], a
            ld hl, cs_evd
            ld de, CS_EVT
            ld c, 7
            call .n
            ld c, CS_NEV
.r:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            push bc
            ld c, 3
            call .n
            pop bc
            dec c
            jr nz, .r
            jp cs_evb
; C colours HL -> DE, level B (each component - 2 B, at least 0)
.n:         push bc
            ld a, b                         ; ($20 + n: brighter)
            bit 5, a
            jr z, .dk
            and 15
            add a, a
            cpl
            inc a
            ld b, a
            jr .d
.dk:        add a, a
            ld b, a                         ; B: off each component
.d:
            ld a, [hl+]
            ld c, a
            and 31
            call .s
            push af                         ; red
            ld a, [hl]
            ld [cs_t + 8], a
            ld a, c                         ; green
            rlca
            rlca
            rlca
            and 7
            ld c, a
            ld a, [hl]
            and 3
            add a, a
            add a, a
            add a, a
            or c
            call .s
            ld c, a
            rrca
            rrca
            rrca
            ld c, a
            and $E0
            push hl
            pop hl
            ld [cs_t + 9], a
            ld a, c
            and 3
            ld c, a                         ; C: green's high bits
            ld a, [hl+]
            rrca
            rrca
            and 31
            call .s
            add a, a
            add a, a
            or c
            ld c, a
            pop af
            push hl
            ld hl, cs_t + 9
            or [hl]
            pop hl
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            inc de
            pop bc
            dec c
            jr nz, .n
            ret
.s:         bit 7, b
            jr nz, .w
            sub b
            ret nc
            xor a
            ret
.w:         sub b
            cp 32
            ret c
            ld a, 31
            ret

cs_tab:     incbin_bytes CS_TAB            ; per place in a cell (8 y + x): its list, its tiles' bank, address
cs_lists:   incbin_bytes CS_LISTS
chaos_end:

section bank BOSSB, boss_end
; (boss.s bw_arm, WRAM 7 mapped; D_GCF 2) a picture's start: the bands' first colours, the first line interrupt. Not while
; the mech's first picture waits for its flip (its palettes come with it)
cs_arm:     ldh a, [bo_v]
            bit 1, a
            ld a, [cs_on]
            ld b, a                         ; B: the bands' events on
            jr z, .g
            ld a, [bw_pal]
            cp 4
            jr z, .o
            cp 3
            jr nz, .g
            ld b, 1                         ; (the mech's last picture still shown)
.g:         ld a, b                         ; (2, the plane: no lines; its fade has all the palettes)
            cp 2
            jr nz, .g1
            ld b, 0
            ldh a, [fd_f]
            rla
            jr c, .p
.g1:        ld hl, CS_EVT
            ld c, low(rBCPS)
            ld a, $82
            call .c3
            ld a, $8A
            call .c3
            ld a, b
            and a
            jr z, .p
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, $80 + 8 * CS_K
            ld l, 4
.m:         ldh [c], a
            inc c
            push af
            ld a, e
            ldh [c], a
            ld a, d
            ldh [c], a
            pop af
            dec c
            add a, 8
            dec l
            jr nz, .m
            ldh a, [rSCY]
            ld l, a
            ld a, 119
            sub l
            ldh [rw_ln], a
            ld a, low(CS_EV)
            ldh [rw_p], a
            ld a, high(CS_EV)
            ldh [rw_p + 1], a
.p:         ld a, [CS_OBD]                  ; the object palettes 1-3
            and a
            jr z, .o
            ldh a, [fd_f]
            rla
            jr c, .o
            ld a, [CS_OBD]
            ld c, a
            xor a
            ld [CS_OBD], a
            ld hl, CS_OBP
            ld a, $88
            ld b, 24
            bit 1, c
            jr z, .q0
            ld l, low(CS_OBP - 8)           ; (bit 1: the palettes 0-3)
            ld a, $80
            ld b, 32
.q0:        ldh [rOCPS], a
.q:         ld a, [hl+]
            ldh [rOCPD], a
            dec b
            jr nz, .q
.o:         ldh a, [fx_lyc]
            jp set_lyc
.c3:        ldh [c], a
            inc c
            ld a, 3
            ld d, a
.c:         ld a, [hl+]
            ldh [c], a
            ld a, [hl+]
            ldh [c], a
            dec d
            jr nz, .c
            dec c
            ret
; (bw_arm past line 151: the step's V-Blank work took longer) the palettes stay as the V-Blank's start set them, but the
; rows' lines are this picture's scroll's: only rw_ln / rw_p, with three lines at least before the first (else as they were)
bw_arml:    ld a, [D_GCF]
            and a
            ret z
            cp 2
            jr z, .cs
            ld a, [bw_pal]
            cp 3
            ret z
            ld hl, BW_RS
            ld a, [bw_rs]
            and a
            jr z, .s0
            ld l, low(BW_RS + 90)
.s0:        ld a, [hl+]
            add a, a
            add a, a
            add a, a
            ld b, a
            ldh a, [rSCY]
            cpl
            inc a
            add a, b
            ld d, a                         ; D = row 0's line
            ld a, l
            add a, 18
            ld l, a
.r:         ld a, [hl]
            inc a
            ld e, 0
            jr z, .set                      ; (no row more: none)
            ld a, d
            add a, 8
            ld d, a
            cp 3
            jr c, .n
            cp $C8
            jr nc, .n
            cp 144
            jr nc, .set
            dec a
            ld e, a
            jr .set
.n:         ld a, l
            add a, 10
            ld l, a
            jr .r
.cs:        ldh a, [bo_v]                   ; (Chaotic Space's bands, as cs_arm)
            bit 1, a
            ret nz
            ld a, [cs_on]
            dec a
            ret nz
            ldh a, [rSCY]
            ld e, a
            ld a, 119
            sub e
            ld e, a
            ld hl, CS_EV
; E: the first line (0 none), HL: its record
.set:       ldh a, [rLY]
            add a, 3
            ld d, a
            cp 144
            jr nc, .ok
            ldh a, [rw_ln]                  ; (the one set before still to come)
            and a
            jr z, .o0
            cp d
            ret c
.o0:        ld a, e
            and a
            jr z, .ok
            cp d
            ret c
.ok:        di
            ld a, e
            ldh [rw_ln], a
            ld a, l
            ldh [rw_p], a
            ld a, h
            ldh [rw_p + 1], a
            ldh a, [fx_lyc]
            call set_lyc
            reti
cs_arm_end:
