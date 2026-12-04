; FF2 native engine: the events that are not plain scripts (bank EVX_BANK). Our own code, FF2's rules
; and state changes from the everything8215/ff2 disassembly:
; - the world map's tiles by the story's switches when it loads (0F/D9A3: places revealed, sealed, the
;   palace of Pandaemonium standing): metatile swaps through w_remap (the strip drawer's lookup;
;   the sources are in the world's tile set, fdata.world_blob) and their tile properties;
; - the world map's special places (0F/C995, tiles with property bit 6): the crystal rod, the wyvern,
;   the Sunfire, FF2's script $16;
; - FF2's event types (03/A006): 2 the wyvern's flight (03/A4F5), 3 the crystal rod (03/A46B), 4 the
;   airship taxi flying to its destination (03/A0E3), 5 the Dreadnought exploding (03/A71B, 03/A1CE),
;   6 the Dreadnought taking the airship (03/A62F);
; - script commands $E1 (the Dreadnought's launch, 03/A5B8), $E2 (it explodes), $E3 / $E8 (the map's
;   colours filtered red / blue, 0F/DCE3), $E4 (people dancing), $E5 (Pandaemonium rising, 03/B398),
;   $E9 (Leviathan's waves, 03/A27D).
; The animations are shorter Game Boy ones (flashes, shakes, FF2's noise); every state change is
; FF2's.

section bank EVX_BANK, $4000
; ---- 0F/D9A3: the swaps (tprop holds the world's properties already)
w_swaps:    ld hl, w_remap
            xor a
.id:        ld [hl+], a
            inc a
            cp $80
            jr nz, .id
            ld a, [save_page + $12]
            ld c, a
            bit 1, c
            jr z, .a
            ld a, $EA
            call w_seal
            ld a, $EC
            call w_seal
.a:         bit 2, c
            ld de, $6434
            call nz, w_swap
            bit 4, c
            ld de, $7A34
            call nz, w_swap
            bit 5, c
            ld de, $7234
            call nz, w_swap
            bit 6, c
            ld de, $7C69
            call nz, w_swap
            bit 7, c
            ld de, $7D69
            call nz, w_swap
            ld a, [save_page + $13]
            ld c, a
            bit 0, c
            ld de, $7E69
            call nz, w_swap
            bit 1, c
            ld de, $7F69
            call nz, w_swap
            bit 4, c
            ld de, $7934
            call nz, w_swap
            bit 5, c
            jr z, .b
            ld a, $F6
            call w_seal
.b:         bit 2, c
            ret z
            ld de, $3B51
            call w_swap
            ld de, $3C52
            call w_swap
            ld de, $3D53
            call w_swap
            ld de, $3E54
            call w_swap
            ld de, $7765
            call w_swap
            ld de, $7866
            jp w_swap
; tprop + A (a byte offset, 0F/DA52) = $0F: nothing passes
w_seal:     ld l, a
            ld h, high(tprop)
            ld [hl], $0F
            ret
; metatile D drawn as E, with E's properties (0F/DA5E); keeps BC
w_swap:     ld h, high(w_remap)
            ld l, d
            ld [hl], e
            ld a, e
            add a, a
            ld l, a
            ld h, high(tprop)
            ld a, [hl+]
            ld b, [hl]
            push af
            ld a, d
            add a, a
            ld l, a
            pop af
            ld [hl+], a
            ld [hl], b                      ; (B clobbered: C keeps the switches)
            ret

; ---- 0F/C995: a special place on the world map (A = its id, f_p45); not during an event
w_special:  ld b, a
            ld a, [f_ev]
            and a
            ret nz
            ld a, b
            and a
            jr nz, .n0
            ld a, [save_page + $1B]         ; 0: the crystal rod and switch $6043 bit 1: FF2's
            and $20                         ;   script $16 (nobody standing: the leader revived)
            ret z
            ld a, [save_page + $43]
            and 2
            ret z
            call w_alive
            jr c, .s16
            ld a, [save_page + $101]
            and $1F
            ld [save_page + $101], a
.s16:       ld a, $16
            jp ev_init
.n0:        cp 1
            jr nz, .n1
            ld a, [save_page + $1B]         ; 1: the crystal rod: event 3
            and $20
            ret z
            ld a, 3
            ld [f_ev], a
            ret
.n1:        cp 3
            jr nz, .n3
            ld a, [save_page + $12]         ; 3: the wyvern: event 2
            and 4
            ret nz
            ld a, [save_page + $1B]
            and $40
            ret z
            ld a, 2
            ld [f_ev], a
            ret
.n3:        cp 4
            ret nz
            ld a, [save_page + $1B]         ; 4: the Sunfire: metatile $79 back as it was, event 6
            and 1
            ret z
            ld a, [save_page + $13]
            and $10
            ret z
            ld a, [save_page + $47]
            and 2
            ret z
            ld a, [save_page + $13]
            and $EF
            or $80
            ld [save_page + $13], a
            ld a, $79
            ld [w_remap + $79], a
            ld a, W_BANK
            ld hl, W_PROPS + $F2
            call far_byte
            ld [tprop + $F2], a
            ld a, W_BANK
            ld hl, W_PROPS + $F3
            call far_byte
            ld [tprop + $F3], a
            call fld_redrawall
            ld a, 6
            ld [f_ev], a
            ret
; carry: a main character stands (0F/F308: the three, not dead, stone or toad)
w_alive:    ld hl, save_page + $101
            ld b, 3
.l:         ld a, [hl]
            and $E0
            jr z, .y
            ld a, l
            add a, $40
            ld l, a
            jr nc, .n
            inc h
.n:         dec b
            jr nz, .l
            and a
            ret
.y:         scf
            ret

; ---- 0F/CC30: a trigger tile on a normal map (f_p45 its type; not during an event): 0-2 nothing;
; 3 event 3 while switch 1 is clear; 4 event 4 with key item $601A bit 6 while switch $37 is clear;
; 5 event 5 when switches 3 and $20 are set; 6 event 6 when switch $28 is set (4, 5: nobody
; standing, the leader revived); 7 up: event $45
trig_tile:  ld a, [f_p45]
            cp 7
            jr nc, .go
            cp 3
            ret c
            jr nz, .n3
            ld a, 1
            call ev_sw
            and a
            ret nz
            jr .go
.n3:        cp 4
            jr nz, .n4
            ld a, [save_page + $1A]
            and $40
            ret z
            ld a, $37
            call ev_sw
            and a
            ret nz
            jr .rv
.n4:        cp 5
            jr nz, .n5
            ld a, 3
            call ev_sw
            and a
            ret z
            ld a, $20
            call ev_sw
            and a
            ret z
            jr .rv
.n5:        ld a, $28                       ; 6
            call ev_sw
            and a
            ret z
            jr .go
.rv:        call w_alive
            jr c, .go
            ld a, [save_page + $101]
            and $1F
            ld [save_page + $101], a
.go:        ld a, [f_p45]
            jp ev_init

; ---- the event types (f_ev 2-6), from ev_step (ev_dir cleared)
ev_type:    ld a, [f_ev]
            cp 4
            jr z, ev_taxi
            cp 2
            jr z, ev_wyvern
            cp 3
            jr z, ev_rod
            cp 5
            jp z, ev_boom
            cp 6
            jp z, ev_dock
            xor a
            ld [f_ev], a
            ret
; 4 (03/A0E3): the airship taxi: right / left to the destination's column, then up / down to its
; row; there, A (0F/C785 lands it)
ev_taxi:    ld a, [f_x]
            add a, 7
            ld hl, save_page + $2FC
            cp [hl]
            jr z, .y
            ld b, $10
            jr c, .d
            ld b, $20
            jr .d
.y:         ld a, [f_y]
            add a, 7
            ld hl, save_page + $2FD
            cp [hl]
            jr z, .at
            ld b, $80
            jr c, .d
            ld b, $40
.d:         ld a, b
            ld [ev_dir], a
            ret
.at:        xor a
            ld [f_ev], a
            ld a, [f_btn]
            or 1
            ld [f_btn], a
            ret
; 2 (03/A4F5): the wyvern carries the party off: then entrance $62BD
ev_wyvern:  ld b, 3
.l:         push bc
            call ev_flash
            pop bc
            dec b
            jr nz, .l
            xor a
            ld [f_ev], a
            ld a, [save_page + $2BD]
            ld [f_p45], a
            ld a, $80
            ld [f_p44], a
            ret
; 3 (03/A46B): the crystal rod: the screen flickers, then metatile $68 is a way in and the party
; steps up into it
ev_rod:     ld b, 8
.l:         push bc
            call ev_flash
            call ev_shake
            pop bc
            dec b
            jr nz, .l
            xor a
            ld [f_ev], a
            ld a, $80
            ld [tprop + $D0], a
            ld a, $40
            ld [ev_dir], a
            ret
; 5 (03/A71B, 03/A1CE): the Dreadnought explodes; the party escapes in the airship, which flies them
; to Altair as the taxi does
ev_boom:    ld b, 6
.l:         push bc
            call ev_shake
            call ev_flash
            pop bc
            dec b
            jr nz, .l
            xor a
            ld [save_page + $14], a         ; (gone)
            ld a, 2
            ld [save_page + 4], a
            ld a, [save_page + $238]
            ld [save_page + $2FC], a
            ld a, [save_page + $239]
            ld [save_page + $2FD], a
            ld a, 8
            ld [f_veh], a
            ld a, 4
            ld [f_ev], a
            jp fld_vehgfx
; 6 (03/A62F): the Dreadnought takes the airship and lands at its dock
ev_dock:    ld b, 4
.l:         push bc
            call ev_shake
            pop bc
            dec b
            jr nz, .l
            xor a
            ld [save_page + 4], a
            ld [f_ev], a
            ld a, 1
            ld [save_page + $14], a
            ld a, [save_page + $23A]
            ld [save_page + $15], a
            ld a, [save_page + $23B]
            ld [save_page + $16], a
            jp fld_vehgfx

; ---- script commands $E1-$E9 not in bank 0 (A = the low nibble)
ev_cmdx:    cp 1
            jr nz, .n1
            ld b, 4                         ; $E1: the Dreadnought launches (03/A5B8): gone from the
.l1:        push bc                         ;   world map, the script ends
            call ev_shake
            pop bc
            dec b
            jr nz, .l1
            xor a
            ld [save_page + $14], a
            ld [f_ev], a
            ret
.n1:        cp 2
            jr nz, .n2
            ld a, $40                       ; $E2: out to the map before, then event 5
            ld [f_p44], a
            ld a, 5
            ld [f_ev], a
            ret
.n2:        cp 3
            jr z, ev_tint
            cp 8
            jr z, ev_night
            cp 4
            jr nz, .n4
            ld b, 64                        ; $E4: people dance (03/AD28): they move a while
.l4:        push bc
            call wait_frame
            call fld_spr_fd
            pop bc
            dec b
            jr nz, .l4
            ret
.n4:        cp 5
            jr nz, .n5
            ld b, 8                         ; $E5: Pandaemonium rises (03/B398): switch $6013 bit 2,
.l5:        push bc                         ;   the world's tiles again
            call ev_shake
            pop bc
            dec b
            jr nz, .l5
            ld a, [save_page + $13]
            or 4
            ld [save_page + $13], a
            call w_swaps
            jp fld_redrawall
.n5:        cp 9
            ret nz
            ld b, 6                         ; $E9: Leviathan's waves (03/A27D)
.l9:        push bc
            call ev_flash
            call ev_shake
            pop bc
            dec b
            jr nz, .l9
            ret
; $E8: the inn's night (its only use, event $14, the party in bed): the screen fades to black, a
; pause, back in FF2's blue; then the party gets up and leaves (owner 2026-12-04: the night came
; before the walk to the bed, nothing happened in it)
ev_night:   ld a, [fade_lv]
.o:         inc a
            push af
            ld [fade_lv], a
            call pal_upd
            ld b, 4
            call ev_vb
            pop af
            cp 4
            jr c, .o
            ld b, 60
            call ev_vb
            ld a, 8
            call ev_tint
            ld a, 3
.i:         push af
            ld [fade_lv], a
            call pal_upd
            ld b, 4
            call ev_vb
            pop af
            dec a
            cp $FF
            jr nz, .i
            ret
; B V-Blanks
ev_vb:      push bc
            call wait_vbl
            pop bc
            dec b
            jr nz, ev_vb
            ret
; $E3 red, $E8 blue (0F/DCE3): the map's colours (BG palettes 0-3) as shades of red / blue on the
; Color, until the map loads again; the plain Game Boy: its shades stay
ev_tint:    ld [f_tmp], a
            ldh a, [is_cgb]
            and a
            ret z
            ld hl, pal_buf
            ld b, 16
.c:         push bc
            ld a, [hl+]                     ; RGB555 -> L = (r + 2 g + b) / 4
            ld e, a
            ld a, [hl-]
            ld d, a
            ld a, e
            and $1F
            ld c, a
            ld a, d
            and 3
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, e
            swap a
            srl a
            and 7
            or b
            add a, a
            add a, c
            ld c, a
            ld a, d
            srl a
            srl a
            and $1F
            add a, c
            srl a
            srl a
            ld c, a                         ; (C = L, B = L / 4)
            srl a
            srl a
            ld b, a
            ld a, [f_tmp]
            cp 3
            jr nz, .bl
            ld e, c                         ; red: (L, L / 4, L / 4)
            ld d, b
            jr .pk
.bl:        ld e, b                         ; blue: (L / 4, L / 4, L)
            ld d, c
.pk:        ld a, b                         ; lo = r | (g & 7) << 5, hi = g >> 3 | b << 2
            and 7
            swap a
            add a, a
            or e
            ld [hl+], a
            ld a, d
            add a, a
            add a, a
            ld d, a
            ld a, b
            srl a
            srl a
            srl a
            or d
            ld [hl+], a
            pop bc
            dec b
            jr nz, .c
            jp pal_upd
