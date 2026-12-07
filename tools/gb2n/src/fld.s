; FF2 native engine: the field (normal maps), bank 0 with the field's data bank (FD_BANK) mapped at
; $4000. Our own code, written from what the everything8215/ff2 disassembly says FF2's routines do
; (0F/CA41 map main, 0F/CB20 input, 0F/CBFC passability, 0F/CE6F movement, 00/9D52 map init and
; trigger numbering, 03/B26F people, 03/AF4A people's movement, 0F/E30C sprites). FF2's variables
; keep their meaning (names after the NES addresses in the comments). Data from the user's ROM at build
; time (fdata.py): maps, tile sets, people, palettes.
;
; Screen: the party stands at (72, 64) on the 160 x 144 screen (FF2: (112, 112) on the 256 x 240
; NES view whose top-left map cell is ($29, $2A)), so the camera is the NES view moved 40 / 48 pixels.
; BG map $9800 holds 16 x 16 metatiles; the cells around the party, 12 x 11 (columns x-5..x+6, rows
; y-5..y+5), are kept drawn; a step draws the next column or row first. BG tiles: the map's tile set
; ($9000, ids 0-127). Sprites (8 x 8): the party's 16 tiles at 0, people's graphics at 16 + 16 slot.

FD_HDRSZ   = 8
NPC_N      = 12

section wram, $D800           ; (shared) with the menus' RAM: loaded again after a menu
tprop:      ds 256          ; tile properties of the 128 metatiles (FF2's $0400: $44, $45 pairs)
section wram, $D900           ; (shared)
fmap:       ds 1024         ; the map's 32 x 32 metatiles (FF2's $7000)
w_remap    = fmap           ; (the world map: each metatile's drawn metatile, evx.s; fmap is free there)
section wram, $DE00
npc:        ds 16 * NPC_N   ; people (FF2's $7500 records: id, flags, dest x, y, x, y, sub x, y,
                            ;   speed x, y, npc id, wait, direction, talk flags, frame data)
npc2:       ds 4 * NPC_N    ;   and FF2's $7400 bytes: tile props under, shown, animation speed,
                            ;   movement wait
npc_tb:     ds NPC_N        ;   their first sprite tile
f_ovr:      ds 1            ; the choice window (Ask / Learn / Items) is over the map: people under it hidden
section wram, $C240
f_strip:    ds 12 * 10      ; a strip of metatiles to draw: BG address, 4 tiles, 4 attributes
section wram, $D4BA           ; (free: between shop.s and dlg.s's tk_cur)
wa_t:       ds 1            ; the world map's water: frames shown (a step every 4), the pending lists
wa_sp:      ds 2            ;   (sea, river; 0: none) in WA_CGB / WA_DMG (fdata.py world_water)
wa_rp:      ds 2
section wram, $D49F           ; (free: between core.s and talk.s)
wa_bud:     ds 1            ;   bytes left this frame for H-Blank copies
section wram, $CFFA
f_warp:     ds 1            ; a field spell from the menus: Warp's maps back, $FF Teleport

section wram, $DF00
f_map:      ds 1            ; $48 map id
f_x:        ds 1            ; $29, $2A the view's top-left cell (the party at + 7)
f_y:        ds 1
f_sx:       ds 1            ; $35, $36 sub-cell position (pixels)
f_sy:       ds 1
f_spd:      ds 1            ; $34 movement speed (0: still)
f_face:     ds 1            ; $33 facing (1 right, 2 left, 4 down, 8 up)
f_tx:       ds 1            ; $84, $85 a cell
f_ty:       ds 1
f_p44:      ds 1            ; $44, $45 the cell's tile properties
f_p45:      ds 1
f_p43:      ds 1            ; $43 the party's cell's sprite priority bits
f_mx:       ds 1            ; $68, $69 the cell the party moves to
f_my:       ds 1
f_ev:       ds 1            ; $6C event running
f_cbank:    ds 1            ; the tile set's bank and address (high byte)
f_caddr:    ds 1
f_rng:      ds 1            ; $F4 people's random number index
f_rate:     ds 1            ; $F8 random battle rate
f_npck:     ds 1            ; $4A the person whose random move is next (x 16)
F_DEPN     = 40
F_STK      = $B800          ; (cartridge RAM bank 0, on only around each access; save.s keeps a copy
                            ;   in the suspend point)
f_dep:      ds 1            ; maps entered (FF2's recursion): x, y, map of each at F_STK (FF2 recurses
                            ;   on the CPU stack down to $20 (0F/CAC1), about 44 deep: the White
                            ;   Mask's rooms nest 15, the Mysidian Tower 17)
f_on:       ds 1            ; 1: the field is up (the menus return to it)
f_vs:       ds 1            ; people's graphics slots used
f_vg:       ds 7            ;   their graphics ids
f_tmp:      ds 4
f_shm:      ds 4            ; the tile set's shade maps (plain Game Boy)
f_shc:      ds 1            ;   the one in use
f_nk:       ds 1            ; the person being updated, their record (low byte)
f_nb:       ds 1
f_ny:       ds 1            ;   their sprite's NES y, x
f_nx:       ds 1
f_pri:      ds 1            ; spr4: priority bits, tile base, half (0 top, 1 bottom)
f_tb:       ds 1
f_half:     ds 1
f_oam:      ds 1            ; the next OAM entry (low byte)
f_tpr:      ds 1            ; npc_free: the destination's tile properties
f_wld:      ds 1            ; 1: the world map (FF2's $2D bit 0 clear)
f_veh:      ds 1            ; $42 vehicle (1 on foot, 2 canoe, 4 ship, 8 airship)
f_wx:       ds 1            ; the world map's view (FF2's $27, $28) while on a map
f_wy:       ds 1
ev_ptr:     ds 2            ; $72 the event script's next command
ev_rep:     ds 1            ; $17 repeat counter
ev_cmd:     ds 1            ; $70, $71 the command and its parameter
ev_par:     ds 1
ev_wait:    ds 1            ; $74, $75 the wait command's counter and flag
ev_wfl:     ds 1
ev_dlg:     ds 1            ; $76 event dialogue to show
ev_dir:     ds 1            ; the direction the script presses this frame (FF2's $20)
f_btn:      ds 1            ; A / B / Select / Start pressed since last looked at (FF2's $22-$25)
f_wtop:     ds 1            ; sprites from this NES y down hidden (the dialogue window; $FF none)
f_ntile:    ds 1            ; the tile set's tiles (ids above are free: windows over the map)
f_vmt:      ds 1            ; strip_cell: a given metatile instead of the map's (0: the map's)
f_btl:      ds 1            ; $6A the battle asked for
f_frz:      ds 1            ; people stand still (a dialogue: 03/AF79 draws them without moving)
f_r5:       ds 1            ; $F5, $F6 the encounters' walk over the random table, $F7 the group's
f_r6:       ds 1
f_r7:       ds 1
f_tm:       ds 1            ; the tile fld_props looked at (veh.s: snow)
f_air:      ds 1            ; the airship's height (NES y; $4F flying)
f_bgo:      ds 1            ; a battle asked for (f_btl; any id, 0 too)
f_keep:     ds 1            ; back from a battle or a menu: the people stay as they were (0F/D07B
                            ;   re-inits the map without 0F/D083's people load)

section hram, $FF90
cmask:      ds 1            ; map coordinates' mask: $3F normal maps, $FF the world map
section hram, $FFE0           ; (free; rebuilt by every map load, so not in the suspend point's $DF00-$DF7F)
f_tk:       ds 1            ; $88 trigger index while numbering
f_tn:       ds 7            ; $61-$67 trigger metatile counters
f_props:    ds 16           ; the map's properties (00/A000)

section bank 0, $2000
; A = a map coordinate wrapped (cmask)
cmk:        push bc
            ld b, a
            ldh a, [cmask]
            and b
            pop bc
            ret

; ---- the world map from a loaded file: f_x, f_y, f_veh set (0F/C072)
field_world: xor a
            ld [f_dep], a
            ld [f_ev], a
            ld [f_p44], a
            inc a
            ld [f_on], a
            ld [f_wld], a
            jp map_main

; ---- the field from a map and position (a new game, a test build): A = map, B = x, C = y (the
; party's cell)
field_start: push af                         ; (the menus' portrait outlines off: 8 x 8 sprites)
            push bc
            push de
            push hl
            call fcall
            db OL_BANK
            dw ol_off
            pop hl
            pop de
            pop bc
            pop af
            ld [f_map], a
            ld a, b
            sub 7
            and $3F
            ld [f_x], a
            ld a, c
            sub 7
            and $3F
            ld [f_y], a
            xor a
            ld [f_dep], a
            ld [f_ev], a
            ld [f_wld], a
            ld a, 1
            ld [f_on], a
            if MENDTEST                     ; (test builds: the load's record mending)
            call fcall
            db TITLE_BANK
            dw rec_mend
            endif
            if EVTEST                       ; (test builds: an event at once)
            ld a, F_EV
            call ev_init
            endif
            if BTLTEST                      ; (test builds: a battle at once)
            ld a, F_BTL
            ld [f_btl], a
            ld a, 1
            ld [f_bgo], a
            endif
            ; fall through
; ---- map main (0F/CA41): load the map, then the frame loop
map_main:   call map_load
            call fcall                      ; (a new place: its name in a banner, FF1's rule)
            db UIGFX_BANK
            dw bn_check
            if SHOPTEST                     ; (test builds: keeper F_SHOP at once)
            ld a, F_SHOP
            ld [t_npc], a
            ld a, SHOP_BANK
            ld hl, shop_go
            call bank_call
            ld a, UI_BANK
            ld hl, dlg_close
            call bank_call
            endif
            if MSGTEST                      ; (test builds: every message of table MSG_T in turn,
            ld a, MSG_F                     ;   A / B through the pages; the id in f_tmp + 3)
.mt:        ld [f_tmp + 3], a
            ld c, a
            ld a, MSG_T
            call fcall
            db UI_BANK
            dw dlg_msg
            call fcall
            db UI_BANK
            dw dlg_close
            ld a, [f_tmp + 3]
            inc a
            jr nz, .mt
            endif
            if BTLTEST
            ld a, [f_bgo]
            and a
            jr z, .loop
            ld a, $20
            ld [f_p44], a
            endif
.loop:      call fld_frame
            call bn_tick
            ld a, [f_spd]
            and a
            jr nz, .mv
            ld a, [f_p44]                   ; still: a trigger from the last step, else input
            and $E0
            jr nz, .trig
            call fld_input
            jr c, .back                     ; (back from a menu: the map again)
.mv:        call fld_sprites
            jr .loop
.trig:      ld b, a
            ld a, [f_wld]
            and a
            ld a, b
            jr nz, .wtrig
            cp $40
            jr c, .batl
            jr z, .prev
            cp $80
            jr z, .ent
            call fld_fadeout                ; $C0: out to the world map at the exit's place
            ld a, [f_p45]                   ;   (00/B4C0, B4E0)
            ld e, a
            ld d, 0
            ld hl, FD_ENT + $C0
            add hl, de
            ld a, [hl]
            sub 7
            ld [f_x], a
            ld hl, FD_ENT + $E0
            add hl, de
            ld a, [hl]
            sub 7
            ld [f_y], a
.toworld:   xor a
            ld [f_dep], a
            ld [f_p44], a
            inc a
            ld [f_wld], a
            jp map_main
.back:      ld a, [f_warp]                  ; Warp / Teleport cast in the menus (magic.s, 0E/ABDB:
            and a                           ;   FF2 unwinds its map recursion level + 1 times;
            jr z, .keep                     ;   past the first map: the world map)
            ld b, a
            xor a
            ld [f_warp], a
            ld [f_p44], a
            ld a, [f_dep]
            sub b
            jr c, .top
            jr .pstk
.prev:      call fld_fadeout                ; $40: back to the map before
            ld a, [f_dep]
            and a
            jr z, .top
            dec a
.pstk:      ld [f_dep], a
            call fstk_at
            ld a, [hl+]
            ld [f_x], a
            ld a, [hl+]
            ld [f_y], a
            ld a, [hl]
            ld [f_map], a
            xor a
            ld [$0000], a
            jp map_main
.top:       ld a, [f_wx]                    ; (the first map: back to the world map where it was)
            ld [f_x], a
            ld a, [f_wy]
            ld [f_y], a
            jr .toworld
.stay:      xor a
            ld [f_p44], a
            jp map_main
.batl:      xor a                           ; $20: a battle (f_btl; random encounters: next)
            ld [f_p44], a
            ld a, [f_bgo]
            and a
            jp z, .mv
            xor a
            ld [f_bgo], a
            call fcall                      ; (FF1's encounter transition: trans.s)
            db BTL_BANK
            dw fld_trans
            ld a, [f_btl]
            call fcall
            db BTL_BANK
            dw battle_go
.keep:      ld a, 1                         ; (an event's people hidden before its battle stay
            ld [f_keep], a                  ;   hidden: the Lamia Queen's fake Hilda)
            jp map_main
.wtrig:     bit 7, a                        ; the world map: $80 an entrance (00/B400-B480)
            jr z, .batl
            call fld_fadeout
            ld a, [f_x]
            ld [f_wx], a
            ld a, [f_y]
            ld [f_wy], a
            ld a, [f_p45]
            ld e, a
            ld d, 0
            ld hl, FD_ENT
            add hl, de
            ld a, [hl]
            sub 7
            and $3F
            ld [f_x], a
            ld hl, FD_ENT + $40
            add hl, de
            ld a, [hl]
            sub 7
            and $3F
            ld [f_y], a
            ld hl, FD_ENT + $80
            add hl, de
            ld a, [hl]
            ld [f_map], a
            xor a
            ld [f_wld], a
            ld [f_dep], a
            ld [f_p44], a
            jp map_main
.ent:       ld a, [f_dep]                   ; $80: into map $45 (at its start, 00/B000-B100)
            cp F_DEPN
            jr nc, .stay
            ld c, a
            inc a
            ld [f_dep], a
            ld a, c
            call fstk_at
            ld a, [f_x]
            ld [hl+], a
            ld a, [f_y]
            ld [hl+], a
            ld a, [f_map]
            ld [hl], a
            xor a
            ld [$0000], a
            call fld_fadeout
            ld a, [f_p45]
            ld [f_map], a
            ld e, a
            ld d, 0
            ld hl, FD_INITX
            add hl, de
            ld a, [hl]
            and $1F
            sub 7
            and $3F
            ld [f_x], a
            ld hl, FD_INITY
            add hl, de
            ld a, [hl]
            sub 7
            and $3F
            ld [f_y], a
            jp map_main

; HL = level A's record at F_STK, cartridge RAM bank 0 on (the caller switches it off)
fstk_at:    ld c, a
            add a, a
            add a, c
            add a, low(F_STK)
            ld l, a
            ld h, high(F_STK)
            ld a, $0A
            ld [$0000], a
            xor a
            ld [$4000], a
            ret

; ---- the place-name banner: its frames counted, then taken off (the window layer off unless the
; dialogue window is up); bn_off also as a map loads
bn_tick:    ld a, [bn_on]
            and a
            ret z
            ld hl, bn_t
            dec [hl]
            ret nz
bn_off:     ld a, [bn_on]
            and a
            ret z
            di                              ; (its STAT interrupt off with it)
            xor a
            ld [bn_on], a
            ld [f_wbot], a
            ldh a, [rIE]
            and $FD
            ldh [rIE], a
            ei
            ld a, [dl_on]
            and a
            ret nz
            ldh a, [rLCDC]
            and $9F
            ldh [rLCDC], a
            ret

; ---- one frame: wait, then the step under way (0F/CDD0, 0F/CE6F)
fld_frame:  call wait_frame
            call wa_tick                    ; (the world map's / a town's water, in this V-Blank)
            ld a, [f_ev]                    ; (presses kept until the party is still; none
            and a                           ;   during an event: 0F/DB5C reads no joypad then)
            jr nz, .np
            ld a, [pad_new]
            and $0F
            ld hl, f_btn
            or [hl]
            ld [hl], a
.np:
            ld a, [f_spd]
            and a
            ret z
            call fld_move
            ld a, [f_sx]                    ; mid-step: the party's cell's priority bits
            ld b, a
            ld a, [f_sy]
            or b
            cp 8
            ret nz
            ld a, [f_wld]                   ; (the world map, 0F/C0E7: on foot only, bit 4: the
            and a                           ;   forests hide the party's lower half)
            jr z, .np6
            ld a, [f_veh]
            cp 1
            ret nz
            ld a, [f_p44]
            and $10
            ld [f_p43], a
            ret
.np6:       ld a, [f_p44]
            and 6
            ld [f_p43], a
            ret

; ---- the step: sub position by the speed; a whole cell: the position (0F/CE13-CEEC)
fld_move:   ld a, [f_face]
            rrca
            jr c, .r
            rrca
            jr c, .l
            rrca
            jr c, .d
            ld a, [f_sy]                    ; up
            and a
            jr nz, .u1
            ld a, [f_y]
            dec a
            call cmk
            ld [f_y], a
            xor a
.u1:        ld hl, f_spd
            sub [hl]
            and $0F
            ld [f_sy], a
            jr nz, .cam
            jr .stop
.d:         ld a, [f_sy]
            ld hl, f_spd
            add a, [hl]
            and $0F
            ld [f_sy], a
            jr nz, .cam
            ld a, [f_y]
            inc a
            call cmk
            ld [f_y], a
            jr .stop
.r:         ld a, [f_sx]
            ld hl, f_spd
            add a, [hl]
            and $0F
            ld [f_sx], a
            jr nz, .cam
            ld a, [f_x]
            inc a
            call cmk
            ld [f_x], a
            jr .stop
.l:         ld a, [f_sx]
            and a
            jr nz, .l1
            ld a, [f_x]
            dec a
            call cmk
            ld [f_x], a
            xor a
.l1:        ld hl, f_spd
            sub [hl]
            and $0F
            ld [f_sx], a
            jr nz, .cam
.stop:      xor a
            ld [f_spd], a
            ld [f_sx], a
            ld [f_sy], a
            ; fall through
; the camera from the position (the V-Blank writes it): SCX = 16 x + sx + 40, SCY = 16 y + sy + 48
.cam:
fld_cam:    ld a, [f_x]
            swap a
            and $F0
            ld hl, f_sx
            add a, [hl]
            add a, 40
            ld [scx_v], a
            ld a, [f_y]
            swap a
            and $F0
            ld hl, f_sy
            add a, [hl]
            add a, 48
            ld [scy_v], a
            ret

; ---- input with the party still (0F/CB20): A talk / look, Start the menu, Select Order, a direction
; a step. Carry: a menu was open (the map is loaded again).
fld_input:  ld a, [f_btn]
            ld b, a
            xor a
            ld [f_btn], a
            ld a, b
            bit 3, a
            jr nz, .menu
            bit 2, a
            jr nz, .order
            bit 0, a
            jr nz, .look
            ld a, [f_ev]                    ; an event: its commands press the buttons (0F/DB5C)
            and a
            jr z, .pad
            call ev_step
            call ev_say
            ld a, [ev_dir]
            and a
            ret z
            jr .dir
.pad:       ld a, [pad]                     ; a direction held: face it, step if the way is free
            and $F0
            ret z
.dir:
            ld b, 1                         ; (pad bits 7-4 D U L R -> FF2's 8 up, 4 down, 2 left,
            bit 4, a                        ;   1 right)
            jr nz, .f
            ld b, 2
            bit 5, a
            jr nz, .f
            ld b, 8
            bit 6, a
            jr nz, .f
            ld b, 4
.f:         ld a, b
            ld [f_face], a
            call fld_pass
            jp nc, fld_step
            and a                           ; (blocked: only turned)
            ret
.look:      ld a, [f_wld]
            and a
            jr z, .lk
            call fcall
            db VEH_BANK
            dw veh_a
            and a
            ret
.lk:        call fld_talk
            and a
            ret
.menu:      ld hl, menu_field
            jr .call
.order:     ld hl, order_field
.call:      push hl
            call fcall                      ; (the field's VRAM kept through the menus: copied
            db OL_BANK                      ;   in the fade, ol.s fs_init / fs_step / fs_save)
            dw fs_init
            call fld_fadeout
            call fcall
            db OL_BANK
            dw fs_save
            call fld_hide
            xor a
            ld [scx_v], a
            ld [scy_v], a
            pop hl
            ld a, UI_BANK
            call bank_call
            xor a
            ld [menu_snd], a
            scf
            ret

; ---- the cell in the facing direction -> f_tx, f_ty (0F/CD21)
fld_ahead:  ld a, [f_face]
            ld b, 7
            ld c, 7
            rrca
            jr nc, .n1
            inc b
            jr .go
.n1:        rrca
            jr nc, .n2
            dec b
            jr .go
.n2:        rrca
            jr nc, .n3
            inc c
            jr .go
.n3:        dec c
.go:        ld a, [f_x]
            add a, b
            call cmk
            ld [f_tx], a
            ld a, [f_y]
            add a, c
            call cmk
            ld [f_ty], a
            ret

; ---- the metatile at (B, C) (map cells 0-63; bit 5 set: the fill tile $38) -> A; HL its fmap byte
; (or tprop's $38 entry when outside)
map_mt:     ld a, [f_wld]
            and a
            jr nz, .w
            ld a, b
            or c
            and $20
            jr z, .in
            ld a, $38
            ret
.w:         push hl                         ; the world map: row C (bank C / 64, $4000 + 256 (C & 63)), B
            ld a, c
            and $3F
            add a, $40
            ld h, a
            ld l, b
            ld a, c
            rlca
            rlca
            and 3
            add a, WROW_BANK
            call far_byte
            and $7F
            pop hl
            ret
.in:        ld a, c                         ; fmap + 32 y + x
            rrca
            rrca
            rrca
            ld h, a
            and $E0
            or b
            ld l, a
            ld a, h
            and $03
            add a, high(fmap)
            ld h, a
            ld a, [hl]
            ret

; ---- tile properties of (f_tx, f_ty) -> f_p44, f_p45 (0F/CD54)
fld_props:  ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            ld c, a
            call map_mt
            ld [f_tm], a
            add a, a
            ld l, a
            ld h, high(tprop)
            ld a, [hl+]
            ld [f_p44], a
            ld a, [hl]
            ld [f_p45], a
            ret

; ---- may the party step ahead? (0F/CBFC) carry: no
fld_pass:   call fld_ahead
            ld a, [f_wld]
            and a
            jr nz, .world
            call npc_touch
            jr c, .no
            call fld_props
            ld a, [f_p44]
            cp $40
            jr c, .lo
            and a                           ; >= $40: free (exits, entrances)
            ret
.lo:        cp $10
            jr c, .low
            and $30                         ; $10-$3F: $10 blocked, $20 / $30 a door opens
            cp $20
            jr c, .no
            call door_open                  ; (0F/CF87: drawn open, its sound; then the entrance)
            call door_snd
            ld a, $80
            ld [f_p44], a
            and a
            ret
.low:       and 9
            cp 1
            jr z, .no
            cp 8
            jr z, .trig
            jp enc_map                      ; passable: a random battle? (0F/CF57)
.trig:      ld a, [f_ev]                    ; a trigger tile (0F/CC30, evx.s): types 0-2 nothing,
            and a                           ;   3-6 events 3-6 by switches, 7 up the event $45;
            ret nz                          ;   passable (NC)
            call fcall
            db EVX_BANK
            dw trig_tile
            and a
            ret
.world:     ld a, [f_veh]                   ; (the airship goes anywhere, no entrances or battles:
            cp 8                            ;   0F/C292)
            jr nz, .wnf
            xor a
            ld [f_p44], a
            ld [f_p45], a
            ret
.wnf:       call fld_props                  ; the world map (0F/C4B4): impassable for the vehicle
            ld a, [f_p44]                   ; (a special place: 0F/C995, evx.s)
            and $40
            jr z, .wsp
            ld a, [f_p45]
            call fcall
            db EVX_BANK
            dw w_special
.wsp:
            ld a, [f_veh]                   ;   when its bit is set (another vehicle may go on:
            ld b, a                         ;   veh.s); $80 an entrance (after the step), $40 a
            ld a, [f_p44]                   ;   special place (with events)
            and b
            jr z, .wok
            call fcall
            db VEH_BANK
            dw veh_block
            jr c, .no
.wok:
            ld a, [f_p44]                   ; (entrances, special places: no battle)
            and $C0
            ret nz
            jp enc_world
.no:        xor a
            ld [f_p45], a
            ld a, [f_p43]
            ld [f_p44], a
            scf
            ret

; ---- 0F/CF57: a random battle on a normal map: not during an event, nor on maps $40-$4F with
; $6012 bit 0; a roll under the map's rate: a battle of its group (0B/8100). NC always
enc_map:    ld a, [f_ev]
            and a
            ret nz
            ld a, [CF_CODE]                 ; (the code's No Encounters)
            bit 4, a
            ret nz
            ld a, [save_page + $12]
            rrca
            jr nc, .r
            ld a, [f_map]
            and $F0
            cp $40
            jr z, .x
.r:         call enc_rnd
            ld b, a
            ld a, [f_rate]
            ld c, a
            ld a, b
            cp c
            jr nc, .x
            ld a, [f_map]
            ld e, a
            ld d, 0
            ld hl, $4100
            add hl, de
            ld a, BD11
            call far_byte
            call enc_pick
            ld a, [f_p43]
            or $20
            ld [f_p44], a
.x:         and a
            ret
; 0F/C50B: on the world map: not during an event nor by airship; the rate by vehicle (ship $62B9,
; canoe $62B8 unless $6019 = $40, on foot $62B7 when $6008 = 2, else $62B6); the group: the ship's
; 1, else by the place (0B/8200: x / 32, y / 32, $6012 bit 6)
enc_world:  ld a, [f_ev]
            and a
            ret nz
            ld a, [CF_CODE]
            bit 4, a
            ret nz
            ld a, [f_veh]
            cp 8
            jr z, .x
            ld b, a
            ld a, [save_page + $2B9]
            ld c, a
            ld a, b
            cp 4
            jr z, .go
            cp 2
            jr nz, .ft
            ld a, [save_page + $19]
            cp $40
            jr z, .x
            ld a, [save_page + $2B8]
            ld c, a
            jr .go
.ft:        ld a, [save_page + $2B7]
            ld c, a
            ld a, [save_page + 8]
            cp 2
            jr z, .go
            ld a, [save_page + $2B6]
            ld c, a
.go:        call enc_rnd
            cp c
            jr nc, .x
            ld a, [f_veh]
            cp 4
            ld a, 1
            jr z, .g
            ld a, [f_x]
            add a, 7
            swap a
            srl a
            and 7
            ld c, a
            ld a, [f_y]
            add a, 7
            srl a
            srl a
            and $38
            or c
            ld c, a
            ld a, [save_page + $12]
            and $40
            or c
            ld e, a
            ld d, 0
            ld hl, $4200
            add hl, de
            ld a, BD11
            call far_byte
.g:         call enc_pick
            ld a, $20
            ld [f_p44], a
.x:         and a
            ret
; A = a battle group: one of its eight battles by FF2's chances (0B/8280, 0F/C5C8) -> f_btl
enc_pick:   ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $4280
            add hl, de
            push hl
            ld hl, f_r7
            inc [hl]
            ld l, [hl]
            ld h, high(FD_RNG)
            ld a, [hl]
            and $3F
            ld e, a
            ld d, 0
            ld hl, BX_PROB
            add hl, de
            ld a, BX_BANK
            call far_byte
            pop hl
            ld e, a
            ld d, 0
            add hl, de
            ld a, BD11
            call far_byte
            ld [f_btl], a
            ld a, 1
            ld [f_bgo], a
            ret
; 0F/C5AD: the encounters' random number: a walk over the table (+ or - by $F6's sign; every 256
; steps $F6 + 160)
enc_rnd:    ld a, [f_r6]
            bit 7, a
            ld hl, f_r5
            jr nz, .d
            inc [hl]
            jr nz, .g
            jr .s
.d:         dec [hl]
            jr nz, .g
.s:         ld a, [f_r6]
            add a, $A0
            ld [f_r6], a
.g:         ld a, [f_r5]
            ld l, a
            ld h, high(FD_RNG)
            ld a, [hl]
            ret

; ---- start a step (0F/D4AD): the cell moved to, the strip that comes into view, speed 1
fld_step:   ld a, [f_x]
            add a, 7
            ld b, a
            ld a, [f_y]
            add a, 7
            ld c, a
            ld a, [f_face]
            rrca
            jr c, .r
            rrca
            jr c, .l
            rrca
            jr c, .d
            dec c                           ; up
            ld a, c
            call cmk
            ld [f_my], a
            ld a, b
            call cmk
            ld [f_mx], a
            ld a, c
            sub 5
            jr .row
.d:         inc c
            ld a, c
            call cmk
            ld [f_my], a
            ld a, b
            call cmk
            ld [f_mx], a
            ld a, c
            add a, 5
.row:       call cmk
            ld c, a
            ld a, [f_x]
            add a, 2
            ld b, a
            call strip_row
            jr .go
.r:         inc b
            ld a, b
            call cmk
            ld [f_mx], a
            ld a, c
            call cmk
            ld [f_my], a
            ld a, b
            add a, 6
            jr .col
.l:         dec b
            ld a, b
            call cmk
            ld [f_mx], a
            ld a, c
            call cmk
            ld [f_my], a
            ld a, b
            sub 5
.col:       call cmk
            ld b, a
            ld a, [f_y]
            add a, 2
            ld c, a
            call strip_col
.go:        ld a, [f_wld]                   ; (the world map: the vehicle's speed)
            and a
            ld a, 1
            jr z, .s0
            call fcall
            db VEH_BANK
            dw veh_speed
.s0:        cp 1                            ; on foot with B held: a dash, 2 pixels a frame (FF1's
            jr nz, .sp                      ;   rule; encounters still counted per step); not in
            ld b, a                         ;   events, not on the chocobo or in a vehicle
            ld a, [f_ev]
            and a
            jr nz, .s1
            ld a, [pad]
            bit 1, a
            jr z, .s1
            ld a, [ext_page]                ; (Config's B Dash: off with bit 3)
            bit 3, a
            jr nz, .s1
            ld a, [f_wld]
            and a
            jr z, .ds
            ld a, [f_veh]
            cp 2
            jr nc, .s1
            ld a, [save_page + 8]
            cp 2
            jr z, .s1
.ds:        ld b, 2
.s1:        ld a, b
.sp:        ld [f_spd], a
            and a                           ; (no carry: fld_input reads carry as "a menu was open")
            ret

; ---- is a person at (f_tx, f_ty)? carry: yes (0F/CC5B: their destination cell, or the cell they
; are leaving)
npc_touch:  ld hl, npc
            ld b, NPC_N
.l:         ld a, [hl]
            and a
            jr z, .nx
            push hl
            inc hl
            inc hl
            ld a, [f_tx]
            cp [hl]
            jr nz, .np
            inc hl
            ld a, [f_ty]
            cp [hl]
            jr nz, .np
            pop hl                          ; (their random-move wait cut to 0-3)
            push hl
            ld de, 11
            add hl, de
            ld a, [hl]
            and 3
            ld [hl], a
            pop hl
            scf
            ret
.np:        pop hl
.nx:        ld de, 16
            add hl, de
            dec b
            jr nz, .l
            ld hl, npc                      ; (0F/CC83) the cell someone is leaving: no block, they
            ld b, NPC_N                     ;   hurry on (moved every frame: $750D)
.h:         ld a, [hl]
            and a
            jr z, .hn
            push hl
            ld a, l
            or 4
            ld l, a
            ld d, [hl]                      ; D, E = x, y
            inc l
            ld e, [hl]
            ld a, l
            or 8
            ld l, a                         ; (5 | 8 = $D: the x speed is at 8)
            res 0, l
            res 2, l
            ld a, [hl+]                     ; x speed
            bit 7, a
            jr z, .hy
            inc d                           ; (moving left: x is where they go, x + 1 they leave)
            jr .hc
.hy:        bit 7, [hl]                     ; y speed: up -> y + 1 they leave; else x, y
            jr z, .hc
            inc e
.hc:        ld a, d
            and $3F
            ld d, a
            ld a, [f_tx]
            cp d
            jr nz, .hp
            ld a, e
            and $3F
            ld e, a
            ld a, [f_ty]
            cp e
            jr nz, .hp
            ld a, l
            or $0D
            ld l, a
            ld [hl], 1
.hp:        pop hl
.hn:        ld de, 16
            add hl, de
            dec b
            jr nz, .h
            and a
            ret

; ---- draw strips: a row of 12 metatiles from (B, C) right, a column of 11 from (B, C) down
strip_row:  ld d, 12
            ld e, 1
            jr strip
strip_col:  ld d, 11
            ld e, 0
strip:      ld a, d
            ld [f_tmp], a
            ld hl, f_strip
            ld a, [f_cbank]                 ; (the tile set's bank for the corner reads)
            ld [rombank], a
            ld [MBC5_BANKL], a
.c:         push de
            push bc
            ld a, b
            call cmk
            ld b, a
            ld a, c
            call cmk
            ld c, a
            call strip_cell
            pop bc
            pop de
            bit 0, e
            jr z, .dn
            inc b
            jr .nx
.dn:        inc c
.nx:        dec d
            jr nz, .c
            ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, [f_tmp]
            ; fall through
; send A strip entries to VRAM (LCD on: pairs in STAT mode 0 / 1)
strip_send: ld d, a
            ld hl, f_strip
.e:         ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a                         ; BC = the BG address
            push hl
            push bc
            call .pair
            ld a, c
            add a, 32
            ld c, a
            jr nc, .n1
            inc b
.n1:        call .pair
            pop bc
            ldh a, [is_cgb]
            and a
            jr z, .nc
            ld a, 1
            ldh [rVBK], a
            call .pair
            ld a, c
            add a, 32
            ld c, a
            jr nc, .n2
            inc b
.n2:        call .pair
            xor a
            ldh [rVBK], a
            pop hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .ne
            inc h
.ne:        jr .nn
.nc:        pop hl
            ld a, l
            add a, 8
            ld l, a
            jr nc, .nn
            inc h
.nn:        dec d
            jr nz, .e
            ret
.pair:      ld a, [hl+]                     ; two bytes HL -> BC, BC+1 (the row of a metatile)
            ld e, a
            di
.w:         ldh a, [rSTAT]
            bit 1, a
            jr nz, .w
            ld a, e
            ld [bc], a
            inc c
            ld a, [hl+]
            ld [bc], a
            ei
            dec c
            ret

; one strip entry at HL for the metatile at (B, C): BG address, 4 tiles, 4 attributes (the tile set's
; bank mapped)
strip_cell: push hl
            ld a, c                         ; $9800 + 64 (y & 15) + 2 (x & 15)
            and 15
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, b
            and 15
            add a, a
            add a, l
            ld l, a
            ld a, h
            add a, $98
            ld h, a
            ld d, h
            ld e, l
            pop hl
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            push hl
            ld a, [f_vmt]                   ; (a given metatile: the door's halves)
            and a
            jr nz, .v
            call map_mt
            ld e, a                         ; (the world map: FF2's swapped metatiles, evx.s)
            ld a, [f_wld]
            and a
            ld a, e
            jr z, .v
            ld d, high(w_remap)
            ld a, [de]
.v:         ld l, a                         ; corners: the tile set + 4 metatile
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, [f_caddr]
            add a, h
            ld h, a
            ld d, h
            ld e, l
            pop hl
            ld b, 4
.t:         ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .t
            push hl                         ; attributes: each tile's palette (pairs list)
            dec hl
            dec hl
            dec hl
            dec hl
            ld b, 4
.a:         ld a, [hl+]
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            ld de, 520 + 4 + 32 + 1 + 1     ; (the pair's palette byte)
            add hl, de
            ld a, [f_caddr]
            add a, h
            ld h, a
            ld e, [hl]
            pop hl
            push hl
            inc hl
            inc hl
            inc hl
            ld [hl], e
            pop hl
            dec b
            jr nz, .a
            pop hl
            ld a, l
            add a, 4
            ld l, a
            ret nc
            inc h
            ret

; ---- the view drawn again from another bank (its bank mapped again after)
fld_redrawall: ld a, [rombank]
            push af
            call fld_drawall
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret
; the vehicles' sprite tiles again (the Dreadnought shown or gone)
fld_vehgfx: call fcall
            db VEH_BANK
            dw veh_gfx
            ret

; ---- the whole view drawn: rows y+2..y+12, columns x+2..x+13
fld_drawall: ld a, [f_y]
            add a, 2
            ld c, a
            ld e, 11
.r:         push de
            push bc
            ld a, [f_x]
            add a, 2
            ld b, a
            call strip_row
            pop bc
            pop de
            inc c
            dec e
            jr nz, .r
            ret

; ---- load the map f_map (0F/D083, 0F/D09A): tile properties, map, triggers, people, graphics,
; palettes, the view; then the song and a fade in
map_load:   call bn_off
            ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, [f_wld]
            ld [world_map], a               ; (saves: FF2 allows them on the world map only)
            and a
            ld a, $3F
            jr z, .cm
            ld a, $FF
.cm:        ldh [cmask], a
            ld a, [f_wld]
            and a
            jr z, .nw
            xor a                           ; (the world map has no people: nothing kept)
            ld [f_keep], a
            jp wld_load
.nw:        xor a
            ld [f_spd], a
            ld [f_sx], a
            ld [f_sy], a
            ld [f_ovr], a
            dec a
            ld [f_wtop], a
            ld hl, FD_TPROP                 ; tile properties
            ld de, tprop
            ld bc, 256
            call memcpy
            ld a, [f_map]                   ; the map's properties
            swap a
            ld l, a
            and $0F
            add a, high(FD_PROPS)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ld de, f_props
            ld bc, 16
            call memcpy
            ld a, [f_props + 6]             ; (00/9F06: metatiles $26 / $37's trigger id)
            ld [tprop + $4D], a
            ld [tprop + $6F], a
            ld a, [f_map]                   ; the native header: tile set, group, map
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, FD_HDR
            add hl, de
            ld a, [hl+]
            call sgb_map                    ; (a Super Game Boy: the tile set's colours)
            push hl
            add a, a                        ; the tile set's location
            ld l, a
            ld h, 0
            ld de, FD_COMBO
            add hl, de
            ld a, [hl+]
            ld [f_cbank], a
            ld a, [hl]
            ld [f_caddr], a
            pop hl
            inc hl                          ; (group: from the tile set's pairs)
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld h, d
            ld l, e
            add hl, hl
            ld de, FD_MMAP
            add hl, de
            ld a, [hl+]
            ld b, a
            ld h, [hl]
            ld l, 0
            ld a, b
            ld de, fmap
            ld bc, 1024
            call far_copy
            call trig_init
            ld a, [f_keep]
            and a
            call z, npc_load
            xor a
            ld [f_keep], a
            call fcall                      ; (back from the menus: the field's VRAM put back,
            db OL_BANK                      ;   ol.s fs_rest; fs_did then skips the loads below)
            dw fs_rest
            call fld_gfx
            xor a                           ; (no water list pending: a world map's would land in
            ld [wa_sp], a                   ;   this tile set; the towns' water keeps its step)
            ld [wa_sp + 1], a
            ld [wa_rp], a
            ld [wa_rp + 1], a
            ldh a, [fs_did]
            and a
            jr nz, .sh
            call fcall                      ; (the window frames' shared tiles: the world map's
            db UI_BANK                      ;   tile set overwrites ids $E0-$FE, so a dialogue
            dw shared_load                  ;   after the world map had broken frames)
.sh:
            call fld_pal
            call face_ok                    ; the facing kept through doors, stairs and menus
            jr z, .fk                       ;   (owner, 2026-12-03; FF2 faces down: 0F/D0F1);
            ld a, 4
            ld [f_face], a
.fk:
            ld a, [f_x]                     ; the party's cell: its priority bits; a trigger tile
            add a, 7                        ;   under it (0F/D10B)
            call cmk
            ld [f_mx], a
            ld [f_tx], a
            ld a, [f_y]
            add a, 7
            call cmk
            ld [f_my], a
            ld [f_ty], a
            call fld_props
            ld a, [f_p44]
            and 6
            ld [f_p43], a
            ld a, [f_p44]                   ; a trigger tile under the party (0F/D114): its event
            and 8                           ;   (the game's start on the bed, script 3; not while
            jr z, .nt                       ;   an event runs: 0F/CC30)
            ld a, [f_ev]
            and a
            jr nz, .nt
            call fcall
            db EVX_BANK
            dw trig_tile
.nt:        xor a
            ld [f_p44], a
            ld [f_p45], a
            ld a, [f_map]                   ; random battle rate (0B/8000)
            ld e, a
            ld d, 0
            ld hl, FD_RATE
            add hl, de
            ld a, [hl]
            ld [f_rate], a
            ldh a, [fs_did]
            and a
            call z, fld_drawall
            xor a
            ldh [fs_did], a
            call fld_cam
            xor a
            ld [f_btn], a
            ld a, [f_props + 15]            ; the map's song (0F/D0C1)
            or $40
            ld [MZ + $E0], a
            call fld_sprites
            jp fld_fadein

; ---- FF2's trigger numbering (00/9D52, 00/9F24): cells $39-$3F become the next metatile of their
; type's range, their trigger id put in its tile properties; an opened chest (treasure switch clear)
; becomes $7F
trig_init:  ld hl, f_tn                     ; $61-$67: $80, $A0, $B0, ... (tprop offsets)
            ld a, $80
            ld [hl+], a
            ld a, $A0
            ld [hl+], a
            ld a, $B0
            ld [hl+], a
            ld a, $C0
            ld [hl+], a
            ld a, $D0
            ld [hl+], a
            ld a, $E0
            ld [hl+], a
            ld a, $F0
            ld [hl], a
            xor a
            ld [f_tk], a
            ld hl, fmap
.c:         ld a, [hl]
            cp $39
            jr c, .nx
            push hl
            sub $39
            ld c, a                         ; C = type
            ld a, [f_tk]                    ; the trigger id (00/9FBE: properties bytes 7 on)
            ld e, a
            inc a
            ld [f_tk], a
            ld a, e
            cp 9
            ld a, 0
            jr nc, .id0
            ld d, 0
            ld hl, f_props + 7
            add hl, de
            ld a, [hl]
.id0:       ld d, a                         ; D = trigger id
            ld a, c
            and a
            jr nz, .cnt
            ld a, d                         ; a chest: its treasure switch ($6020 + id / 8, bit
            and 7                           ;   id & 7); clear: opened
            ld b, a
            ld a, d
            rrca
            rrca
            rrca
            and $1F
            add a, $20
            ld l, a
            ld h, high(save_page)
            ld a, [hl]
            inc b
.sh:        dec b
            jr z, .sd
            rrca
            jr .sh
.sd:        and 1
            jr nz, .cnt
            pop hl
            ld [hl], $7F
            jr .nx
.cnt:       ld b, 0
            ld hl, f_tn
            add hl, bc
            ld a, [hl]
            ld e, a
            add a, 2
            ld [hl], a
            ld l, e                         ; tprop + offset + 1 = the id
            ld h, high(tprop)
            inc hl
            ld [hl], d
            ld a, e
            srl a
            pop hl
            ld [hl], a
.nx:        inc hl
            ld a, h
            cp high(fmap) + 4
            jr nz, .c
            ret

; ---- people (03/B26F): 12 from the map's set (00/B500 multi, 00/BE00 single), each shown when its
; switch ($6040) is set; graphics slots by graphics id
npc_load:   ld hl, npc
            ld bc, 16 * NPC_N + 4 * NPC_N
            xor a
            call memset
            xor a
            ld [f_vs], a
            ld [f_npck], a
            ld a, [f_props]
            and $7F
            cp $40
            jr c, .multi
            and $3F
            ld l, a
            add a, a
            add a, l
            ld l, a
            ld h, 0
            ld de, FD_SNPC
            add hl, de
            ld b, 1
            jr .go
.multi:     ld l, a                         ; x 36
            ld h, 0
            add hl, hl
            add hl, hl
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, FD_MNPC
            add hl, de
            ld b, NPC_N
.go:        xor a
            ld [f_tmp], a                   ; (person index)
.p:         push bc
            push hl
            call npc_one
            pop hl
            inc hl
            inc hl
            inc hl
            ld a, [f_tmp]
            inc a
            ld [f_tmp], a
            pop bc
            dec b
            jr nz, .p
            ret

; person f_tmp from the 3 bytes at HL (id, flags | x, y)
npc_one:    ld a, [hl+]
            ld c, a                         ; C = npc id
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            and $1F
            ld e, a                         ; D = flags | x, E = y
            push de
            ld a, [f_tmp]
            swap a
            ld l, a
            ld h, high(npc)
            ld a, c                         ; shown if its switch is set
            call ev_sw
            ld a, 0
            jr z, .h
            ld a, c
.h:         ld [hl+], a                     ; 0 id
            pop de
            ld a, d
            and $E0
            ld [hl+], a                     ; 1 flags
            ld a, d
            and $1F
            ld [hl+], a                     ; 2 dest x
            ld b, a
            ld a, e
            ld [hl+], a                     ; 3 dest y
            ld a, b
            ld [hl+], a                     ; 4 x
            ld a, e
            ld [hl+], a                     ; 5 y
            ld a, l
            add a, 4
            ld l, a
            ld a, c
            ld [hl+], a                     ; $A npc id
            inc hl
            inc hl
            inc hl
            ld a, $20                       ; $E frames: facing down (03/B24F)
            ld [hl], a
            push bc
            ld c, e                         ; the tile properties under them
            call map_mt
            add a, a
            ld l, a
            ld h, high(tprop)
            ld a, [hl]
            and 6
            ld b, a
            ld a, [f_tmp]
            add a, a
            add a, a
            add a, low(npc2)
            ld l, a
            ld h, high(npc2)
            ld a, b
            ld [hl+], a
            ld [hl+], a
            pop bc
            push hl
            ld b, 0                         ; speeds (03/BE00): animation, movement
            ld hl, FD_NPCS
            add hl, bc
            ld a, [hl]
            pop hl
            ld b, a
            and $0F
            ld [hl+], a
            ld a, b
            swap a
            and $0F
            ld [hl], a
            ld b, 0                         ; graphics (00/8D00) -> a slot
            ld hl, FD_NPCG
            add hl, bc
            ld a, [hl]
            ld c, a
            ld hl, f_vg
            ld a, [f_vs]
            ld b, a
            and a
            jr z, .new
            ld e, 0
.f:         ld a, [hl+]
            cp c
            jr z, .got
            inc e
            dec b
            jr nz, .f
            ld a, [f_vs]
            cp 6
            jr nc, .full
.new:       ld a, [f_vs]
            ld e, a
            inc a
            ld [f_vs], a
            ld a, e
            ld hl, f_vg
            add a, l
            ld l, a
            ld [hl], c
            jr .got
.full:      ld e, 5                         ; (more than 6 graphics: the last slot shared; tiles
                                            ;   $7C-$7F hold the hand)
.got:       ld a, e
            swap a
            add a, 16
            ld b, a
            ld a, [f_tmp]
            ld e, a
            ld d, 0
            ld hl, npc_tb
            add hl, de
            ld [hl], b
            ret

; A = event switch -> NZ when set ($6040 + A / 8, bit A & 7; 03/B328)
ev_sw:      push hl
            push bc
            ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and $1F
            add a, $40
            ld l, a
            ld h, high(save_page)
            ld a, [hl]
            inc c
.s:         dec c
            jr z, .t
            rrca
            jr .s
.t:         and 1
            pop bc
            pop hl
            ret

; ---- graphics: the tile set (Color: as FF2's; plain Game Boy: re-coded per palette) at $9000, the
; party's leader at sprite tile 0, people's graphics at 16 + 16 slot
fld_gfx:    ld a, [f_cbank]
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, [f_caddr]                 ; the shade maps and the pairs list
            ld h, a
            ld l, 0
            ld de, 520
            add hl, de
            ld de, f_shm                    ; (shade maps)
            ld b, 4
.sm:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .sm
            ld de, 32
            add hl, de
            ld a, [hl+]
            ld b, a                         ; B = tiles
            ld [f_ntile], a
            ldh a, [fs_did]                 ; (put back: ol.s fs_rest)
            and a
            jr nz, .sk
            ld de, $9000
.t:         push bc
            ld a, d                         ; (tile 128 on: $8800)
            cp $98
            jr nz, .t1
            ld d, $88
.t1:        ld a, [hl+]                     ; NES tile, palette
            ld c, a
            ld a, [hl+]
            push hl
            push de
            call tile_get                   ; -> the 16 bytes at f_strip (group graphics, re-coded)
            pop de
            push de
            ld hl, f_strip
            ld bc, 16
            call vram_copy
            pop de
            ld hl, 16
            add hl, de
            ld d, h
            ld e, l
            pop hl
            pop bc
            dec b
            jr nz, .t
.sk:        ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
fld_gfx_spr: ld hl, save_page + $100        ; the party's leader: the first not dead / stone / toad
            ld b, 4
.ld:        inc hl
            ld a, [hl-]
            and $E0
            jr z, .lf
            ld a, l
            add a, $40
            ld l, a
            dec b
            jr nz, .ld
            ld l, 0
.lf:        ld a, [hl]
            and $0F
            ld [rf_gid], a
            ld de, $8000
            call spr_copy
            ld a, RF_BANK
            ld hl, refl_new
            call bank_call
            ld a, UIGFX_BANK                ; the hand (dialogue choices) -> sprite tiles $7C-$7F
            ld hl, UG_HAND
            ld de, f_strip
            ld bc, 64
            call far_copy
            ld hl, f_strip
            ld de, $87C0
            ld bc, 64
            call vram_copy
            ldh a, [fs_did]                 ; (put back: ol.s fs_rest)
            and a
            ret nz
            ld hl, f_vg                     ; people's graphics
            ld a, [f_vs]
            and a
            ret z
            ld b, a
            ld de, $8100
.g:         push bc
            ld a, [hl+]
            push hl
            call spr_copy
            pop hl
            pop bc
            dec b
            jr nz, .g
            ret

; A = graphics id (< $20: 02/9B00 + $100 A; else misc. 02/BB00 + pointer 0F/E6C3) -> 256 bytes at DE
; (VRAM, LCD on); DE += 256
spr_copy:   push de
            cp $20
            jr c, .ch
            sub $20
            add a, a
            ld l, a
            ld h, 0
            ld bc, FD_MISC
            add hl, bc
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            add a, $20
            ld b, a
            jr .cp
.ch:        ld b, a
            ld c, 0
.cp:        ld hl, SPR_ADDR
            add hl, bc
            pop de                          ; (16 tiles: 8 copies of 32 bytes through the buffer)
            push de
            ld b, 8
.c:         push bc
            push de
            push hl
            ld a, SPR_BANK
            ld de, f_strip
            ld bc, 32
            call far_copy
            pop hl
            pop de
            push hl
            ld hl, f_strip
            ld bc, 32
            call vram_copy
            pop hl
            ld bc, 32
            add hl, bc
            pop bc
            dec b
            jr nz, .c
            pop de
            inc d
            ret

; C = NES tile, A = palette: its group graphics (Color: as they are; plain Game Boy: each colour index
; through the palette's shade map) -> f_strip (16 bytes). The tile set's bank is mapped on return.
tile_get:   push af
            ld a, c                         ; (the NES tile, for the towns' water below)
            ld [f_shc], a
            ld a, [f_map]                   ; the group's graphics: bank, address
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, FD_HDR + 1
            add hl, de
            ld a, FD_BANK
            call far_byte
            add a, a
            ld l, a
            ld h, 0
            ld de, FD_GROUP
            add hl, de
            ld a, FD_BANK
            call far_byte
            ld b, a
            inc hl
            ld a, FD_BANK
            call far_byte
            ld h, a
            ld l, c                         ; + 16 tile
            ld a, l
            swap a
            and $F0
            ld l, a
            ld a, c
            swap a
            and $0F
            add a, h
            ld h, a
            ld a, b
            ld de, f_strip
            ld bc, 16
            call far_copy
            pop af
            ld c, a
            ld a, [f_cbank]
            ld [rombank], a
            ld [MBC5_BANKL], a
            ldh a, [is_cgb]
            and a
            ret nz
            ld b, 0                         ; the plain Game Boy: re-code with the shade map
            ld hl, f_shm
            add hl, bc
            ld e, [hl]
            ld a, c                         ; (the towns' water, its shadow and their corner: shadow
            cp 2                            ;   dark, water light, specks white, as Gatea's palette
            jr nz, .ns                      ;   shades them, so the moving water shows; fdata.py
            ld a, [f_shc]                   ;   town_water)
            cp $20
            jr z, .ws
            cp $30
            jr z, .ws
            cp $31
            jr nz, .ns
.ws:        ld e, WT_SHM
.ns:        ld a, e
            ld [f_shc], a
            ld hl, f_strip
            ld b, 8
.r:         push bc
            ld a, [f_shc]
            ld e, a
            ld a, [hl+]
            ld c, a                         ; C = low plane, B = high plane
            ld a, [hl-]
            ld b, a
            call recode
            ld [hl+], a                     ; (A = new low, D = new high)
            ld a, d
            ld [hl+], a
            pop bc
            dec b
            jr nz, .r
            ret

; C = low, B = high plane of 8 pixels, E = shade map (2 bits per colour index) -> A = low, D = high
recode:     push hl
            ld hl, 0                        ; H = new high, L = new low
            ld a, c                         ; colour 0: ~lo & ~hi
            or b
            cpl
            call .add
            srl e
            srl e
            ld a, b                         ; colour 1: lo & ~hi
            cpl
            and c
            call .add
            srl e
            srl e
            ld a, c                         ; colour 2: ~lo & hi
            cpl
            and b
            call .add
            srl e
            srl e
            ld a, c                         ; colour 3: lo & hi
            and b
            call .add
            ld a, l
            ld d, h
            pop hl
            ret
.add:       ld d, a                         ; pixels D get shade E & 3
            bit 0, e
            jr z, .a0
            or l
            ld l, a
.a0:        bit 1, e
            ret z
            ld a, d
            or h
            ld h, a
            ret

; ---- palettes (00/9CC3): BG 0-3 the map's (the generic map palette with the map's three), sprites
; 0-1 the party (its leader's colour), 2-3 the map's people (properties bytes 4, 5). The Color: as
; RGB555; the plain Game Boy: BGP as the re-coded tiles, OBP by the colours' brightness
fld_pal:    ld hl, FD_GPAL                  ; 32 NES colours -> f_strip
            ld de, f_strip
            ld bc, 32
            call memcpy
            ld a, [f_props + 1]
            ld e, 1
            call fp_map3
            ld a, [f_props + 2]
            ld e, 5
            call fp_map3
            ld a, [f_props + 3]
            ld e, 9
            call fp_map3
            ld a, [f_props + 4]
            ld e, $19
            call fp_map3
            ld a, [f_props + 5]
            ld e, $1D
            call fp_map3
            jr fld_pal_c
fld_pal_w:  ld hl, FD_GPAL                  ; (the world map: the generic palette alone)
            ld de, f_strip
            ld bc, 32
            call memcpy
            jr fp_lead                      ; (palette 3 stays the forests' greens: the Color's
fld_pal_c:  xor a                           ;   windows have palettes of their own)
            ld [f_strip + 13], a
            ld a, $02
            ld [f_strip + 14], a
            ld a, $30
            ld [f_strip + 15], a
fp_lead:    ld hl, save_page + $100         ; the leader's colour (00/83A0) -> colours $12, $16
            ld b, 4
fp_ld:        inc hl
            ld a, [hl-]
            and $E0
            jr z, fp_lf
            ld a, l
            add a, $40
            ld l, a
            dec b
            jr nz, fp_ld
            ld l, 0
fp_lf:        ld a, [hl]
            and $0F
            add a, a
            ld e, a
            ld d, 0
            ld hl, FD_CPAL
            add hl, de
            ld a, [hl+]
            ld [f_strip + $12], a
            ld a, [hl]
            ld [f_strip + $16], a
            ld hl, f_strip                  ; BG 0-3 -> pal_buf 0-31, sprites 0-3 -> pal_buf 64-95
            ld de, pal_buf
            ld b, 16
            call fp_rgb
            ld de, pal_buf + 64
            ld b, 16
            call fp_rgb
            ld a, RF_BANK                   ; (the reflection's OBJ 5 / 6)
            ld hl, refl_pal
            call bank_call
            ld a, UI_BANK                   ; (the Color: the dialogue window's palettes 4 / 5, the
            ld hl, ui_winpal                ;   hand's OBJ 4)
            call bank_call
            ld a, $36                       ; the plain Game Boy (fdata.py: map tiles coded for it)
            ld [dmg_b0], a
            ld a, [f_strip + $11]
            ld b, a
            ld a, [f_strip + $12]
            ld c, a
            ld a, [f_strip + $13]
            call fp_obp
            ld [dmg_o0], a
            ld a, [f_strip + $15]
            ld b, a
            ld a, [f_strip + $16]
            ld c, a
            ld a, [f_strip + $17]
            call fp_obp
            ld [dmg_o1], a
            ret
fp_map3:      ld l, a                         ; colours 00/8E00, 8E80, 8F00 + A -> f_strip + E
            ld h, 0
            ld bc, FD_MPAL
            add hl, bc
            push hl
            ld d, 0
            ld hl, f_strip
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld a, [hl]
            ld [de], a
            inc de
            ld bc, $80
            add hl, bc
            ld a, [hl]
            ld [de], a
            inc de
            add hl, bc
            ld a, [hl]
            ld [de], a
            ret
fp_rgb:       ld a, [hl+]
            push hl
            and $3F
            add a, a
            ld l, a
            ld h, high(FD_RGB)
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            pop hl
            dec b
            jr nz, fp_rgb
            ret
fp_obp:       push af                         ; B, C, A = colours 1-3 -> OBP (colour 0 clear)
            ld a, b
            call fp_sh
            cp 3                            ; (colour 1, the outline: dark grey at least)
            jr z, .o
            ld a, 2
.o:         add a, a
            add a, a
            ld d, a
            ld a, c
            call fp_sh
            swap a
            or d
            ld d, a
            pop af
            call fp_sh
            rrca
            rrca
            or d
            ret
fp_sh:        and $3F
            add a, low(FD_SSH)
            ld l, a
            ld h, high(FD_SSH)
            ld a, [hl]
            ret

; ---- fades (FF2's 0F/DDA4 steps: darker, two frames each; out ends black)
fld_fadeout: ld a, [fade_lv]
            cp 3
            ret nc
            inc a
.l:         push af
            ld [fade_lv], a
            call pal_upd
            call .w
            call .w
            pop af
            inc a
            cp 5                            ; (then black: the load behind it unseen)
            jr nz, .l
            ret
.w:         call wait_vbl
            call fcall                      ; (the menus asked for: the field's VRAM copied
            db OL_BANK                      ;   meanwhile, ol.s fs_step)
            dw fs_step
            ret
fld_fadein: ld a, 2
.l:         push af
            ld [fade_lv], a
            call pal_upd
            call fld_sprites
            call wait_vbl
            call wait_vbl
            pop af
            dec a
            cp $FF
            jr nz, .l
            ret

; ---- the sprites from another bank (the dialogue): the field's data bank mapped meanwhile
fld_spr_fd: ld a, [rombank]
            push af
            ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            call fld_sprites
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret

; ---- the map rows under a window over it drawn again (from another bank: rows y+5..y+9)
fld_redraw: ld a, [rombank]
            push af
            ld a, [f_y]
            add a, 5
            ld c, a
            ld e, 5
.r:         push de
            push bc
            ld a, [f_x]
            add a, 2
            ld b, a
            call strip_row
            pop bc
            pop de
            inc c
            dec e
            jr nz, .r
            pop af
            ld [rombank], a
            ld [MBC5_BANKL], a
            ret

; ---- sprites hidden
fld_hide:   ld hl, oam_buf
            ld b, 160
            xor a
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ret

; ---- the sprites (0F/E30C): the party, then people (moving them: 03/AF4A), the rest hidden
fld_sprites: ld hl, oam_buf
            ld a, [f_wld]                   ; (the world map: a vehicle drawn instead, and those
            and a                           ;   parked: veh.s)
            jr z, .pty
            call fcall
            db VEH_BANK
            dw veh_draw
            jr c, .npc
.pty:       ld a, [f_sx]                    ; the party (0F/E073): x $70, y $6C; frame (sub & 8) |
            and a                           ;   facing's offset (0F/E31F) into 0F/E32F
            jr nz, .s
            ld a, [f_sy]
.s:         and 8
            ld b, a
            ld a, [f_face]
            ld e, a
            ld d, 0
            push hl
            ld hl, FD_PFACE
            add hl, de
            ld a, [hl]
            or b
            ld e, a
            ld [rf_fo], a                   ; (its reflection: refl.s)
            ld hl, FD_PFRM
            add hl, de
            ld d, h
            ld e, l                         ; DE = the frame's 4 (tile, flags)
            pop hl
            ld a, [f_p43]
            ld [f_pri], a
            ld bc, $706C
            xor a
            call spr4
            ld a, [f_wld]
            and a
            jr z, .npc
            call fcall
            db VEH_BANK
            dw veh_parked
.npc:       call npc_all
            call fcall                      ; (the party's reflection in a town's water)
            db RF_BANK
            dw refl_draw
            ld a, l                         ; hide the rest
.h:         cp 160
            ret nc
            ld [hl], 0
            inc l
            inc l
            inc l
            inc l
            ld a, l
            jr .h

; four sprites at HL from the frame at DE: B = NES x, C = NES y (sprite y, drawn a line lower), A =
; tile base, f_pri = priority bits (4 top halves, $12 bottom halves). Order TL, BL, TR, BR
; (03/A902). NES flags -> GB: palette (Color bits 0-1, plain Game Boy OBP by bit 0), flips, behind BG
spr4:       ld [f_tb], a
            xor a
            call .one                       ; TL (x, y)
            ld a, c
            add a, 8
            ld c, a
            ld a, 1
            call .one                       ; BL
            ld a, c
            sub 8
            ld c, a
            ld a, b
            add a, 8
            ld b, a
            xor a
            call .one                       ; TR
            ld a, c
            add a, 8
            ld c, a
            ld a, 1
            call .one                       ; BR
            ret
.one:       ld [f_half], a
            ld a, l                         ; (no room: dropped)
            cp 160
            jr nc, .skip
            ld a, [f_wtop]                  ; (behind the dialogue window: hidden)
            dec a
            cp c
            jr c, .skip
            ld a, [f_ovr]                   ; (behind the choice window, screen cells 13-19 x
            and a                           ;   6-10: NES x >= 137, y 88-134, hidden)
            jr z, .nov
            ld a, b
            cp 137
            jr c, .nov
            ld a, c
            cp 88
            jr c, .nov
            cp 135
            jr c, .skip
.nov:       ld a, [f_wbot]                  ; (behind the banner: hidden; 0 no banner)
            and a
            jr z, .vis
            dec a
            cp c
            jr nc, .skip
.vis:       ld a, c                         ; visible on the Game Boy screen? NES y 32-190, x 33-199
            cp 32
            jr c, .skip
            cp 191
            jr nc, .skip
            ld a, b
            cp 33
            jr c, .skip
            cp 200
            jr nc, .skip
            ld a, c
            sub 31
            ld [hl+], a
            ld a, b
            sub 32
            ld [hl+], a
            push bc
            ld a, [de]                      ; tile, NES flags
            inc de
            push hl
            ld hl, f_tb
            add a, [hl]
            pop hl
            ld [hl+], a
            ld a, [de]
            inc de
            ld b, a
            ld a, [f_half]                  ; behind the BG: top halves by bit 2, bottom by $12
            and a
            ld a, [f_pri]
            jr nz, .bot
            and $04
            jr .pr
.bot:       and $12
.pr:        jr z, .np
            ld a, b
            xor $20
            ld b, a
.np:        ld a, b                         ; GB attributes
            and 3
            ld c, a
            bit 0, a
            jr z, .p0
            set 4, c
.p0:        bit 6, b
            jr z, .nh
            set 5, c
.nh:        bit 7, b
            jr z, .nv
            set 6, c
.nv:        bit 5, b
            jr z, .nb
            set 7, c
.nb:        ld a, c
            ld [hl+], a
            pop bc
            ret
.skip:      inc de
            inc de
            ret

; ---- people: each frame their steps and sprites (03/B10D, 03/B15E), then one random move (03/AF91).
; HL = the OAM pointer (returned past their sprites)
npc_all:    ld a, l
            ld [f_oam], a
            xor a
.l:         ld [f_nk], a
            swap a
            ld l, a
            ld h, high(npc)
            ld a, [hl]
            and a
            call nz, npc_upd
            ld a, [f_nk]
            inc a
            cp NPC_N
            jr nz, .l
            call npc_rand
            ld a, [f_oam]
            ld l, a
            ld h, high(oam_buf)
            ret

; person f_nk (HL = its record: L = 16 k, so fields are L | n)
npc_upd:    ld a, l
            ld [f_nb], a
            ld a, [f_nk]                    ; DE = its $7400 bytes
            add a, a
            add a, a
            add a, low(npc2)
            ld e, a
            ld d, high(npc2)
            ld a, [f_frz]                   ; (a dialogue: drawn where they are)
            and a
            jr nz, .draw
            ld a, l                         ; talked to: every frame; else every (anim speed)
            or $0D
            ld l, a
            ld a, [hl]
            and a
            jr nz, .mv
            inc e
            inc e
            ld a, [de]
            dec e
            dec e
            ld b, a
            ld a, [frames]
            and b
            jr nz, .draw
.mv:        ld a, [f_nb]
            or 8
            ld l, a
            ld a, [hl+]                     ; x speed
            and a
            jr z, .vy
            ld b, a
            ld a, l
            and $F0
            or 6
            ld l, a
            ld a, [hl]
            add a, b
            and $0F
            ld [hl], a
            jr nz, .draw
            call .stop
            or 2
            ld l, a
            ld a, [hl]                      ; x = dest x
            inc l
            inc l
            ld [hl], a
            jr .draw
.vy:        ld a, [hl]                      ; y speed
            and a
            jr z, .draw
            ld b, a
            ld a, l
            and $F0
            or 7
            ld l, a
            ld a, [hl]
            add a, b
            and $0F
            ld [hl], a
            jr nz, .draw
            call .stop
            or 3
            ld l, a
            ld a, [hl]                      ; y = dest y
            inc l
            inc l
            ld [hl], a
.draw:      ld a, [f_nb]                    ; (03/B15E) mid-step: the shown priority bits from the cell
            or 6
            ld l, a
            ld a, [hl+]
            or [hl]
            cp 8
            jr nz, .np
            ld a, [de]
            inc e
            ld [de], a
            dec e
.np:        inc e
            ld a, [de]
            ld [f_pri], a
            ld a, [f_nb]                    ; y on the view
            or 5
            ld l, a
            ld b, [hl]
            set 1, l
            ld c, [hl]
            ld a, [f_y]
            ld d, a
            ld a, [f_sy]
            ld e, a
            call rel_y
            ret c
            cp $E8
            ret nc
            sub 3
            ld [f_ny], a
            ld a, [f_nb]                    ; x
            or 4
            ld l, a
            ld b, [hl]
            set 1, l
            ld c, [hl]
            ld a, [f_x]
            ld d, a
            ld a, [f_sx]
            ld e, a
            call rel_x
            ret c
            cp $F8
            ret nc
            ld [f_nx], a
            ld a, [f_nb]                    ; the frame: facing the party while talked to, else by
            or $0D                          ;   the animation type
            ld l, a
            bit 7, [hl]
            jr z, .an
            res 7, [hl]
            ld a, [f_face]
            ld e, $10                       ; (party right -> their left frames, left -> right,
            rrca                            ;   down -> up, up -> down)
            jr c, .fr
            ld e, $00
            rrca
            jr c, .fr
            ld e, $30
            rrca
            jr c, .fr
            ld e, $20
.fr:        ld a, [f_nb]                    ; (kept as their facing: they face the party all through
            or $0E                          ;   the talk and after, until they move again)
            ld l, a
            ld [hl], e
            jr .fr0
.an:        ld a, [f_nb]
            or 1
            ld l, a
            ld a, [hl]
            and $E0
            jr z, .walk
            cp $C0
            jr z, .t2
            bit 6, a
            jr nz, .t3
            xor a
            jr .add
.t2:        ld a, [frames]
            rrca
            and 8
            jr .add
.t3:        ld a, [frames]
            and $10
            jr .add
.walk:      ld a, [f_nb]
            or 6
            ld l, a
            ld a, [hl+]
            or [hl]
            add a, a
            and 8
.add:       ld b, a
            ld a, [f_nb]
            or $0E
            ld l, a
            ld a, [hl]
            add a, b
            ld e, a
.fr0:       ld d, 0                         ; DE = the frame's 4 (tile, flags)
            ld hl, FD_ANIM
            add hl, de
            ld d, h
            ld e, l
            ld a, [f_nk]
            ld c, a
            ld b, 0
            ld hl, npc_tb
            add hl, bc
            ld a, [hl]
            push af
            ld a, [f_nx]
            ld b, a
            ld a, [f_ny]
            ld c, a
            ld a, [f_oam]
            ld l, a
            ld h, high(oam_buf)
            pop af
            call spr4
            ld a, l
            ld [f_oam], a
            ret
.stop:      ld a, [f_nb]                    ; speeds, direction, talk flags 0; A = the record's L
            or 8
            ld l, a
            xor a
            ld [hl+], a
            ld [hl], a
            set 2, l                        ; (9 | 4 = $D)
            ld [hl], a
            dec l
            ld [hl], a
            ld a, [f_nb]
            ret

; B = cell, C = sub, D = view cell, E = view sub -> A = low byte of 16 (B - D) + C - E (- 1 for y),
; carry when the result (mod 1024) >= 256
rel_y:      ld a, c
            scf
            sbc a, e
            jr rel2
rel_x:      ld a, c
            sub e
rel2:       ld c, a
            ld a, b
            sbc a, d
            and $3F
            cp $10
            ccf
            ret c
            swap a
            ld b, a
            ld a, c
            and $0F
            or b
            ret

; one random step (03/AF91): the next person in turn, when free to move and their wait is over
npc_rand:   ld a, [f_ev]
            ld hl, f_frz
            or [hl]
            ret nz
            ld a, [f_npck]
            add a, $10
            and $F0
            cp $C0
            jr c, .k
            xor a
.k:         ld [f_npck], a
            ld l, a
            ld h, high(npc)
            ld a, [hl]
            and a
            ret z
            inc hl
            ld a, [hl-]
            and $80
            ld b, a
            ld a, l
            add a, $0C
            ld e, a
            ld d, h
            ld a, [de]
            or b
            ret nz
            dec e                           ; wait
            ld a, [de]
            and a
            jr z, .go
            dec a
            ld [de], a
            ret
.go:        inc hl
            inc hl
            ld a, [hl+]
            ld [f_tx], a
            ld a, [hl-]
            ld [f_ty], a
            dec hl
            dec hl                          ; HL = the record
            ld a, [f_rng]
            inc a
            ld [f_rng], a
            ld e, a
            ld d, high(FD_RNG)
            ld a, [de]
            ; fall through
; move the person at HL in direction A & 3 (03/AFD2: 0 right, 1 left, 2 down, 3 up)
npc_move:   and 3
            ld c, a
            cp 2
            jr c, .h
            ld a, [f_ty]
            jr nz, .u
            inc a
            jr .v
.u:         dec a
.v:         and $3F
            ld [f_ty], a
            jr .chk
.h:         ld a, [f_tx]
            and a
            bit 0, c
            jr nz, .l
            inc a
            jr .w
.l:         dec a
.w:         and $3F
            ld [f_tx], a
.chk:       push hl
            push bc
            call npc_free
            pop bc
            pop hl
            ret c
            ld a, c
            ld b, h
            and a
            jr z, .mr
            dec a
            jr z, .ml
            dec a
            jr z, .md
            ld a, l                         ; up: dest y = y, speed -1, sub 15
            add a, 3
            ld c, a
            ld a, [f_ty]
            ld [bc], a
            inc c
            inc c
            ld [bc], a
            ld a, l
            add a, 9
            ld c, a
            ld a, $FF
            ld [bc], a
            dec c
            dec c
            ld a, $0F
            ld [bc], a
            ld d, 4
            ld e, $30
            jr .set
.md:        ld a, l
            add a, 3
            ld c, a
            ld a, [f_ty]
            ld [bc], a
            ld a, l
            add a, 9
            ld c, a
            ld a, 1
            ld [bc], a
            ld d, 8
            ld e, $20
            jr .set
.ml:        ld a, l
            add a, 4
            ld c, a
            ld a, [f_tx]
            ld [bc], a
            dec c
            dec c
            ld [bc], a
            ld a, l
            add a, 8
            ld c, a
            ld a, $FF
            ld [bc], a
            dec c
            dec c
            ld a, $0F
            ld [bc], a
            ld d, 2
            ld e, $10
            jr .set
.mr:        ld a, l
            add a, 2
            ld c, a
            ld a, [f_tx]
            ld [bc], a
            ld a, l
            add a, 8
            ld c, a
            ld a, 1
            ld [bc], a
            ld d, 1
            ld e, $00
.set:       ld a, l                         ; direction, frames, wait = movement speed
            add a, $0C
            ld c, a
            ld a, d
            ld [bc], a
            ld a, l
            add a, $0E
            ld c, a
            ld a, e
            ld [bc], a
            ld a, l
            swap a
            add a, a
            add a, a
            add a, low(npc2) + 3
            ld c, a
            ld b, high(npc2)
            ld a, [bc]
            push af
            ld a, l
            add a, $0B
            ld c, a
            ld b, h
            pop af
            ld [bc], a
            ret

; may a person step to (f_tx, f_ty)? (03/B0C0) carry: no. Not the party's cell (where it is
; going), a free tile (properties & $F9 = 0), no one else's destination; HL = the person
npc_free:   ld a, [f_ev]
            and a
            jr nz, .props
            ld a, [f_tx]
            ld b, a
            ld a, [f_mx]
            cp b
            jr nz, .np
            ld a, [f_ty]
            ld b, a
            ld a, [f_my]
            cp b
            jr z, .no
.np:        push hl
            call .tp
            pop hl
            and $F9
            jr nz, .no
            ld de, npc
            ld b, NPC_N
.o:         ld a, e
            cp l
            jr z, .on
            ld a, [de]
            and a
            jr z, .on
            push de
            inc de
            inc de
            ld a, [f_tx]
            ld c, a
            ld a, [de]
            cp c
            jr nz, .od
            inc de
            ld a, [f_ty]
            ld c, a
            ld a, [de]
            cp c
            jr nz, .od
            pop de
            jr .no
.od:        pop de
.on:        ld a, e
            add a, 16
            ld e, a
            dec b
            jr nz, .o
            jr .ok
.props:     push hl
            call .tp
            pop hl
.ok:        ld a, [f_tpr]                   ; (the destination's priority bits -> $7400)
            and 6
            push af
            ld a, l
            swap a
            add a, a
            add a, a
            add a, low(npc2)
            ld e, a
            ld d, high(npc2)
            pop af
            ld [de], a
            and a
            ret
.no:        scf
            ret
.tp:        ld a, [f_tx]                    ; A = the tile properties' first byte at (f_tx, f_ty);
            ld b, a                         ;   kept in f_tmp + 2
            ld a, [f_ty]
            ld c, a
            call map_mt
            add a, a
            ld l, a
            ld h, high(tprop)
            ld a, [hl]
            ld [f_tpr], a
            ret

; ---- A: talk to the person ahead, or look (0F/CB24): their script gives the message (talk.s), the
; dialogue window shows it (dlg.s)
fld_talk:   call fld_ahead
            call npc_find
            jr nc, .look
            ld a, [hl]                      ; their id -> the script
            push hl
            call fld_sprites                ; (facing the party at once)
            pop hl
            ld a, [hl]
            cp $C0
            jr c, .person
            ld [t_npc], a                   ; shops, the inn, the ferries, the statue (shop.s)
            ld a, 1
            ld [f_frz], a
            call fld_park                   ; (the shop's comparisons use the field's map RAM)
            ld a, SHOP_BANK
            ld hl, shop_go
            call bank_call
            ld a, UI_BANK
            ld hl, dlg_close
            call bank_call
            call fld_unpark
            xor a
            ld [f_frz], a
            ld [f_btn], a
            ld a, [t_ev]
            and a
            call nz, ev_init
            ret
.person:    ld [t_npc], a
            cp GREET_NPC                    ; (Altair's greeter: the Bestiary's gift, best.s rb_talk)
            jr nz, .tk
            ld a, BEST_BANK
            ld hl, rb_talk
            call bank_call
            and a
            jr nz, .show2
.tk:        ld a, TALK_BANK
            ld hl, talk_go
            call bank_call
            jr .show2
.look:      xor a                           ; no one: a chest, a locked door, or nothing there
            ld [t_tab], a                   ;   (0F/CD85: system messages; no event or battle from
            ld [t_ev], a                    ;   a talk before)
            ld [t_btl], a
            call fld_chest
            ld [t_res], a
.show:
.show2:     ld a, 1
            ld [f_frz], a
            ld a, UI_BANK
            ld hl, dlg_req
            call bank_call
            ld a, [t_tab]                   ; people < $60 with nothing else to do: Ask / Learn /
            cp 1                            ;   Items (FF2's 0E/9145)
            jr nz, .nk
            ld a, [t_ev]
            ld hl, t_btl
            or [hl]
            jr nz, .nk
            ld a, UI_BANK
            ld hl, talk_ui
            call bank_call
.nk:        ld a, [t_ev]                    ; an event (0F/C6F4), a battle (0E/98E1)
            and a
            call nz, ev_init
            ld a, [t_btl]
            and a
            jr z, .nb
            ld a, [t_bid]
            ld [f_btl], a
            ld a, 1
            ld [f_bgo], a
            ld a, $20
            ld [f_p44], a
.nb:
            ld a, UI_BANK
            ld hl, dlg_close
            call bank_call
            xor a
            ld [f_btn], a
            ld [f_frz], a
            ret

; ---- the field's map and tile properties parked in cartridge RAM ($B900-$BDFF, bank 0) while code
; that shares their RAM runs over the map (the shop's Equip-it-now comparisons use $D800, the field's
; tile properties: without this, a step after buying read stray triggers and ran random story events)
FPARK      = $B900          ; (tprop $D800-$D8FF, then fmap $D900-$DCFF: one block)
fld_park:   ld hl, tprop
            ld de, FPARK
            jr fld_pk
fld_unpark: ld hl, FPARK
            ld de, tprop
fld_pk:     ld a, $0A                       ; (cartridge RAM on only while copying)
            ld [$0000], a
            xor a
            ld [$4000], a
            ld bc, 256 + 1024
            call memcpy
            xor a
            ld [$0000], a
            ret

; ---- the person whose cell (by their sub position) is f_tx, f_ty (0F/CCDE) -> HL, carry; they turn
; to the party unless their flags say not ($20)
npc_find:   ld hl, npc
            ld b, NPC_N
.l:         ld a, [hl]
            and a
            jr z, .n
            push hl
            ld a, l                         ; x + (sub x >= 8)
            or 6
            ld l, a
            ld c, 0
            ld a, [hl]
            cp 8
            jr c, .x0
            inc c
.x0:        ld a, l
            and $F0
            or 4
            ld l, a
            ld a, [hl]
            add a, c
            and $3F
            ld c, a
            ld a, [f_tx]
            cp c
            jr nz, .np
            ld a, l                         ; y + (sub y >= 8)
            or 7
            ld l, a
            ld c, 0
            ld a, [hl]
            cp 8
            jr c, .y0
            inc c
.y0:        ld a, l
            and $F0
            or 5
            ld l, a
            ld a, [hl]
            add a, c
            and $3F
            ld c, a
            ld a, [f_ty]
            cp c
            jr nz, .np
            pop hl
            push hl
            inc hl
            ld a, [hl]
            pop hl
            and $20
            jr nz, .f
            ld a, l
            or $0D
            ld l, a
            set 7, [hl]
            ld a, l
            and $F0
            ld l, a
.f:         scf
            ret
.np:        pop hl
.n:         ld a, l
            add a, 16
            ld l, a
            dec b
            jr nz, .l
            and a
            ret

; ---- the door's noise (0F/D05F: $400C = $0C, $400E = $0E, $400F = $30) through the output layer
door_snd:   di
            ld l, $0C
            ld a, $0C
            call aw
            ld l, $0E
            ld a, $0E
            call aw
            ld l, $0F
            ld a, $30
            call aw
            ei
            ret

; ---- event switches: A = switch: set / clear ($6040 + A / 8, bit A & 7)
ev_set:     call ev_addr
            or [hl]
            ld [hl], a
            ret
ev_clr:     call ev_addr
            cpl
            and [hl]
            ld [hl], a
            ret
ev_addr:    ld b, a                         ; -> HL = the byte, A = the bit's mask
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and $1F
            add a, $40
            ld l, a
            ld h, high(save_page)
            ld a, 1
            inc c
.s:         dec c
            ret z
            add a, a
            jr .s

; ---- A = item into the first free bag slot (0E/9873); carry when the bag is full. Key items (< $10)
; set their switch ($601A + item / 8) and play song 7
item_add:   ld c, a
            ld hl, save_page + $60
            ld b, 32
.l:         ld a, [hl]
            and a
            jr z, .put
            inc hl
            dec b
            jr nz, .l
            scf
            ret
.put:       ld [hl], c
            ld a, c
            cp $10
            jr nc, .ok
            and 7
            ld b, a
            ld a, c
            rrca
            rrca
            rrca
            and $1F
            add a, $1A
            ld l, a
            ld h, high(save_page)
            ld a, 1
            inc b
.s:         dec b
            jr z, .set
            add a, a
            jr .s
.set:       or [hl]
            ld [hl], a
            ld a, $47
            ld [MZ + $E0], a
.ok:        and a
            ret

; ---- what is ahead when no one is (0F/CD85) -> A = the system message: a chest opened (FF2's
; give treasure 0F/EF48: an item, gil, or a monster), "You need a key" ($30), else nothing (0)
fld_chest:  call fld_props
            ld a, [f_p44]
            and $30
            cp $10
            jr z, .chest
            cp $30
            ld a, 0
            ret nz
            ld a, 4
            ret
.chest:     ld a, [f_p45]
            ld [t_treas], a
            ld a, [f_props]                 ; gil chests (the map's byte 0 bit 7)
            bit 7, a
            jr nz, .gil
            ld a, [f_p45]                   ; an item (00/8C00)
            ld e, a
            ld d, 0
            ld hl, FD_TREAS
            add hl, de
            ld a, [hl]
            ld [t_item], a
            call item_add
            ld a, 3                         ; ("carrying too much": the chest stays shut)
            ret c
            ld a, [f_p45]
            cp $E0
            jr c, .it
            and $1F                         ; a monster in it (battle 0 too: 0F/EF6F)
            ld [t_bid], a
            ld a, 1
            ld [t_btl], a
            call .open
            ld a, $4C
            ret
.it:        ld a, [t_item]
            cp $0F
            jr c, .key
            cp $60
            jr z, .key
            ld a, $48
            jr .song
.key:       ld a, $47
.song:      ld [MZ + $E0], a
            call .open
            ld a, 1
            ret
.gil:       ld a, [f_p45]                   ; gil: the price table's entry (0E/8000)
            ld l, a
            ld h, 0
            add hl, hl
            ld de, FD_PRICE
            add hl, de
            ld a, [hl+]
            ld [t_gil], a
            ld c, a
            ld a, [hl]
            ld [t_gil + 1], a
            ld b, a
            ld hl, save_page + $1C          ; + gil, at most 9 999 999 (0F/EFCF)
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            cp $98
            jr c, .g
            ld a, $98
            ld [hl-], a
            ld a, $96
            ld [hl-], a
            ld [hl], $7F
.g:         ld a, $48
            ld [MZ + $E0], a
            call .open
            ld a, 2
            ret
.open:      ld a, [f_p45]                   ; the treasure switch cleared, the chest drawn open
            call tr_clr
            ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            ld c, a
            call map_mt
            ld [hl], $7F
            ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            ld c, a
            ld d, 1
            ld e, 1
            jp strip
; A = treasure: its switch ($6020 + A / 8, bit A & 7) cleared
tr_clr:     call ev_addr
            push af
            ld a, l
            sub $20                         ; (ev_addr: $6040 based)
            ld l, a
            pop af
            cpl
            and [hl]
            ld [hl], a
            ret

; ---- a door opening (0F/CF87, 0F/D02B): the cell above it gets the door's top (metatile 128),
; the door cell its open half (129)
door_open:  ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            dec a
            and $3F
            ld c, a
            ld a, 128
            call strip_one
            ld a, [f_tx]
            ld b, a
            ld a, [f_ty]
            ld c, a
            ld a, 129
            ; fall through
; one metatile A (the tile set's corner table) drawn at (B, C)
strip_one:  ld [f_vmt], a
            ld a, [f_cbank]
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld hl, f_strip
            call strip_cell
            ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            xor a
            ld [f_vmt], a
            ld a, 1
            jp strip_send

; ---- Z: f_face is one direction (1, 2, 4 or 8), as a load keeps it
face_ok:    ld a, [f_face]
            and a
            jr z, .no
            cp $10
            jr nc, .no
            ld b, a
            dec a
            and b
            ret
.no:        or 1
            ret

; ---- the world map (0F/C832): its tile properties, tile set, palettes, the party, the view, song 4
wld_load:   ld a, $FF                       ; (a Super Game Boy: the world's colours)
            call sgb_map
            call fcall                      ; (back from the menus: the world's VRAM put back,
            db OL_BANK                      ;   ol.s fs_rest; its water's step and lists kept)
            dw fs_rest
            ldh a, [fs_did]
            and a
            jr nz, .wk
            xor a
            ld [wa_t], a                    ; (the water: the tile set's pictures are step 0)
            ld [wa_sp], a
            ld [wa_sp + 1], a
            ld [wa_rp], a
            ld [wa_rp + 1], a
.wk:        xor a
            ld [f_spd], a
            ld [f_sx], a
            ld [f_sy], a
            ld [f_vs], a
            dec a
            ld [f_wtop], a
            ld hl, npc                      ; (no people)
            ld bc, 16 * NPC_N
            xor a
            call memset
            ld a, [f_veh]
            and a
            jr nz, .v
            inc a
            ld [f_veh], a
.v:         ld a, W_BANK                    ; tile properties (00/8000)
            ld hl, W_PROPS
            ld de, tprop
            ld bc, 256
            call far_copy
            call fcall                      ; (FF2's swaps by the story's switches: evx.s)
            db EVX_BANK
            dw w_swaps
            ld a, W_BANK                    ; the tile set: the Color's or the plain Game Boy's
            ld [f_cbank], a
            ldh a, [is_cgb]
            and a
            ld a, W_CGB
            jr nz, .c
            ld a, W_DMG
.c:         ld [f_caddr], a
            ldh a, [fs_did]
            and a
            jr nz, .tk
            ld a, W_BANK                    ; tiles (GB format at + $400)
            ld [rombank], a
            ld [MBC5_BANKL], a
            ld a, [f_caddr]
            ld h, a
            ld l, 0
            push hl
            ld de, 556
            add hl, de
            ld a, [hl]
            ld [f_ntile], a
            ld b, a
            pop hl
            inc h                           ; (the GB tiles at + $500)
            inc h
            inc h
            inc h
            inc h
            ld de, $9000
.t:         push bc
            ld a, d
            cp $98
            jr nz, .t1
            ld d, $88
.t1:        push hl
            push de
            ld de, f_strip
            ld bc, 16
            call memcpy
            pop de
            push de
            ld hl, f_strip
            ld bc, 16
            call vram_copy
            pop de
            ld hl, 16
            add hl, de
            ld d, h
            ld e, l
            pop hl
            ld bc, 16
            add hl, bc
            pop bc
            dec b
            jr nz, .t
.tk:        ld a, FD_BANK
            ld [rombank], a
            ld [MBC5_BANKL], a
            call fld_gfx_spr                ; the party, the hand
            call fcall                      ; (the vehicles' graphics)
            db VEH_BANK
            dw veh_gfx
            xor a                           ; palettes: the generic map palette (no map's own)
            ld [f_props + 1], a
            ld [f_props + 2], a
            ld [f_props + 3], a
            ld [f_props + 4], a
            ld [f_props + 5], a
            call fld_pal_w
            call face_ok                    ; (the facing kept, as on the maps)
            jr z, .fk
            ld a, 4
            ld [f_face], a
.fk:
            xor a
            ld [f_p43], a
            ld [f_p44], a
            ld [f_p45], a
            ld a, [f_x]
            add a, 7
            ld [f_mx], a
            ld a, [f_y]
            add a, 7
            ld [f_my], a
            ldh a, [fs_did]
            and a
            call z, fld_drawall
            xor a
            ldh [fs_did], a
            call fld_cam
            xor a
            ld [f_btn], a
            ld a, $44                       ; song 4 (0F/C88A)
            ld [MZ + $E0], a
            call fld_sprites
            jp fld_fadein

; ==== FF2's event scripts (0F/C6F4, 0F/DB5C, 03/A06C, 03/AD48, 03/B4F7): one command a frame while
; the party stands still; the scripts are FF2's bank 13 as it is (EV_BANK)
; A = event: its script (0D/BFC0 + 2 A)
ev_init:    add a, a
            ld l, a
            ld h, high($BFC0 - $4000)
            ld a, l
            add a, low($BFC0 - $4000)
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, EV_BANK
            call far_byte
            ld c, a
            inc hl
            ld a, EV_BANK
            call far_byte
            sub $40                         ; ($8000 -> $4000)
            ld [ev_ptr + 1], a
            ld a, c
            ld [ev_ptr], a
            ld a, 1
            ld [f_ev], a
            xor a
            ld [ev_rep], a
            ld [ev_wfl], a
            ld [ev_dir], a
            ret

; the script's byte at ev_ptr + C -> A
ev_byte:    ld a, [ev_ptr]
            add a, c
            ld l, a
            ld a, [ev_ptr + 1]
            adc a, 0
            ld h, a
            ld a, EV_BANK
            jp far_byte
; ev_ptr += A (signed)
ev_adv:     ld c, a
            ld b, 0
            bit 7, a
            jr z, .p
            dec b
.p:         ld a, [ev_ptr]
            ld l, a
            ld a, [ev_ptr + 1]
            ld h, a
            add hl, bc
            ld a, l
            ld [ev_ptr], a
            ld a, h
            ld [ev_ptr + 1], a
            ret
; the repeat counter: counted down, or the pointer moved past a 1-byte command
ev_next1:   ld a, [ev_rep]
            and a
            jr z, .a
            dec a
            ld [ev_rep], a
            ret
.a:         ld a, 1
            jr ev_adv

ev_step:    ld a, [f_ev]                    ; (the pressed direction is cleared as FF2's 03/A006 does,
            cp 1                            ;   when a command runs: not on a $F9 frame, where the
            jr z, .s                        ;   party keeps walking a step more, as on the NES)
            xor a
            ld [ev_dir], a
            ld a, [f_ev]
            cp 1
            ret c
            call fcall                      ; (event types 2-6: evx.s)
            db EVX_BANK
            dw ev_type
            ret
.s:
            ld a, [ev_rep]
            and a
            jr nz, .run
            ld c, 0
            call ev_byte
            cp $F9
            jr nz, .cmd
            ld c, 1                         ; $F9: the command before again, count - 1 more times
            call ev_byte
            dec a
            ld [ev_rep], a
            ld a, 2
            jp ev_adv
.cmd:       ld [ev_cmd], a
            ld c, 1
            call ev_byte
            ld [ev_par], a
.run:       xor a
            ld [ev_dir], a
            ld a, [ev_cmd]
            cp $C0
            jp c, ev_npc
            cp $D0
            jr c, ev_player
            cp $E0
            jr c, ev_bit
            cp $F0
            jp c, ev_eX
            jp ev_fX

; $C0-$CF: the party (03/A07F): press a direction, face, A / B / Start / Select, stop
ev_player:  call ev_next1
            ld a, [ev_cmd]
            and $0F
            cp 4
            jr nc, .f
            ld e, a                         ; (pressed as the joypad's bits: right, left, down,
            ld d, 0                         ;   up = FF2's $C0-$C3; fld_input reads pad bits)
            ld hl, .pad
            add hl, de
            ld a, [hl]
            ld [ev_dir], a
            ret
.pad:       db $10, $20, $80, $40
.f:         cp 8
            jr nc, .b
            and 3
            call ev_dirs
            ld [f_face], a
            ret
.b:         ld b, $01
            cp 8
            jr z, .p
            ld b, $02
            cp 9
            jr z, .p
            ld b, $08
            cp $0A
            jr z, .p
            ld b, $04
            cp $0B
            jr z, .p
            cp $0F
            ret nz
            xor a
            ld [ev_dir], a
            ret
.p:         ld a, [f_btn]
            or b
            ld [f_btn], a
            ret
ev_dirs:    ld e, a                         ; 0-3 -> 1 right, 2 left, 4 down, 8 up
            ld a, 1
            inc e
.s:         dec e
            ret z
            add a, a
            jr .s

; $D0-$DF: a bit of $6012-$6013 toggled (03/B4F7)
ev_bit:     ld a, 1
            call ev_adv
            ld a, [ev_cmd]
            and $0F
            ld b, a
            and 7
            ld c, a
            ld a, b
            rrca
            rrca
            rrca
            and 1
            add a, $12
            ld l, a
            ld h, high(save_page)
            ld a, 1
            inc c
.s:         dec c
            jr z, .t
            add a, a
            jr .s
.t:         xor [hl]
            ld [hl], a
            ret

; $00-$BF: person cmd >> 4 (03/AD48): move, face, show, start / stop animating, hide; waits while
; they move
ev_npc:     ld a, [ev_cmd]
            and $F0
            ld l, a
            ld h, high(npc)
            ld a, l
            or $0C
            ld l, a
            ld a, [hl]
            and a
            ret nz                          ; (still moving)
            ld a, l
            and $F0
            ld l, a
            push hl
            call ev_next1
            pop hl
            ld a, [ev_cmd]
            and $0F
            cp 4
            jr nc, .f
            push af                         ; move (03/AFD2) from their destination cell
            inc hl
            inc hl
            ld a, [hl+]
            ld [f_tx], a
            ld a, [hl-]
            ld [f_ty], a
            dec hl
            dec hl
            pop af
            jp npc_move
.f:         cp 8
            jr nc, .s
.face:      and 3                           ; face: their frames (03/ADC2)
            swap a
            ld b, a
            ld a, l
            or $0E
            ld l, a
            ld [hl], b
            ret
.s:         cp $0C
            jr nc, .an
            push af                         ; show and face
            ld a, l
            or $0A
            ld l, a
            ld a, [hl]
            ld b, a
            ld a, l
            and $F0
            ld l, a
            ld [hl], b
            pop af
            jr .face
.an:        jr nz, .st
            inc hl                          ; $C: start animating (flags | $40)
            set 6, [hl]
            ret
.st:        cp $0D
            jr nz, .hide
            inc hl                          ; $D: stop (flags & $A0)
            ld a, [hl]
            and $A0
            ld [hl], a
            ret
.hide:      ld [hl], 0                      ; $E, $F: hide
            ret

; $E0-$EF (03/B545): shake, animations, flash, credits, palette filters, guests
ev_eX:      ld a, 1
            call ev_adv
            ld a, [ev_cmd]
            and $0F
            jr z, ev_shake
            cp 6
            jr z, ev_flash
            cp $0A
            jr c, .n
            cp $0D
            jr nc, .g
            ld a, TALK_BANK                 ; $EA-$EC: the kept guest back (the swap)
            ld hl, guest_swap
            jp bank_call
.g:         jr nz, .leon
            ld a, TALK_BANK                 ; $ED: Leila joins (the guest kept first)
            ld hl, guest_save
            call bank_call
            ld a, 7
            jr .load
.leon:      cp $0E
            jr nz, .rm
            ld a, 9                         ; $EE: Leon joins
.load:      ld [ev_par], a
            ld a, TALK_BANK
            ld hl, guest_ld2
            jp bank_call
.rm:        cp $0F
            ret nz
            ld a, $80                       ; $EF: the guest leaves; rows checked (0F/F2C8)
            ld [save_page + $2F5], a
            jp rows_fix
.n:         cp 7                            ; $E7: the ending (0F/F34D)
            jr z, .end
            call fcall                      ; ($E1-$E5, $E8, $E9: evx.s)
            db EVX_BANK
            dw ev_cmdx
            ret
.end:
            call fld_fadeout
            call fld_hide
            xor a
            ld [scx_v], a
            ld [scy_v], a
            ld a, TITLE_BANK
            ld hl, t_ending
            jp bank_call
ev_shake:   ld b, 17                        ; (0F/B691: the view jerks 2 pixels, noise)
.l:         ld a, b
            and 2
            ld c, a
            ld a, [scx_v]
            push af
            xor c
            ld [scx_v], a
            push bc
            call wait_vbl
            ld l, $0C
            ld a, $08
            di
            call aw
            ld l, $0E
            ld a, $0E
            call aw
            ld l, $0F
            xor a
            call aw
            ei
            pop bc
            pop af
            ld [scx_v], a
            dec b
            jr nz, .l
            ret
ev_flash:   ld a, 1                         ; (03/B669: greyscale every other two frames: the
            ld [dmg_fx], a                  ;   palettes at their brightest on the Game Boy;
            ld b, 17                        ;   darkened on the plain Game Boy)
.l:         push bc
            ld a, b
            and 2
            ld a, 0
            jr z, .s
            ld a, 1
.s:         ld [fade_lv], a
            call pal_upd
            call wait_vbl
            pop bc
            dec b
            jr nz, .l
            xor a
            ld [fade_lv], a
            ld [dmg_fx], a
            jp pal_upd

; $F0-$FF (03/B51A)
ev_fX:      ld a, [ev_cmd]
            cp $FD
            ld a, 2
            jr c, .a
            dec a
.a:         call ev_adv
            ld a, [ev_cmd]
            and $0F
            jr nz, .n0
            ld a, [ev_par]                  ; $F0: event dialogue
            ld [ev_dlg], a
            ret
.n0:        cp 1
            jr nz, .n1
            ld b, $C0                       ; $F1: out to the world map
            jr .trig
.n1:        cp 2
            jr z, .ent
            cp 4
            jr nz, .n4
.ent:       ld b, $80                       ; $F2, $F4: an entrance
.trig:      ld a, [ev_par]
            ld [f_p45], a
            ld a, b
            ld [f_p44], a
            ret
.n4:        cp 3
            jr nz, .n3
            ld a, [ev_par]                  ; $F3: a battle
            ld [f_btl], a
            ld a, 1
            ld [f_bgo], a
            ld a, $20
            ld [f_p44], a
            ret
.n3:        cp 5
            jr nz, .n5
            ld a, [ev_par]                  ; $F5: a song
            ld [MZ + $E0], a
            ret
.n5:        cp 6
            jr nz, .n6
            ld a, [ev_par]                  ; $F6: a switch set
            jp ev_set
.n6:        cp 7
            jr nz, .n7
            ld a, [ev_par]                  ; $F7: a switch cleared
            jp ev_clr
.n7:        cp 8
            jr nz, .n8
            ld a, [ev_wfl]                  ; $F8: wait (the command again until counted out)
            and a
            jr nz, .w
            ld a, $80
            ld [ev_wfl], a
            ld a, [ev_par]
            ld [ev_wait], a
.w:         ld a, [ev_wait]
            sub 1
            ld [ev_wait], a
            jr nc, .back
            xor a
            ld [ev_wfl], a
            ret
.back:      ld a, -2
            jp ev_adv
.n8:        cp $0D
            jr nz, .nd
            ld a, $40                       ; $FD: back to the map before
            ld [f_p44], a
            ret
.nd:        cp $0E
            jr nz, .ne
            ld a, -1                        ; $FE: this command forever
            jp ev_adv
.ne:        cp $0F
            ret nz
            xor a                           ; $FF: the end
            ld [f_ev], a
            ret

; event dialogue (0F/E8AA): its text (table 3), the window closed after
ev_say:     ld a, [ev_dlg]
            and a
            ret z
            ld [t_res], a
            xor a
            ld [ev_dlg], a
            ld a, 3
            ld [t_tab], a
            ld a, 1
            ld [f_frz], a
            ld a, UI_BANK
            ld hl, dlg_req
            call bank_call
            ld a, UI_BANK
            ld hl, dlg_close
            call bank_call
            xor a
            ld [f_frz], a
            ret

; 0F/F2C8: someone in the front row (the guest counts unless leaving), else the first fit member
; goes there
rows_fix:   ld a, [save_page + $2F5]
            bit 7, a
            jr z, .g
            xor a
.g:         ld hl, save_page + $2B5
            or [hl]
            ld hl, save_page + $275
            or [hl]
            ld hl, save_page + $235
            or [hl]
            rrca
            ret c
            ld hl, save_page + $101
            ld de, save_page + $235
            ld b, 3
.l:         ld a, [hl]
            and $C0
            jr z, .set
            ld a, l
            add a, $40
            ld l, a
            ld a, e
            add a, $40
            ld e, a
            dec b
            jr nz, .l
            ld de, save_page + $2F5
.set:       ld a, 1
            ld [de], a
            ret

; ---- the world map's moving water (fdata.py world_water; FF1's sea, tools/gbn src/wanim.s): the copy
; lists in WA_CGB / WA_DMG, the routine at $7C00 in both (build.py copies it)
WA_HB = 48
wa_tick:    ldh a, [is_cgb]
            and a
            ld a, WA_DMG
            jr z, .d
            ld a, WA_CGB
.d:         ld hl, wa_run
            jp bank_call

section bank WA_CGB, $7C00
; a new step every 4 frames once the last one's lists are copied (none skipped: each holds only what
; changes); records copied while the V-Blank lasts (LY 144-151), the rest the next frame
wa_run:     ldh a, [rLCDC]
            bit 7, a
            ret z
            ld a, [f_wld]
            and a
            jr z, .town
            ld hl, wa_t                     ; (every frame counts; a step's start waits only while
            inc [hl]                        ;   the last one's copies are still pending)
            ld a, [hl]
            and 3
            jr nz, .copy
            ld a, [wa_sp]
            ld hl, wa_sp + 1
            or [hl]
            ld hl, wa_rp
            or [hl]
            inc hl
            or [hl]
            ld hl, wa_t
            jr z, .new
            dec [hl]
            jr .copy
.new:       ld a, [hl]                      ; s = (t / 4) & 63: the sea's list
            rrca
            rrca
            and 63
            ld c, a
            add a, a
            ld l, a
            ld h, $40
            set 7, l
            ld a, [hl+]
            ld [wa_sp], a
            ld a, [hl]
            ld [wa_sp + 1], a
            ld a, c                         ; the river's step r = ((s + 2) / 4) & 15, new when
            add a, 2                        ;   (s + 2) & 3 = 0
            ld b, a
            and 3
            jr nz, .copy
            ld a, b
            rrca
            rrca
            and 15
            add a, a
            add a, $40
            ld l, a
            ld h, $40
            ld a, [hl+]
            ld [wa_rp], a
            ld a, [hl]
            ld [wa_rp + 1], a
.copy:      ldh a, [is_cgb]
            and a
            jr z, .nv
            xor a
            ldh [rVBK], a
.nv:        ld a, WA_HB                     ; (bytes this frame may copy outside the V-Blank, two
            ld [wa_bud], a                  ;   an H-Blank, as strip_send: the field's own rows fit)
            ld hl, wa_sp
            call .list
            ret c
            ld hl, wa_rp
.list:      ld a, [hl+]                     ; the list at [HL] (0: none); C: out of time
            ld d, [hl]
            ld e, a
            or d
            ret z
            push hl
            ld h, d
            ld l, e
.rec:       ld a, [hl]                      ; (the end: a zero word)
            inc hl
            or [hl]
            dec hl
            jr z, .end0
            ld b, 8
            bit 0, [hl]
            jr z, .r8
            ld b, 16
.r8:        di                              ; (in the V-Blank: a record, under a line; not from
            ldh a, [rLY]                    ;   line 151, and with interrupts held: the music's
            sub 144                         ;   tick within one carried its end into drawing time,
            cp 7                            ;   lines 1 / 14, owner's Altea video 2026-12-03)
            jr c, .vb
            ei
            ld a, [wa_bud]                  ; (else in H-Blanks, while the budget lasts)
            sub b
            jr c, .late
            ld [wa_bud], a
            ld a, [hl+]
            and $FE
            ld e, a
            ld a, [hl+]
            ld d, a
            srl b
.hb:        di
.hw:        ldh a, [rSTAT]
            bit 1, a
            jr nz, .hw
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ei
            dec b
            jr nz, .hb
            jr .rec
.vb:        ld a, [hl+]
            and $FE
            ld e, a
            ld a, [hl+]
            ld d, a
.b8:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .b8
            ei
            jr .rec
.end0:      inc hl
            inc hl
.end:       pop hl                          ; (done: the pointer 0)
            xor a
            ld [hl-], a
            ld [hl], a
            ret
; a town's water (fdata.py town_water): the map's slot at TW_TAB + map ($FF: none); a band step when
; t & 7 = 4, its list TW_LIST + 1 KB slot + 32 (t / 8 & 31), once the last one is copied
.town:      ld a, [f_map]
            ld l, a
            ld h, high(TW_TAB)
            ld a, [hl]
            cp $FF
            ret z
            add a, a
            add a, a
            add a, high(TW_LIST)
            ld b, a                         ; B = the slot's high byte
            ld hl, wa_t
            inc [hl]
            ld a, [hl]
            and 7
            cp 4
            jr nz, .tc
            ld a, [wa_sp]
            ld c, a
            ld a, [wa_sp + 1]
            or c
            jr z, .tn
            dec [hl]                        ; (the last list still pending: this step waits)
            jr .tc
.tn:        ld a, [hl]                      ; (t / 8 & 31) * 32 = (t & $F8) * 4
            and $F8
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld a, h
            add a, b
            ld [wa_sp + 1], a
            ld a, l
            ld [wa_sp], a
.tc:        ldh a, [is_cgb]
            and a
            jr z, .tv
            xor a
            ldh [rVBK], a
.tv:        ld a, WA_HB
            ld [wa_bud], a
            ld hl, wa_sp
            jp .list
.late:      ld d, h                         ; (the rest next frame)
            ld e, l
            pop hl
            ld a, d
            ld [hl-], a
            ld [hl], e
            scf
            ret
