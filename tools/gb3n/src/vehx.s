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
            jp veh_inv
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
            call map_at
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

