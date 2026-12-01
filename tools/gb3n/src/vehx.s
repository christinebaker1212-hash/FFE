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
