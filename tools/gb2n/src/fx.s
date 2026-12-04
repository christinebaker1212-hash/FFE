; FF2 native engine: the attack animations (bank FX_BANK). Our own code, written from what FF2's
; "show attack animation" does (0B/B071-BF24, the everything8215/ff2 disassembly): a member's
; weapon swing or spell cast (0B/B469, B4B5: the weapon's poses and graphics, a bow's arrow, the
; casting flash), then on the target: a member shoved (B131; a critical hit: pushed off and back),
; a monster's hits by weapon type (B199: slash, burst, arrows), or the spell's animation (B5FF:
; 24 kinds, most of them FF2's object engine B6C3: objects at random places in the target's box,
; each running a frame list of sprite pieces after a random delay). Every table and graphic is
; FF2's: the code reads its bank 11 (BD11) and the effects' tiles come from the user's ROM
; (btldata.fx_gfx). FF2's sound effects play with them (snd.s bsfx_play).
; Coordinates are FF2's (NES pixels); the monsters' boxes come from their tile places (b_x, b_y,
; b_w, b_h: the NES nametable's), the members' from our party column (c_x + 20, c_y + 47: FF2's
; sprites show a line below their y, its background does not), and
; fx_spr turns them into Game Boy sprites (SCX 20, SCY 48). The effects own OAM 0-7 and 32-39
; (the hands and the status bubbles, put back after); more than 16 sprites take turns per frame.
; FF2's sprite tiles $44-$6F are the Game Boy's $54-$7F (+ $10).

FX_DT      = $10            ; Game Boy tile - FF2 tile (effects)
FX_PX      = 48             ; FF2's party column is 48 pixels right of ours (x $D0 against 160)

section wram, $C358         ; (shared) the battle's sattr rows 0-11 past its own variables
fz:         ds 30           ; FF2's $00-$1D while an animation runs
fx_n:       ds 1            ; effect sprites drawn this frame, the last frame's, the turn (flicker)
fx_pn:      ds 1
fx_ph:      ds 1
fx_t:       ds 2            ; the hands' animation types (FF2's $20, $21)
fx_d:       ds 2            ; the hands' items - $30 ($D0, $D1)
fx_wt:      ds 2            ; the hands' weapon types ($1E, $1F)
fx_k:       ds 1            ; the hand ($22)
section wram, $C380         ; (shared) battle only: the menus' attribute rows over it are not used then
fx_w:       ds 256          ; FF2's $7600-$76FF (the object engine)
fx_c1       = fx_w + $F0    ; the effects palette's colour 1 (NES), for the flashes
fx_mx       = fx_w + $F1    ; the attacking member's place (NES), for its weapon
fx_my       = fx_w + $F2
fx_p6       = fx_w + $F3    ; the swing's two poses (FF2's $06, $07 before its weapon code uses them)
fx_p7       = fx_w + $F4
fx_pm       = fx_w + $F5    ; the member being pushed
fx_dmgb     = fx_w + $F6    ; the plain Game Boy's BGP above the windows at rest ($36; darker after a
                            ;   boss's fade); bs_open sets it
fx_ds       = fx_w + $F7    ; a dying monster (0B/A970): its slot, the kind ($A5: 1 killed, 2 ran,
fx_dt       = fx_w + $F8    ;   3 in an animation), its box, the plain Game Boy's copies (first tile,
fx_dx       = fx_w + $F9    ;   room); its cells' tiles at fx_w, their Color attributes at fx_w + $48
fx_dy       = fx_w + $FA
fx_dw       = fx_w + $FB
fx_dh       = fx_w + $FC
fx_db       = fx_w + $FD
fx_dn       = fx_w + $FE
fx_hd       = fx_w + $FF    ; a fight on a monster, FF1's swing per hit: bit 7 on, bit k hand k's hits already
                            ;   shown with its swings (fx_hits skips it)
section wram, $D79C         ; (shared) past the battle's $7CB0-$7D7A (the field items' message buffer: no battle then)
b_anim:     ds 1            ; $7CB0 the magic animation, $7CB1 its palette, $29 the spell's level
b_apal:     ds 1
b_alv:      ds 1
fx_act:     ds 1            ; 1 while an animation owns OAM 0-7 and 32-39

macro BD
            ld hl, \1 - $4000
            call fx_bd
endm

section bank FX_BANK, $4000
; ==== the entry (bs_show, after its first line): the attacker's animation (the first target only),
; then the target's
fx_attack:  ld a, 1
            ld [fx_act], a
            xor a
            ld [bub_on], a
            ld [fx_ph], a
            ld [fx_pn], a
            call fx_clr
            ld a, [z_26]
            cp 4
            jr nc, .m
            ld a, [z_2B]
            and a
            call z, fx_swing
            jr .t
.m:         ld a, [z_2B]                    ; (a monster: it flashes first)
            and a
            call z, fx_eflash
.t:         call fx_target
            call fx_clr
            call fx_bg0
            xor a
            ld [fx_act], a
            ldh a, [is_cgb]                 ; (the bubbles' palette back: OBJ 4)
            and a
            jr z, .nc
            ld a, $7C
            ld de, pal_buf + 64 + 32
            FAR BTL2_BANK, bs_bgpal
            call pal_upd
.nc:        FAR BTL2_BANK, bs_sprites
            ret

; ---- helpers -----------------------------------------------------------------------------------
fx_bdi:     add a, l                        ; A = BD11[HL + A]
            ld l, a
            jr nc, fx_bd
            inc h
fx_bd:      ld a, BD11                      ; A = BD11[HL]
            jp far_byte
; A = an offset in FF2's $7600 page -> HL
fx_wp:      add a, low(fx_w)
            ld l, a
            ld a, high(fx_w)
            adc a, 0
            ld h, a
            ret
; a battle sound effect: A = its index in 0B/930B
fx_bsfx:    ld hl, $530B
            call fx_bdi
            jp bsfx_play
; the magic animation's sound (0B/9E6B: 0B/930B + $10 + the animation)
fx_msfx:    ld a, [b_anim]
            add a, $10
            jr fx_bsfx
; A frames (FF2's waits): the sprites drawn shown; the next frame's turn of them
fx_wait:    push af
            ld a, [fx_n]
            ld [fx_pn], a
            pop af
.l:         push af
            call wait_frame
            ld a, [rp_on]                   ; (a spell's ripple on its target: its next copies)
            and a
            jr z, .nr
            FAR BTL5_BANK, rp_step
.nr:        pop af
            dec a
            jr nz, .l
            ld a, [fx_pn]
            cp 17
            jr c, .z
            ld b, a
            ld a, [fx_ph]
            add a, 16
            cp b
            jr c, .s
.z:         xor a
.s:         ld [fx_ph], a
            ret
fx_w1:      ld a, 1
            jr fx_wait
; the effects' sprites hidden (OAM 0-7, 32-39), none drawn yet
fx_clr:     xor a
            ld [fx_n], a
            ld hl, oam_buf
            ld b, 32
.a:         ld [hl+], a
            dec b
            jr nz, .a
            ld hl, oam_buf + 4 * 32
            ld b, 32
.b:         ld [hl+], a
            dec b
            jr nz, .b
            ret
; a sprite in FF2's terms: B = y, C = x, D = tile, E = attributes (palette 0-3, flips, behind);
; y >= $F0: hidden. Keeps BC, DE, HL
fx_spr:     ld a, b
            cp $F0
            ret nc
            ld a, d
            cp $44
            ret c
            cp $70
            ret nc
            push hl
            ld hl, fx_n
            ld a, [hl]
            inc [hl]
            ld hl, fx_ph
            sub [hl]
            jr c, .x
            cp 16
            jr nc, .x
            cp 8
            jr c, .lo
            add a, 24
.lo:        add a, a
            add a, a
            ld l, a
            ld h, high(oam_buf)
            ld a, b
            sub 31                          ; (FF2's sprites show a line below their y)
            ld [hl+], a
            ld a, c
            sub 12
            ld [hl+], a
            ld a, d
            add a, FX_DT
            ld [hl+], a
            push bc
            push hl
            ld a, e
            and 3
            ld c, a
            ld b, 0
            ld hl, fx_pmap
            add hl, bc
            ld c, [hl]
            pop hl
            ld a, e
            and $C0
            rrca
            or c
            bit 5, e
            jr z, .p
            or $80
.p:         ld [hl], a
            pop bc
.x:         pop hl
            ret
fx_pmap:    db $11, $12, $05, $13           ; FF2's sprite palettes: the members' 0 / 1, the effects (2:
                                            ;   Color OBJ 5, OBP0), stone (3)
; FF2's sprite piece X (0B/93FA y, 947A tile, 94FA attributes, 957A x) at (fz + 0, fz + 1)
fx_piece:   push hl
            ld a, l
            push af
            ld hl, $53FA
            call fx_bdi
            ld b, a
            ld a, [fz + 1]
            add a, b
            ld b, a
            pop af
            push af
            ld hl, $547A
            call fx_bdi
            ld d, a
            pop af
            push af
            ld hl, $54FA
            call fx_bdi
            ld e, a
            pop af
            ld hl, $557A
            call fx_bdi
            ld c, a
            ld a, [fz + 0]
            add a, c
            ld c, a
            call fx_spr
            pop hl
            ret
; L = the first piece, A = how many, at (fz + 0, fz + 1)
fx_pieces:  ld h, a
.l:         push hl
            call fx_piece
            pop hl
            inc l
            dec h
            jr nz, .l
            ret
; the effects palette (OBJ 5 on the Color): battle palette A (0B/FC03); fx_c1 its colour 1
fx_epal:    push af
            ld e, a
            ld d, 0
            ld hl, BX_PAL1
            add hl, de
            ld a, BX_BANK
            call far_byte
            ld [fx_c1], a
            pop af
            ldh a, [is_cgb]
            and a
            ret z
            ld a, e
            ld de, pal_buf + 64 + 40
            FAR BTL2_BANK, bs_bgpal
            jp pal_upd
; the effects palette from three NES colours B, C, D
fx_ecol:    ld a, b
            ld [fx_c1], a
            ldh a, [is_cgb]
            and a
            ret z
            xor a
            ld [pal_buf + 64 + 40], a
            ld [pal_buf + 64 + 41], a
            push de
            push bc
            ld de, pal_buf + 64 + 42
            ld a, b
            FAR BTL2_BANK, bs_rgb
            pop bc
            ld de, pal_buf + 64 + 44
            ld a, c
            FAR BTL2_BANK, bs_rgb
            pop af
            ld de, pal_buf + 64 + 46
            FAR BTL2_BANK, bs_rgb
            jp pal_upd
; the battlefield's backdrop (0B/9D71): A = NES colour ($0F black, as at rest)
fx_bg0:     ld a, $0F
fx_bg:      ld b, a
            ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld a, b
            ld de, pal_buf + 8 * BS_PALA
            FAR BTL2_BANK, bs_rgb
            ld a, [pal_buf + 8 * BS_PALA]
            ld [pal_buf + 8 * BS_PALB], a
            ld a, [pal_buf + 8 * BS_PALA + 1]
            ld [pal_buf + 8 * BS_PALB + 1], a
            jp pal_upd
.dmg:       ld a, b                         ; (the plain Game Boy: the blank's black lit grey above
            cp $0F                          ;   the windows, at rest fx_dmgb)
            ld a, $16
            jr nz, fx_btop
            ld a, [fx_dmgb]
; the plain Game Boy's BGP above the windows A (BGP split at line 95: core.s dmg_spl; $36 none)
fx_btop:    ld [dmg_b0], a
            cp $36
            jr z, .off
            ld a, [dmg_spl]
            and a
            jr nz, .x
            ld a, $36
            ld [dmg_spl], a
            di
            ld a, 95
            ldh [rLYC], a
            ld a, $40
            ldh [rSTAT], a
            ldh a, [rIE]
            or 2
            ldh [rIE], a
            ei
            jr .x
.off:       ld a, [dmg_spl]
            and a
            jr z, .x
            xor a
            ld [dmg_spl], a
            di
            ldh a, [rIE]
            and $FD
            ldh [rIE], a
            ei
.x:         jp pal_upd
; tiles to VRAM: HL = the source (this bank), DE = the destination, BC = bytes
fx_tiles:   jp vram_copy
; the target's box (0B/B7C8 / B7D4): from fz + 0..3 (members: their place - (fz + 0, fz + 1);
; monsters: their centre - (fz + 2, fz + 3)) -> fz + $0A, $0B (and fz + 0, 1), size fz + $0C, $0D
fx_box:     ld a, [z_27]
            cp 4
            jr nc, .m
            ld e, a
            ld d, 0
            ld a, 3
            ld [fz + $0D], a
            dec a
            ld [fz + $0C], a
            ld hl, c_y
            add hl, de
            ld a, [hl]
            add a, 47
            ld hl, fz + 1
            sub [hl]
            ld b, a
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, 20
            ld hl, fz + 0
            sub [hl]
            jr .st
.m:         sub 4
            ld e, a
            ld d, 0
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [fz + $0D], a
            srl a
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld hl, fz + 3
            sub [hl]
            ld b, a
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [fz + $0C], a
            srl a
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld hl, fz + 2
            sub [hl]
.st:        ld [fz + $0A], a
            ld [fz + 0], a
            ld a, b
            ld [fz + $0B], a
            ld [fz + 1], a
            ret
; the target monster's slot -> E (D = 0)
fx_slot:    ld a, [z_27]
            sub 4
            ld e, a
            ld d, 0
            ret
; FF2's battle palette id of the target monster's colours (0B/B7B2)
fx_mpal:    call fx_slot
            ld hl, b_spal
            add hl, de
            ld a, [hl]
            ld e, a
            ld hl, b_pal
            add hl, de
            ld a, [hl]
            ret

; ---- the attacker: a member's swing or cast (0B/B07D) -------------------------------------------
fx_swing:   xor a                           ; (FF1: a swing per hit, each hit's burst on the monster
            ld [fx_hd], a                   ;   after its swing, when a fight lands on a monster)
            ld a, [z_27]
            cp 4
            jr c, .ni
            ld a, [z_28]
            and $C0
            cp $C0
            jr nz, .ni
            ld a, $80
            ld [fx_hd], a
            ld hl, FXG_HIT                  ; (the hits' tiles, as fx_hits)
            ld de, $8000 + 16 * ($44 + FX_DT)
            ld bc, 96
            call fx_tiles
.ni:        ld a, [z_26]                    ; 0B/B469: the hands' animation types
            rrca
            rrca
            and $C0
            add a, $1C
            ld l, a
            ld h, high(save_page) + 1
            ld a, [hl+]
            sub $30
            ld [fx_d], a
            ld a, [hl]
            sub $30
            ld [fx_d + 1], a
            xor a
            ld [fx_t], a
            ld [fx_t + 1], a
            ld a, [z_28]
            bit 7, a
            jr nz, .f
            ld a, 4
            ld [fx_t], a
            jr .go
.f:         ld a, [fx_d]                    ; (0F/FDC7: byte 0 of the weapon's properties, 0C/80F6)
            call fx_wtype
            ld [fx_wt], a
            ld hl, $53DE
            call fx_bdi
            ld [fx_t], a
            ld a, [fx_d + 1]
            call fx_wtype
            ld [fx_wt + 1], a
            ld hl, $53DE
            call fx_bdi
            ld [fx_t + 1], a
            ld a, [fx_wt]
            ld b, a
            ld a, [fx_wt + 1]
            or b
            cp 2
            jr nc, .go
            ld a, 2
            ld [fx_t], a
            xor a
            ld [fx_t + 1], a
.go:        ld a, [z_26]                    ; (the member's place, for its weapon)
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, 20
            ld [fx_mx], a
            ld hl, c_y
            add hl, de
            ld a, [hl]
            add a, 47
            ld [fx_my], a
            ld a, 1                         ; the right hand, then the left
.h:         ld [fx_k], a
            call fx_hand
            ld a, [fx_k]
            sub 1
            jr nc, .h
            ld a, [z_26]                    ; (its standing pose again)
            FAR BTL2_BANK, bs_spose
            call fx_clr
            FAR BTL2_BANK, bs_sprites
            jp fx_w1
; A = a hand's item - $30 -> its weapon type (0C/80F6 + 9 A)
fx_wtype:   ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, $40F6
            add hl, de
            ld a, BD12
            jp far_byte
; hand fx_k: its two poses (0B/93E6 / 93EB), the weapon's graphics and palette, the swing
fx_hand:    ld e, a
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            and a
            ret z
            ld b, a
            ld a, e
            and a
            ld a, b
            jr z, .y
            add a, 10
.y:         push af
            ld hl, $53E6
            call fx_bdi
            ld [fx_p6], a
            pop af
            ld hl, $53EB
            call fx_bdi
            ld [fx_p7], a
            call fx_small
            jr z, .w
            ld a, 2
            ld [fx_p6], a
            inc a
            ld [fx_p7], a
.w:         ld a, [fx_k]                    ; 0B/ABA9: the weapon's graphics (8 tiles from 09/9800
            ld e, a                         ;   + 64 type') at FF2's $50
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            cp 4
            ld a, 8
            jr z, .g
            ld hl, fx_wt
            add hl, de
            ld a, [hl]
.g:         and a
            jr z, .g1
            dec a
.g1:        cp 7
            jr nz, .g2
            inc a
.g2:        ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, FXG_WPN
            add hl, de
            ld de, $8000 + 16 * ($50 + FX_DT)
            ld bc, 128
            call fx_tiles
            call fx_hpal
            jp fx_sw                        ; 0B/B4B5
; Z unless the attacking member is a toad or mini
fx_small:   ld a, [z_26]
            ld e, a
            ld d, 0
            ld hl, c_look
            add hl, de
            ld a, [hl]
            and 3
            ret
; hand fx_k's palette (0B/B436): magic the spell's, a weapon's 0B/8D88 + item - $3A (none below)
fx_hpal:    ld a, [fx_k]
            ld e, a
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            cp 4
            ld a, [b_apal]
            jr z, .p
            ld hl, fx_d
            add hl, de
            ld a, [hl]
            sub $0A
            jp c, fx_w1
            ld hl, $4D88
            call fx_bdi
.p:         call fx_epal
            jp fx_w1
; the swing (0B/B4B5): its kind by type and hand (0B/B5DE)
fx_sw:      xor a
            ld [fz + $16], a
            ld a, 4
            ld [fz + $17], a
            ld a, [fx_k]
            and a
            ld a, 0
            jr z, .k
            ld a, 5
.k:         ld b, a
            ld a, [fx_k]
            ld e, a
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            add a, b
            ld hl, $75DE
            call fx_bdi
            and a
            ret z
            ld [fz + $19], a
            cp 3
            jr c, fx_sw1
            jr z, fx_sw3
            cp 4
            jr z, fx_sw4
            ; fall through
; 5: a spell cast (0B/B578): the backdrop flashing with the spell's colour, the casting poses
fx_sw5:     ld a, 6
            ld [fz + $19], a
            ld a, 3
            call fx_bsfx
            ld a, 12
.l:         ld [fz + $18], a
            and 1
            ld a, $0F
            jr nz, .b
            ld a, [fx_c1]
.b:         call fx_bg
            ld a, [fz + $18]
            ld hl, $75E8
            call fx_bdi
            ld [fz + $16], a
            call fx_pose
            ld a, [fz + $18]
            sub 1
            jr nc, .l
            jp fx_bg0
; 1, 2: a blade (0B/B4E5: four swings); FF1 (owner, 2026-11-23): a swing per hit, 1 to 8, each followed
; by that hit's slash or burst on the monster
fx_sw1:     call fx_nsw
.l:         ld [fz + $18], a
            ld a, 2                         ; (raised, then down: one swing)
.p:         push af
            xor a
            call fx_bsfx
            call fx_pose
            ld a, [fz + $16]
            xor 1
            ld [fz + $16], a
            pop af
            dec a
            jr nz, .p
            call fx_hitk
            ld a, [fz + $18]
            dec a
            jr nz, .l
            ret
; this hand's swings: its share of the hits (the right hand the larger half when both hold a weapon),
; at least 1, at most 8 together
fx_nsw:     ld a, [z_9C]
            cp 9
            jr c, .c
            ld a, 8
.c:         ld b, a
            ld a, [fx_t + 1]                ; (the left hand used: the hits shared)
            and a
            jr z, .one
            ld a, [fx_t]
            and a
            jr z, .one
            ld a, [fx_k]
            and a
            ld a, b
            jr z, .lft
            inc a                           ; right: (h + 1) / 2
.lft:       srl a                           ; left: h / 2
            ld b, a
.one:       ld a, b
            and a
            ret nz
            inc a
            ret
; after a swing: hand fx_k's hit on the monster, once (fx_hd on: a fight that landed; slash or burst)
fx_hitk:    ld a, [fx_hd]
            bit 7, a
            ret z
            ld a, [z_9C]                    ; (more swings than hits: no burst for the extra)
            and a
            ret z
            ld a, [fx_k]
            ld e, a
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            cp 3
            ret nc                          ; (arrows: FF2's volleys after the swings)
            and a
            ret z
            push af
            ld a, [fx_k]                    ; (this hand done: fx_hits skips it)
            inc a
            ld b, a
            xor a
            scf
.b:         rla
            dec b
            jr nz, .b
            ld hl, fx_hd
            or [hl]
            ld [hl], a
            pop af
            dec a
            jp z, fx_slash1
            ld a, 2
            call fx_burstn
            call fx_clr
            jp fx_hpal                      ; (the burst's colours: the weapon's again)
; 3: fists, (hits + 2) x 2 punches (0B/B4FC)
fx_sw3:     ld a, 3
            ld [fz + $19], a
            call fx_nsw                     ; (FF1: a punch per hit, 1 to 8, each with its burst)
.l:         ld [fz + $18], a
            ld a, 2
.p:         push af
            ld a, 1
            call fx_bsfx
            call fx_pose
            ld hl, fz + $16
            inc [hl]
            pop af
            dec a
            jr nz, .p
            call fx_hitk
            ld a, [fz + $18]
            dec a
            jr nz, .l
            ret
; 4: a bow: the arrow flies off to the left (0B/B513; a toad or mini punches)
fx_sw4:     call fx_small
            jr nz, fx_sw3
            call fx_w1
            ld a, [fx_mx]
            sub 12
            ld [fz + $1C], a
            ld a, [fx_my]
            add a, 4
            ld [fz + $1D], a
            ld a, 1
            ld [fz + $16], a
            call fx_clr
            call fx_arrow
            call fx_pose0
            xor a
            ld [fz + $16], a
            ld a, 8
            ld [fz + $17], a
            ld a, [fz + $1C]
            add a, 8
            ld [fz + $1C], a
            call fx_clr
            call fx_arrow
            call fx_pose0
            ld a, 2
            call fx_bsfx
            ld a, 1
            ld [fz + $17], a
.l:         call fx_clr
            call fx_arrow
            call fx_pose0
            ld hl, fz + $16
            inc [hl]
            ld a, [fz + $1C]
            sub 8
            ld [fz + $1C], a
            ld b, a
            ld a, [fx_mx]
            sub $30                         ; (FF2: on while x >= $A0, the member at $D0)
            cp b
            jr c, .l
            jr z, .l
            ret
; the arrow (0B/AD09 frame 5: 0B/9355 set $0E at fz + $1C, $1D)
fx_arrow:   ld a, $0E
            call fx_wset
            ld a, [fz + $1D]
            ld b, a
            ld a, [fz + $1C]
            ld c, a
            ld a, [fz + $0E]
            ld d, a
            ld a, [fz + $12]
            ld e, a
            call fx_spr
            ld a, c
            add a, 8
            ld c, a
            ld a, [fz + $0F]
            ld d, a
            ld a, [fz + $13]
            ld e, a
            jp fx_spr
; the member in pose fz + $16 & 1 (fz + 6 / 7) with the weapon's frame fz + $19, fz + $17 frames
; (0B/B5AE)
fx_pose:    call fx_clr
fx_pose0:   ld a, [fz + $16]
            and 1
            ld a, [fx_p6]
            jr z, .p
            ld a, [fx_p7]
.p:         ld b, a
            ld a, [z_26]
            ld e, a
            ld d, 0
            ld hl, c_pose
            add hl, de
            ld [hl], b
            ld a, [z_26]
            ld [bs_i], a
            FAR BTL2_BANK, bs_ptile
            FAR BTL2_BANK, bs_sprites
            call fx_small
            jr nz, .w
            call fx_wpn
.w:         ld a, [fz + $17]
            jp fx_wait
; the weapon in frame fz + $19 (0B/AC4B; fz + $16 the step)
fx_wpn:     ld a, [fz + $19]
            dec a
            jr z, .f1
            dec a
            jr z, .f2
            dec a
            jr z, .f3
            dec a
            jr z, .f4
            dec a
            ret z                           ; (5: the arrow, drawn by fx_arrow)
            ld a, [fz + $16]                ; 6: the cast
            add a, 3
            call fx_wset
            ld a, 1
            call fx_wpos
            jp fx_w4
.f1:        call .s6
            call fx_wset
            ld a, [fz + 6]
            xor 1
            call fx_wpos
            jp fx_w4
.f2:        call .s6
            call fx_wset
            ld a, [fz + 6]
            inc a
            call fx_wpos
            jp fx_w4
.s6:        ld a, [fz + $16]
            and 1
            xor 1
            ld [fz + 6], a
            ret
.f3:        ld a, [fz + $16]                ; a fist: one sprite on odd steps
            bit 0, a
            ret z
            ld c, a
            ld a, [fx_mx]
            sub 5
            bit 1, c
            jr z, .x3
            add a, 2
.x3:        ld c, a
            ld a, [fx_my]
            add a, 9
            ld b, a
            push bc
            ld a, [z_26]
            ld e, a
            ld d, 0
            ld hl, c_look
            add hl, de
            ld a, [hl]
            ld hl, c_pal
            add hl, de
            bit 2, a
            ld a, [hl]
            jr z, .p3
            ld a, 3
.p3:        ld e, a
            ld d, $53
            pop bc
            jp fx_spr
.f4:        ld a, 3                         ; the bow
            call fx_wpos
            ld a, [fz + $16]
            and a
            jr z, .b4
            ld a, $F0
            ld [fz + $0B], a
            ld [fz + $0D], a
            ld a, $0D
.b4:        call fx_wset
            jp fx_w4
; the weapon's four sprites' places (0B/AD3F): 0B/93AC + 2 A from the member
fx_wpos:    add a, a
            push af
            ld hl, $53AC
            call fx_bdi
            ld b, a
            ld a, [fx_mx]
            add a, b
            ld [fz + 6], a
            ld [fz + 8], a
            add a, 8
            ld [fz + 7], a
            ld [fz + 9], a
            pop af
            inc a
            ld hl, $53AC
            call fx_bdi
            ld b, a
            ld a, [fx_my]
            add a, b
            ld [fz + $0A], a
            ld [fz + $0B], a
            add a, 8
            ld [fz + $0C], a
            ld [fz + $0D], a
            ret
; the weapon's tiles and attributes (0B/AD64): 0B/9355 + 5 A, attributes 0B/93A0 + 4 (its fifth)
fx_wset:    ld b, a
            add a, a
            add a, a
            add a, b
            ld c, a
            ld hl, fz + $0E
            ld b, 4
.t:         push bc
            push hl
            ld a, c
            ld hl, $5355
            call fx_bdi
            pop hl
            ld [hl+], a
            pop bc
            inc c
            dec b
            jr nz, .t
            ld a, c
            ld hl, $5355
            call fx_bdi
            add a, a
            add a, a
            ld c, a
            ld hl, fz + $12
            ld b, 4
.a:         push bc
            push hl
            ld a, c
            ld hl, $53A0
            call fx_bdi
            pop hl
            ld [hl+], a
            pop bc
            inc c
            dec b
            jr nz, .a
            ret
; its four sprites (0B/AD19)
fx_w4:      ld c, 0
.l:         ld hl, fz + $0A
            call .i
            ld b, a
            ld hl, fz + $0E
            call .i
            ld d, a
            ld hl, fz + $12
            call .i
            ld e, a
            ld hl, fz + 6
            call .i
            push bc
            ld c, a
            call fx_spr
            pop bc
            inc c
            ld a, c
            cp 4
            jr nz, .l
            ret
.i:         ld a, l
            add a, c
            ld l, a
            ld a, [hl]
            ret

; ---- the target (0B/B0EB) ----------------------------------------------------------------------
fx_target:  ld a, [z_27]
            cp 4
            jr nc, .mon
            ld a, [z_28]
            bit 6, a
            ret z
            bit 7, a
            jp z, fx_magic
            ld a, [z_24]
            and a
            jr nz, .crit
            ld a, $0D
            call fx_bsfx
            jp fx_shove
.crit:      ld a, $0A                       ; (a critical hit: pushed off to the right and back)
            call fx_bsfx
            ld a, [z_27]
            ld b, 32
            ld c, 4
            call fx_push
            jp fx_shove
.mon:       ld a, [z_26]
            cp 4
            jr c, .mm
            ld a, 2
            ld [fx_t], a
            ld [fx_t + 1], a
.mm:        ld a, [z_28]
            bit 6, a
            ret z
            bit 7, a
            jp z, fx_magic
            jp fx_hits
; the target member shoved eight times (0B/B131)
fx_shove:   ld a, 8
.l:         push af
            ld a, [z_27]
            ld b, 4
            ld c, 2
            call fx_push
            pop af
            dec a
            jr nz, .l
            ret
; member A moved right B pixels in steps of C, then back to its place (0B/B14B)
fx_push:    ld [fx_pm], a
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, b
            ld [fz + $11], a
            ld a, c
            ld [fz + $10], a
.o:         call .st
            ld a, [fz + $10]
            add a, [hl]
            ld [hl], a
            ld b, a
            ld a, [fz + $11]
            cp b
            jr z, .b
            jr nc, .o
.b:         ld a, [fx_pm]
            FAR BTL2_BANK, bs_basex
            ld [fz + $11], a
.r:         call .st
            ld a, [hl]
            ld b, a
            ld a, [fz + $11]
            cp b
            jr nc, .x
            ld a, b
            ld hl, fz + $10
            sub [hl]
            push af
            call .hl
            pop af
            ld [hl], a
            jr .r
.x:         ld [hl], a
            FAR BTL2_BANK, bs_sprites
            jp fx_w1
.st:        FAR BTL2_BANK, bs_sprites
            call fx_w1
.hl:        ld a, [fx_pm]
            ld e, a
            ld d, 0
            ld hl, c_x
            add hl, de
            ret

; ---- the hits on a monster by weapon type (0B/B199) ---------------------------------------------
fx_hits:    ld hl, FXG_HIT                  ; (FF2's tiles $44-$49: 09/9320)
            ld de, $8000 + 16 * ($44 + FX_DT)
            ld bc, 96
            call fx_tiles
            xor a
.k:         ld [fx_k], a
            ld b, a                         ; (shown with its swings already: FF1's swing per hit)
            inc b
            ld a, [fx_hd]
.kb:        rrca
            dec b
            jr nz, .kb
            jr c, .kn
            call fx_hpal
            ld a, [fx_k]
            ld e, a
            ld d, 0
            ld hl, fx_t
            add hl, de
            ld a, [hl]
            call fx_hit1
.kn:        ld a, [fx_k]
            inc a
            cp 2
            jr nz, .k
            ret
fx_hit1:    and a
            ret z
            dec a
            jr z, fx_slash
            dec a
            jp z, fx_burst
            jp fx_spark
; 1: a slash, four sprites down a diagonal, shown one by one, then gone one by one (0B/B291;
; a critical hit: again, the other way)
fx_slash:   xor a
            ld [fz + 2], a
.rep:       ld a, 7
            call fx_bsfx
            ld a, [fz + 2]
            and a
            ld b, 1
            ld c, -8 & $FF
            jr z, .d
            ld b, -2 & $FF
            ld c, 8
.d:         ld a, c
            ld [fz + 5], a
            call fx_slot
            ld hl, b_w
            add hl, de
            ld a, [hl]
            srl a
            add a, b
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 4], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            srl a
            sub 2
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 6], a
            ld a, 1                         ; shown one by one ...
.s:         ld [fz + 7], a
            ld b, 0
            call fx_sldraw
            call fx_w1
            ld a, [fz + 7]
            inc a
            cp 5
            jr nz, .s
            ld a, 1                         ; ... then gone one by one
.h:         ld [fz + 8], a
            ld b, a
            ld a, 4
            ld [fz + 7], a
            call fx_sldraw
            call fx_w1
            ld a, [fz + 8]
            inc a
            cp 5
            jr nz, .h
            ld a, [z_24]
            and a
            ret z
            ld a, [fz + 2]
            xor $40
            ld [fz + 2], a
            jr nz, .rep
            ret
fx_sldraw:  push bc                         ; sprites B .. fz + 7 - 1
            call fx_clr
            pop bc
.dl:        ld a, b
            ld hl, fz + 7
            cp [hl]
            ret nc
            push bc
            ld [fz + 9], a
            ld hl, $7461
            call fx_bdi
            ld d, a
            ld a, [fz + 9]
            ld hl, $7465
            call fx_bdi
            ld hl, fz + 2
            xor [hl]
            ld e, a
            ld a, [fz + 9]
            add a, a
            add a, a
            add a, a
            ld hl, fz + 6
            add a, [hl]
            ld b, a                         ; y = y0 + 8 i
            ld a, [fz + 9]
            inc a
            ld c, a
            ld a, [fz + 4]
.m:         dec c
            jr z, .md
            ld hl, fz + 5
            add a, [hl]
            jr .m
.md:        ld c, a                         ; x = x0 + i dx
            call fx_spr
            pop bc
            inc b
            jr .dl
; FF1's swing per hit: one slash, quick (two sprites a frame, in and out), each hit the other way
fx_slash1:  ld a, 7
            call fx_bsfx
            ld a, [fz + 2]                  ; (alternate directions)
            xor $40
            ld [fz + 2], a
            and a
            ld b, 1
            ld c, -8 & $FF
            jr z, .d
            ld b, -2 & $FF
            ld c, 8
.d:         ld a, c
            ld [fz + 5], a
            call fx_slot
            ld hl, b_w
            add hl, de
            ld a, [hl]
            srl a
            add a, b
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 4], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            srl a
            sub 2
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 6], a
            ld a, 2
            ld [fz + 7], a
            ld b, 0
            call fx_sldraw
            call fx_w1
            ld a, 4
            ld [fz + 7], a
            ld b, 0
            call fx_sldraw
            call fx_w1
            call fx_w1
            ld b, 2
            call fx_sldraw
            call fx_w1
            jp fx_clr

; 2: a burst at random places in the monster, blinking, hits x 2 times (0B/B344)
fx_burst:   ld b, $16
            ld c, $26
            ld d, $30
            call fx_ecol
            ld a, [z_9C]
            add a, a
            ret z
; A = blinks (two a hit)
fx_burstn:  push af
            ld b, $16
            ld c, $26
            ld d, $30
            call fx_ecol
            pop af
.l:         ld [fz + $17], a
            ld a, 8
            call fx_bsfx
            call fx_clr
            call fx_slot
            ld hl, b_h
            add hl, de
            ld a, [hl]
            sub 2
            ld b, 0
            call brnd
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 1], a
            ld a, [fz + $17]
            and 1
            jr z, .y
            ld a, $F0
            ld [fz + 1], a
.y:         ld hl, b_w
            add hl, de
            ld a, [hl]
            sub 2
            ld b, 0
            call brnd
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [fz + 1]
            ld b, a
            ld de, $4602
            call fx_spr
            ld a, c
            add a, 8
            ld c, a
            ld d, $47
            call fx_spr
            ld a, b
            add a, 8
            ld b, a
            ld e, $82
            call fx_spr
            ld a, c
            sub 8
            ld c, a
            ld d, $46
            call fx_spr
            ld a, 3
            call fx_wait
            ld a, [fz + $17]
            dec a
            jr nz, .l
            ret
; 3+: arrows flying in from the monster's right edge, (hits / 4) volleys of up to four (0B/B1E7)
fx_spark:   ld hl, fz + $0A
            ld b, 8
            ld a, $F0
.f:         ld [hl+], a
            dec b
            jr nz, .f
            ld a, 1
            ld [fz + $1D], a
            ld a, [z_9C]
            cp 4
            jr c, .c
            srl a
            srl a
            ld [fz + $1D], a
            ld a, 3
.c:         ld [fz + $1C], a
.round:     call fx_w1
            ld a, [fz + $1C]
.p:         ld [fz + 9], a
            call fx_slot
            ld hl, b_x
            add hl, de
            ld a, [hl]
            ld hl, b_w
            add hl, de
            add a, [hl]
            ld b, a
            inc a
            call brnd
            add a, a
            add a, a
            add a, a
            push af
            ld a, [fz + 9]
            ld c, a
            ld b, 0
            ld hl, fz + $0A
            add hl, bc
            pop af
            ld [hl], a
            call fx_slot
            ld hl, b_y
            add hl, de
            ld a, [hl]
            ld b, a
            inc b
            ld hl, b_h
            add hl, de
            add a, [hl]
            dec a
            call brnd
            add a, a
            add a, a
            add a, a
            push af
            ld a, [fz + 9]
            ld c, a
            ld b, 0
            ld hl, fz + $0E
            add hl, bc
            pop af
            ld [hl], a
            ld a, [fz + 9]
            sub 1
            jr nc, .p
            call fx_w1
            call fx_slot
            ld hl, b_w
            add hl, de
            ld a, [hl]
            srl a
            ld [fz + $19], a
            call .draw
            ld a, 9
            call fx_bsfx
.mv:        call fx_w1
            ld hl, fz + $0A                 ; (0B/B425: each 8 pixels left)
            ld b, 4
.ml:        ld a, [hl]
            cp $F0
            jr z, .mn
            sub 8
            ld [hl], a
.mn:        inc hl
            dec b
            jr nz, .ml
            call .draw
            ld a, [fz + $19]
            dec a
            ld [fz + $19], a
            jr nz, .mv
            call fx_clr
            call fx_w1
            ld a, 8
            call fx_wait
            ld a, [fz + $1D]
            dec a
            ld [fz + $1D], a
            jr nz, .round
            ret
.draw:      call fx_clr                     ; (0B/B3D7: two sprites each)
            ld c, 0
.dl:        push bc
            ld hl, fz + $0E
            ld a, l
            add a, c
            ld l, a
            ld b, [hl]
            ld hl, fz + $0A
            ld a, l
            add a, c
            ld l, a
            ld c, [hl]
            ld de, $4802
            call fx_spr
            ld a, c
            add a, 8
            ld c, a
            ld d, $49
            call fx_spr
            pop bc
            inc c
            ld a, c
            cp 4
            jr nz, .dl
            ret

; ---- the spells (0B/B5FF) ----------------------------------------------------------------------
fx_magic:   ld a, [b_anim]
            cp $18
            ret nc
            ld l, a                         ; its 12 tiles (0B/B662's pointer) at FF2's $44
            ld h, 0
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, de                      ; 12 A
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl                      ; 192 A
            ld de, FXG_MAG
            add hl, de
            ld de, $8000 + 16 * ($44 + FX_DT)
            ld bc, 192
            call fx_tiles
            ld hl, FXG_SPR                  ; (and the battle's own at FF2's $60: 09/9B00)
            ld de, $8000 + 16 * ($60 + FX_DT)
            ld bc, 192
            call fx_tiles
            call fx_clr
            call fx_w1
            ld a, [b_apal]
            call fx_epal
            call fx_w1
            ld a, [b_anim]
            add a, a
            ld e, a
            ld d, 0
            ld hl, fx_mtab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ld a, [b_anim]                  ; (FF1's ripple on a monster target, by the spell's
            cp 7                            ;   element: not for 7, the monster recoloured)
            jr z, .nr
            ld a, [z_26]
            call ent
            ld de, $28
            add hl, de
            ld a, [hl]
            FAR BTL5_BANK, rp_start
.nr:        pop hl
            call .go
            FAR BTL5_BANK, rp_stop
            call fx_clr
            jp fx_w1
.go:        jp hl
fx_mtab:    dw fx_m0, fx_m1, fx_m2, fx_m3, fx_m4, fx_m5, fx_m6, fx_m7
            dw fx_m8, fx_m9, fx_m10, fx_m11, fx_m12, fx_m13, fx_m13, fx_m13
            dw fx_m16, fx_m17, fx_m18, fx_m18, fx_m18, fx_m21, fx_m22, fx_m22

; -- FF2's object engine (0B/B6C3): fz + $12 the frame list, $13 frames per frame, $14 the delays'
; spread; the objects at random places in the target's box
fx_m2:      ld bc, $0104                    ; (0B/BA3D: (level / 4) x 2 + 7 objects)
            ld a, 6
            jr fx_genl
fx_m8:      ld bc, $0106                    ; (0B/BBD3)
            ld a, 8
fx_genl:    ld [fz + $14], a
            ld a, b
            ld [fz + $12], a
            ld a, c
            ld [fz + $13], a
            ld a, [b_alv]
            srl a
            srl a
            add a, a
            add a, 7
            cp 16
            jr c, fx_genc
            ld a, 15
            jr fx_genc
fx_m3:      ld bc, $0A06                    ; (0B/BF16)
            jr fx_gen6
fx_m4:      ld bc, $0404                    ; (0B/BA56)
            jr fx_gen6
fx_m9:      ld bc, $0505
            jr fx_gen6
fx_m10:     ld bc, $0606
            jr fx_gen6
fx_m11:     ld bc, $0704
fx_gen6:    ld a, 6
            ld [fz + $14], a
            ld a, b
            ld [fz + $12], a
            ld a, c
            ld [fz + $13], a
fx_gen:     ld a, [b_alv]                   ; (level, at most 7, odd) objects
            cp 8
            jr c, .c
            ld a, 7
.c:         or 1
fx_genc:    ld [fz + $18], a
            ld a, 1
            call fx_init
            ld a, 8                         ; 0B/B6FE: the box
            ld [fz + 0], a
            ld [fz + 1], a
            ld a, [z_27]
            cp 4
            jr c, .b
            call fx_slot
            ld hl, b_w
            add hl, de
            ld a, [hl]
            add a, a
            add a, a
            ld [fz + 2], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            add a, a
            add a, a
            ld [fz + 3], a
.b:         call fx_box
            ld a, [z_27]
            cp 4
            jr c, .r
            ld hl, fz + $0C
            dec [hl]
            dec [hl]
            inc hl
            dec [hl]
            dec [hl]
.r:         ld a, [fz + $18]
            call fx_rpos
            call fx_delay
            call fx_msfx
            ld a, [fz + $12]
            call fx_def
fx_run:     call fx_draw
            ld a, [fz + $13]
            call fx_wait
            call fx_adv
            call fx_busy
            jr nz, fx_run
            ret
; 0B/B8E5: every object's frame "not started", its delay A
fx_init:    ld c, a
            ld a, $20
            call fx_wp
            ld b, 16
.a:         ld [hl], $FF
            inc hl
            dec b
            jr nz, .a
            ld b, 16
.b:         ld [hl], c
            inc hl
            dec b
            jr nz, .b
            ret
; 0B/B814: A objects at random places in the box (fz + $0A, $0B; sizes fz + $0C, $0D, in tiles)
fx_rpos:    dec a
            ld [fz + 9], a
            call fx_w1
.l:         ld b, 0
            ld a, [fz + $0C]
            call brnd
            add a, a
            add a, a
            add a, a
            ld hl, fz + $0A
            add a, [hl]
            ld c, a
            ld a, [fz + 9]
            call fx_wp
            ld [hl], c
            ld b, 0
            ld a, [fz + $0D]
            call brnd
            add a, a
            add a, a
            add a, a
            ld hl, fz + $0B
            add a, [hl]
            ld c, a
            ld a, [fz + 9]
            add a, $10
            call fx_wp
            ld [hl], c
            ld a, [fz + 9]
            and 2
            call z, fx_w1
            ld a, [fz + 9]
            sub 1
            ld [fz + 9], a
            jr nc, .l
            jp fx_w1
; 0B/B84C: each object's delay: random 0 .. spread (fz + $14), less the spread
fx_delay:   ld a, [fz + $14]
fx_delayA:  ld [fz + $1C], a
            call fx_w1
            ld a, [fz + $18]
.l:         dec a
            push af
            ld b, 0
            ld a, [fz + $1C]
            call brnd
            ld hl, fz + $1C
            sub [hl]
            ld c, a
            pop af
            push af
            add a, $30
            call fx_wp
            ld [hl], c
            pop af
            jr nz, .l
            jp fx_w1
; 0B/B8AD: frame list A (0B/BF25): pieces per frame fz + $1A, frames fz + $1B, the pieces at
; $7640 + 16 frame
fx_def:     add a, a
            push af
            ld hl, $7F25
            call fx_bdi
            ld e, a
            pop af
            inc a
            ld hl, $7F25
            call fx_bdi
            ld d, a                         ; DE = its NES address
            ld hl, -$4000
            add hl, de
            push hl
            call fx_bd
            ld [fz + $1A], a
            pop hl
            inc hl
            push hl
            call fx_bd
            ld [fz + $1B], a
            pop hl
            inc hl
            ld a, $40
            ld [fz + 9], a                  ; (the row)
            ld a, [fz + $1B]
            ld b, a
.f:         push bc
            ld a, [fz + 9]
            ld c, a
            ld a, [fz + $1A]
            ld b, a
.p:         push bc
            push hl
            call fx_bd
            ld b, a
            ld a, c
            call fx_wp
            ld [hl], b
            pop hl
            inc hl
            pop bc
            inc c
            dec b
            jr nz, .p
            ld a, [fz + 9]
            add a, 16
            ld [fz + 9], a
            pop bc
            dec b
            jr nz, .f
            ret
; 0B/B86A: the objects drawn (started ones: their frame's pieces)
fx_draw:    call fx_clr
            xor a
.o:         ld [fz + 2], a
            add a, $30
            call fx_wp
            bit 7, [hl]
            jr nz, .n
            ld a, [fz + 2]
            add a, $20
            call fx_wp
            ld a, [hl]
            bit 7, a
            jr nz, .n
            swap a
            add a, $40
            ld [fz + 4], a
            ld a, [fz + 2]
            call fx_wp
            ld a, [hl]
            ld [fz + 0], a
            ld a, [fz + 2]
            add a, $10
            call fx_wp
            ld a, [hl]
            ld [fz + 1], a
            ld a, [fz + $1A]
            ld [fz + 3], a
.p:         ld a, [fz + 4]
            call fx_wp
            ld l, [hl]
            call fx_piece
            ld hl, fz + 4
            inc [hl]
            ld hl, fz + 3
            dec [hl]
            jr nz, .p
.n:         ld a, [fz + 2]
            inc a
            ld hl, fz + $18
            cp [hl]
            jr nz, .o
            ret
; 0B/B727: each object's delay / frame on (past its last frame: done, $80)
fx_adv:     xor a
.l:         ld [fz + 2], a
            add a, $30
            call fx_wp
            inc [hl]
            ld a, [hl]
            bit 7, a
            jr nz, .s
            push hl
            push af
            ld a, [fz + 2]
            add a, $20
            call fx_wp
            inc [hl]
            pop af
            ld b, a
            ld a, [fz + $1B]
            ld c, a
            ld a, b
            cp c
            jr c, .k
            ld [hl], $80
            ld a, $80
.k:         pop hl
.s:         ld [hl], a
            ld a, [fz + 2]
            inc a
            ld hl, fz + $18
            cp [hl]
            jr nz, .l
            ret
; NZ while an object is not done (0B/B746)
fx_busy:    xor a
.l:         push af
            add a, $20
            call fx_wp
            ld a, [hl]
            cp $80
            jr z, .d
            pop af
            or 1                            ; (NZ)
            ret
.d:         pop af
            inc a
            ld hl, fz + $18
            cp [hl]
            jr nz, .l
            xor a
            ret

; -- 0 (0B/B8FB): columns of FF2's pieces rising from the target's foot and sinking again
fx_m0:      ld a, [b_alv]
            cp 8
            jr c, .a
            ld a, 8
.a:         srl a
            ld [fz + 6], a
            srl a
            ld [fz + 7], a
            ld a, $10
            ld [fz + 0], a
            ld a, $E8
            ld [fz + 1], a
            ld a, $18
            ld [fz + 2], a
            xor a
            ld [fz + 3], a
            call fx_box
            ld a, [z_27]
            cp 4
            jr c, .mb
            call fx_slot
            ld hl, b_h
            add hl, de
            ld a, [hl]
            add a, a
            add a, a
            ld hl, fz + $0B
            add a, [hl]
            ld [hl], a
.mb:        ld a, 2
            ld hl, fz + 7
            sub [hl]
            add a, a
            add a, a
            add a, a
            ld hl, fz + $0A
            add a, [hl]
            ld [hl], a
            ld a, [fz + 6]
            ld hl, $79AA
            call fx_bdi
            ld [fz + $0C], a
            ld [fz + $17], a
            ld a, [fz + 6]
            ld hl, $79AF
            call fx_bdi
            ld [fz + $0D], a
            ld [fz + $16], a
            ld a, [fz + 6]
            add a, a
            add a, 3
            ld hl, fz + $0E
            ld b, 8
.f:         ld [hl+], a
            xor 1
            dec b
            jr nz, .f
            call fx_msfx
            xor a
.fr:        ld [fz + $18], a
            call fx_clr
            ld a, [fz + $0A]
            ld [fz + 8], a
            ld a, [fz + 7]
            inc a
            ld [fz + $19], a
.c:         ld a, [fz + $18]
            ld e, a
            ld d, 0
            ld hl, fz + $0C
            add hl, de
            ld a, [hl]
            srl a
            push af                         ; (carry: the flipped pieces)
            add a, a
            add a, 2
            ld [fz + $1A], a
            srl a
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, [fz + $0B]
            sub b
            ld [fz + 1], a
            ld a, [fz + 8]
            ld [fz + 0], a
            add a, $10
            ld [fz + 8], a
            pop af
            ld l, 0
            jr nc, .x
            ld l, $0C
.x:         ld a, [fz + $1A]
            call fx_pieces
            ld hl, fz + $19
            dec [hl]
            jr nz, .c
            ld a, 3
            call fx_wait
            ld a, [fz + $18]
            inc a
            cp 12
            jr nz, .fr
            ret

; -- 1 (0B/B9B4): bolts striking at random places from the top, then a bolt down onto the target (FF2
; also blacks out its background palette 2, the battle's backdrop picture, which this layout has not)
fx_m1:      call fx_msfx
            ld a, 5
.l:         ld [fz + $0E], a
            ld b, $20
            ld a, $C0
            call brnd
            ld [fz + 0], a
            ld a, 8
            ld [fz + 1], a
            call fx_clr
            ld l, $18
            ld a, 12
            call fx_pieces
            call fx_w1
            call fx_clr
            ld a, 2
            call fx_wait
            ld a, [fz + $0E]
            dec a
            jr nz, .l
            call fx_clr
            ld a, 3
            call fx_wait
            ld a, $FC
            ld [fz + 0], a
            ld a, $10
            ld [fz + 1], a
            ld a, $18
            ld [fz + 3], a
            ld a, 4
            ld [fz + 2], a
            call fx_box
            ld b, 5
.b:         push bc
            ld l, $26
            call fx_piece
            ld a, [fz + 1]
            add a, 8
            ld [fz + 1], a
            pop bc
            dec b
            jr nz, .b
            ld a, 3
            jp fx_wait

; -- 5 (0B/BA65): a field of shards over the target, sinking through its frames
fx_m5:      call fx_slot
            ld hl, b_cls
            add hl, de
            ld a, [z_27]
            cp 4
            ld a, 0
            jr c, .c
            ld a, [hl]
.c:         push af
            ld hl, $7B38
            call fx_bdi
            ld [fz + 2], a
            pop af
            ld hl, $7B48
            call fx_bdi
            ld [fz + 3], a
            ld a, $10
            ld [fz + 0], a
            ld [fz + 1], a
            call fx_box
            ld a, 9
            ld [fz + $12], a
            ld a, [fz + $0B]
            add a, $30
            ld b, a
            ld a, [z_27]
            cp 4
            jr c, .w
            call fx_slot
            ld hl, b_h
            add hl, de
            ld a, [hl]
            cp 7
            jr c, .w
            ld a, b
            add a, $30
            ld b, a
            ld hl, fz + $12
            sla [hl]
            ld hl, b_w
            add hl, de
            ld a, [hl]
            cp 7
            jr c, .w
            ld hl, fz + $12
            sla [hl]
.w:         ld a, b
            ld [fz + $10], a
            ld c, 0                         ; the nine places (0B/BB58: x / y in tiles, nybbles)
.p:         ld a, c
            ld hl, $7B58
            push bc
            call fx_bdi
            pop bc
            push af
            and $0F
            ld b, a                         ; (low: y)
            pop af
            swap a
            and $0F                         ; (high: x)
            add a, a
            add a, a
            add a, a
            ld hl, fz + $0A
            add a, [hl]
            push bc
            ld b, a
            ld a, c
            add a, $C0
            call fx_wp
            ld [hl], b
            ld a, c
            add a, $C9
            call fx_wp
            ld [hl], b
            ld a, b
            add a, $30
            ld b, a
            ld a, c
            add a, $D2
            call fx_wp
            ld [hl], b
            ld a, c
            add a, $DB
            call fx_wp
            ld [hl], b
            pop bc
            ld a, b
            add a, a
            add a, a
            add a, a
            ld hl, fz + $0B
            add a, [hl]
            push bc
            ld b, a
            ld a, c
            call fx_wp
            ld [hl], b
            ld a, c
            add a, $12
            call fx_wp
            ld [hl], b
            ld a, b
            add a, $30
            ld b, a
            ld a, c
            add a, $09
            call fx_wp
            ld [hl], b
            ld a, c
            add a, $1B
            call fx_wp
            ld [hl], b
            pop bc
            inc c
            ld a, c
            cp 9
            jr nz, .p
            call fx_w1
            call fx_msfx
            ld a, 2
            ld [fz + 3], a
            ld a, $44
.t:         ld [fz + $0E], a
            ld a, 6
.fr:        ld [fz + $11], a
            call fx_clr
            xor a
.o:         ld [fz + 9], a
            ld a, [fz + 3]
            xor $40
            ld [fz + 3], a
            ld a, [fz + 9]
            call fx_wp
            ld a, [hl]
            add a, 8
            ld b, a
            ld a, [fz + $10]
            cp b
            jr nz, .y
            ld a, [fz + $0B]
            ld b, a
.y:         ld [hl], b
            ld a, [fz + 9]
            add a, $C0
            call fx_wp
            ld c, [hl]
            ld a, [fz + $0E]
            ld d, a
            ld a, [fz + 3]
            ld e, a
            call fx_spr
            ld a, [fz + 9]
            inc a
            ld hl, fz + $12
            cp [hl]
            jr nz, .o
            call fx_w1
            ld a, [fz + $11]
            dec a
            jr nz, .fr
            ld a, [fz + $0E]
            inc a
            cp $48
            jr nz, .t
            jp fx_killm                     ; (0B/BB2B)

; -- 6 (0B/BB61): one object, frame list 3, at the target
fx_m6:      ld a, 1
            ld [fz + $18], a
            call fx_init
            xor a
            ld [fx_w + $20], a
            ld [fx_w + $30], a
            ld a, 4
            ld [fz + 1], a
            ld a, 8
            ld [fz + 0], a
            ld a, $0F
            ld [fz + 3], a
            ld a, $10
            ld [fz + 2], a
            call fx_box
            ld a, [fz + $0A]
            ld [fx_w], a
            ld a, [fz + $0B]
            ld [fx_w + $10], a
            call fx_msfx
            ld a, 3
            call fx_def
            call fx_draw
            ld a, 4
            call fx_wait
            jp fx_killm                     ; (0B/BBA5)

; -- 7 (0B/BBAC): the monster in the battle's window palette (0B/A216, palette 3: black, grey, black,
; white), 6 frames, then dead (0B/A951)
fx_m7:      call fx_msfx
            ld a, [z_27]
            cp 4
            ret c
            ld a, 1
            call fx_rsh
            ld a, 6
            call fx_wait
            call fx_kill
            xor a
            jp fx_rsh

; -- 12 (0B/BC16): one object bobbing on the target, level frames
fx_m12:     ld a, 1
            ld [fz + $18], a
            call fx_init
            ld a, [z_27]
            cp 4
            jr nc, .m
            ld e, a
            ld d, 0
            ld a, 8
            ld [fz + $10], a
            ld hl, c_y
            add hl, de
            ld a, [hl]
            add a, 47
            ld b, a
            ld hl, c_x
            add hl, de
            ld a, [hl]
            add a, 20 - 8
            jr .s
.m:         ld a, $0E
            ld [fz + $10], a
            call fx_slot
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [fz + $0D], a
            srl a
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            sub $0D
            ld b, a
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [fz + $0C], a
            dec a
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
.s:         ld [fx_w], a
            ld a, b
            ld [fx_w + $10], a
            ld a, [b_alv]
            cp 8
            ld a, [fz + $10]
            jr c, .d
            inc a
.d:         call fx_def
            ld a, [b_alv]
            srl a
            add a, a
            or 1
            ld [fz + 7], a
            cpl
            ld [fz + 9], a
            xor a
            ld [fx_w + $20], a
            ld [fx_w + $30], a
            ld [fz + 8], a
            ld [fz + $0F], a
            call fx_msfx
            ld a, [b_alv]
            and a
            ret z
.l:         ld [fz + $0E], a
            call fx_draw
            call fx_w1
            ld a, [fz + $0F]
            ld e, a
            ld d, 0
            ld hl, fz + 7
            add hl, de
            ld a, [fx_w + $10]
            add a, [hl]
            ld [fx_w + $10], a
            ld a, e
            inc a
            cp 3
            jr c, .k
            xor a
.k:         ld [fz + $0F], a
            ld a, [fz + $0E]
            dec a
            jr nz, .l
            ret

; -- 13-15 (0B/BED8): the backdrop flashing with the spell's colour, 16 times
fx_m13:     call fx_msfx
            ld a, 16
.l:         ld [fz + 4], a
            and 1
            ld a, $0F
            jr nz, .b
            ld a, [fx_c1]
.b:         call fx_bg
            ld a, 2
            call fx_wait
            ld a, [fz + 4]
            dec a
            jr nz, .l
            jp fx_bg0

; -- 16 (0B/BCC0): the object engine (list $0A), then a frog hopping off the monster
fx_m16:     call fx_m3
            ld a, [z_27]
            cp 4
            ret c
            call fx_kill                    ; (0B/BF09)
            call fx_mctr
.l:         ld a, [fz + 3]
            and 7
            ld [fz + 3], a
            ld e, a
            ld d, 0
            ld hl, $5333
            add hl, de
            call fx_bd
            ld b, a
            ld a, [fz + 0]
            sub b
            ld [fz + 0], a
            ld hl, $533B
            add hl, de
            call fx_bd
            ld b, a
            ld a, [fz + 1]
            add a, b
            ld [fz + 1], a
            ld hl, $5343
            add hl, de
            call fx_bd
            add a, $43
            ld [fz + 2], a
            ld hl, fz + 3
            inc [hl]
            call fx_one
            ld a, [fz + 4]
            dec a
            ld [fz + 4], a
            jr nz, .l
            ret
; -- 17 (0B/BCFF): the object engine, then a tiny one creeping off the monster
fx_m17:     call fx_m3
            ld a, [z_27]
            cp 4
            ret c
            call fx_kill
            call fx_mctr
            ld a, $44
            ld [fz + 2], a
.l:         ld hl, fz + 0
            dec [hl]
            ld a, [fz + 2]
            xor 1
            ld [fz + 2], a
            call fx_one
            ld a, [fz + 4]
            dec a
            ld [fz + 4], a
            jr nz, .l
            ret
; (0B/B792) the monster's centre at fz + 0, 1, its colours for the effects; 16 steps
fx_mctr:    call fx_clr
            call fx_slot
            ld hl, b_w
            add hl, de
            ld a, [hl]
            srl a
            ld hl, b_x
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 0], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            srl a
            ld hl, b_y
            add hl, de
            add a, [hl]
            add a, a
            add a, a
            add a, a
            ld [fz + 1], a
            call fx_mpal
            call fx_epal
            xor a
            ld [fz + 3], a
            ld a, $10
            ld [fz + 4], a
            jp fx_w1
; one sprite, tile fz + 2, at fz + 0, 1 (0B/B779), then 2 frames
fx_one:     call fx_clr
            ld a, [fz + 1]
            ld b, a
            ld a, [fz + 0]
            ld c, a
            ld a, [fz + 2]
            ld d, a
            ld e, 2
            call fx_spr
            ld a, 2
            jp fx_wait

; -- 18-20 (0B/BD31): the field shaken and its backdrop flashed through FF2's table (0B/93B6: scroll,
; colour, frames); 18 shakes only, 19 flashes only; 20: the attacker is gone (self-destruct)
fx_m18:     call fx_msfx
            ld hl, $53B6
            call fx_bd
            ld [fz + 1], a
            ld a, 1
.l:         ld [fz + 2], a
            ld b, a                         ; (FF2's $39: the field's scroll, a shake; not for $13)
            ld a, [b_anim]
            cp $13
            jr z, .ns
            ld a, b
            ld hl, $53B6
            call fx_bdi
            add a, BS_SCX
            ld [scx_v], a
.ns:        ld a, [fz + 2]
            inc a
            ld b, a
            ld a, [b_anim]
            cp $12
            jr z, .nb
            ld a, b
            ld hl, $53B6
            call fx_bdi
            call fx_bg
.nb:        ld a, [fz + 2]
            add a, 2
            ld hl, $53B6
            call fx_bdi
            and a
            jr nz, .w
            inc a
.w:         call fx_wait
            ld a, [fz + 2]
            add a, 3
            ld b, a
            ld a, [fz + 1]
            dec a
            ld [fz + 1], a
            ld a, b
            jr nz, .l
            call fx_bg0
            ld a, BS_SCX
            ld [scx_v], a
            ld a, [b_anim]
            cp $14
            ret nz
            ld a, [z_26]                    ; (FF2's self-destruct: the attacker dead and taken off)
            cp 4
            ret c
            call ent
            ld de, 8
            add hl, de
            ld [hl], $80
            ld a, [z_26]
            sub 4
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            ret z
            ld [hl], $FF
            ld a, e
            ld b, 3
            call fx_die
            ld hl, b_left
            dec [hl]
            ret

; -- 21 (0B/BD9D): three falls of four-tile drops from one corner of the field to the other, then
; the target member shoved
fx_m21:     ld a, 3
.r:         ld [fz + $14], a
            call fx_drops
            ld a, [fz + $14]
            dec a
            jr nz, .r
            ld a, [z_27]
            cp 4
            ret nc
            jp fx_shove
fx_drops:   ld a, 1
            call fx_init
            ld a, $0B
            call fx_def
            ld a, 3
            ld [fz + $18], a
            ld a, 7                         ; the places they fall to ...
            call fx_zone
            ld a, 3
            call fx_rpos
            ld b, 3                         ; (kept: fx_w + $C0 x, $C4 y)
.k:         dec b
            ld a, b
            call fx_wp
            ld c, [hl]
            ld a, b
            add a, $C0
            call fx_wp
            ld [hl], c
            ld a, b
            add a, $10
            call fx_wp
            ld c, [hl]
            ld a, b
            add a, $C4
            call fx_wp
            ld [hl], c
            ld a, b
            and a
            jr nz, .k
            ld a, 3                         ; ... and from
            call fx_zone
            ld a, 3
            call fx_rpos
            ld b, 3
.d:         dec b                           ; dx ($C8), dy ($CC), the error ($D0)
            ld a, b
            add a, $C0
            call fx_wp
            ld c, [hl]
            ld a, b
            call fx_wp
            ld a, c
            sub [hl]
            ld c, a
            ld a, b
            add a, $C8
            call fx_wp
            ld [hl], c
            ld a, b
            add a, $C4
            call fx_wp
            ld c, [hl]
            ld a, b
            add a, $10
            call fx_wp
            ld a, c
            sub [hl]
            ld c, a
            ld a, b
            add a, $CC
            call fx_wp
            ld [hl], c
            srl c
            ld a, b
            add a, $D0
            call fx_wp
            ld [hl], c
            ld a, b
            and a
            jr nz, .d
            ld a, $7F
            call fx_delayA
.fr:        ld a, 8
.st:        push af
            call fx_dstep
            pop af
            dec a
            jr nz, .st
            call fx_draw
            call fx_w1
            ld b, 3                         ; all there?
.ck:        dec b
            ld a, b
            add a, $10
            call fx_wp
            ld c, [hl]
            ld a, b
            add a, $C4
            call fx_wp
            ld a, c
            cp [hl]
            jr nz, .fr
            ld a, b
            and a
            jr nz, .ck
            jp fx_w1
; the zone (0B/BE23): 0B/BEA0 (member targets) / BEA8 (monsters) bytes A-3 .. A -> fz + $0A-$0D
; (the members' x moved to our party column)
fx_zone:    ld b, a
            ld a, [z_27]
            cp 4
            ld a, $A0 - 3
            jr c, .t
            ld a, $A8 - 3
.t:         add a, b
            ld c, a
            ld b, 4
            ld hl, fz + $0A
.l:         push bc
            push hl
            ld a, c
            ld hl, $7E00
            call fx_bdi
            pop hl
            ld [hl+], a
            pop bc
            inc c
            dec b
            jr nz, .l
            ld a, [z_27]
            cp 4
            ret nc
            ld a, [fz + $0A]
            sub FX_PX
            ld [fz + $0A], a
            ret
; a step of every drop (0B/BE4F): started ones move down a pixel, and right as their line goes
fx_dstep:   xor a
.l:         ld [fz + $16], a
            add a, $30
            call fx_wp
            inc [hl]
            bit 7, [hl]
            jr nz, .n
            push hl
            call fx_msfx                    ; (0B/BE5B: every step of a falling drop)
            pop hl
            xor a
            ld [hl], a
            ld a, [fz + $16]
            add a, $20
            call fx_wp
            ld [hl], 0
            ld a, [fz + $16]
            add a, $10
            call fx_wp
            ld c, [hl]
            ld a, [fz + $16]
            add a, $C4
            call fx_wp
            ld a, c
            cp [hl]
            jr nz, .mv
            ld a, [fz + $16]
            add a, $30
            call fx_wp
            ld [hl], $80
            jr .n
.mv:        ld a, [fz + $16]
            add a, $10
            call fx_wp
            inc [hl]
            ld a, [fz + $16]
            add a, $C8
            call fx_wp
            ld c, [hl]
            ld a, [fz + $16]
            add a, $D0
            call fx_wp
            ld a, [hl]
            add a, c
            ld [hl], a
            ld b, a
            push hl
            ld a, [fz + $16]
            add a, $CC
            call fx_wp
            ld c, [hl]
            pop hl
            ld a, b
            cp c
            jr c, .n
            push hl
            ld a, [fz + $16]
            call fx_wp
            inc [hl]
            pop hl
            ld a, [hl]
            cp c
            jr c, .n
            sub c
            ld [hl], a
.n:         ld a, [fz + $16]
            inc a
            ld hl, fz + $18
            cp [hl]
            jr nz, .l
            ret

; -- 22, 23 (0B/BEB0 / BEC4): a member target shoved
fx_m22:     ld a, [z_27]
            cp 4
            ret nc
            ld a, $0D
            call fx_bsfx
            jp fx_shove

; ---- a monster's death (0B/A970) --------------------------------------------------------------
; the target monster killed inside an animation (0B/A951): the death (kind 3: no sound), dead, its
; slot empty, one monster less; fx_killm: only for a monster target
fx_killm:   ld a, [z_27]
            cp 4
            ret c
fx_kill:    ld a, [z_27]
            sub 4
            ld b, 3
            call fx_die
            ld a, [z_27]
            call ent
            ld de, 8
            add hl, de
            set 7, [hl]
            ld a, [z_27]
            sub 4
            ld e, a
            ld d, 0
            ld hl, b_slot
            add hl, de
            ld a, [hl]
            cp $FF
            ret z
            ld [hl], $FF
            ld hl, b_left
            dec [hl]
            ret

; A = the slot, B = the kind (1 killed, 2 ran away, 3 in an animation; 0: none). Normal monsters: a
; curtain of FF2's six dither strips (its sprites $58-$5D, black) sliding down the monster, a row a
; step (4 frames), the rows erased six steps behind it; here the strips' pixels are put into copies
; of the cells' tiles (the Color: VRAM bank 1; the plain Game Boy: tiles past the battle's), the same
; picture without FF2's 36 sprites. Bosses: their palettes faded out; the Emperor: dissolved
fx_die:     push af                         ; (a ripple on it: its own cells back first)
            push bc
            FAR BTL5_BANK, rp_stop
            pop bc
            pop af
            ld [fx_ds], a
            ld a, b
            ld [fx_dt], a
            and a
            ret z
            call fx_clr
            call fx_w1
            ld a, [fx_ds]
            ld e, a
            ld d, 0
            ld hl, b_cls
            add hl, de
            ld a, [hl]
            cp 9
            jp nc, fx_dboss
            call fx_dbox
            call fx_dread
            ldh a, [is_cgb]
            and a
            jr nz, .s
            call fx_pool                    ; (the plain Game Boy: tiles for the copies)
.s:         ld a, [fx_dt]                   ; (0B/AA2E: the sound, 0B/ABA7)
            cp 3
            jr z, .go
            dec a
            ld hl, $6BA7
            call fx_bdi
            call fx_bsfx
.go:        xor a
.it:        ld [fz + $18], a                ; step i: its frames counted from here
            ld a, [frames]
            ld [fz + $19], a
            ld a, [fz + $18]                ; row i - 7 erased
            sub 7
            jr c, .ne
            ld hl, fx_dh
            cp [hl]
            call c, fx_derase
.ne:        ld c, 0                         ; strip k on row i - 1 - k
.k:         ld a, [fz + $18]
            sub c
            jr c, .kn
            jr z, .kn
            dec a
            ld hl, fx_dh
            cp [hl]
            jr nc, .kn
            push bc
            ld b, c
            call fx_dcover
            pop bc
.kn:        inc c
            ld a, c
            cp 6
            jr nz, .k
.w:         call wait_frame
            ld a, [frames]
            ld hl, fz + $19
            sub [hl]
            cp 4
            jr c, .w
            ld a, [fz + $18]
            inc a
            ld b, a
            ld a, [fx_dh]
            add a, 7
            cp b
            ld a, b
            jr nc, .it
            jp fx_w1
; the dying monster's box (tiles)
fx_dbox:    ld a, [fx_ds]
            ld e, a
            ld d, 0
            ld hl, b_x
            add hl, de
            ld a, [hl]
            ld [fx_dx], a
            ld hl, b_y
            add hl, de
            ld a, [hl]
            ld [fx_dy], a
            ld hl, b_w
            add hl, de
            ld a, [hl]
            ld [fx_dw], a
            ld hl, b_h
            add hl, de
            ld a, [hl]
            ld [fx_dh], a
            ret
; HL = the map cell of the box's row A, column C
fx_dcell:   ld hl, fx_dy
            add a, [hl]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [fx_dx]
            add a, c
            add a, l
            ld l, a
            ld a, h
            adc a, $98
            ld h, a
            ret
; VRAM byte at HL -> A / A -> VRAM at HL (outside drawing time)
fx_vrd:     di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, [hl]
            ei
            ret
fx_vwr:     push af
            di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            pop af
            ld [hl], a
            ei
            ret
; the box's cells: tiles at fx_w + row w + column, the Color's attributes at fx_w + $48 + ..
fx_dread:   xor a
.r:         ld [fz + 2], a
            ld c, 0
.c:         ld a, [fz + 2]
            call fx_dcell
            push hl
            call fx_vrd
            ld b, a
            call fx_didx
            ld [hl], b
            pop hl
            ldh a, [is_cgb]
            and a
            jr z, .n
            ld a, 1
            ldh [rVBK], a
            call fx_vrd
            ld b, a
            xor a
            ldh [rVBK], a
            call fx_didx
            ld a, l
            add a, $48
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
            ld [hl], b
.n:         inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ld a, [fz + 2]
            inc a
            ld hl, fx_dh
            cp [hl]
            jr nz, .r
            ret
; HL = fx_w + (fz + 2) w + C (keeps BC)
fx_didx:    push bc
            ld a, [fx_dw]
            ld b, a
            ld a, [fz + 2]
            ld e, a
            xor a
.m:         dec e
            jr z, .z
            bit 7, e
            jr nz, .x
            add a, b
            jr .m
.z:         add a, b
.x:         pop bc
            add a, c
            jp fx_wp
; row A: its cells back to the field's blank (0B/AB7D), the Color's palette as the field's
fx_derase:  ld [fz + 2], a
            ld c, 0
.c:         ld a, [fz + 2]
            call fx_dcell
            ld a, BS_MBLANK
            call fx_vwr
            ldh a, [is_cgb]
            and a
            jr z, .n
            ld a, 1
            ldh [rVBK], a
            ld a, BS_PALA
            call fx_vwr
            xor a
            ldh [rVBK], a
.n:         inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ret
; row A under strip B: each cell a copy of its tile with the strip's pixels black (the Color: colour
; 0 of its palette; the plain Game Boy: shade index 2); the copies first shown with strip 0
fx_dcover:  ld [fz + 2], a
            ld a, b
            ld [fz + 3], a
            ld a, [fz + 2]                  ; the copies' row: row mod 6
.md:        cp 6
            jr c, .mz
            sub 6
            jr .md
.mz:        ld [fz + 4], a
            ld c, 0
.c:         push bc
            call fx_didx
            ld a, [hl]
            cp BS_MBLANK
            jp z, .n
            ld [fz + 5], a                  ; the tile
            ld a, [fx_dw]                   ; the copy: (row mod 6) w + column
            ld b, a
            ld a, [fz + 4]
            ld e, a
            xor a
            inc e
.cm:        dec e
            jr z, .cz
            add a, b
            jr .cm
.cz:        pop bc
            push bc
            add a, c
            ld [fz + 6], a
            ldh a, [is_cgb]
            and a
            jr nz, .cg
            ld a, [fz + 5]                  ; (the plain Game Boy: a tile no other cell shows is
            call fx_cnt                     ;   masked where it is; others get a copy from the
            ld a, [hl]                      ;   pool; no copy left: where it is too)
            and $7F
            cp 2
            jr c, .ip
            ld a, [fx_dn]
            ld b, a
            ld a, [fz + 6]
            cp b
            jr nc, .ip
            add a, $90
            call fx_wp
            ld a, [hl]
            ld [fz + 6], a
            cp $80
            jr c, .cg
            call fx_tsum0
            jr .cg
.ip:        ld a, [fz + 5]
            ld [fz + 6], a
            jr .dat
.cg:        ld a, [fz + 3]
            and a
            jr nz, .dat
            ld a, [fz + 2]                  ; strip 0: the cell shows the copy
            call fx_dcell
            ld a, [fz + 6]
            call fx_vwr
            ldh a, [is_cgb]
            and a
            jr z, .dat
            push hl
            call fx_didx
            ld a, l
            add a, $48
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
            ld a, [hl]
            and 7
            or $08                          ; (VRAM bank 1)
            pop hl
            ld b, a
            ld a, 1
            ldh [rVBK], a
            ld a, b
            call fx_vwr
            xor a
            ldh [rVBK], a
.dat:       ld a, [fz + 5]                  ; the tile's pixels
            call fx_taddr
            ld de, rowbuf
            ld b, 16
.rd:        call fx_vrd
            ld [de], a
            inc hl
            inc de
            dec b
            jr nz, .rd
            ld a, [fz + 3]                  ; the strip's mask (FXG_CUR + 8 k)
            add a, a
            add a, a
            add a, a
            add a, low(FXG_CUR)
            ld l, a
            ld h, high(FXG_CUR)
            ld de, rowbuf
            ld b, 8
            ldh a, [is_cgb]
            ld c, a
.mk:        ld a, [hl+]
            push hl
            cpl
            ld h, a                         ; H = ~mask
            ld a, [de]
            and h
            ld [de], a
            inc de
            ld a, c
            and a
            ld a, [de]
            jr z, .dm
            and h
            jr .ms
.dm:        ld l, a                         ; (plain Game Boy: index 2 = plane 1 set)
            ld a, h
            cpl
            or l
.ms:        ld [de], a
            inc de
            pop hl
            dec b
            jr nz, .mk
            ld a, [fz + 6]                  ; to the copy
            call fx_taddr
            ld d, h
            ld e, l
            ldh a, [is_cgb]
            and a
            jr z, .wb
            ld a, 1
            ldh [rVBK], a
.wb:        ld hl, rowbuf
            ld bc, 16
            call vram_copy
            ldh a, [is_cgb]                 ; (VBK only on the Color: Lot Check)
            and a
            jr z, .n
            xor a
            ldh [rVBK], a
.n:         pop bc
            inc c
            ld a, [fx_dw]
            cp c
            jp nz, .c
            ret
; A = a tile -> HL = its pixels ($9000 + 16 A below $80, $8000 + 16 A from $80: $8800 mode)
fx_taddr:   cp $80
            jr c, fx_t9000
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $80
            ld h, a
            ret
; a window tile A ($80+) lent to the battlefield: its text sum forgotten (vwf.s resends it)
fx_tsum0:   ld l, a
            ld h, 0
            add hl, hl
            ld de, tsum
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], a
            ret
; A = a tile -> HL = its count (the plain Game Boy's tally: rowbuf + 16 + A)
fx_cnt:     add a, low(rowbuf + 16)
            ld l, a
            ld a, high(rowbuf + 16)
            adc a, 0
            ld h, a
            ret
; the plain Game Boy's tile pool: each tile's cells counted on the battlefield (map rows 6-17) and
; in the windows ($9C00 rows 0-5); the pool = monster tiles $00-$7E and window text tiles $80-$DF
; no cell shows, at fx_w + $90 (fx_dn of them, at most 96)
fx_pool:    ld hl, rowbuf + 16
            ld bc, 256
            xor a
            call memset
            ld hl, $9800 + 32 * 6
            ld b, 12
.r:         push bc
            ld c, 32
            call .row
            pop bc
            dec b
            jr nz, .r
            ld hl, $9C00
            ld b, 6
.w:         push bc
            ld c, 20
            call .row
            ld a, l
            add a, 12
            ld l, a
            jr nc, .wn
            inc h
.wn:        pop bc
            dec b
            jr nz, .w
            xor a
            ld [fx_dn], a
            ld c, 0
.p:         ld a, c
            cp BS_MBLANK
            jr z, .pn
            cp $E0
            jr nc, .px
            call fx_cnt
            ld a, [hl]
            and a
            jr nz, .pn
            ld a, [fx_dn]
            cp 96
            jr nc, .px
            push af
            inc a
            ld [fx_dn], a
            pop af
            add a, $90
            call fx_wp
            ld [hl], c
.pn:        inc c
            jr .p
.px:        ret
.row:       call fx_vrd                     ; C cells from HL counted (at most 127 each)
            push hl
            call fx_cnt
            ld a, [hl]
            cp $7F
            jr nc, .sat
            inc [hl]
.sat:       pop hl
            inc hl
            dec c
            jr nz, .row
            ret
; A = a tile 0-$7F -> HL = $9000 + 16 A
fx_t9000:   ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $90
            ld h, a
            ret

; bosses (0B/AADB): the Emperor (slot 0's class $0F) dissolved; others: sound 5, the monsters'
; palettes faded out in 4 steps of 6 frames (0B/9E7D)
fx_dboss:   ld a, [b_cls]
            cp $0F
            jp z, fx_demp
            ld a, 5
            call fx_bsfx
            ld a, 1
.st:        ld [fz + 2], a
            ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld a, [b_pal]
            ld de, pal_buf + 8 * BS_PALA + 2
            call .pal
            ld a, [b_pal + 1]
            ld de, pal_buf + 8 * BS_PALB + 2
            call .pal
            call pal_upd
            jr .w
.dmg:       ld a, [fz + 2]                  ; (the plain Game Boy: the field's shades darkened a step)
            ld e, a
            ld a, $36
            call dmg_dark
            ld [fx_dmgb], a
            call fx_btop
.w:         ld a, 6
            call fx_wait
            ld a, [fz + 2]
            inc a
            cp 5
            jr nz, .st
            ret
.pal:       ld c, a                         ; battle palette A's colours 1-3 faded fz + 2 times
            ld b, 0
            ld hl, BX_PAL1
            add hl, bc
            call .one
            ld hl, BX_PAL2
            add hl, bc
            call .one
            ld hl, BX_PAL3
            add hl, bc
.one:       ld a, BX_BANK                   ; (0B/9E7D: a step: $10 darker, below $10 black)
            call far_byte
            and $3F
            push de
            ld d, a
            ld a, [fz + 2]
            ld e, a
            ld a, d
.f:         cp $10
            jr nc, .fs
            ld a, $1F
.fs:        sub $10
            dec e
            jr nz, .f
            pop de
            FAR BTL2_BANK, bs_rgb
            ret

; the Emperor (0B/AAEE): the music stopped, sound 6, his tiles eaten away in seven passes of FF2's
; masks (09/9AD0 back to 9A80: FXG_EMP), 8 tiles a frame, the field jittering a pixel each frame,
; 4 frames between passes
fx_demp:    ld a, $40
            ld [MZ + $E0], a
            ld a, 6
            call fx_bsfx
            call fx_dbox
            ld hl, fx_w                     ; each of his tiles' source: fx_w + t (0 none), its
            ld b, $90                       ;   palette at fx_w + $80 + t / 8, bit t & 7
            xor a
.cl:        ld [hl+], a
            dec b
            jr nz, .cl
            xor a
.r:         ld [fz + 2], a
            ld c, 0
.c:         ld a, [fz + 2]
            call fx_dcell
            call fx_vrd
            cp BS_MBLANK
            jr nc, .n
            ld [fz + 3], a
            push bc
            ld a, [fz + 2]
            call fx_csrc                    ; -> A canonical tile ($20+, 0 blank), B palette
            pop de
            push de
            and a
            jr z, .n0
            ld c, a
            ld a, [fz + 3]
            push bc
            call fx_wp
            pop bc
            ld [hl], c
            ld a, b
            and a
            jr z, .n0
            ld a, [fz + 3]
            call fx_pbit
            or [hl]
            ld [hl], a
.n0:        pop bc
.n:         inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ld a, [fz + 2]
            inc a
            ld hl, fx_dh
            cp [hl]
            jr nz, .r
            xor a
.p:         ld [fz + 4], a                  ; pass
            xor a
.q:         ld [fz + 5], a                  ; eight tiles
            ld a, [scx_v]
            xor 1
            ld [scx_v], a
            ld c, 8
.t:         push bc
            ld a, [fz + 5]
            add a, a
            add a, a
            add a, a
            add a, 8
            sub c
            ld [fz + 3], a
            call fx_wp
            ld a, [hl]
            and a
            jr z, .tn
            ld [fz + 6], a
            ld a, [fz + 3]
            call fx_pbit
            and [hl]
            ld b, 0
            jr z, .pb
            inc b
.pb:        ld a, [fz + 4]
            ld c, a
            ld a, [fz + 6]
            call fx_tsrc                    ; the tile with the pass's mask, shaded, at rowbuf
            ld a, [fz + 3]
            call fx_t9000
            ld d, h
            ld e, l
            ld hl, rowbuf
            ld bc, 16
            call vram_copy
.tn:        pop bc
            dec c
            jr nz, .t
            call wait_frame
            ld a, [fz + 5]
            inc a
            cp 16
            jr nz, .q
            ld a, 4
            call fx_wait
            ld a, [fz + 4]
            inc a
            cp 7
            jr nz, .p
            ld a, BS_SCX
            ld [scx_v], a
            jp fx_w1
; A = a tile -> HL = its palette byte (fx_w + $80 + A / 8), A = its bit
fx_pbit:    push bc
            ld b, a
            srl a
            srl a
            srl a
            add a, $80
            call fx_wp
            ld a, b
            and 7
            ld b, a
            ld a, 1
            inc b
.s:         dec b
            jr z, .x
            add a, a
            jr .s
.x:         pop bc
            ret
; the dying monster's cell (row A, column C) -> A its canonical FF2 tile ($20 + .., 0 blank), B its
; palette (as bs_mtiles: normal monsters' tiles in order from 0B/9FA5's first, bosses' from their map
; 0B/8DDE + $90 (class - 9) with the block palettes 0B/9216)
fx_csrc:    ld [z_00 + 7], a
            ld a, c
            ld [bs_line], a
            ld a, [fx_ds]
            ld e, a
            ld d, 0
            ld hl, b_cls
            add hl, de
            ld a, [hl]
            ld [z_00], a
            ld hl, b_spal
            add hl, de
            ld a, [hl]
            ld [z_00 + 1], a
            ld a, [fx_dw]
            ld [z_00 + 2], a
            ld a, [z_00 + 7]                ; cell index row w + column
            ld e, a
            ld a, [fx_dw]
            ld b, a
            xor a
            inc e
.m:         dec e
            jr z, .mz
            add a, b
            jr .m
.mz:        ld hl, bs_line
            add a, [hl]
            ld e, a
            ld d, 0
            ld a, [z_00]
            cp 9
            jr nc, .boss
            push de
            ld e, a
            ld hl, $5FA5
            add hl, de
            ld a, BD11
            call far_byte
            pop de
            add a, e
            jr .can
.boss:      sub 9
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            push hl
            add hl, hl
            add hl, hl
            add hl, hl
            pop bc
            add hl, bc
            add hl, de
            ld de, $4DDE
            add hl, de
            ld a, BD11
            call far_byte
            push af
            FAR BTL2_BANK, bs_bpal
            pop af
.can:       cp $20                          ; (BX_CANON + 224 set + tile - $20: the first tile
            jr c, .z                        ;   with the same pixels)
            sub $20
            ld e, a
            ld d, 0
            ld a, [b_gset]
            ld h, a
            swap a
            add a, a
            ld c, a
            xor a
            sub c
            ld l, a
            ld a, h
            sbc a, 0
            ld h, a                         ; HL = 256 set - 32 set
            add hl, de
            ld de, BX_CANON
            add hl, de
            ld a, BX_BANK
            call far_byte
            ld b, a
            ld a, [z_00 + 1]
            ld c, a
            ld a, b
            ld b, c
            ret
.z:         xor a
            ld b, a
            ret
; canonical tile A ($20+), palette B (0 / 1), pass C (FXG_EMP + 16 C; $FF: none) -> rowbuf: its
; Game Boy tile (BGFX), masked; the plain Game Boy: shaded as bs_tid does (BX_SHADE)
fx_tsrc:    push bc
            sub $20
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [b_gset]                  ; ($4000 + (set & 3) $0E00 + 16 tile)
            and 3
            ld b, a
            add a, a
            add a, a
            add a, a
            sub b
            add a, a
            add a, h
            add a, $40
            ld h, a
            ld de, rowbuf
            ld bc, 16
            ld a, [b_gset]
            srl a
            srl a
            add a, BGFX_BANK
            call far_copy
            pop bc
            push bc
            ld a, c
            cp $FF
            jr z, .sh
            swap a                          ; the pass's mask: plane 0 rows, then plane 1 rows
            ld l, a
            ld h, 0
            ld de, FXG_EMP
            add hl, de
            ld de, rowbuf
            ld b, 8
.mk:        ld a, [de]
            and [hl]
            ld [de], a
            inc de
            push hl
            ld a, l
            add a, 8
            ld l, a
            ld a, [de]
            and [hl]
            ld [de], a
            pop hl
            inc hl
            inc de
            dec b
            jr nz, .mk
.sh:        pop bc
            ldh a, [is_cgb]
            and a
            ret nz
            ld a, b                         ; (the shade map: BX_SHADE + 8 battle + 4 palette;
            cp 2                            ;   B = 2: the window palette's, black / grey / black /
            ld e, $E2                       ;   white)
            jr z, .rc
            add a, a
            add a, a
            ld e, a
            ld a, [b_id]
            and $7F
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld d, 0
            add hl, de
            ld de, BX_SHADE + 3
            add hl, de
            ld e, 0
            ld b, 4
.sm:        ld a, BX_BANK
            call far_byte
            dec hl
            sla e
            sla e
            or e
            ld e, a
            dec b
            jr nz, .sm
.rc:        ld hl, rowbuf
            ld b, 8
.r:         push bc
            push de
            ld c, [hl]
            inc hl
            ld b, [hl]
            dec hl
            call recode
            ld [hl+], a
            ld [hl], d
            inc hl
            pop de
            pop bc
            dec b
            jr nz, .r
            ret

; the target monster in the battle window's palette (A = 1: 0B/A216 palette 3: black, grey, black,
; white; A = 0: nothing, it has died). The Color: its cells' palette 4; the plain Game Boy: its tiles
; shaded again from their source (FF2's graphics), a tile another monster shows copied first
fx_rsh:     and a
            jr z, .back
            call fx_slot
            ld a, e
            ld [fx_ds], a
            call fx_dbox
            ldh a, [is_cgb]
            and a
            jr z, .dmg
            ld de, pal_buf + 8 * 4          ; (the Color: palette 4, the cells to it)
            ld a, $0F
            FAR BTL2_BANK, bs_rgb
            xor a
            FAR BTL2_BANK, bs_rgb
            ld a, $0F
            FAR BTL2_BANK, bs_rgb
            ld a, $30
            FAR BTL2_BANK, bs_rgb
            call pal_upd
            xor a
.cr:        ld [fz + 2], a
            ld c, 0
.cc:        ld a, [fz + 2]
            call fx_dcell
            ld a, 1
            ldh [rVBK], a
            ld a, 4
            call fx_vwr
            xor a
            ldh [rVBK], a
            inc c
            ld a, [fx_dw]
            cp c
            jr nz, .cc
            ld a, [fz + 2]
            inc a
            ld hl, fx_dh
            cp [hl]
            jr nz, .cr
            ret
.dmg:       call fx_pool                    ; (the plain Game Boy: each of its tiles shaded again
            xor a                           ;   from its source; a tile another monster shows
.r:         ld [fz + 2], a                  ;   gets a copy from the pool first, its cells moved
            ld c, 0                         ;   to it)
.c:         ld a, [fz + 2]
            call fx_dcell
            call fx_vrd
            cp BS_MBLANK
            jp z, .n
            ld [fz + 3], a
            call fx_cnt                     ; (done before: bit 7)
            bit 7, [hl]
            jp nz, .n
            push bc
            ld a, [fz + 3]
            call fx_inbox                   ; -> A its cells in this box
            pop bc
            push bc
            ld b, a
            ld a, [fz + 3]
            call fx_cnt
            ld a, [hl]
            cp b
            ld a, [fz + 3]
            ld [fz + 4], a                  ; (the target: the tile itself ...)
            jr z, .src
            ld a, [fx_dn]                   ; (... or a copy, when the pool has one)
            and a
            jr z, .src
            dec a
            ld [fx_dn], a
            add a, $90
            call fx_wp
            ld a, [hl]
            ld [fz + 4], a
            cp $80
            call nc, fx_tsum0
            ld a, [fz + 4]
            call fx_moveto                  ; (the box's cells showing fz + 3 now show A)
.src:       pop bc
            push bc
            ld a, [fz + 2]
            call fx_csrc
            and a
            jr z, .sk
            push af
            ld a, [fz + 4]
            call fx_cnt
            set 7, [hl]
            ld a, [fz + 3]
            call fx_cnt
            set 7, [hl]
            pop af
            ld b, 2
            ld c, $FF
            call fx_tsrc
            ld a, [fz + 4]
            call fx_taddr
            ld d, h
            ld e, l
            ld hl, rowbuf
            ld bc, 16
            call vram_copy
.sk:        pop bc
.n:         inc c
            ld a, [fx_dw]
            cp c
            jp nz, .c
            ld a, [fz + 2]
            inc a
            ld hl, fx_dh
            cp [hl]
            jp nz, .r
            ret
.back:      ret                             ; (nothing: shared tiles were never changed)
; ---- a monster about to act flashes (owner, 2026-12-03 / 12-04: FF1's GB port's flash, from Dawn of
; Souls). The Color, as FF1's: a white silhouette, then a black one with a white one-pixel outline,
; twice, 4 frames each: outline tiles (fx_eol: the body colour 2, the outline round it colour 1) in
; VRAM bank 1 at the monster's tile numbers, its cells to them in palette 5 (a portrait palette,
; unused in battle) set black / black / white / white, then black / white / black / black. The plain
; Game Boy / SGB, as FF1's there: a white silhouette and the picture in turn (its cells moved to
; silhouette copies of their tiles from the pool; none when the pool is short). Bosses, as FF1's
; fiends, 4 times: the Color turns their palettes white in turn; the plain Game Boy / SGB the
; battlefield's shades (BGP above the windows: bosses fight alone)
fx_eflash:  ld a, [z_26]
            sub 4
            ld [fx_ds], a
            ld e, a
            ld d, 0
            ld hl, b_cls
            add hl, de
            ld a, [hl]
            cp 9
            jp nc, .boss
            call fx_dbox
            call fx_dread
            ldh a, [is_cgb]
            and a
            jr nz, .cg
            call fx_pool
            call fx_esil
            ret c
            jr .go
.cg:        call fx_eol
            ld a, $30                       ; white: colours 2, 3
            call .p5
            call pal_upd
            call wait_frame
            ld b, 2
.cl:        push bc
            ld a, $30
            call .p5
            call pal_upd
            ld a, 1
            call fx_eput
            ld a, 4
            call fx_wait
            ld a, $0F                       ; black, the outline white (colour 1)
            call .p5
            call pal_upd
            ld a, 4
            call fx_wait
            pop bc
            dec b
            jr nz, .cl
            xor a
            jp fx_eput
.go:        ld b, 2
.l:         push bc
            ld a, 1
            call fx_eput
            ld a, 4
            call fx_wait
            xor a
            call fx_eput
            ld a, 4
            call fx_wait
            pop bc
            dec b
            jr nz, .l
            ret
.p5:        push af                         ; palette 5: black, ~A, ~A, A ($30 white / $0F black;
            ld de, pal_buf + 8 * 5          ;   colour 2 unused: the gradient's)
            ld a, $0F
            FAR BTL2_BANK, bs_rgb
            pop af
            push af
            xor $3F
            FAR BTL2_BANK, bs_rgb
            pop af
            push af
            xor $3F
            FAR BTL2_BANK, bs_rgb
            pop af
            FAR BTL2_BANK, bs_rgb
            ret
.boss:      ldh a, [is_cgb]
            and a
            jr nz, .bc
            ld b, 4                         ; (the plain Game Boy / SGB: the battlefield's shades
.dl:        push bc                         ;   white over black, BGP $30 above the windows)
            ld a, $30
            call fx_btop
            call pal_upd
            ld a, 4
            call fx_wait
            ld a, [fx_dmgb]                 ; (the split kept: turned off mid-frame, the windows
            ld [dmg_b0], a                  ;   would show the flash's shades for a frame)
            call pal_upd
            ld a, 4
            call fx_wait
            pop bc
            dec b
            jr nz, .dl
            ld a, [fx_dmgb]
            jp fx_btop
.bc:        ld b, 4
.bl:        push bc
            ld de, pal_buf + 8 * BS_PALA + 2
            call .wh
            ld de, pal_buf + 8 * BS_PALB + 2
            call .wh
            call pal_upd
            ld a, 4
            call fx_wait
            ld a, [b_pal]
            ld de, pal_buf + 8 * BS_PALA
            FAR BTL2_BANK, bs_bgpal
            ld a, [b_pal + 1]
            ld de, pal_buf + 8 * BS_PALB
            FAR BTL2_BANK, bs_bgpal
            call pal_upd
            ld a, 4
            call fx_wait
            pop bc
            dec b
            jr nz, .bl
            ret
.wh:        ld a, $30                       ; three colours white at DE
            FAR BTL2_BANK, bs_rgb
            ld a, $30
            FAR BTL2_BANK, bs_rgb
            ld a, $30
            FAR BTL2_BANK, bs_rgb
            ret
; the Color: the box's tiles (fx_dread) as outline tiles in VRAM bank 1 at the same numbers, a tile
; row at a time: the body (any pixel) colour 3, the pixels next to it (8 ways, inside the box's drawn
; cells) colour 1. rowbuf: the mask's 10 pixel rows (8r - 1 .. 8r + 8) x w bytes, then the tile.
FX_ML      = rowbuf
FX_MT      = rowbuf + 80
fx_eol:     xor a
.tr:        ld [fz + 13], a                 ; tile row r
            ld b, 0                         ; mask rows k = 0-9: pixel row 8r - 1 + k
.mk:        push bc
            ld a, [fz + 13]
            add a, a
            add a, a
            add a, a
            dec a
            add a, b
            ld [fz + 14], a                 ; the pixel row (wraps below 0: out)
            ld c, 0
.mc:        push bc
            call .mrow                      ; A = the mask byte of pixel row fz + 14, column C
            pop bc
            push af
            ld a, b                         ; FX_ML + 8 k + c
            add a, a
            add a, a
            add a, a
            add a, c
            ld e, a
            ld d, 0
            ld hl, FX_ML
            add hl, de
            pop af
            ld [hl], a
            inc c
            ld a, [fx_dw]
            cp c
            jr nz, .mc
            pop bc
            inc b
            ld a, b
            cp 10
            jr nz, .mk
            ld c, 0                         ; each cell of the row
.cc:        ld a, [fz + 13]
            ld [fz + 2], a
            push bc
            call fx_didx
            pop bc
            ld a, [hl]
            cp BS_MBLANK
            jp z, .cn
            ld [fz + 15], a
            ld b, 0                         ; its 8 rows
.yr:        push bc
            ld a, b                         ; HL = FX_ML + 8 (y + 1) + c: this row
            inc a
            add a, a
            add a, a
            add a, a
            add a, c
            ld e, a
            ld d, 0
            ld hl, FX_ML
            add hl, de
            push hl
            ld de, -8
            add hl, de
            call .dil
            ld [fz + 16], a
            pop hl
            push hl
            call .dil
            ld hl, fz + 16
            or [hl]
            ld [hl], a
            pop hl
            push hl
            ld de, 8
            add hl, de
            call .dil
            ld hl, fz + 16
            or [hl]
            ld d, a
            pop hl
            ld a, [hl]                      ; the body
            ld e, a
            cpl
            and d                           ; the outline: next to the body, not on it
            ld d, a
            pop bc
            push bc
            ld a, b
            add a, a
            ld l, a
            ld h, 0
            push de
            ld de, FX_MT
            add hl, de
            pop de
            ld a, d                         ; (the body colour 3: the gradient repaints
            or e                            ;   colour 2 of this palette line by line)
            ld [hl+], a
            ld [hl], e
            pop bc
            inc b
            ld a, b
            cp 8
            jr nz, .yr
            push bc
            ld a, [fz + 15]
            call fx_taddr
            ld d, h
            ld e, l
            ld a, 1
            ldh [rVBK], a
            ld hl, FX_MT
            ld bc, 16
            call vram_copy
            xor a
            ldh [rVBK], a
            pop bc
.cn:        inc c
            ld a, [fx_dw]
            cp c
            jp nz, .cc
            ld a, [fz + 13]
            inc a
            ld hl, fx_dh
            cp [hl]
            jp nz, .tr
            ret
; A = the 8 pixels of mask row HL (FX_ML + 8 k + c) and their neighbours left and right (C = c)
.dil:       push bc
            ld a, [hl]
            ld b, a
            srl a
            or b
            ld d, a
            ld a, b
            add a, a
            or d
            ld d, a
            ld a, c                         ; the byte to the left: its last pixel
            and a
            jr z, .dl
            dec hl
            ld a, [hl+]
            rrca
            and $80
            or d
            ld d, a
.dl:        ld a, c                         ; the byte to the right: its first pixel
            inc a
            ld b, a
            ld a, [fx_dw]
            cp b
            jr z, .dr
            inc hl
            ld a, [hl]
            rlca
            and 1
            or d
            ld d, a
.dr:        ld a, d
            pop bc
            ret
; A = the mask (any pixel) of pixel row fz + 14 of column C (0 outside the box or on a blank cell)
.mrow:      ld a, [fz + 14]
            ld b, a
            srl a
            srl a
            srl a
            ld hl, fx_dh
            cp [hl]
            jr nc, .m0
            ld [fz + 2], a
            call fx_didx
            ld a, [hl]
            cp BS_MBLANK
            jr z, .m0
            call fx_taddr
            ld a, b
            and 7
            add a, a
            add a, l
            ld l, a
            jr nc, .m1
            inc h
.m1:        call fx_vrd
            ld b, a
            inc hl
            call fx_vrd
            or b
            ret
.m0:        xor a
            ret

; the box's cells: A = 1 the silhouette, 0 the picture (fx_dread's tiles / attributes)
fx_eput:    ld [fz + 8], a
            xor a
.r:         ld [fz + 2], a
            ld c, 0
.c:         push bc
            call fx_didx
            ld a, [hl]
            cp BS_MBLANK
            jr z, .n
            ld b, a                         ; B = the tile, E = its attribute (the Color) / copy
            ld de, $48
            add hl, de
            ld e, [hl]
            ldh a, [is_cgb]
            and a
            jr nz, .cg
            ld a, [fz + 8]
            and a
            jr z, .dt
            ld b, e
.dt:        ld a, [fz + 2]
            call fx_dcell
            ld a, b
            call fx_vwr
            jr .n
.cg:        ld b, e
            ld a, [fz + 8]
            and a
            jr z, .ca
            ld a, e
            and $F0
            or $08 | 5                      ; (VRAM bank 1: the outline tile; palette 5)
            ld b, a
.ca:        ld a, [fz + 2]
            call fx_dcell
            ld a, 1
            ldh [rVBK], a
            ld a, b
            call fx_vwr
            xor a
            ldh [rVBK], a
.n:         pop bc
            inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ld a, [fz + 2]
            inc a
            ld hl, fx_dh
            cp [hl]
            jr nz, .r
            ret
; the plain Game Boy: each tile of the box a silhouette copy from the pool (white, shade index 3,
; where it has a pixel; black, index 2, elsewhere), the box's copies at fx_w + $48; C: the pool short
fx_esil:    ld a, [fx_dw]
            ld b, a
            ld a, [fx_dh]
            ld c, a
            xor a
.m:         add a, b
            dec c
            jr nz, .m
            ld [fz + 9], a                  ; the box's cells
            ld b, a
            ld a, $48
            call fx_wp
            ld a, BS_MBLANK
.i:         ld [hl+], a
            dec b
            jr nz, .i
            xor a
.k:         ld [fz + 10], a
            call fx_wp
            ld a, [hl]
            cp BS_MBLANK
            jp z, .nx
            ld [fz + 11], a                 ; the tile
            ld a, [fz + 10]
            add a, $48
            call fx_wp
            ld a, [hl]
            cp BS_MBLANK
            jp nz, .nx                      ; (it has its copy)
            ld a, [fx_dn]
            and a
            jr z, .short
            dec a
            ld [fx_dn], a
            add a, $90
            call fx_wp
            ld a, [hl]
            ld [fz + 12], a                 ; the copy
            cp $80
            call nc, fx_tsum0
            ld a, [fz + 10]                 ; every cell from here showing the tile: the copy
            ld c, a
.j:         ld a, c
            call fx_wp
            ld a, [fz + 11]
            cp [hl]
            jr nz, .jn
            ld a, c
            add a, $48
            call fx_wp
            ld a, [fz + 12]
            ld [hl], a
.jn:        inc c
            ld a, [fz + 9]
            cp c
            jr nz, .j
            ld a, [fz + 11]                 ; the silhouette
            call fx_taddr
            ld de, rowbuf
            ld b, 16
.rd:        call fx_vrd
            ld [de], a
            inc hl
            inc de
            dec b
            jr nz, .rd
            ld hl, rowbuf
            ld b, 8
.s:         ld a, [hl+]
            ld c, a
            ld a, [hl-]
            cpl
            or c
            ld [hl+], a
            ld a, $FF
            ld [hl+], a
            dec b
            jr nz, .s
            ld a, [fz + 12]
            call fx_taddr
            ld d, h
            ld e, l
            ld hl, rowbuf
            ld bc, 16
            call vram_copy
.nx:        ld a, [fz + 10]
            inc a
            ld hl, fz + 9
            cp [hl]
            jp nz, .k
            and a
            ret
.short:     scf
            ret
; A = a tile -> A = how many cells of the box (fx_dx .. fx_dh) show it
fx_inbox:   ld [fz + 5], a
            xor a
            ld [fz + 6], a
            ld [fz + 7], a
.r:         ld c, 0
.c:         ld a, [fz + 7]
            call fx_dcell
            call fx_vrd
            ld hl, fz + 5
            cp [hl]
            jr nz, .n
            ld hl, fz + 6
            inc [hl]
.n:         inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ld a, [fz + 7]
            inc a
            ld [fz + 7], a
            ld hl, fx_dh
            cp [hl]
            jr nz, .r
            ld a, [fz + 6]
            ret
; the box's cells showing tile fz + 3 moved to tile A
fx_moveto:  ld [fz + 5], a
            xor a
            ld [fz + 7], a
.r:         ld c, 0
.c:         ld a, [fz + 7]
            call fx_dcell
            call fx_vrd
            ld b, a
            ld a, [fz + 3]
            cp b
            jr nz, .n
            ld a, [fz + 5]
            call fx_vwr
.n:         inc c
            ld a, [fx_dw]
            cp c
            jr nz, .c
            ld a, [fz + 7]
            inc a
            ld [fz + 7], a
            ld hl, fx_dh
            cp [hl]
            jr nz, .r
            ret
