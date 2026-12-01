section bank BOSSB, $4000
; ---- Sonic Pocket Adventure for Game Boy Color: the bosses (spa.asm BossObjPrgm and the BossN code),
; written from what the original does. The boss's tile map (the NGPC's scroll plane 1) is drawn into
; the background by the compositor (bow.s, WRAM 7); its sprites (Eggman, the hammer, ...) are objects
; as on the NGPC. While the map shows, the step's sprites and scroll are shown with the background
; copy that carries the boss (main.s bo_vblk), so the parts never part.

; ---- the boss starts: the compositor and the level's boss directory into WRAM 7, the slots' place,
; the level's palettes K-7 kept (for the end), the boss's palettes asked for
bo_init:    ld a, 7
            ldh [rSVBK], a
            ld hl, bow_rom
            ld de, BOW
            ld bc, BOW_LEN
            call memcpy
            ld a, [lvl_bank]                ; (the level's header: main.s bo_bcopy maps it)
            ld hl, $4F00
            ld de, BW_DIR
            ld bc, $E0
            call bo_bcopy
            ld a, [D_CW]                    ; CW x CH, W x H, SR x 2
            ld b, a
            ld a, [D_CH]
            ld c, a
            xor a
.m:         add a, b
            dec c
            jr nz, .m
            ld [D_CWH], a
            ld c, a
            ld a, 128                       ; the first slot's tile: 128 - CWH; VRAM $9000 + 16 t
            sub c
            ld [D_SLOT], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $9000
            add hl, de
            ld a, l
            ld [D_VRAM], a
            ld a, h
            ld [D_VRAM + 1], a
            ld a, [D_W]
            ld b, a
            ld a, [D_H]
            ld c, a
            xor a
.m2:        add a, b
            dec c
            jr nz, .m2
            ld [D_WH], a
            ld a, [D_SR]
            ld l, a
            ld h, 0
            add hl, hl
            ld a, l
            ld [D_SR2], a
            ld a, h
            ld [D_SR2 + 1], a
            ld a, [D_K]                     ; the level's palettes K-7 (header $4010 + 8 K)
            add a, a
            add a, a
            add a, a
            add a, $10
            ld l, a
            ld h, $40
            ld de, BW_LP
            ld bc, 64
            ld a, [lvl_bank]
            call bo_bcopy
            xor a
            ld [bw_req], a
            ld [bw_np], a
            ld [bo_fb7], a
            ld [bw_last], a
            ld a, $FF
            ld [bw_last + 5], a
            ld a, 1                         ; the boss's palettes
            ld [bw_pal], a
            ld a, 4                         ; (object code: WRAM 4)
            ldh [rSVBK], a
            xor a
            ldh [bo_flp], a
            ld a, 3                         ; overlay on, palettes due
            ldh [bo_v], a
            ret

; ---- the boss's palettes: A = 1 normal, 2 hit, 3 the level's again (in the next V-Blank)
bo_pal:     ld c, a
            ld a, 7
            ldh [rSVBK], a
            ld a, c
            ld [bw_pal], a
            ld a, 4
            ldh [rSVBK], a
            ldh a, [bo_v]
            set 1, a
            ldh [bo_v], a
            ret

; ---- the map's place from the boss object (sub_3A07AD + LoadBossCamera): shown while +3A is set
; (bit 7: mirrored); origin X - A (mirrored: X - (8 W - A)), Y (from the top) height - 1 - (Y + C)
bo_map:     call bo_shtick                  ; (DoShakeCamera)
            ld a, $12                       ; on screen: shown (sub_3A07DB / sub_3A07FA)
            call og16
            ld b, h
            ld c, l
            ld a, $16
            call og16
            ld d, h
            ld e, l
            call is_on_screen
            jr c, .off
            ld a, $3A
            call og8
            and a
            jr z, .show
            and $C0
            ld b, a
            ld a, $14
            call og8
            and $C0
            cp b
            jr z, .pos
.show:      ld a, $14
            call og8
            and $C0
            set 5, a
            ld e, a
            ld a, $3A
            call os8
            jr .pos
.off:       ld e, 0
            ld a, $3A
            call os8
.pos:       ld a, 7
            ldh [rSVBK], a
            ld a, $3A                       ; (the object's RAM is WRAM 4: read before the switch)
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, 4
            ldh [rSVBK], a
            ld b, [hl]                      ; +3A
            ld a, l
            and $80
            or $12
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a                         ; DE = X
            inc l
            inc l
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            push af                         ; Y high
            ld a, 7
            ldh [rSVBK], a
            ld a, b
            and a
            ld [bw_req], a
            ld a, b
            rlca
            and 1
            ld [bw_flip], a
            jr z, .nf
            ld a, [D_W]                     ; mirrored: 8 W - A
            add a, a
            add a, a
            add a, a
            ld hl, D_A
            sub [hl]
            jr .ax
.nf:        ld a, [D_A]
.ax:        ld l, a
            ld a, e
            sub l
            ld [bw_mx], a
            ld a, d
            sbc 0
            ld [bw_mx + 1], a
            pop af                          ; Y + C
            ld b, a
            ld a, [D_C]
            add a, c
            ld c, a
            ld a, b
            adc 0
            ld b, a
            ld a, [lv_h]                    ; height - 1 - (Y + C)
            sub 1
            ld l, a
            ld a, [lv_h + 1]
            sbc 0
            ld h, a
            ld a, l
            sub c
            ld [bw_my], a
            ld a, h
            sbc b
            ld [bw_my + 1], a
            ld a, 4
            ldh [rSVBK], a
            ret

; ---- the overlay and palettes off (the map gone for good), the level's palettes back
bo_off:     ld a, 7
            ldh [rSVBK], a
            xor a
            ld [bw_req], a
            ld a, 3
            ld [bw_pal], a
            ld a, 4
            ldh [rSVBK], a
            ldh a, [bo_v]                   ; (the overlay removed by the next build; bits 0 and 2 off at
            or 6                            ;   the flip that shows that: bow.s bw_vbl)
            ldh [bo_v], a
            ret

; ---- SetCameraShake: the original's table (B:HL, bytes until 99) read a step at a time
bo_shake:   ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, b
            ld [bo_shp + 2], a
            ret
bo_shtick:  ld a, [bo_shp + 2]
            and a
            jr z, .z
            ld b, a
            ld a, [bo_shp]
            ld l, a
            ld a, [bo_shp + 1]
            ld h, a
            push hl
            call ngp_get4
            call rbank
            pop hl
            inc hl
            ld a, l
            ld [bo_shp], a
            ld a, h
            ld [bo_shp + 1], a
            ld a, [pt_buf]
            cp 99
            jr nz, .s
            xor a
            ld [bo_shp + 2], a
.z:         xor a
.s:         ldh [bo_shk], a
            ret

; ---- DoBossCam_X: GetCameraLimits, X limits from IX = HL, width IY = DE: [HL, HL + DE - 160]
bo_camx:    ld a, l
            ld [lim_x0], a
            ld a, h
            ld [lim_x0 + 1], a
            push hl
            ld hl, -160
            add hl, de
            pop de
            add hl, de
            ld a, l
            ld [lim_x1], a
            ld a, h
            ld [lim_x1 + 1], a
            ld hl, lim_en
            set 0, [hl]
            ret

; ---- small helpers (the object's fields: oapi.s og8 / os8 / og16 / os16)
; the creator's (+08) byte at offset A -> A
pg8:        ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl]
            ret
; the creator's byte at offset A <- E
ps8:        ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld [hl], e
            ret
; the creator's word at offset A -> HL
pg16:       ld c, a
            ld a, $08
            call og16
            ld a, l
            or c
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; a child's (DE: base) word at offset A <- HL
cs16:       push de
            or e
            ld e, a
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            pop de
            ret
; the object's byte at offset A decremented -> Z when 0
odec:       call ozf
            dec [hl]
            ret
; the object's byte at offset A: bit B set / reset
oset:       call ozf
            ld a, [hl]
            or b
            ld [hl], a
            ret
ores:       call ozf
            ld a, b
            cpl
            and [hl]
            ld [hl], a
            ret
; the object's 4 bytes at offset A <- B:HL (an original address), 0
oset3:      push hl
            call ozf
            pop de
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld [hl], b
            inc l
            ld [hl], 0
            ret
; SetAniScriptObj with the original address in B:HL
oscr:       jp o_script
; PlaySound HL
osnd:       jp snd_play

; ---- obj12: the boss (BossObjPrgm): its ID from the entry; waits for the player's touch on its body
; box (BossBdyBoxes), then its BossN_Load
BOSSBDY    = $3A067F
ngp_3A0614: call o_ent
            ld a, [t_ent + 6]
            ld e, a
            ld a, $10
            call os8
            ld a, [t_ent + 6]
            ld hl, BOSSBDY & $FFFF
            ld b, BOSSBDY >> 16
            call o_ptr4
            ld a, $2E
            call oset3
            ld hl, .run
            ld a, BOSSB
            jp obj_setprg
.run:       call obj_offkill
            call o_touch
            ret nc
            call obj_deact_gone
            ld a, $10
            call og8
            and a
            jp z, boss0_load
            ret

; ---- shared: SetBossHits (Opts_BossHitCnt: 6 on easy, else 8), +3A / +38 / +3C 0, +3B 1
bo_hits:    ld a, [opt_diff]
            and a
            ld e, 6
            jr z, .e
            ld e, 8
.e:
#if T_BOSS1
            ld e, 1                         ; (test builds, --boss1: one hit)
#endif
            ld a, $39
            call os8
            ld e, 0
            ld a, $3A
            call os8
            ld a, $38
            call os8
            ld a, $3C
            call os8
            ld e, 1
            ld a, $3B
            jp os8
; the hit flash (Boss0_Update's start): while +38 bit 2, +3C counts down (then bits 0 and 2 off); the
; boss's palettes hit (odd) / normal (even)
bo_flash:   ld a, $38
            call og8
            bit 2, a
            ret z
            ld a, $3C
            call odec
            jr nz, .p
            ld b, $05
            ld a, $38
            call ores
.p:         ld a, $3C
            call og8
            and 1
            inc a
            jp bo_pal
; KillChildObjs: the objects this one made, gone (their palettes back)
bo_kids:    ldh a, [oz]
            ld e, a
            ldh a, [oz + 1]
            ld d, a
            ld hl, OBJS
            ld b, NOBJ
.l:         ld a, l
            or $08
            ld c, a
            push hl
            ld l, c
            ld a, [hl+]
            cp e
            jr nz, .n
            ld a, [hl]
            cp d
            jr nz, .n
            pop hl
            push hl
            ld a, [hl+]
            or [hl]
            jr z, .n
            push de
            push bc
            ldh a, [oz]                     ; (pal_rem works on oz: the child's for a moment)
            push af
            ldh a, [oz + 1]
            push af
            ld a, l
            and $80
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            xor a
            call pal_rem
            ld a, 1
            call pal_rem
            pop af
            ldh [oz + 1], a
            pop af
            ldh [oz], a
            pop bc
            pop de
            pop hl
            push hl
            xor a
            ld [hl+], a
            ld [hl], a
.n:         pop hl
            ld a, l
            add a, $80
            ld l, a
            jr nc, .k
            inc h
.k:         dec b
            jr nz, .l
            ret
; HL = the object's word at offset A + DE
oadd16:     push de
            call og16
            pop de
            add hl, de
            ret
; the object's word at offset C <- its word at offset A + DE
omov16:     push bc
            call oadd16
            pop bc
            ld d, h
            ld e, l
            ld a, c
            jp os16

; ---- Boss0 (Neo South Island): Eggman's hammer car. Boss0_Load: hits, the player's screen height
; ($6E), the camera's X range [X - 64] (DoBossCam_X), the boss theme's group
B0_IDLE    = $3A1499                ; AniScr_3A1499 (Spr_02BB)
B0_RUN     = $3A1481
B0_FACE    = $3A0B22                ; Eggface's scripts and palettes (off_3A0B22)
B0_SHAKE   = $3A1456                ; BossShakeBig
B0_ESC     = $3A0BAE                ; the escape's record
HAM_UP     = $3A149D
HAM_SM1    = $3A14AD
HAM_SM2    = $3A1569
HAM_PW     = $3A1671
HAM_FLY    = $3A18AC
EXPL_ANI   = $3A0BCE
boss0_load: call bo_hits
            ld a, 1                         ; (sub_39D0AA: the boss's music kept; the player in front)
            ld [bgm_lock], a
            ld hl, P_SF
            ld a, [hl]
            or $18
            ld [hl], a
            ld a, $6E
            ld [scr_y1], a
            ld a, $12
            ld de, -64
            call oadd16
            ld de, 160
            call bo_camx
            ld a, $1C
            call snd_group
            ld hl, boss0_init
            ld a, BOSSB
            jp obj_setprg
; Boss0_Init: the animation, palettes and tiles; 152 px above its landing Y, moving left; the theme
boss0_init: ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            xor a
            call o_pal
            ld e, $10
            ld a, $14
            call os8
            ld de, 0
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld a, $32
            call os16
            ld a, $34
            call os16
            call bo_init
            ld a, $12                       ; X + 64
            ld de, 64
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16                       ; +3E = Y - 1, Y = +3E + 152
            ld de, -1
            call oadd16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld a, $3E
            ld c, $16
            ld de, 152
            call omov16
            ld e, 0
            ld a, $40
            call os8
            ld a, $3D
            call os8
            ld a, $41
            call os8
            ld a, $42
            call os8
            ld de, -384
            ld a, $1A
            call os16
            ld de, 0
            ld a, $1C
            call os16
            ld hl, $3E
            call snd_play
            ld hl, boss0_setdelay
            ld a, BOSSB
            jp obj_setprg
; Boss0_SetDelay: two seconds before it appears
boss0_setdelay:
            ld e, 1
            ld a, $3B
            call os8
            ld e, 60
            ld a, $3D
            call os8
            ld hl, boss0_waitdrop
            ld a, BOSSB
            jp obj_setprg
; Boss0_WaitDrop: Eggman's face and the hammer, the bomb sound, then the fall
boss0_waitdrop:
            ld a, $3D
            call odec
            ret nz
            ld hl, eggface
            call o_new
            ret c
            ld hl, B0_FACE & $FFFF
            ld a, $2A
            call cs16
            ld a, $2C
            push de
            or e
            ld e, a
            ld a, B0_FACE >> 16
            ld [de], a
            inc de
            xor a
            ld [de], a
            pop de
            ld hl, b0_hammer
            call o_new
            ld hl, $BC
            call snd_play
            ld hl, boss0_fall
            ld a, BOSSB
            call obj_setprg
; Boss0_Fall: four pixels a frame down to the landing Y; the camera shakes, the explosion sound
boss0_fall: ld a, $16
            ld de, -4
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $3E                       ; Y > +3E: on
            call og16
            ld a, l
            sub e
            ld a, h
            sbc d
            bit 7, a
            jp nz, boss0_update
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld hl, B0_SHAKE & $FFFF
            ld b, B0_SHAKE >> 16
            call bo_shake
            ld hl, $BA
            call snd_play
            ld e, 35
            ld a, $3D
            call os8
            ld hl, boss0_waitshake
            ld a, BOSSB
            call obj_setprg
; Boss0_WaitShake, then Eggman laughs
boss0_waitshake:
            ld a, $3D
            call odec
            jp nz, boss0_update
            ld b, $10
            ld a, $38
            call oset
            ld e, 46
            ld a, $3D
            call os8
            ld hl, boss0_waitlaugh
            ld a, BOSSB
            call obj_setprg
; Boss0_WaitLaugh, then the camera's range widened (40 px left: [x0 - 40, x0]), the drive
boss0_waitlaugh:
            ld a, $3D
            call odec
            jp nz, boss0_update
            ld a, [lim_x0]
            ld l, a
            ld a, [lim_x0 + 1]
            ld h, a
            ld de, -40
            add hl, de
            ld de, 200
            call bo_camx
            ld a, [cam_x]                   ; CalcPlayerScrX
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            ld e, $0C
            ld a, $3B
            call os8
            ld b, $02
            ld a, $38
            call oset
            ld hl, B0_RUN & $FFFF
            ld b, B0_RUN >> 16
            call oscr
            ld hl, boss0_main
            ld a, BOSSB
            call obj_setprg
; boss0_main: the player's hits, hurting the player, the drive between the camera's edges, the stops
boss0_main: ld a, $38
            call og8
            bit 0, a
            jr nz, .hurt
            call o_atkby
            jr nc, .hurt
            ld b, $05                       ; hit: invulnerable (bits 0, 2), 30 frames, the rebound
            ld a, $38
            call oset
            ld e, 30
            ld a, $3C
            call os8
            ld hl, P_FL
            set 3, [hl]
            ld a, $39
            call odec
            jp z, boss0_dead
            ld hl, $8B
            call snd_play
            jr .mv
.hurt:      call bo_patk                    ; (the attacking player is not hurt)
            jr c, .mv
            call o_hurt
            jr nc, .mv
            ld b, $10
            ld a, $38
            call oset
.mv:        ld a, $3B
            call og8
            cp $0D
            jr z, .pw
            cp $0E
            jr z, .pw
            ld a, $41
            call og8
            and a
            jr z, .turn
            ld e, 0
            ld a, $41
            call os8
            ld a, $42
            call ozf
            inc [hl]
            ld a, $39                       ; hits left > 4: no stops
            call og8
            cp 5
            jr nc, .turn
            ld a, $38
            call og8
            bit 7, a
            jr z, .turn
            ld a, $3B
            call og8
            cp $0B
            ld c, 2
            jr nz, .c2
            inc c
.c2:        ld a, $42
            call og8
            cp c
            jr nz, .turn
            ld a, $3B
            call og8
            ld e, $0D
            cp $0C
            jr nz, .st
            ld e, $0E
.st:        ld a, $3B
            call os8
            ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
.pw:        ld a, $41
            call og8
            and a
            jp z, boss0_update
            ld a, $3B
            call og8
            ld e, $0B
            cp $0E
            jr nz, .sr
            ld e, $0C
.sr:        ld a, $3B
            call os8
            ld hl, B0_RUN & $FFFF
            ld b, B0_RUN >> 16
            call oscr
            jp boss0_update
.turn:      ld a, [lim_x0]                  ; X <= x0 - 72 or X >= x1 + 232: turn
            ld l, a
            ld a, [lim_x0 + 1]
            ld h, a
            ld de, -72
            add hl, de
            push hl
            ld a, $12
            call og16
            pop de
            call cps                        ; X < x0 - 72
            jr c, .tn
            ld a, l
            cp e
            jr nz, .t2
            ld a, h
            cp d
            jr z, .tn                       ; (X = x0 - 72)
.t2:        push hl
            ld a, [lim_x1]
            ld l, a
            ld a, [lim_x1 + 1]
            ld h, a
            ld de, 232
            add hl, de
            ld d, h
            ld e, l
            pop hl
            call cps
            jr c, .go
.tn:        ld a, $1A
            call og16
            xor a
            sub l
            ld e, a
            ld a, 0
            sbc h
            ld d, a
            ld a, $1A
            call os16
            ld a, $14
            call ozf
            ld a, [hl]
            xor $80
            ld [hl], a
            ld e, 0
            ld a, $42
            call os8
            ld a, $3B
            call og8
            ld e, $0B
            cp $0C
            jr z, .t3
            ld e, $0C
.t3:        ld a, $3B
            call os8
            ld a, $39
            call og8
            cp 5
            jr nc, .go
            ld b, $80
            ld a, $38
            call oset
.go:        call obj_addspd
; Boss0_Update: flashing, its height (+3E + the hammer's bounce +40), its tile map, its sprite
boss0_update:
            call bo_flash
            ld a, $3B
            call og8
            cp 1
            jr z, .m
            ld a, $40
            call og8
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .p
            dec d
.p:         ld a, $3E
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
.m:         call bo_map
            call o_anim
            ret
; the last hit: the score, the music stopped, the explosion, the wreck; a hop
boss0_dead: ld b, $02
            ld a, $38
            call ores
            ld b, $08
            ld a, $38
            call oset
            ld hl, 1000
            call add_score
            ld hl, $7F
            call snd_play
            ld hl, $8A
            call snd_play
            ld hl, b0_wreck
            call o_new
            ld de, 0
            ld a, $1A
            call os16
            ld de, $200
            ld a, $1C
            call os16
            ld a, $3E
            ld de, -8
            call oadd16
            ld d, h
            ld e, l
            ld a, $3E
            call os16
            ld e, 75
            ld a, $3D
            call os8
            ld hl, boss0_defeated
            ld a, BOSSB
            jp obj_setprg
; Boss0_Defeated: hops and falls with explosions every four frames; then its tile map and children
; gone, the escape
boss0_defeated:
            ld a, $3D
            call odec
            jr nz, .x
            xor a
            ld e, a
            ld a, $3A
            call os8
            call bo_off
            call bo_kids
            ld hl, B0_ESC & $FFFF
            ld b, B0_ESC >> 16
            ld a, $2A
            call oset3
            jp bo_escape
.x:         ld a, $3D
            call og8
            and 3
            jr nz, .mv
            ld hl, bo_expl
            call o_new
            jr c, .mv
            ld a, $12
            call og16
            ld a, $12
            call cs16
            ld a, $16
            push de
            ld de, 16
            call oadd16
            pop de
            ld a, $16
            call cs16
            ld a, e
            or $0D
            ld l, a
            ld h, d
            ld [hl], 4
.mv:        call obj_addspd
            ld a, $1C
            ld de, -$80
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            ld a, $16                       ; Y <= +3E: Y speed 0
            call og16
            push hl
            ld a, $3E
            call og16
            ld d, h
            ld e, l
            pop hl
            call cps
            jr c, .z
            ld a, l
            cp e
            jr nz, .f
            ld a, h
            cp d
            jr nz, .f
.z:         ld de, 0
            ld a, $1C
            call os16
.f:         call bo_flash
            jp bo_map

; IsPlrAttacking (an attack box other than the invincibility one: carry)
bo_patk:    ld a, [P_ATK]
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

; ---- reading the boss's record (+2A: an original address) at offset A: 4 bytes -> pt_buf
bo_rec:     push af
            ld a, $2A
            call ozf
            ld e, [hl]
            inc l
            ld d, [hl]
            inc l
            ld b, [hl]
            pop af
            ld l, a
            ld h, 0
            add hl, de
            call ngp_get4
            jp rbank
; SetAniScriptObj with the script at the record's offset A
bo_recscr:  call bo_rec
            ld a, [pt_buf]
            ld l, a
            ld a, [pt_buf + 1]
            ld h, a
            ld a, [pt_buf + 2]
            ld b, a
            jp oscr
; AddObjPalette: the record's word at offset A, slot C
bo_recpal:  push bc
            call bo_rec
            pop bc
            ld a, [pt_buf]
            ld l, a
            ld a, [pt_buf + 1]
            ld h, a
            ld a, c
            jp o_pal
; position and facing from the creator (+12, +16, +14)
bo_follow:  ld a, $12
            call pg16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call pg16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld a, $14
            call pg8
            ld e, a
            ld a, $14
            jp os8

; ---- Boss_Eggface: Eggman's face, by its boss's flags (+38: bit 3 beaten, 6 hidden, 2 hurt, 4 laugh,
; 5 another); record (+2A): scripts at +0 / +4 laugh / +8 / +C hurt (looking left / right) / +10
; beaten / +14, palettes at +18 / +1A
eggface:    xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            xor a
            call bo_recscr
            ld de, $100A
            ld a, $0E
            call os16
            ld a, $1A
            ld c, 1
            call bo_recpal
            ld a, $18
            ld c, 0
            call bo_recpal
            ld a, $38
            call pg8
            ld e, a
            ld a, $38
            call os8
            ld a, $39
            call os8
            ld hl, .main
            ld a, BOSSB
            call obj_setprg
.main:      ld a, $38                       ; Eggface_Main
            call pg8
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jr z, .n3
            ld a, $39
            call og8
            bit 3, a
            jr nz, .pos
            ld a, $10
            call bo_recscr
            jr .pos
.n3:        bit 6, e
            jr nz, .pos
            bit 2, e
            jr z, .n2
            ld a, $39
            call og8
            bit 2, a
            jr nz, .n2
            ld a, $12                       ; the player right of it: +C, else +8
            call og16
            ld d, h
            ld e, l
            ld a, [P_X]
            ld l, a
            ld a, [P_X + 1]
            ld h, a
            call cps
            ld a, $08
            jr c, .hs
            ld a, $0C
.hs:        call bo_recscr
            jr .pos
.n2:        ld a, $38
            call og8
            bit 4, a
            jr z, .n4
            ld b, $10
            ld a, $38
            call ores
            ld a, $04
            call bo_recscr
            ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            res 4, [hl]
.n4:        ld a, $38
            call og8
            bit 5, a
            jr z, .pos
            ld b, $20
            ld a, $38
            call ores
            ld a, $14
            call bo_recscr
            ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            res 5, [hl]
.pos:       ld a, $38
            call og8
            ld e, a
            ld a, $39
            call os8
            call bo_follow
            ld a, $38
            call og8
            bit 6, a
            ret nz
            jp o_anim

; ---- Boss0_Hammer: raised while the boss appears (+3B 1), then smashing by the boss's move: $0B
; right, $0C left, $0D / $0E the power smash; it hurts on its attack box, its landings (+41 2) shake
; the camera and hurt a player on the ground; +40 its bounce and +41 1 the swing's end go to the boss
b0_hammer:  xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            ld a, $40
            call os8
            ld a, $41
            call os8
            ld hl, HAM_UP & $FFFF
            ld b, HAM_UP >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            ld a, 1
            call o_pal
            ld hl, $12D
            xor a
            call o_pal
            ld de, 0
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld a, $2E
            call os16
            ld a, $30
            call os16
            ld hl, .wt
            ld a, BOSSB
            jp obj_setprg
.wt:        ld a, $3B                       ; Boss0_HammerWt
            call pg8
            ld e, a
            ld a, $3B
            call os8
            cp 1
            jp z, .pos
            ld e, $0C
            ld a, $3B
            call os8
            ld hl, HAM_SM2 & $FFFF
            ld b, HAM_SM2 >> 16
            call oscr
            ld hl, .act
            ld a, BOSSB
            call obj_setprg
.act:       ld a, $38                       ; Boss0_HammerAct
            call pg8
            ld e, a
            ld a, $38
            call os8
            bit 3, e
            jp nz, .fly
            ld a, $3B
            call pg8
            ld c, a
            push bc
            ld a, $3B
            call og8
            pop bc
            cp c
            jr z, .hit
            ld e, c
            ld a, $3B
            call os8
            ld a, c
            ld hl, HAM_SM2 & $FFFF
            ld b, HAM_SM2 >> 16
            cp $0C
            jr z, .sc
            ld hl, HAM_PW & $FFFF
            ld b, HAM_PW >> 16
            cp $0D
            jr z, .sc
            cp $0E
            jr z, .sc
            ld hl, HAM_SM1 & $FFFF
            ld b, HAM_SM1 >> 16
.sc:        call oscr
.hit:       ld a, $38
            call og8
            bit 1, a
            jr z, .land
            call o_hurt
            jr nc, .land
            call .laugh
.land:      ld a, $41
            call og8
            cp 2
            jr nz, .pos
            ld e, 0
            ld a, $41
            call os8
            ld hl, B0_SHAKE & $FFFF
            ld b, B0_SHAKE >> 16
            call bo_shake
            ld a, [P_FL]
            bit 1, a
            jr nz, .pos
            call plr_hit
            call .laugh
.pos:       ld a, $14                       ; Boss0_HammerPos: X -+ $18 by facing, Y + $0F
            call pg8
            ld e, a
            ld a, $14
            call os8
            push de
            ld a, $12                       ; (pg16 uses C)
            call pg16
            pop de
            ld bc, -$18
            bit 7, e
            jr z, .f
            ld bc, $18
.f:         add hl, bc
            ld d, h
            ld e, l
            ld a, $12
            call os16
            ld a, $16
            call pg16
            ld de, $0F
            add hl, de
            ld d, h
            ld e, l
            ld a, $16
            call os16
            call o_anim
            ld a, $40
            call og8
            ld e, a
            ld a, $40
            call ps8
            ld a, $41
            call og8
            cp 1
            ret nz
            ld e, 0
            ld a, $41
            call os8
            ld e, 1
            ld a, $41
            jp ps8
.laugh:     ld a, $08
            call og16
            ld a, l
            or $38
            ld l, a
            set 4, [hl]
            ret
.fly:       ld de, 0                        ; the beaten boss's hammer flies off
            ld a, $32
            call os16
            ld a, $34
            call os16
            ld hl, HAM_FLY & $FFFF
            ld b, HAM_FLY >> 16
            call oscr
            ld a, $14
            call pg8
            ld e, a
            ld a, $14
            call os8
            ld de, -$300
            bit 7, e
            jr z, .fx
            ld de, $300
.fx:        ld a, $1A
            call os16
            ld de, $300
            ld a, $1C
            call os16
            ld hl, .fl
            ld a, BOSSB
            call obj_setprg
.fl:        call is_on_screen0              ; Boss0_HammerFly
            jp c, obj_kill
            call obj_addspd
            jp o_anim
; IsOnScreen for the object's own place: carry when off
is_on_screen0:
            ld a, $12
            call og16
            ld b, h
            ld c, l
            ld a, $16
            call og16
            ld d, h
            ld e, l
            jp is_on_screen

; ---- an explosion (loc_3A0A16): within 16 px of its place at random; the sound by +0D (1 always, 2+
; one time in four); gone when its animation ends
bo_expl:    call rng_next
            ld a, l
            and $1F
            sub $10
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .x
            dec d
.x:         ld a, $12
            call oadd16
            ld d, h
            ld e, l
            ld a, $12
            call os16
            call rng_next
            ld a, h
            and $1F
            sub $10
            ld e, a
            ld d, 0
            bit 7, a
            jr z, .y
            dec d
.y:         ld a, $16
            call oadd16
            ld d, h
            ld e, l
            ld a, $16
            call os16
            ld e, $18
            ld a, $14
            call os8
            ld hl, EXPL_ANI & $FFFF
            ld b, EXPL_ANI >> 16
            call oscr
            ld de, $1064
            ld a, $0E
            call os16
            ld hl, $15C
            xor a
            call o_pal
            ld a, $0D
            call og8
            and a
            jr z, .s
            cp 1
            jr z, .snd
            call rng_next
            ld a, l
            and $22
            jr nz, .s
.snd:       ld hl, $8A
            call snd_play
.s:         ld hl, .run
            ld a, BOSSB
            call obj_setprg
.run:       call o_anim
            ret nc
            jp obj_kill

; ---- Boss0_WreckLoad: the boss's wreck at its place, falling until off the screen
b0_wreck:   xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            call bo_follow
            ld hl, B0_IDLE & $FFFF
            ld b, B0_IDLE >> 16
            call oscr
            ld de, $1000
            ld a, $0E
            call os16
            ld hl, $12F
            xor a
            call o_pal
            ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld hl, .run
            ld a, BOSSB
            call obj_setprg
.run:       call is_on_screen0
            jp c, obj_kill
            call obj_addspd
            ld a, $1C
            ld de, -$80
            call oadd16
            ld d, h
            ld e, l
            ld a, $1C
            call os16
            jp o_anim

; ---- the escape (loc_3A093A): the Eggmobile as a sprite (record +2A: script +0, palette +4, the face's
; record +6, +0A 1: straight up), up at 2 px, then off right at 5 px; off the screen: the level's music
; and camera back (Boss0_EndCamX: one-way to the right), all gone
bo_escape:  xor a
            ld e, a
            ld a, $11
            call os8
            ld a, $15
            call os8
            xor a
            call bo_recscr
            ld de, $1008
            ld a, $0E
            call os16
            ld a, $14
            call ozf
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld a, 1
            call pal_rem
            xor a
            call pal_rem
            ld a, $04
            ld c, 0
            call bo_recpal
            ld hl, eggface
            call o_new
            jr c, .nf
            push de
            ld a, $06
            call bo_rec
            pop de
            ld a, e
            or $2A
            ld l, a
            ld h, d
            ld a, [pt_buf]
            ld [hl+], a
            ld a, [pt_buf + 1]
            ld [hl+], a
            ld a, [pt_buf + 2]
            ld [hl+], a
            ld [hl], 0
.nf:        ld de, 0
            ld a, $1A
            call os16
            ld a, $1C
            call os16
            ld e, $14
            ld a, $3D
            call os8
            ld hl, .e2
            ld a, BOSSB
            jp obj_setprg
.e2:        ld a, $3D
            call odec
            jr nz, .em
            ld de, $200
            ld a, $1C
            call os16
            ld hl, $B9
            call snd_play
            ld a, $0A
            call bo_rec
            ld a, [pt_buf]
            cp 1
            jr z, .e4
            ld e, $1E
            ld a, $3D
            call os8
            ld hl, .e3
            ld a, BOSSB
            jp obj_setprg
.e3:        ld a, $3D
            call odec
            jr nz, .em
            ld de, $500
            ld a, $1A
            call os16
            ld de, $80
            ld a, $1C
            call os16
            ld b, $80
            ld a, $14
            call oset
.e4:        ld hl, .e5
            ld a, BOSSB
            jp obj_setprg
.e5:        call is_on_screen0
            jr nc, .em
            ld e, $14
            ld a, $3D
            call os8
            ld hl, .e6
            ld a, BOSSB
            jp obj_setprg
.e6:        ld a, $3D
            call odec
            jr nz, .em
            xor a                           ; sub_39D1F6, RestoreBGM, sub_39D0B9, Boss0_EndCamX
            ld [bgm_lock], a
            call restore_bgm
            ld hl, P_SF
            ld a, [hl]
            and $E7
            or $10
            ld [hl], a
            ld hl, lim_en
            res 0, [hl]
            ld a, [cam_x]
            ld c, a
            ld a, [P_X]
            sub c
            ld [scr_x], a
            call bo_kids
            jp obj_kill
.em:        call obj_addspd
            jp o_anim

bow_rom:    ds BOW_LEN                      ; (bow.s, put here by build.py)
boss_end:

section wram, $C0B9                 ; (after game.s cur_level .. plr_start)
bo_shp:     ds 3

section bank 0, scr_end0                ; (the fixed bank's last bytes)
; the level's start (game.s level_load): the boss's VRAM slots (the last CW x CH tiles of VRAM bank 1
; $9000-$97FF: slots 383 down) kept out of the tile cache, nothing shown
bo_lvl:     xor a
            ldh [bo_v], a
            ldh [bo_flp], a
            ldh [bo_shk], a
            ld [bo_shp + 2], a
            ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [$4F00]
            dec a
            ret nz
            ld a, [$4F03]
            ld b, a
            ld a, [$4F04]
            ld c, a
            xor a
.m:         add a, b                        ; CW x CH
            dec c
            jr nz, .m
            ld b, a
            ld a, 2
            ldh [rSVBK], a
            ld hl, SLOT_REF + 383
.r:         ld [hl], $FF
            dec hl
            dec b
            jr nz, .r
            ld a, 1
            ldh [rSVBK], a
            ret
; HL -> DE, BC bytes from ROM bank A; the caller's bank (hbank) back
bo_bcopy:   ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call memcpy
            jp rbank
bo_end0:
