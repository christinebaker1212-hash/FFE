; ---- the vehicles' A button on the world maps (moved from veh.s to bank CODE10: bank 0 room; main.s
; calls it by far_call) - 3E/C2B7 A, 3E/C35C boarding, 3E/C7A5 landing
veh_a:      ld a, [VEH]
            and a
            jr z, .foot
            cp 1
            jr z, .choco
            cp 3
            jr z, .ship
            cp 4
            ret c
            cp 7
            jp z, veh_jump
            jp veh_land
.choco:     ld a, $80                       ; (3E/C2E7: the chocobo runs off from (112, 111))
            ld [ch_b0], a
            ld a, $70
            ld [ch_b1], a
            ld a, $6F
            ld [ch_b2], a
            xor a
            ld [VEH], a
            jp snd_world
.ship:      ld a, [GS + $20]                ; (the ship takes off as the Enterprise)
            and $30
            cp $10
            ret nz
            ld a, 4
            jr veh_board
.foot:      ld a, [GS + $20]
            and 1
            jr z, .f2
            ld a, [GS + $00]
            and a
            ret z
            call .here
            ret nz
            call veh_sink
            ld a, 5
            jr veh_board
.f2:        ld a, [GS + $20]
            bit 6, a
            jr z, .inv
            ld a, [GS + $03]
            ld b, a
            ld a, [cur_world]
            cp b
            ret nz
            call .here
            jr nz, .inv
            call veh_sink
            ld a, 6
            jr veh_board
.inv:       ld a, [GS + $04]                ; 3E/C942: the Invincible here: its inside
            and a
            ret z
            ld a, [GS + $07]
            ld b, a
            ld a, [cur_world]
            cp b
            ret nz
            ld a, [GS + $05]
            ld b, a
            ld a, [px]
            cp b
            ret nz
            ld a, [GS + $06]
            ld b, a
            ld a, [py]
            cp b
            ret nz
            jp veh_5f
.here:      ld a, [GS + $01]                ; Z if the parked vehicle is at the party's tile
            ld b, a
            ld a, [px]
            cp b
            ret nz
            ld a, [GS + $02]
            ld b, a
            ld a, [py]
            cp b
            ret
; 3E/C292 into the Invincible: the tile below - properties 1 & $81 (an entrance, or no ground to
; stand on) - sets switch $5F, else clears it; the inside's deck exit (map 180's trigger $3D) lets the
; party off only with $5F clear (3E/C2A3)
veh_5f:     ld a, [px]
            ld e, a
            ld a, [py]
            ld d, a
            call map_atb
            ld l, a
            ld h, high(M_P1)
            ld a, [hl]
            and $81
            ld hl, GS + $2B
            res 7, [hl]
            jp z, veh_inv
            set 7, [hl]
            jp veh_inv
; 3B/A199 event $CE: off the vehicle, the Invincible parked at the world position ($27 / $28: on a map
; that is the map stack's first entry, the world tile the party went in from)
veh_ceoff:  xor a
            ld [GS + $0F], a
            ld a, [cur_world]
            ld [GS + $07], a
            ld a, [px]
            ld b, a
            ld a, [py]
            ld c, a
            ldh a, [is_world]
            and a
            jr nz, .w
            ld a, [stk_n]
            and a
            jr z, .w
            ld a, [stack + 2]
            ld b, a
            ld a, [stack + 3]
            ld c, a
.w:         ld a, b
            ld [GS + $05], a
            ld a, c
            ld [GS + $06], a
            ld a, 1
            ld [GS + $04], a
            ret
; the party sinks into the airship standing at its tile (FF1's [61]): 16 frames, the airship in front
; (its sprites swapped into OAM 0-3), the party's lower half hidden for 8, then all of it for 8
veh_sink:   ld c, 16
.f:         push bc
            call make_oam
            call veh_late
            ld hl, oam_buf
            ld de, oam_buf + 4 * 36
            ld b, 16
.s:         ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .s
            pop bc
            push bc
            xor a
            ld [oam_buf + 4 * 37], a
            ld [oam_buf + 4 * 39], a
            ld a, c
            cp 9
            jr nc, .w
            xor a
            ld [oam_buf + 4 * 36], a
            ld [oam_buf + 4 * 38], a
.w:         call wait_vbl
            pop bc
            dec c
            jr nz, .f
            ret
; 3E/C35C: board vehicle A
veh_board:  ld [VEH], a
            ld b, $AD
            cp 4
            jr nz, .s
            ld b, $AA
.s:         ld a, b
            ld [S49], a
            jp snd_world
; 3E/C7A5: land the airship where property 1 allows (the Enterprise lands as the ship)
veh_land:   ld a, [px]
            ld e, a
            ld a, [py]
            ld d, a
            call map_atb                    ; (veh.s: map_at maps the world's ROM bank, this one back)
            ld [veh_tile], a
            ld l, a
            ld h, high(M_P1)
            ld a, [hl]
            ld [veh_p1], a
            ld a, [cur_world]
            cp 4
            jr c, .l
            ld a, [veh_p1]                  ; (3E/C786 underwater: surface where bit 1 is clear)
            and 2
            ret nz
            ld a, $AD
            ld [S49], a
            ld a, 3
            jp veh_world
.l:         ld a, low(VEH_LAND)
            call veh_tab
            ld b, a
            ld a, [veh_p1]
            and b
            jr z, .land
            ld a, [cur_world]               ; (no landing; the surface world's deep sea, tile $1E:
            cp 3                            ;   the Nautilus dives, $6020 bit 7)
            ret nz
            ld a, [veh_tile]
            cp $1E
            ret nz
            ld a, [GS + $20]
            bit 7, a
            ret z
            ld a, $A9
            ld [S49], a
            ld a, 4
            jp veh_world
.land:
            ld a, [px]
            ld [GS + $01], a
            ld a, [py]
            ld [GS + $02], a
            ld a, [VEH]
            cp 5
            jr z, .c
            ld a, [cur_world]
            ld [GS + $03], a
.c:         ld a, [VEH]
            cp 4
            ld b, 3
            ld c, $D3
            jr z, .n
            ld b, 0
            ld c, $A4
.n:         ld a, c
            ld [S49], a
            ld a, b
            ld [VEH], a
            jp snd_world

; 3E/CD7E the step speed (pixels a frame): underwater 1; speed 8 starts a step at 4

; ---- (enc.s) the world maps' random battles, moved here from bank 0 (main.s far_calls it)
; world map (3D/BC68): rate by world / vehicle (FF3 $78 / $42)
enc_world:  ld a, [ev_on]
            and a
            ret nz
            ld a, [GS + $0F]                ; (the vehicle: on foot until the vehicles are in)
            ld [enc_v], a
            ld a, [cur_world]
            and a
            jr nz, .w2
            ld e, 7                         ; floating continent: on foot $9D47, canoe $9D48,
            ld a, [enc_v]                   ;   ship $9D49, else none
            and a
            jr z, .rate
            inc e
            cp 2
            jr z, .rate
            inc e
            cp 3
            jr z, .rate
            ret
.w2:        cp 2
            jr nz, .w3
            ld e, $0A                       ; flooded world: on foot only
            ld a, [enc_v]
            and a
            ret nz
            jr .rate
.w3:        cp 3
            jr nz, .uw
            ld e, $0B                       ; surface world: on foot, canoe, ship, chocobo
            ld a, [enc_v]
            and a
            jr z, .rate
            inc e
            cp 2
            jr z, .rate
            inc e
            cp 3
            jr z, .rate
            ld b, a
            ld a, [GS + $2F]
            rrca
            ret nc
            ld e, $0E
            ld a, b
            cp 4
            jr nc, .rate
            ret
.uw:        ld e, $0F                       ; underwater
.rate:      ld l, e
            ld h, high(ENC_ONE)
            call enc_rd
            ld [enc_r], a
            call rnd_get
            ld b, a
            ld a, [enc_r]
            ld c, a
            ld a, b
            cp c
            ret nc
            ld a, [SC_NOENC]                ; (the Sound Test code's No Encounters - kn.s)
            and a
            ret nz
            ld a, [cur_world]               ; the group (3D/BCD1)
            and a
            jr nz, .g2
            ld a, [enc_v]
            and a
            jr z, .gp0
            ld l, 0                         ; canoe $9D40, ship $9D41
            cp 2
            jr z, .g1
            inc l
.g1:        ld h, high(ENC_ONE)
            call enc_rd
            jp enc_pick
.gp0:       ld a, [px]                      ; world 0: ((x and $7F) >> 5) | ((y and $60) >> 3)
            and $7F
            swap a
            rrca
            and 3
            ld b, a
            ld a, [py]
            and $60
            rrca
            rrca
            rrca
            or b
            ld l, a
            ld h, high(ENC_W0)
            ld a, l
            add a, low(ENC_W0)
            ld l, a
            call enc_rd
            jp enc_pick
.g2:        cp 2
            jr nz, .g3
            ld l, 2                         ; flooded: $9D42
            jr .g1
.g3:        cp 3
            jr nz, .g4
            ld a, [enc_v]
            ld l, 3                         ; canoe $9D43
            cp 2
            jr z, .g1
            inc l                           ; ship $9D44
            cp 3
            jr z, .g1
            inc l                           ; airship $9D45
            cp 4
            jr nc, .g1
            ld a, [px]                      ; world 3: (x >> 5) | ((y and $E0) >> 2)
            swap a
            rrca
            and 7
            ld b, a
            ld a, [py]
            and $E0
            rrca
            rrca
            or b
            add a, low(ENC_W3)
            ld l, a
            ld h, high(ENC_W3)
            call enc_rd
            jp enc_pick
.g4:        ld l, 6                         ; underwater $9D46
            jr .g1


; 3E/C65D (C6D5 -> C6DF, C911) then C603, for the world map step that passed the passability
; check (veh.s veh_step; veh_p1 / veh_tile the tile): a tile whose property 2 has bit 7 set runs
; trigger event (property 2 & $7F) with any vehicle, not during an event (fix:E6C6: 2C/8880);
; then the boulder at (81, 54) on the floating continent (3E/C603, from C513 on foot / by chocobo
; and C590 by airship, not the canoe or the ship) refuses the step while $6020 bit 0 is set: carry
vstep:      ld a, [veh_p1]
            rla
            jr nc, .bld
            ld a, [veh_tile]
            ld l, a
            ld h, high(M_P2)
            ld a, [hl]
            bit 7, a
            jr z, .bld
            ld b, a
            ld a, [ev_on]
            and a
            jr nz, .bld
            ld a, b
            and $7F
            call trig_id                    ; (event.s: its bank back on return)
.bld:       ld a, [VEH]
            sub 2
            cp 2
            jr c, .no                       ; (the canoe, the ship)
            ld a, [cur_world]
            and a
            jr nz, .no
            ld a, [GS + $20]
            rrca
            jr nc, .no
            ld a, [ppx]
            cp $51
            jr nz, .no
            ld a, [ppy]
            cp $36
            jr nz, .no
            scf
            ret
.no:        and a
            ret

; 3C/9274 (its end, from event.s ev_vsw): the vehicle's event flag set (VEH: FF3's $42 / $46):
; the chocobo $6021 bit 7 (switch $0F), the Enterprise $602F bit 3 ($7B), Cid's airship bit 2
; ($7A), the Nautilus bit 4 ($7C), the Invincible bit 5 ($7D)
vsw_veh:    ld a, [VEH]
            cp 1
            jr z, .cho
            sub 4
            ret c
            cp 4
            ret nc
            ld hl, .t
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [GS + $2F]
            or [hl]
            ld [GS + $2F], a
            ret
.cho:       ld hl, GS + $21
            set 7, [hl]
            ret
.t:         db $08, $04, $10, $20

; event commands moved out of bank 0 (event.s ev_chain / ev_surf / ev_hp1: rst $30 stubs)
; $D9 the ship chained up at (169, 184) on world 3
ev_chainx:  ld a, $A9
            ld [GS + $01], a
            ld a, $B8
            ld [GS + $02], a
            ld a, 1
            ld [GS + $00], a
            ld a, 3
            ld [GS + $03], a
            ld a, [GS + $20]
            or $20
            ld [GS + $20], a
            ret
; $DE the surface world emerges (the world 3 from now on)
ev_surfx:   ld a, [GS + $11]
            or $80
            ld [GS + $11], a
            ld a, 3
            ld [cur_world], a
            ret
; $DF HP 1 for those at 0
ev_hp1x:    ld hl, GS + $10C
            ld b, 4
.l:         ld a, [hl+]
            or [hl]
            dec hl
            jr nz, .n
            ld [hl], 1
.n:         ld a, l
            add a, $40
            ld l, a
            jr nc, .c
            inc h
.c:         dec b
            jr nz, .l
            ret
