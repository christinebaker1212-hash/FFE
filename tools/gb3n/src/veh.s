; ---- vehicles on the world maps (FF3 bank 3E): the vehicle in GS + $0F (FF3's $46, saved at
; $600F): 0 on foot, 1 chocobo, 2 canoe, 3 ship, 4-6 airships, 7 the Invincible. Passability
; by vehicle (3E/C6CD), boarding / leaving (3E/C4FC: canoe on rivers, the ship from its place,
; dismounting onto walkable land; 3E/C2B7 A: airships, the ship taking off, landing by 3E/C851),
; speeds (3E/CD76), the vehicle's sprite (3E/D8D3) and the parked ones (3E/DAD4, DB09, DB2F).
; The parked vehicle: $6000 shown, $6001 / $6002 its tile, $6003 its world; flags $6020.
VEH_TILES  = $6000              ; SPR_BANK: 0B/8800 (96 tiles: sprite tiles $20-$7F)
VEH_FR     = $7F50              ;   3E/DCAA vehicle frames (GB attributes)
VEH_Y      = $7FA0              ;   3E/D8CA the sprite's y by vehicle
VEH_MASK   = $7FA8              ;   3E/C6CD impassable when (property 1 & mask) = mask
VEH_LAND   = $7FB0              ;   3E/C851 no landing where (property 1 & it)
VEH_SPD    = $7FB8              ;   3E/CD76 pixels a frame
VEH        = GS + $0F
INV_TILES  = $6600              ; SPR_BANK: 0B/9A80 the Invincible (sprite tiles $C0-$FF)
INV_LISTS  = $7000              ;   3C/83E0 its frames' pointers, the lists (dy, tile, attr, dx)

; the vehicles' tiles -> VRAM bank 1 tiles $20-$7F (world maps)
veh_gfx:    ldh a, [is_world]
            and a
            ret z
            ld hl, .base                    ; 3D/BDE0: (0B tile, VRAM tile, count) from W0B_BANK
            call .list
            ld a, [GS + $20]                ; the other airships (tiles $68-$7F): bit 6 0B/8E00,
            bit 6, a                        ;   bit 0 0B/8F80
            ld hl, .alt6
            call nz, .list
            ld a, [GS + $20]
            bit 0, a
            ld hl, .alt0
            call nz, .list
            ld a, [cur_world]               ; worlds 2-3: the floating continent's shadow, bubble /
            srl a                           ;   fish / cannonball / chain; 0-1: Bahamut, or Hein's
            ld hl, .surf                    ;   castle (bits 2-3)
            jr nz, .l
            ld a, [GS + $20]
            and $0C
            ld hl, .bah
            jr z, .l
            ld hl, .hein
.l:
.list:      ld a, [hl+]                     ; 0B tile (16 bits), VRAM tile, count; 0 count ends
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            and a
            ret z
            push hl
            push af
            ld l, c                         ; source $4000 + 16 tile
            ld h, b
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, h
            add a, $40
            ld h, a
            ld a, e                         ; destination $8000 + 16 tile
            swap a
            ld d, a
            and $F0
            ld e, a
            ld a, d
            and $0F
            or $80
            ld d, a
            pop af
            ld b, a
            ld a, W0B_BANK
            ld [vc_src], a
            ld a, 1
            call vcopyx
            pop hl
            jr .list
.base:      dw $080
            db $20, 96                      ; 0B/8800 canoe, chocobo, ship, Enterprise
            dw $070
            db $80, 16                      ; 0B/8700 explosions
            dw $1E8
            db $90, 8                       ; 0B/9E80 boulder
            dw $190
            db $98, 8                       ; 0B/9900 Leviathan's shadow
            dw $1A8
            db $C0, 64                      ; 0B/9A80 the Invincible
            dw 0
            db 0, 0
.alt6:      dw $0E0
            db $68, 24
            dw 0
            db 0, 0
.alt0:      dw $0F8
            db $68, 24
            dw 0
            db 0, 0
.surf:      dw $198
            db $A0, 16                      ; 0B/9980 the floating continent
            dw $1F0
            db $B0, 16                      ; 0B/9F00 bubble, fish, cannonball, chain
            dw 0
            db 0, 0
.bah:       dw $150
            db $A0, 32                      ; 0B/9500 Bahamut
            dw 0
            db 0, 0
.hein:      dw $170
            db $A0, 32                      ; 0B/9700 Hein's castle, whirlpool
            dw 0
            db 0, 0

; a byte of SPR_BANK at VEH_* + vehicle
veh_tab:    ld e, a
            ld a, [VEH]
            add a, e
            ld l, a
            ld h, high(VEH_MASK)
            ld a, SPR_BANK
            jp rd_byte

; 3E/C65D + C4FC: the world map step onto property 1 = A (HL its M_P1 cell): carry = stop;
; else Z = an ordinary step (the caller's trigger / battle checks), NZ = a vehicle step (none)
veh_step:   ld [veh_p1], a
            ld a, l
            ld [veh_tile], a
            ld a, low(VEH_MASK)
            call veh_tab
            ld b, a
            ld a, [veh_p1]
            and b
            cp b
            jr z, veh_block
            ld a, [VEH]
            and a
            ret z                           ; (on foot: the usual checks)
            cp 4
            jr nc, .air
            cp 1
            jr z, .ch
            cp 3                            ; (the ship: FF3's own blocks first, 3E/C4B8)
            call z, veh_sxb
            ret c
.vs:        or 1                            ; (canoe / ship / chocobo: a plain step)
            ret
.ch:        ld a, [veh_p1]                  ; (the chocobo: no entrances, no battles)
            bit 7, a
            scf
            ret nz
            jr .vs
.air:       ld a, [cur_world]               ; (airships: no triggers, no battles; 3E/C556)
            and a
            jr z, .w0
            cp 4
            jr z, .ok
            ld a, [ppx]                     ; (the flooded / surface world: (32, 224) goes back up
            cp $20                          ;   to the floating continent, 3E/C966)
            jr nz, .ok
            ld a, [ppy]
            cp $E0
            jr nz, .ok
            ld a, [GS + $0C]
            add a, 7
            ld [px], a
            ld a, [GS + $0D]
            add a, 7
            ld [py], a
            xor a
            jr veh_world
.w0:        ld a, [veh_tile]                ; (the floating continent's edge, tile $64: down to
            cp $64                          ;   world 2 / 3 at (32, 222), 3E/C566)
            jr nz, .ok
            ld a, [px]
            sub 7
            ld [GS + $0C], a
            ld a, [py]
            sub 7
            ld [GS + $0D], a
            ld a, $20
            ld [px], a
            ld a, $DE
            ld [py], a
            ld a, [GS + $21]
            and $20
            ld a, 2
            jr z, veh_world
            inc a
            jr veh_world
.ok:        or 1
            ret
; world A at (px, py): the world map loaded (the step dropped: carry)
veh_world:  ld [cur_world], a
            add a, 3
            ld [cur_grp], a
            call load_map
            scf
            ret

; the vehicle can't go there (3E/C51B, C52B, C541): board the canoe or the ship, or get off
veh_block:  ld a, [VEH]
            and a
            jr z, .foot
            cp 2
            jr z, veh_off
            cp 3
            jr z, .ship
            scf
            ret
.foot:      call veh_canoe
            ret nc
            jp veh_ship
.ship:      call veh_canoe
            ret nc
            ; (fall through)
; 3E/C5B5: get off onto walkable land (the ship left where it was)
veh_off:    ld a, [veh_p1]
            rra
            ret c
            ld a, [VEH]
            ld b, a
            xor a
            ld [VEH], a
            ld a, b
            cp 3
            call z, veh_park
            call snd_world
            or 1
            ret
; 3E/C59E: the ship parked at the party's tile
veh_park:   ld a, [px]
            ld [GS + $01], a
            ld a, [py]
            ld [GS + $02], a
            ld a, [cur_world]
            ld [GS + $03], a
            ret
; 3E/C5DE: board the canoe on a river (property 1 bit 1 clear), the canoe obtained ($602E bit 0)
veh_canoe:  ld a, [GS + $2E]
            rra
            ccf
            ret c
            ld a, [veh_p1]
            bit 1, a
            scf
            ret nz
            ld a, [VEH]
            cp 3
            call z, veh_park
            ld a, 2
            ld [VEH], a
            call snd_world
            or 1
            ret
; 3E/C4B8: the ship's passable step still stopped (carry) on the floating continent at (67, 32)
; while $6020 bit 2 is set, and on world 3 west of x = $A6 while it is chained ($6020 bit 5)
veh_sxb:    ld a, [cur_world]
            and a
            jr nz, .w3
            ld a, [GS + $20]
            and $04
            ret z
            ld a, [ppx]
            cp $43
            jr nz, .ok
            ld a, [ppy]
            cp $20
            jr nz, .ok
            scf
            ret
.w3:        cp 3
            jr nz, .ok
            ld a, [GS + $20]
            and $20
            ret z
            ld a, [ppx]
            cp $A6
            ret
.ok:        and a
            ret
; 3E/C61B: board the ship at the destination tile
veh_ship:   ld a, [GS + $20]                ; (3E/C61B: LDA $6020, LSR, BCS -> SEC: bit 0 set,
            rra                             ;   no boarding; then AND #$20 on the shifted byte:
            ret c                           ;   bit 6 set, none either. This was inverted here
            and $20                         ;   (bit 0 set returned "go on"), and $6020 bit 0 is set
            scf                             ;   from the start of a new game: every tile the party
            ret nz                          ;   may not walk on let it through on the world maps)
            ld a, [GS + $00]
            and a
            scf
            ret z
            ld a, [GS + $03]
            ld b, a
            ld a, [cur_world]
            cp b
            scf
            ret nz
            ld a, [GS + $01]
            ld b, a
            ld a, [ppx]
            cp b
            scf
            ret nz
            ld a, [GS + $02]
            ld b, a
            ld a, [ppy]
            cp b
            scf
            ret nz
            ld a, 3
            ld [VEH], a
            call snd_world
            or 1
            ret

; 3E/C2B7: A on the world map, standing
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
            jr veh_inv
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
veh_speed:  ldh a, [is_world]
            and a
            jr z, .foot
            ld a, [cur_world]
            cp 4
            jr nc, .foot
            ld a, [VEH]                     ; (a vehicle: its speed)
            and a
            jr z, .foot
            ld a, low(VEH_SPD)
            jp veh_tab
.foot:      ld a, [opt_dash]                ; on foot: B held dashes (Config's B Dash, FF1's;
            and a                           ;   the steps and their encounters as walking)
            ld a, 1
            ret nz
            ld a, [mpad]                    ; (the moving pad: the player's, or during an event or
            and 2                           ;   cutscene its own, which never holds B: no running
            ld a, 1                         ;   through scripted walks; it read the real pad)
            ret z
            inc a
            ret

; ---- sprites: the party's vehicle (instead of the walking sprite) and the parked ones
; (OAM 36-39). B, C = OAM x, y; A = tile offset; E = frame offset (DCAA); HL = OAM
veh_spr:    ld [veh_off8], a
            push hl
            ld a, e
            add a, low(VEH_FR)
            ld l, a
            ld h, high(VEH_FR)
            ld de, veh_buf
            push bc
            ld bc, 8
            ld a, SPR_BANK
            call rd_copy
            pop bc
            pop hl
            ld de, veh_buf
            call .s                         ; TL
            ld a, c
            add a, 8
            ld c, a
            call .s                         ; BL
            ld a, b
            add a, 8
            ld b, a
            ld a, c
            sub 8
            ld c, a
            call .s                         ; TR
            ld a, c
            add a, 8
            ld c, a
.s:         ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [de]
            inc de
            push hl
            ld hl, veh_off8
            add a, [hl]
            pop hl
            ld [hl+], a
            ld a, [de]
            inc de
            ld [hl+], a
            ret

; the party's sprite on a vehicle (make_oam's): Z if on foot (the caller draws the walker)
veh_oam:    ldh a, [is_world]
            and a
            ret z
            ld a, [VEH]
            and a
            ret z
            cp 7
            jr nz, .nv
            ld a, low(VEH_Y)                ; (3E/D622: the Invincible, frame facing x 2 + the
            call veh_tab                    ;   animation every 4 frames)
            add a, PY0 + 16 - $6F
            ld c, a
            ld b, PX0 + 8
            ld a, [facing]
            and $0F
            add a, a
            ld e, a
            ld a, [fcnt]
            and 4
            add a, a
            add a, a
            add a, a
            or e
            ld [inv_f], a
            ld a, $F0                       ; (the walker's OAM 0-3 off; drawn in veh_late)
            ld [oam_buf], a
            ld [oam_buf + 4], a
            ld [oam_buf + 8], a
            ld [oam_buf + 12], a
            or 1
            ret
.nv:
            ld a, low(VEH_Y)                ; y = PY0 + 16 + (3E/D8CA - $6F)
            call veh_tab
            add a, PY0 + 16 - $6F
            ld c, a
            ld b, PX0 + 8
            ld a, [VEH]                     ; animation: the step (airships: the frame count)
            cp 4
            ld a, [mcount]
            jr c, .a
            ld a, [fcnt]
            add a, a
.a:         and 8
            ld d, a
            ld a, [facing]
            ld l, a
            ld h, high(M_FACE)
            ld a, [hl]
            or d
            ld e, a
            ld a, [VEH]
            ld hl, veh_offs
            add a, l
            ld l, a
            jr nc, .o
            inc h
.o:         ld a, [hl]
            ld hl, oam_buf
            call veh_spr
            or 1
            ret
veh_offs:   db 0, $38, $20, $50, $68, $68, $68, $68

; the parked vehicle (3E/DAD4 ship, DB09, DB2F airships) -> OAM 36-39
; after the people's sprites (npc_frame hides the rest): the Invincible (OAM 8-31), the parked
; vehicle (36-39)
veh_late:   call inv_parked
            ldh a, [is_world]
            and a
            jr z, veh_parked
            ld a, [VEH]
            cp 7
            jr nz, veh_parked
            ld a, low(VEH_Y)
            call veh_tab
            add a, PY0 + 16 - $6F
            ld c, a
            ld b, PX0 + 8
            ld a, [inv_f]
            call inv_draw
veh_parked: ld hl, oam_buf + 4 * 36
            ld a, $F0
            ld [hl], a
            ld [oam_buf + 4 * 37], a
            ld [oam_buf + 4 * 38], a
            ld [oam_buf + 4 * 39], a
            ldh a, [is_world]
            and a
            ret z
            ld a, [GS + $20]
            ld c, a
            and 1
            jr nz, .nau
            ld a, c
            and $20
            jr nz, .air
            ld a, [VEH]                     ; the ship (not while on it or the Enterprise)
            cp 3
            ret z
            cp 4
            ret z
            call .world
            ret nz
            ld a, [GS + $00]
            and a
            ret z
            ld e, 0
            ld a, $50
            jr .draw
.nau:       ld a, [VEH]                     ; (3E/DB09)
            cp 5
            ret z
            ld a, [GS + $00]
            and a
            ret z
            jr .ap
.air:       ld a, c                         ; (3E/DB2F)
            and $40
            ret z
            ld a, [VEH]
            cp 6
            ret z
            call .world
            ret nz
.ap:        ld e, $10
            ld a, $68
.draw:      ld [veh_off8], a
            push de
            ld a, [GS + $01]                ; on screen: (tile x 16 - SCX), (tile y 16 - SCY)
            swap a
            and $F0
            ld b, a
            ldh a, [scx]
            ld c, a
            ld a, b
            sub c
            cp 160 + 8
            jr nc, .off
            add a, 8
            ld b, a
            ld a, [GS + $02]
            swap a
            and $F0
            ld d, a
            ldh a, [scy]
            ld c, a
            ld a, d
            sub c
            cp 144 + 8
            jr nc, .off
            add a, 16 - 3
            ld c, a
            pop de
            ld a, [veh_off8]
            ld hl, oam_buf + 4 * 36
            jp veh_spr
.off:       pop de
            ret
.world:     ld a, [GS + $03]
            ld b, a
            ld a, [cur_world]
            cp b
            ret

; 3D/B66F the Invincible's jump: three tiles on if the tile there lets it land (properties
; 1 & $30 clear), three steps the move makes regardless of the tiles between
veh_jump:   ld a, [facing]
            ld de, $0003                    ; (D = dy, E = dx)
            bit 0, a
            jr nz, .t
            ld e, $FD
            bit 1, a
            jr nz, .t
            ld de, $0300
            bit 2, a
            jr nz, .t
            ld d, $FD
.t:         ld a, [px]
            add a, e
            ld e, a
            ld a, [py]
            add a, d
            ld d, a
            call map_at
            ld l, a
            ld h, high(M_P1)
            ld a, [hl]
            and $30
            ret nz
            ld a, 3
            ld [veh_jn], a
            ret

; 3E/D666 the parked Invincible (not while aboard): at ($6005, $6006 - 1) on world $6007, frame
; (frames & $10) x 2
inv_parked: ldh a, [is_world]                 ; (world maps: OAM 8-31 cleared first; 4-7
            and a                           ;   are the guest's)
            ret z
            ld hl, oam_buf + 4 * 8
            ld b, 24
.c:         ld [hl], $F0
            inc hl
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .c
            ldh a, [is_world]
            and a
            ret z
            ld a, [VEH]
            cp 7
            ret z
            ld a, [GS + $04]
            and a
            ret z
            ld a, [GS + $07]
            ld b, a
            ld a, [cur_world]
            cp b
            ret nz
            ld a, [GS + $05]
            swap a
            and $F0
            ld b, a
            ldh a, [scx]
            ld c, a
            ld a, b
            sub c
            cp 160 + 8
            ret nc
            add a, 8
            ld b, a
            ld a, [GS + $06]
            dec a
            swap a
            and $F0
            ld d, a
            ldh a, [scy]
            ld c, a
            ld a, d
            sub c
            cp 144 + 16
            ret nc
            add a, 16 - 3
            ld c, a
            ld a, [fcnt]
            and $10
            add a, a
            ; (fall through)
; 3C/8857 draw the Invincible: frame index A (3C/83E0 + A), from OAM (B, C): each sprite's dy,
; tile, attributes, dx (signed, adding up) to $FF; then its shadow (3C/8608, every other frame)
; 24 below. OAM 8-31
inv_draw:   ld [veh_off8], a
            ld a, b
            ld [inv_x], a
            ld a, c
            ld [inv_y], a
            ld a, [veh_off8]
            ld e, a
            ld d, 0
            ld hl, INV_LISTS
            add hl, de
            ld a, SPR_BANK
            call rd_byte
            ld e, a
            ld a, SPR_BANK
            call rd_byte
            ld d, a
            ld hl, INV_LISTS - $83E0
            add hl, de
            ld de, oam_buf + 4 * 8
            call .list
            ld a, [fcnt]
            rra
            ret nc
            ld a, [inv_x]
            ld b, a
            ld a, [inv_y]
            add a, $18
            ld c, a
            ld hl, INV_LISTS + $8608 - $83E0
            jr .s
.list:      ld a, [inv_x]                   ; (B, C the running position)
            ld b, a
            ld a, [inv_y]
            ld c, a
.s:         ld a, SPR_BANK
            call rd_byte
            cp $FF
            ret z
            add a, c
            ld c, a
            ld a, SPR_BANK
            call rd_byte
            ld [inv_t], a
            ld a, SPR_BANK
            call rd_byte
            ld [inv_a], a
            ld a, SPR_BANK
            call rd_byte
            add a, b
            ld b, a
            ld a, e                         ; (OAM 8-31 only)
            cp low(oam_buf + 4 * 32)
            ret z
            ld a, c
            ld [de], a
            inc e
            ld a, b
            ld [de], a
            inc e
            ld a, [inv_t]
            ld [de], a
            inc e
            ld a, [inv_a]                   ; (NES flips / palette -> the GB's, VRAM bank 1)
            push bc
            ld c, a
            and 3
            or 8
            ld b, a
            ld a, c
            and $40
            rrca
            or b
            ld b, a
            ld a, c
            and $80
            rrca
            or b
            ld b, a
            ld a, c
            and $20
            rlca
            rlca
            or b
            pop bc
            ld [de], a
            inc e
            jr .s

; 3E/C282 B on the world map: aboard the Invincible, its inside (3E/C292)
veh_b:      ld a, [VEH]
            cp 7
            ret nz
veh_inv:    xor a                           ; (the world map's entrance 0)
            ld [act_id], a
            ld a, $90
            ld [act], a
            ret

section wram, $C3F1
tst_choc:   ds 1

section wram, $C310
veh_p1:     ds 1
veh_tile:   ds 1
veh_jn:     ds 1
inv_x:      ds 1
inv_y:      ds 1
inv_t:      ds 1
inv_a:      ds 1
inv_f:      ds 1
veh_off8:   ds 1
veh_buf:    ds 8
