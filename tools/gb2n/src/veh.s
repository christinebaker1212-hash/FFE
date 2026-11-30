; FF2 native engine: vehicles on the world map (bank VEH_BANK). Our own code, FF2's rules (0F/C29E
; moves by vehicle, 0F/C640 on foot, 0F/C654 canoe / snowcraft, 0F/C68B the ship, 0F/C6C7 the
; ferry, 0F/C608 leaving the ship, 0F/C21F the chocobo and the airship by A, 0F/C785 landing,
; 0F/C70E the Dreadnought and the chocobo at entrances, 0F/D45D speeds, 0F/E009 drawing). The save
; page holds the state as FF2 keeps it: $6000-$6003 the ship (state, place, graphics), $6004-$6006
; the airship, $6008-$600A the chocobo, $600C-$600E the ferry, $6014-$6016 the Dreadnought,
; $6019 the canoe / snowcraft graphics, $601A the key items. Graphics: FF2's world sprites
; (02/9000-9AFF, 00/9580 the ferry) at build time; sprite tiles: ship / ferry $10, airship $30, canoe
; or snowcraft $48, chocobo $60, the airship's shadow $78.

VG_SHIP    = $10
VG_AIR     = $30
VG_CANOE   = $48
VG_CHOCO   = $60
VG_SHADOW  = $78

section bank VEH_BANK, $4000
; ---- the world map's vehicle graphics into sprite tiles
veh_gfx:    ld a, $4F                       ; (the airship flying)
            ld [f_air], a
            ld a, [save_page + 3]           ; the ship (or the ferry's)
            cp $C0
            jr nz, .s
            ld hl, BV_FERRY
            ld c, 32
            jr .s2
.s:         ld hl, BV_VEH                   ; (NES tile $10 on)
            ld c, 24
.s2:        ld de, $8000 + 16 * VG_SHIP
            call .cp
            ld hl, BV_VEH + 16 * ($28 - $10)
            ld a, [save_page + 4]           ; (the Dreadnought shown, the airship gone: its tiles
            and a                           ;   $88-$9F there instead)
            jr nz, .ai
            ld a, [save_page + $14]
            and a
            jr z, .ai
            ld hl, BV_VEH + 16 * ($88 - $10)
.ai:        ld de, $8000 + 16 * VG_AIR
            ld c, 24
            call .cp
            ld a, [save_page + $19]         ; canoe ($40) or snowcraft ($58)
            cp $58
            ld hl, BV_VEH + 16 * ($40 - $10)
            jr nz, .c
            ld hl, BV_VEH + 16 * ($58 - $10)
.c:         ld de, $8000 + 16 * VG_CANOE
            ld c, 24
            call .cp
            ld hl, BV_VEH + 16 * ($70 - $10)
            ld de, $8000 + 16 * VG_CHOCO
            ld c, 24
            call .cp
            ld hl, BV_VEH + 16 * ($B4 - $10)
            ld de, $8000 + 16 * VG_SHADOW
            ld c, 4
.cp:        push bc                         ; C tiles, 4 at a time through the buffer
            push de
            push hl
            ld de, f_strip
            ld bc, 64
            ld a, BT_BANK
            call far_copy
            pop hl
            pop de
            push hl
            ld hl, f_strip
            ld bc, 64
            call vram_copy
            pop hl
            ld bc, 64
            add hl, bc
            pop bc
            ld a, c
            sub 4
            ld c, a
            jr z, .x
            jr nc, .cp
.x:         ret

; ---- the move ahead is blocked for the vehicle (0F/C29E-C2E2): another way to go on: NC (the
; vehicle changed), else carry
veh_block:  ld a, [f_veh]
            cp 4
            jr z, .ship
            cp 2
            jr z, .canoe
            cp 8
            jr z, .no
            ld a, [save_page + 8]           ; on foot (a chocobo: no)
            cp 2
            jr z, .no
            call veh_canoe
            ret nc
            call veh_ship
            ret nc
            jp veh_ferry
.ship:      call veh_canoe
            ret nc
            jp veh_foot
.canoe:     call veh_foot
            ret nc
            jp veh_ship
.no:        scf
            ret

; 0F/C640: passable on foot: the vehicle off (the ship left where it was)
veh_foot:   ld a, [f_p44]
            and 1
            jr nz, veh_no
            ld a, [f_veh]
            ld b, a
            ld a, 1
            ld [f_veh], a
            ld a, b
            cp 4
            jr z, veh_leave
            and a
            ret
veh_no:     scf
            ret
; 0F/C608: the ship (or the ferry) left at the party's cell
veh_leave:  ld a, [save_page + 3]
            cp $10
            ld a, [f_x]
            jr nz, .f
            add a, 7
            ld [save_page + 1], a
            ld a, [f_y]
            add a, 7
            ld [save_page + 2], a
            jr .x
.f:         add a, 7                        ; the ferry: its place, its side
            ld [save_page + $0D], a
            ld a, [f_y]
            add a, 7
            ld [save_page + $0E], a
            ld a, [save_page + $0C]
            xor 3
            ld [save_page + $0C], a
.x:         and a
            ret
; 0F/C654: a river (canoe) or snow (snowcraft, tile $26) tile, with the key item
veh_canoe:  ld a, [f_p44]
            and 2
            jr nz, veh_no
            ld a, [f_tm]                    ; (the tile ahead)
            cp $26
            jr nz, .r
            ld a, [save_page + $1A]
            and $20
            jr z, veh_no
            ld a, $58
            jr .k
.r:         ld a, [save_page + $1A]
            and 4
            jr z, veh_no
            ld a, $40
.k:         ld [save_page + $19], a
            ld a, [f_veh]
            ld b, a
            ld a, 2
            ld [f_veh], a
            ld a, b
            cp 4
            jr z, veh_leave
            and a
            ret
; 0F/C68B: the ship ahead: boarded (the first time: event 0)
veh_ship:   ld a, [save_page + 0]
            and a
            jr z, veh_no
            call veh_ahead
            ld a, [save_page + 1]
            cp b
            jr nz, veh_no
            ld a, [save_page + 2]
            cp c
            jr nz, veh_no
            ld a, $10
            ld [save_page + 3], a
            xor a
            ld [save_page + $0F], a
            ld a, [save_page + 0]
            cp 2
            jr nc, .b
            ld a, 2
            ld [save_page + 0], a
            xor a
            call ev_init
.b:         ld a, 4
            ld [f_veh], a
            and a
            ret
; 0F/C6C7: the ferry ahead (paid): boarded, its trip (event 1 / 2)
veh_ferry:  ld a, [save_page + $0C]
            cp 2
            jr c, veh_no
            call veh_ahead
            ld a, [save_page + $0D]
            cp b
            jr nz, veh_no
            ld a, [save_page + $0E]
            cp c
            jr nz, veh_no
            ld a, $C0
            ld [save_page + 3], a
            xor a
            ld [save_page + $0F], a
            ld a, [save_page + $0C]
            and 1
            inc a
            call ev_init
            ld a, 4
            ld [f_veh], a
            and a
            ret
; the cell ahead -> B, C
veh_ahead:  ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            ld c, a
            ret

; ---- A on the world map (0F/C27D): on foot: off / on the chocobo, the airship boarded; in the
; airship: landing
veh_a:      ld a, [f_veh]
            cp 8
            jp z, veh_land
            cp 1
            ret nz
            ld a, [save_page + 8]           ; off the chocobo (0F/C1F6)
            cp 2
            jr nz, .air
            ld a, $80
            ld [save_page + 8], a
            ld a, $70
            ld [save_page + 9], a
            ld a, $6F
            ld [save_page + $0A], a
            ld a, $44                       ; song 4
            ld [MZ + $E0], a
            ret
.air:       ld a, [save_page + 4]           ; at the airship: aboard
            cp 2
            jr c, .ch
            call veh_here
            ld a, [save_page + 5]
            cp b
            jr nz, .ch
            ld a, [save_page + 6]
            cp c
            jr nz, .ch
            ld a, 8
            ld [f_veh], a
            call veh_up
            ld a, [save_page + 4]           ; (the taxi waiting for the party: event type 4, the
            and 2                           ;   flight to its destination: evx.s)
            ret z
            ld a, 4
            ld [f_ev], a
            ret
.ch:        ld a, [save_page + 8]           ; at the chocobo: riding (song 3)
            cp 1
            ret nz
            call veh_here
            ld a, [save_page + 9]
            cp b
            ret nz
            ld a, [save_page + $0A]
            cp c
            ret nz
            ld a, 2
            ld [save_page + 8], a
            ld a, $43
            ld [MZ + $E0], a
            ret
; the party's cell -> B, C
veh_here:   ld a, [f_x]
            add a, 7
            ld b, a
            ld a, [f_y]
            add a, 7
            ld c, a
            ret
; 0F/C785: landing: not on tiles with bit 3; FF2's special landing place ($40, type 2, $601B bit
; 6: the airship back at $6236 and an entrance); else parked here, on foot
veh_land:   ld a, [save_page + 4]           ; the taxi at its destination (0F/C793): the party on
            and 2                           ;   foot, the airship flies back to Poft (03/A6D8,
            jr z, .l                        ;   A6F3: there, parked)
            xor a
            ld [f_ev], a
            call veh_down
            ld a, 1
            ld [f_veh], a
            ld [save_page + 4], a
            ld a, [save_page + $23C]
            ld [save_page + 5], a
            ld a, [save_page + $23D]
            ld [save_page + 6], a
            ret
.l:         call veh_here               ; the props of the party's cell
            ld a, [f_tx]
            push af
            ld a, [f_ty]
            push af
            ld a, b
            ld [f_tx], a
            ld a, c
            ld [f_ty], a
            call fld_props
            pop af
            ld [f_ty], a
            pop af
            ld [f_tx], a
            call veh_here
            ld a, [f_p44]
            ld d, a
            ld a, [f_p45]
            ld e, a
            xor a
            ld [f_p44], a
            ld [f_p45], a
            ld a, d
            and $40
            jr z, .n
            ld a, e
            cp 2
            jr nz, .n
            ld a, [save_page + $1B]
            and $40
            jr z, .n
            call veh_down
            ld a, [save_page + $236]
            ld [save_page + 5], a
            ld a, [save_page + $237]
            ld [save_page + 6], a
            ld a, 1
            ld [f_veh], a
            ld a, $80
            ld [f_p44], a
            ld a, [save_page + $2BE]
            ld [f_p45], a
            ret
.n:         ld a, d
            and 8
            jr z, .ok
            jp snd_err                      ; (not here)
.ok:        ld a, [save_page + 8]           ; (not on the chocobo)
            cp 1
            jr nz, .p
            ld a, [save_page + 9]
            cp b
            jr nz, .p
            ld a, [save_page + $0A]
            cp c
            jp z, snd_err
.p:         call veh_down
            call veh_here
            ld a, b
            ld [save_page + 5], a
            ld a, c
            ld [save_page + 6], a
            ld a, 1
            ld [f_veh], a
            ret
; the airship rising / coming down (0F/DF82, DF9C): its height step by step
veh_up:     ld a, $6F
.l:         ld [f_air], a
            call fld_sprites
            call wait_frame
            call wait_frame
            ld a, [f_air]
            dec a
            cp $4E
            jr nz, .l
            ret
veh_down:   ld a, $4F
.l:         ld [f_air], a
            call fld_sprites
            call wait_frame
            call wait_frame
            ld a, [f_air]
            inc a
            cp $70
            jr nz, .l
            ld a, $4F
            ld [f_air], a
            ret

; ---- 0F/D45D: the step's speed by vehicle (ship, chocobo 2; airship 4)
veh_speed:  ld a, [f_veh]
            cp 8
            ld b, 4
            jr z, .x
            cp 4
            ld b, 2
            jr z, .x
            ld b, 1
            cp 2
            jr z, .x
            ld a, [save_page + 8]
            cp 2
            jr nz, .x
            ld b, 2
.x:         ld a, b
            and a                           ; (NC: the field reads carry as a map to load again)
            ret

; ---- 0F/E009: the party's sprite by vehicle and the vehicles parked (HL = the next OAM entry,
; kept: returned past what was drawn)
veh_draw:   xor a                           ; (vehicles: never behind the map, 0F/E05B-E06D)
            ld [f_pri], a
            ld a, [f_veh]
            cp 1
            jr nz, .veh
            ld a, [save_page + 8]           ; on foot: the chocobo ridden, else the party's frame
            cp 2
            jr z, .ch
            and a                           ; (NC: the field draws the party)
            ret
.ch:        ld a, VG_CHOCO
            ld c, $6C
            jr .one
.veh:       cp 2
            jr nz, .s
            ld a, VG_CANOE
            ld c, $6F
            jr .one
.s:         cp 4
            jr nz, .a
            ld a, VG_SHIP
            ld c, $6F
            jr .one
.a:         call .frame8                    ; the airship: its height, the frames by time
            ld a, [f_air]
            ld c, a
            ld b, $70
            ld a, VG_AIR
            call spr4
            ld a, [frames]                  ; (its shadow every other frame)
            rrca
            jr nc, .p
            ld de, veh_shf
            ld bc, $706F
            ld a, VG_SHADOW
            call spr4
            jr .p
.one:       ld [f_tb], a                    ; (spr4's tile base set below)
            push af
            push bc
            call .frame
            pop bc
            pop af
            ld b, $70
            call spr4
.p:         call veh_parked
            scf
            ret
.frame:     ld a, [f_sx]                    ; DE = 0F/E36F + facing (0F/E31F) + (sub & 8)
            and a
            jr nz, .f1
            ld a, [f_sy]
.f1:        and 8
            jr .fd
.frame8:    ld a, [frames]
            add a, a
            and 8
.fd:        ld b, a
            ld a, [f_face]
            ld e, a
            ld d, 0
            push hl
            ld hl, veh_face
            add hl, de
            ld a, [hl]
            or b
            ld e, a
            ld hl, veh_frm
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ret
; the ship, the airship and the chocobo where they are parked
veh_parked: xor a                           ; (never behind the map)
            ld [f_pri], a
            call veh_dread
            ld a, [save_page + 4]           ; (flying off to Poft, 03/A6D8: parked there)
            bit 7, a
            jr z, .nf
            ld a, 1
            ld [save_page + 4], a
            ld a, [save_page + $23C]
            ld [save_page + 5], a
            ld a, [save_page + $23D]
            ld [save_page + 6], a
.nf:        ld a, [f_veh]                   ; the ship (not when aboard)
            cp 4
            jr z, .air
            ld a, [save_page + 0]
            and a
            jr z, .air
            ld a, [save_page + 3]
            cp $10
            jr nz, .air
            ld a, [save_page + 1]
            ld d, a
            ld a, [save_page + 2]
            ld e, a
            ld a, VG_SHIP
            ld c, $6F
            call veh_at
.air:       ld a, [f_veh]                   ; the airship (not when aboard)
            cp 8
            jr z, .ch
            ld a, [save_page + 4]           ; (0F/E1E0: any state but 0 and $80 up)
            and a
            jr z, .ch
            bit 7, a
            jr nz, .ch
            ld a, [save_page + 5]
            ld d, a
            ld a, [save_page + 6]
            ld e, a
            ld a, VG_AIR
            ld c, $6F
            call veh_at
.ch:        ld a, [save_page + 8]           ; the chocobo (waiting: 1)
            cp 1
            ret nz
            ld a, [save_page + 9]
            ld d, a
            ld a, [save_page + $0A]
            ld e, a
            ld a, VG_CHOCO
            ld c, $6C
; the Dreadnought (0F/DEB0, E238: while $6014; 4 x 4 tiles, its cell a cell in from the top left;
; its tiles where the airship's go, the airship being gone then)
veh_dread:  ld a, [save_page + $14]
            and a
            ret z
            ld a, [f_x]
            add a, 7
            ld b, a
            ld a, [save_page + $15]
            sub b
            add a, 8
            cp 17
            ret nc
            sub 8
            swap a
            and $F0
            add a, $60
            ld b, a
            ld a, [f_sx]
            ld c, a
            ld a, b
            sub c
            ld [f_nx], a
            ld a, [f_y]
            add a, 7
            ld b, a
            ld a, [save_page + $16]
            sub b
            add a, 8
            cp 17
            ret nc
            sub 8
            swap a
            and $F0
            add a, $60
            ld b, a
            ld a, [f_sy]
            ld c, a
            ld a, b
            sub c
            ld [f_ny], a
            ld de, veh_dread_f
            ld c, 0
.q:         push bc
            ld a, c                         ; quadrants TL, TR, BL, BR
            and 1
            swap a
            ld b, a
            ld a, [f_nx]
            add a, b
            ld b, a
            ld a, c
            and 2
            add a, a
            add a, a
            add a, a
            ld c, a
            ld a, [f_ny]
            add a, c
            ld c, a
            ld a, VG_AIR
            call spr4
            pop bc
            inc c
            ld a, c
            cp 4
            jr nz, .q
            ret
; the vehicle A (tile base) at world cell D, E, C = its y at the party's place: on screen if near
veh_at:     ld [f_tb], a
            ld a, [f_x]                     ; dx = cell - party (signed), within 6
            add a, 7
            ld b, a
            ld a, d
            sub b
            add a, 6
            cp 13
            ret nc
            sub 6
            add a, a                        ; x = $70 + 16 dx - sx
            add a, a
            add a, a
            add a, a
            add a, $70
            ld b, a
            ld a, [f_sx]
            ld d, a
            ld a, b
            sub d
            ld b, a
            ld a, [f_y]
            add a, 7
            ld d, a
            ld a, e
            sub d
            add a, 5
            cp 11
            ret nc
            sub 5
            add a, a
            add a, a
            add a, a
            add a, a
            add a, c
            ld c, a
            ld a, [f_sy]
            ld d, a
            ld a, c
            sub d
            ld c, a
            push bc
            ld de, veh_frm + $10            ; (facing down, still)
            pop bc
            ld a, [f_tb]
            jp spr4
