section bank MOVB, mv_code_end
; ---- Sonic Pocket Adventure for Game Boy Color: Chaotic Space's end, our own code from what LvlCS_GameClear ..
; LvlCS_GoodEnd, TlsPln_CS* and CSEmer_* do (the boss's and the player's parts: chaos.s). The act results' words and
; Tails's plane are drawn over the moving space as the mech was (chaos.s ce_build; chaos.py text, tornado); the
; numbers, the propeller's blades and the emeralds are OAM entries made here (ce_oam, from spr.s cs_oamf).
; the plane's object: its place; +38 the emeralds' angle, +39 their stage, +3A their radius (8.8), +3C a timer, +40 the
; screen X a step ago (7), +48 the blades' Y a step ago

e_prg:      ld a, MOVB
            jp obj_setprg
e_w:        ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
ce_flash:   ld a, [cs_t]
            ld b, a
            ld hl, be_fadt
            ld a, OBJ5B
            jp far_call
; the level's own object, each step (its state in cs_ls)
ce_lobj:    ld a, [cs_ls]
            add a, a
            add a, low(.t)
            ld l, a
            ld a, high(.t)
            adc a, 0
            ld h, a
            call e_w
            jp hl
.t:         dw .s0, .s1, .s2, .s3, .s4, .s5, .s6, .s7, .s8
.nx:        ld hl, cs_ls
            inc [hl]
            ret
.s0:        ld a, [cs_act]                  ; the results' copies ahead (res.s rs_prep), its ACT word this level's
            cp 4
            ret c
            ld hl, rs_prep
            ld a, CARDB
            call far_call
            ld a, 2
            ldh [rSVBK], a
            ld hl, RS_HDR + H_SCR
            ld a, low(CS_ACT)
            ld [hl+], a
            ld [hl], high(CS_ACT)
            ld a, 7                         ; the uploads' code
            ldh [rSVBK], a
            ld hl, ce_ram
            ld de, CE_TUP
            ld bc, ce_ram_end - ce_ram
            call memcpy
            ld a, 4
            ldh [rSVBK], a
            jr .nx
.s1:        ld a, [cs_act]                  ; LvlCS_GameClear
            cp 5
            ret nz
            ld hl, 1000
            call add_score
            ld hl, rs_load
            ld a, CARDB
            call obj_newa
            jr c, .nc
            ld a, e
            ld [cs_bob], a
            ld a, d
            ld [cs_bob + 1], a
            ld a, e
            or $0D
            ld e, a
            ld a, 1
            ld [de], a
.nc:        ld a, 5
            call snd_group
            ld hl, $25
            call snd_play
            xor a
            ld [cs_by], a
            ld [cs_by + 1], a
            ld e, a
            ld a, $0C
            call os8
            ld hl, ce_ob0.p + 8             ; (the numbers' palette back)
            call ce_ob0
            ld a, 1
            ld [ce_md], a
            jr .nx
.s2:        ld hl, cs_by                    ; LvlCS_ClearWait: the results over, 300 steps at least
            inc [hl]
            jr nz, .s2a
            inc hl
            inc [hl]
.s2a:       ld a, $0C
            call og8
            and a
            ret z
            ld hl, cs_by
            call e_w
            ld de, 300
            call cps
            ret c
            ld e, 0
            ld a, $0C
            call os8
            ld hl, cs_bob                   ; TCardOut_Load (res.s rs_idle)
            call e_w
            ld a, l
            or $0D
            ld l, a
            ld [hl], 3
            jp .nx
.s3:        ld a, $0C                       ; LvlCS_EndCam
            call og8
            and a
            ret z
            xor a
            ld [ce_md], a
            ld [cs_req], a
            ld [cs_ylo], a
            ld [ce_em], a
            ld [cs_h43], a
            ld a, 6
            ld [cs_act], a
            ld a, 5
            call snd_group
            ld hl, $B2
            call snd_play
            ld hl, ce_pln
            ld a, MOVB
            call obj_newa
            jp .nx
.s4:        ld a, [cam_y]                   ; LvlCS_CopyMap
            cp $B8 - $68
            ret c
            ld hl, cs_rw2
            ld a, CHAOSB
            call far_call
            jp .nx
.s5:        ld a, [cs_act]                  ; LvlCS_ToWhite: a level lighter every 3 steps
            cp 10
            ret nz
            ld hl, cf_snap
            ld a, 2
            call far_call
            jp .nx
.s6:        ld hl, cf_keep
            ld a, 2
            call far_call
            ld a, $20
            ld [cs_by], a
            ld a, 1
            ld [cs_by + 1], a
            jp .nx
.s7:        ld hl, cs_by + 1
            dec [hl]
            ret nz
            ld [hl], 3
            dec hl
            inc [hl]
            ld a, [hl]
            ld [cs_t], a
            cp $30
            jp c, ce_flash
            inc hl
            ld [hl], 60
            jp .nx
.s8:        ld hl, cs_by + 1                ; a second, then the ending
            dec [hl]
            ret nz
            ld a, 1
            ldh [rSVBK], a
            jp mv_good                      ; (mov.s: then the title)

; ---- Tails's plane (TlsPln_CS*): once he has sunk far enough, up from under the screen to him
ce_pln:     ld a, [P_Y + 1]
            and a
            ret nz
            ld a, [P_Y]
            cp $7D
            ret nc
            ld a, [P_X]
            sub $20
            ld e, a
            ld a, [P_X + 1]
            sbc 0
            ld d, a
            ld a, $12
            call os16
            ld de, 0
            ld a, $15
            call os16
            ld a, $17
            call os16
            ld a, 2                         ; (no sprites of its own yet)
            ldh [rSVBK], a
            xor a
            ld [CE_LF], a
            ld [CE_LB], a
            ld a, 4
            ldh [rSVBK], a
            ld a, 3
            ld [ce_md], a
            xor a
            ld [cs_t + 15], a
            ld hl, .ld
            call e_prg
            jp ce_show
.ld:        ld hl, $B3
            call snd_play
            ld hl, .fly
            call e_prg
.fly:       ld a, $12
            call og16
            ld a, [P_X]
            sub l
            ld c, a
            ld a, [P_X + 1]
            sbc h
            ld b, a
            ld a, $16
            call og16
            ld a, $4C
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            ld h, b
            ld l, c
            call o_atan
            ld de, $B0
            call o_sine
            push de
            ld d, h
            ld e, l
            ld a, $1A
            call os16
            pop de
            ld a, $1C
            call os16
            call obj_addspd
            call ce_show
            ld a, $12
            call og16
            ld a, [P_X]
            ld e, a
            ld a, [P_X + 1]
            ld d, a
            call cps
            ret c
            ld a, 7
            ld [cs_act], a
            ld hl, ce_ride
            jp e_prg
ce_ride:    ld a, [ce_em]
            and a
            call nz, ce_emer
; TlsPln_Show: its place on the screen for the picture (ce_plane); the propeller's blades
ce_show:    ld a, $12
            call og16
            ld bc, -$30
            add hl, bc
            ld a, [cs_vx]
            ld c, a
            ld a, [cs_vx + 1]
            ld b, a
            ld a, l
            sub c
            ld [cs_sx], a
            ld a, h
            sbc b
            ld [cs_sx + 1], a
            ld a, $16
            call og16
            ld a, [cam_y]
            ld c, a
            ld a, low($B8 + $97 - 2)
            sub l
            ld e, a
            ld a, high($B8 + $97 - 2)
            sbc h
            ld d, a
            ld a, e
            sub c
            ld e, a
            ld [cs_sy], a
            ld a, d
            sbc 0
            ld [cs_sy + 1], a
            ld a, 1
            ld [cs_req], a
            ld a, [ce_em]                   ; (the emeralds begin the list)
            and a
            jr nz, .b
            ld a, 2
            ldh [rSVBK], a
            xor a
            ld [CE_LF], a
            ld a, 4
            ldh [rSVBK], a
.b:         ld a, [cs_sy + 1]
            and a
            ret nz
            ld a, [g_timer]                 ; (TlsPln_PropDraw: 0, 0, 1, 2 (none))
            and 3
            jr z, .f
            dec a
.f:         cp 2
            jr z, .nb
            add a, a                        ; the tiles: 12 emeralds', 6 a picture
            ld b, a
            add a, a
            add a, b
            add a, 128 + 12
            ld c, a
            ld a, [cs_sy]
            add a, 9 + 16
            ld b, a
            ld a, $48                       ; (its Y a step ago: between)
            call ozf
            ld a, [hl]
            ld [hl], b
            and a
            jr nz, .p
            ld a, b
.p:         sub b
            sra a
            ld e, a                         ; E: half its way back
            ld a, [cs_sx]
            add a, 60 + 8
            ld d, a
            ld a, 2
            ldh [rSVBK], a
            ld a, 3
.l:         push af
            ld a, b
            cp 160
            jr nc, .o
            push de
            ld a, d
            ld d, 8                         ; (VRAM bank 1, palette 0)
            ld h, high(CE_LF)
            ld l, low(CE_LF)
            call ce_put
            pop de
.o:         inc c
            inc c
            ld a, b
            add a, 16
            ld b, a
            pop af
            dec a
            jr nz, .l
            ld a, 4
            ldh [rSVBK], a
            ret
.nb:        ld a, $48
            call ozf
            ld a, [cs_sy]
            add a, 9 + 16
            ld [hl], a
            ret
; an entry into the list HL (WRAM 2): y B, its half way back E, x A (the same between), tile C, attributes D
ce_put:     push bc
            push af
            ld a, [hl]
            inc [hl]
            push bc
            ld b, a
            add a, a
            add a, b
            add a, a
            inc a
            add a, l
            ld l, a
            pop bc
            ld a, b
            ld [hl+], a
            add a, e
            ld [hl+], a
            pop af
            ld [hl+], a
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld [hl], d
            pop bc
            ret

; ---- the seven emeralds (CSEmer_*) round him: out to 48 px, a second, in again, and away. The nearest first
ce_emer:    ld a, $39
            call og8
            dec a
            jr z, .hld
            dec a
            jr z, .cl
            dec a
            jr z, .out
            dec a
            jr z, .gone
            ld a, $3A                       ; the first step
            call og16
            ld a, h
            or l
            jr nz, .sp
            ld h, 8
.sp:        ld de, $80
            add hl, de
            ld a, h
            cp $30
            ld b, 4
            jr c, .set
            ld hl, $3000
            push hl
            ld a, 9
            ld [cs_act], a
            ld e, 60
            ld a, $3C
            call os8
            ld e, 1
            jr .ph
.hld:       ld a, $3C
            call ozf
            dec [hl]
            push af
            ld a, $3A
            call og16
            pop af
            ld b, 4
            jr nz, .set
            push hl
            ld e, 2
.ph:        ld a, $39
            call os8
            pop hl
            ld b, 4
            jr .set
.cl:        ld a, $3A
            call og16
            ld de, -$200
            add hl, de
            ld a, h
            cp 8
            ld b, 8
            jr nc, .set
            ld hl, $800
            push hl
            ld a, 10
            ld [cs_act], a
            ld e, 3
            jr .ph
.out:       ld a, $3A
            call og16
            ld de, $600
            add hl, de
            ld b, $0C
            ld a, h
            cp $61
            jr c, .set
            ld e, 4
            ld a, $39
            call os8
.gone:      ld a, 2
            ldh [rSVBK], a
            xor a
            ld [CE_LF], a
            ld [CE_LB], a
            ld [cs_t + 15], a
            ld a, 4
            ldh [rSVBK], a
            ret
.set:       push bc
            ld d, h
            ld e, l
            ld a, $3A
            call os16
            pop bc
            ld a, $38
            call ozf
            ld a, [hl]
            add a, b
            ld [hl], a
            ld [cs_t + 14], a               ; the first one's angle
            ld a, [ce_em]
            dec a
            jr nz, .pl
            ld a, 2                         ; (their palettes)
            ld [ce_em], a
            call ce_emp
.pl:        ld a, 2
            ldh [rSVBK], a
            xor a
            ld [CE_LF], a
            ld [CE_LB], a
            ld [cs_t + 15], a
            ld b, $70                       ; |the angle's way from the farthest place|: from $80 (in front) down, eight
.pass:      ld c, 0                         ;   places at a time
            ld a, [cs_t + 14]
            ld d, a
.e:         ld a, d                         ; D: this one's angle
            add a, $40
            bit 7, a
            jr z, .a
            cpl
            inc a
.a:         and $F0                         ; ($80: the very front)
            jr nz, .a1
            jr .a2
.a1:        cp $80
            jr nz, .a2
            ld a, $70
.a2:        cp b
            jr nz, .n
            push bc
            push de
            call .one
            pop de
            pop bc
.n:         ld a, d
            add a, $24
            ld d, a
            inc c
            ld a, c
            cp 7
            jr nz, .e
            ld a, b
            sub $10
            ld b, a
            jr nc, .pass
            ld a, 4
            ldh [rSVBK], a
            ret
; emerald C at angle D (B: its place's 16s; $40 on: in front)
.one:       ld a, 4
            ldh [rSVBK], a
            push bc
            push de
            ld a, $3B
            call og8
            pop de
            ld e, a
            ld a, d
            ld d, 0
            call o_sine                     ; HL = cos x the radius
            pop bc
            ld a, [P_X]
            add a, l
            ld hl, cs_vx
            sub [hl]
            ld d, a                         ; D: its X on the screen
            push bc
            push de
            ld a, c
            add a, $40
            call ozf
            pop de
            pop bc
            ld a, [hl]
            ld [hl], d
            and a
            jr nz, .h
            ld a, d
.h:         sub d
            sra a
            ld e, a                         ; E: half its way back
            ld a, 2
            ldh [rSVBK], a
            bit 6, b
            ld hl, CE_LB
            jr z, .bk
            push hl                         ; (chaos.s ce_plane: the plane's cells it is in front of)
            ld hl, cs_t + 15
            ld a, [hl]
            inc [hl]
            cp 6
            jr nc, .xs
            add a, low(cs_t + 8)
            ld l, a
            ld [hl], d
.xs:        pop hl
            ld hl, CE_LF
.bk:        push hl
            ld a, c                         ; its palette, tiles
            add a, a
            add a, low(ce_emt)
            ld l, a
            ld a, high(ce_emt)
            adc a, 0
            ld h, a
            ld a, [hl+]
            and a
            jr z, .p0
            add a, 2
.p0:        or 8
            ld b, a
            ld a, [hl]
            add a, a
            add a, a
            add a, 128
            ld c, a
            pop hl
            ld a, l                         ; (behind him: behind the clouds too)
            cp low(CE_LB)
            jr nz, .fr
            set 7, b
.fr:
            ld a, [cs_sy]                   ; (the plane stands: his height is its + 2)
            add a, 2 - 3 + 16
            push af
            ld a, d
            inc a                           ; (-7 + 8)
            ld d, a
            pop af
            call .half
            inc c
            inc c
            ld a, d
            add a, 8
            ld d, a
            ld a, [cs_sy]
            add a, 2 - 3 + 16
; a half: y A, x D, its way back E, tile C, attributes B, list HL (kept)
.half:      push hl
            push af
            ld a, [hl]
            inc [hl]
            push bc
            ld b, a
            add a, a
            add a, b
            add a, a
            inc a
            add a, l
            ld l, a
            pop bc
            pop af
            ld [hl+], a
            ld [hl+], a
            ld a, d
            add a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld [hl], b
            pop hl
            ret
; the explosions' red palette: OBJ 0 (bgc.s pal_canon), with 1-3
ce_red:     ld hl, ce_ob0.p
ce_ob0:     ld a, 7
            ldh [rSVBK], a
            ld de, CS_OBP - 8
            ld bc, 8
            call memcpy
            ld a, 2
            ld [CS_OBD], a
            ld a, 4
            ldh [rSVBK], a
            ret
.p:         incbin_bytes CS_RED
ce_emt:     incbin_bytes CS_EMTAB
ce_obe:     incbin_bytes CS_OBE
; their object palettes: 0-3 with the line interrupts' start (chaos.s cs_arm), 4-7 as the objects' (pal_buf)
ce_emp:     ld hl, ce_obe + 32
            ld de, pal_buf
            ld bc, 32
            call memcpy
            ld a, $0F
            ld [pal_dirty], a
            ld a, 7
            ldh [rSVBK], a
            ld hl, ce_obe
            ld de, CS_OBP - 8
            ld bc, 32
            call memcpy
            ld a, 2
            ld [CS_OBD], a
            ld a, 4
            ldh [rSVBK], a
            ret

; Chaotic Space's end (csend.s): the act results' numbers (res.s RS_DGA, before the objects), the entries at B in the lists' page (WRAM 2; spr.s
; cs_oamf: E the OAM's next)
ce_oam:     ld a, [ce_md]
            and a
            ret z
            ld l, b
            ld h, high(CE_LF)
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            dec b
            jr nz, .o
            ld a, l
            cp low(CE_LF)
            jr nz, .x
            ld hl, RS_DGA
            ld a, [hl+]
            and a
            jr z, .x
            ld b, a
.d:         ld a, e
            cp 160
            jr nc, .x
            ld c, 4
.d1:        ld a, [hl+]
            ld d, high(OAMBUF)
            ld [de], a
            ld d, high(OAMMID)
            ld [de], a
            inc e
            dec c
            jr nz, .d1
            dec b
            jr nz, .d
            jr .x
.o:         ld a, [hl+]
            and a
            jr z, .x
            ld b, a
.l:         ld a, e
            cp 160
            jr nc, .x
            ld d, high(OAMBUF)
            ld a, [hl+]
            ld [de], a
            ld d, high(OAMMID)
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            ld d, high(OAMBUF)
            ld a, [hl+]
            ld [de], a
            inc e
            ld c, 2
.l1:        ld a, [hl+]
            ld [de], a
            ld d, high(OAMMID)
            ld [de], a
            ld d, high(OAMBUF)
            inc e
            dec c
            jr nz, .l1
            dec b
            jr nz, .l
.x:         ld d, high(OAMBUF)
            ld a, 1
            ldh [rSVBK], a
            ret

; ---- the plane's picture (chaos.s ce_build; WRAM 7 mapped): its cells into the mirror, the uploads' list (cs_t + 7 its
; end, + 6 the runs' in CS_SV), the edge cells' tiles made with what is behind them
ce_plane:   xor a
            ld [cs_t + 6], a
            ld a, low(CE_SEG)
            ld [cs_t + 7], a
            ld a, [cs_h43]                  ; the emeralds' and the blades' tiles
            and a
            jr nz, .t
            inc a
            ld [cs_h43], a
            ld c, 128
            ld b, CS_NEM
            ld a, CS_LB
            ld de, CS_EMA
            call .seg
.t:         ld a, [cs_sy + 1]
            and a
            ret nz
            ld a, [cam_x]                   ; the offsets, its first cell on the screen (cs_t + 0, + 1)
            and 7
            ld e, a
            ld a, [cs_sx]
            add a, e
            ld b, a
            rrca
            rrca
            rrca
            and 31
            ld [cs_t + 0], a
            ld a, [cam_y]
            and 7
            ld e, a
            ld a, [cs_sy]
            add a, e
            ret c
            ld c, a
            rrca
            rrca
            rrca
            and 31
            ld [cs_t + 1], a
            cp 19
            ret nc
            ld a, c
            and 7
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, b
            and 7
            or c
            ld c, a                         ; CS_PTAB + 9 n
            ld b, 0
            ld l, c
            ld h, b
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, bc
            ld bc, ce_ptab
            add hl, bc
            ld a, [hl+]
            add a, CS_LB
            ld [ce_bk], a
            ld a, [hl+]
            ld [ce_nf], a
            ld a, [hl+]
            ld [ce_ne], a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a                         ; DE: the full tiles
            ld a, [hl+]
            ld [ce_ea], a
            ld a, [hl+]
            ld [ce_ea + 1], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL: the cells' list
            push de
            ld a, [ce_nf]
            ld c, a
            ld a, [ce_ne]
            add a, c
            ld c, a
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld de, CE_LST
            ld a, [ce_bk]
            call bo_bcopy
            pop de
            ld a, [bw_set]
            and a
            ld c, CE_SET0
            jr z, .s0
            ld c, CE_SET1
.s0:        ld a, c
            ld [ce_ti], a
            ld a, [ce_nf]
            ld b, a
            and a
            ld a, [ce_bk]
            call nz, .seg
            ld a, [ce_nf]
            ld b, a
            ld a, [ce_ti]
            add a, b
            ld c, a
            ld a, [ce_ne]
            ld b, a
            and a
            ld a, MOVB
            ld de, CE_BUF
            call nz, .seg
; the edge cells
            ld a, [ce_nf]                   ; HL: the first one in the list
            ld c, a
            add a, a
            add a, c
            add a, low(CE_LST)
            ld l, a
            ld h, high(CE_LST)
            ld de, CE_BUF
            ld a, [ce_ne]
            and a
            jr z, .cl
.m:         push af
            push hl
            push de
            ld a, [hl+]                     ; its map row - 25
            ld b, a
            ld a, [cs_t + 1]
            add a, b
            cp 19                           ; (under the screen)
            jr nc, .mn
            ld b, a
            ld a, [cam_y]
            rrca
            rrca
            rrca
            and 31
            add a, b
            sub 25
            cp 17
            jr nc, .mn
            ld b, a
            ld a, [cs_t + 0]
            add a, [hl]
            ld c, a
            ld a, [cs_t + 2]
            add a, c
            and 31
            add a, a
            add a, a
            add a, a
            ld l, a
            ld a, b
            add a, high(CS_ROWM)
            ld h, a                         ; HL: the light pixels behind it
            pop de
            push de
            call CE_TUP + ce_mrg0 - ce_ram
.mn:        pop de
            ld hl, 16
            add hl, de
            ld d, h
            ld e, l
            ld hl, ce_ea
            ld a, [hl]
            add a, 24
            ld [hl+], a
            jr nc, .mc
            inc [hl]
.mc:        pop hl
            inc hl
            inc hl
            inc hl
            pop af
            dec a
            jr nz, .m
; the cells into the mirror
.cl:        ld hl, CE_LST
            ld a, [ce_nf]
            ld b, a
            ld a, [ce_ne]
            add a, b
            ld b, a                         ; B: the cells left
            ld a, [ce_ti]
            ld c, a                         ; C: the tile
.c:         ld a, 7
            ldh [rSVBK], a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            ld h, a                         ; H: the attributes
            ld a, [cs_t + 1]
            add a, d
            cp 19
            jr nc, .cn
            ld d, a
            ld a, [cs_t + 0]
            add a, e
            cp 22
            jr nc, .cn
            ld e, a
            ld a, [ce_nf]                   ; a full cell: over the sprites, but where an emerald passes before it
            and a
            jr z, .np
            dec a
            ld [ce_nf], a
            set 7, h
            ld a, d
            cp 12
            call c, .em
.np:        ld a, [cs_t + 2]                ; its place in the mirror
            add a, e
            and 31
            ld e, a
            ld a, [cs_t + 3]
            add a, d
            and 31
            rrca
            rrca
            rrca
            ld d, a
            and $E0
            or e
            ld e, a
            ld a, d
            and 3
            add a, high(MAPA)
            ld d, a
            ld a, 1
            ldh [rSVBK], a
            ld a, h
            ld [de], a
            res 2, d
            ld a, c
            ld [de], a
            set 2, d
            ld a, [cs_t + 6]                ; (chaos.s cs_rest takes it out)
            ld l, a
            ld h, high(CS_SV)
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, 1
            ld [hl+], a
            ld a, l
            ld [cs_t + 6], a
            jr .cx
.cn:        ld a, [ce_nf]
            and a
            jr z, .cx
            dec a
            ld [ce_nf], a
.cx:        pop hl
            inc c
            dec b
            jr nz, .c
            ret
; the cell at the screen's column E: an emerald in front within 12 px -> H's bit 7 off
.em:        push bc
            push de
            ld a, [cam_x]
            and 7
            ld b, a
            ld a, e
            add a, a
            add a, a
            add a, a
            sub b
            add a, 4
            ld b, a
            ld a, [cs_t + 15]
            and a
            jr z, .ex
            cp 6
            jr c, .ec
            ld a, 6
.ec:        ld c, a
            ld de, cs_t + 8
.el:        ld a, [de]
            inc de
            sub b
            add a, 12
            cp 25
            jr c, .eh
            dec c
            jr nz, .el
            jr .ex
.eh:        res 7, h
.ex:        pop de
            pop bc
            ret
; B tiles of bank A at DE to tile C on: into the uploads' list (WRAM 7)
.seg:       push hl
            push af
            ld a, [cs_t + 7]
            ld l, a
            ld h, high(CE_SEG)
            ld a, b
            ld [hl+], a
            pop af
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, c
            swap a
            and $F0
            ld [hl+], a
            ld a, c
            swap a
            and $0F
            or $80
            ld [hl+], a
            inc l
            ld a, l
            ld [cs_t + 7], a
            pop hl
            ret
; the mech's cells where Eggman's pod is: over it (its place: cs_tgt, $CC; 6 x 7 cells)
ce_prio:    ld a, [cs_tgt]
            ld hl, cs_vx
            sub [hl]
            sub 20
            ld hl, cam_x
            add a, [hl]
            rrca
            rrca
            rrca
            and 31
            ld c, a                         ; C: the first column
            ld a, $B8 + $97 - $CC - 26      ; (its Y in the map: the view's own cancels)
            rrca
            rrca
            rrca
            and 31
            ld b, a                         ; B: the row
            ld a, 1
            ldh [rSVBK], a
            ld e, 7
.r:         ld a, b                         ; the row's address
            rrca
            rrca
            rrca
            ld l, a
            and 3
            or high(MAPA)
            ld h, a
            ld a, l
            and $E0
            or c
            ld l, a
            ld d, 6
.c:         bit 3, [hl]
            jr z, .n
            set 7, [hl]
.n:         ld a, l                         ; (round the row's end)
            and $E0
            push af
            ld a, l
            inc a
            and 31
            ld l, a
            pop af
            or l
            ld l, a
            dec d
            jr nz, .c
            ld a, b
            inc a
            and 31
            ld b, a
            dec e
            jr nz, .r
            ld a, 7
            ldh [rSVBK], a
            ret
ce_ptab:    incbin_bytes CS_PTAB
cs_xev:     incbin_bytes CS_XEV
cs_xpal:    incbin_bytes CS_XPALS
cs_ppal:    incbin_bytes CS_PPALS
cs_btop:    incbin_bytes CS_BTOP

; ---- the code in WRAM 7 (CE_TUP; only relative jumps inside). The uploads of the end's pictures, from boss.s bw_tup (VRAM
; bank 1, in a V-Blank): as many of the list's tiles as its lines leave time for
ce_ram:     ld a, [CE_SP]
            ld l, a
            ld h, high(CE_SEG)
.s:         ld a, [hl]
            and a
            jr z, .fin
            ld b, a
            ldh a, [rLY]
            cp 144
            jr c, .x
            cpl
            add a, 149
            jr nc, .x
            ld d, a
            add a, a
            add a, d
            add a, a
            add a, a
            add a, d                        ; 13 tiles a line
            jr z, .x
            cp b
            jr nc, .all
            ld b, a
.all:       ld a, [hl]                      ; B of them now
            sub b
            ld [hl+], a
            ld a, [hl+]
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld [MBC5_BANKH], a
            ld a, b                         ; DE = 16 B
            swap a
            ld e, a
            and $0F
            ld d, a
            ld a, e
            and $F0
            ld e, a
            ld a, [hl]
            ldh [rHDMA2], a
            add a, e
            ld [hl+], a
            ld a, [hl]
            ldh [rHDMA1], a
            adc a, d
            ld [hl+], a
            ld a, [hl]
            ldh [rHDMA4], a
            add a, e
            ld [hl+], a
            ld a, [hl]
            ldh [rHDMA3], a
            adc a, d
            ld [hl+], a
            inc l
            ld a, b
            dec a
            ldh [rHDMA5], a
            ld a, l                         ; (a list entry not done: again from it the next time)
            sub 8
            ld l, a
            ld a, [hl]
            and a
            jr nz, .x
            ld a, l
            add a, 8
            ld l, a
            jr .s
.x:         ld a, l
            ld [CE_SP], a
            xor a
            ld [MBC5_BANKH], a
            ld a, BOSSB
            ld [MBC5_BANKL], a
            jp bw_tup.x
.fin:       xor a
            ld [MBC5_BANKH], a
            ld a, BOSSB
            ld [MBC5_BANKL], a
            jp bw_tup.done
; an edge cell's tile at DE: ce_ea's (a mask, two bytes a row) and the light pixels behind it (the level's bank, HL)
ce_mrg0:    ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld bc, CE_LT
.a:         ld a, [hl+]
            ld [bc], a
            inc c
            ld a, c
            cp low(CE_LT) + 8
            jr nz, .a
            ld a, [ce_bk]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [ce_ea]
            ld l, a
            ld a, [ce_ea + 1]
            ld h, a
            ld c, low(CE_LT)
.b:         ld a, [bc]
            and [hl]
            inc hl
            or [hl]
            inc hl
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            inc c
            ld a, c
            cp low(CE_LT) + 8
            jr nz, .b
            ld a, MOVB
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
ce_ram_end:
csend_end:
