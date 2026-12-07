; ---- the airships' lift-off and landing (bank CODE9, from vehx.s's stubs va_lift / va_land / va_dive
; and veh.s veh_surf): FF3 3E/D697-D81D, 3D/BEB7
; B = FF3's sprite y ($8A)
; 3E/D6A7 (boarding, surfacing): underwater the Nautilus rises out of sight (3E/D697: a pixel a frame,
; $5F to $10); else the Enterprise turns from the ship into the airship (3E/D77D) and rises from y $68,
; the others from $6F, to $5F - a pixel every other frame; then faces left (3E/D6CF)
va_liftx:    ld a, 16                        ; (the guest's slots hidden)
            ld [npc_oam0], a
            ld a, [cur_world]
            cp 4
            jr c, .air
            ld b, $5F
.s:         push bc
            call va_frame
            pop bc
            dec b
            ld a, b
            cp $10
            jr nc, .s
            jr va_hide
.air:       ld b, $6F
            ld a, [VEH]
            cp 4
            jr nz, va_rise
            ld c, 0                         ; (3E/D77D: frames 0-127)
.t:         push bc
            call va_turn
            pop bc
            inc c
            bit 7, c
            jr z, .t
            ld b, $68
va_rise:    push bc                         ; (3E/D6BE)
            call va_frame
            pop bc
            ld a, [fcnt]
            rrca
            jp c, va_rise
            dec b
            ld a, b
            cp $5F
            jr nc, va_rise
            ld a, 2
            ld [facing], a
            ret
; 3E/D710 the landing: down from y $5F to $70 (the Enterprise to $68, then it turns into the ship,
; 3E/D789, facing left), facing right; carry: no landing - up again (3E/D6BE)
va_landx:    push af
            ld a, 16
            ld [npc_oam0], a
            ld b, $5F
.l:         push bc
            call va_frame
            pop bc
            ld a, [fcnt]
            rrca
            jr c, .l
            inc b
            ld c, $70
            ld a, [VEH]
            cp 4
            jr nz, .c
            ld c, $68
.c:         ld a, b
            cp c
            jr c, .l
            pop af
            jp c, va_rise
            ld a, [VEH]
            cp 4
            ld a, 1
            jr nz, .f
            ld c, $7F                       ; (3E/D789: frames 127-0)
.t:         push bc
            call va_turn
            pop bc
            dec c
            bit 7, c
            jr z, .t
            ld a, 2
.f:         ld [facing], a
            ret
; 3E/D6F2 the Nautilus diving: down from y $5F to $70 into the splash (3E/BEB7), a pixel every
; other frame
va_divex:    ld a, 16
            ld [npc_oam0], a
            ld b, $5F
.l:         push bc
            call va_frame
            call va_splash
            pop bc
            ld a, [fcnt]
            rrca
            jr c, .l
            inc b
            ld a, b
            cp $70
            jr c, .l
; (3E/C79E: the party and the guest hidden for the other world's load, $7E = $C0; shown by the play
; that follows, 3E/C165) - the craft and its splash / shadow out of OAM slots 0-9
va_hide:    ld hl, oam_buf
            ld b, 40
            xor a
.h:         ld [hl+], a
            dec b
            jr nz, .h
            ret
; 3E/C18A after surfacing, world 3 loaded (veh.s veh_surf): up from the sea, sounds $52 / $27
va_upw:     ld a, $D2
            ld [S49], a
            ld b, $6F
            ld c, $60
            call va_up
            ld a, $A7
            ld [S49], a
            ret
; 3E/D6D4 up from the sea after surfacing: B = from ($6F), C = to ($60), out of the splash
va_up:      ld a, 16
            ld [npc_oam0], a
.l:         push bc
            call va_frame
            call va_splash
            pop bc
            ld a, [fcnt]
            rrca
            jr c, .l
            dec b
            ld a, b
            cp c
            jr nc, .l
            ret

; 3E/D73E a frame of it: the airship (tiles $68, frame $10 + the animation by fcnt bit 3) at y B, its
; shadow, the world map's other sprites
va_frame:   push bc
            call wa_vbl
            call npc_frame                  ; (fcnt; the sprites from slot 4 hidden)
            pop bc
            push bc
            ld a, [fcnt]
            and 8
            or $10
            ld e, a
            ld a, $68
.dr:        push af
            ld a, b
            add a, PY0 + 16 - $6F
            ld c, a
            ld b, PX0 + 8
            pop af
            ld hl, oam_buf
            call veh_spr
            call veh_sh
            call veh_late
            ld a, CODE6
            ld hl, w_objs
            call far_call
            pop bc
            ret

; 3D/BEB7 below y $6A the craft in the water: its sprites moved behind the splash (slots 6-9, after
; the shadow, as FF3's), the splash in slots 0-3 (mirrored every 4th frame); B = y
va_splash:  ld a, b
            cp $6A
            ret c
            ld hl, oam_buf
            ld de, oam_buf + 4 * 6
            ld bc, 16
            call memcpy
            ld a, [fcnt]
            and 3
            ld hl, VEH_SPL
            jr nz, .t
            ld hl, VEH_SPL + 16
.t:         ld de, oam_buf
            ld bc, 16
            ld a, SPR_BANK
            call rd_copy
            ld hl, oam_buf
            ld b, 4
.a:         ld a, [hl]
            add a, PY0 + 16 - $6F
            ld [hl+], a
            inc hl
            inc hl
            ld a, [hl]
            add a, PX0 + 8 - $70
            ld [hl+], a
            dec b
            jr nz, .a
            ret

; 3E/D799 a frame of the Enterprise turning, C = 0-127: its 4 tiles (sprite tiles $60-$63) from the
; frame C / 8 (0: the ship, 0B/AC00), then the ship (tiles $50, frame $10) at y $6F shaking a pixel
; left / right every 4 frames, from C = $60 at x $70 rising from y $70 to $68
va_turn:    ld a, c
            and 7
            jr nz, .nt
            ld a, c                         ; (a new frame: its tiles)
            and a
            ld hl, VEH_TF + $400
            jr z, .src
            and $78
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, VEH_TF
            add hl, de
.src:       push bc
            ld de, $8600
            ld b, 4
            ld a, SPR_BANK
            ld [vc_src], a
            ld a, 1
            call vcopyx
            pop bc
.nt:        push bc
            call wa_vbl
            call npc_frame
            pop bc
            push bc
            ld a, c
            ld d, $6F                       ; y
            ld e, PX0 + 8 + 1               ; x
            cp $60
            jr nc, .hi
            and 4
            jr nz, .x
            ld e, PX0 + 8 - 1
            jr .x
.hi:        ld e, PX0 + 8
            ld b, a
            ld a, $80
            sub b
            srl a
            srl a
            add a, $68
            ld d, a
.x:         ld a, d
            add a, PY0 + 16 - $6F
            ld c, a
            ld b, e
            ld e, $10
            ld a, $50
            ld hl, oam_buf
            call veh_spr
            call veh_sh
            call veh_late
            ld a, CODE6
            ld hl, w_objs
            call far_call
            pop bc
            ret

; ---- the guest (guest.s's stubs g_frame, g_catch__f)
; (guest.s g_push) the guest's step under way finished and the queue's oldest step made, at once (g_push: a step
; about to be dropped)
g_catch:    ld a, [g_spd]
            and a
            jr z, .q
            ld a, [g_dir]                   ; (left / up moved the tile at the step's start, right /
            ld b, a                         ;   down move it at its end)
            xor a
            ld [g_sx], a
            ld [g_sy], a
            ld [g_spd], a
            ld hl, g_x
            bit 0, b
            jr nz, .inc
            ld hl, g_y
            bit 2, b
            jr z, .q
.inc:       inc [hl]
.q:         ld a, [g_q + 3]
            and $0F
            ld [g_dir], a
            ld b, a
            xor a
            ld [g_q + 3], a
            ld hl, g_x
            ld c, 1
            bit 0, b
            jr nz, .mv
            ld c, $FF
            bit 1, b
            jr nz, .mv
            ld hl, g_y
            ld c, 1
            bit 2, b
            jr nz, .mv
            ld c, $FF
.mv:        ld a, [hl]
            add a, c
            ld [hl], a
            ldh a, [cmask]                  ; (the map's wrap)
            ld b, a
            ld a, [g_x]
            and b
            ld [g_x], a
            ld a, [g_y]
            and b
            ld [g_y], a
            ret

; (guest.s g_frame) 3D/B78A each frame: follow, then a step's pixels. With the party on foot dashing (2 pixels a frame:
; veh.s veh_speed) the guest's frame runs twice, so it keeps 2-4 steps behind as FF3's walk does
g_framex:   call .one
            ld a, [moving]
            and a
            ret z
            ldh a, [is_world]
            and a
            jr z, .ft
            ld a, [GS + $0F]
            and a
            ret nz
.ft:        call veh_speed                  ; (on foot: 2 while B Dash runs)
            cp 2
            ret nz
.one:       ld a, [GUEST]
            and a
            jp z, g_reset
            ld a, [g_wait]
            and a
            jr nz, .f
            ldh a, [is_world]
            and a
            jr z, .f
            ld a, [GS + $0F]                ; (in a vehicle: reset)
            and a
            jp nz, g_reset
.f:         call g_follow
            ld a, [g_spd]
            and a
            ret z
            ld b, a
            ld a, [g_dir]
            rrca
            jr nc, .l
            ld a, [g_sx]                    ; right
            add a, b
            and $0F
            ld [g_sx], a
            ret nz
            ld hl, g_x
            inc [hl]
            jr .end
.l:         rrca
            jr nc, .d
            ld a, [g_sx]                    ; left
            sub b
            jr nc, .l1
            ld hl, g_x
            dec [hl]
.l1:        and $0F
            ld [g_sx], a
            ret nz
            jr .end
.d:         rrca
            jr nc, .u
            ld a, [g_sy]                    ; down
            add a, b
            and $0F
            ld [g_sy], a
            ret nz
            ld hl, g_y
            inc [hl]
            jr .end
.u:         ld a, [g_sy]                    ; up
            sub b
            jr nc, .u1
            ld hl, g_y
            dec [hl]
.u1:        and $0F
            ld [g_sy], a
            ret nz
.end:       ldh a, [cmask]                  ; (the map's wrap)
            ld b, a
            ld a, [g_x]
            and b
            ld [g_x], a
            ld a, [g_y]
            and b
            ld [g_y], a
            xor a
            ld [g_spd], a
            ret

; 3D/B716 the next step from the queue: 4 behind (speed 1-2 by the random table), 3 behind,
; 2 behind (every other 16 frames unless waited for: speed 1), 1 behind: facing only
g_follow:   ld a, [g_spd]
            and a
            ret nz
            ld a, [g_q + 3]
            and a
            jr z, .q3
            ld b, a
            xor a
            ld [g_q + 3], a
            ld a, b
.go:        and $0F
            ld [g_dir], a
            ld a, [fcnt]
            ld l, a
            ld h, high(N_RNG)
            ld a, [hl]
            and 2
            jr nz, .s
            or 1
.s:         ld [g_spd], a
            ret
.q3:        ld a, [g_q + 2]
            and a
            jr z, .q2
            ld b, a
            xor a
            ld [g_q + 2], a
            ld a, b
            jr .go
.q2:        ld a, [g_q + 1]
            and a
            jr z, .q1
            ld a, [g_wait]
            and a
            jr nz, .q2a
            ld a, [fcnt]
            and $10
            ret nz
.q2a:       ld a, [g_q + 1]
            ld b, a
            xor a
            ld [g_q + 1], a
            ld a, b
            call .go
            ld a, 1
            ld [g_spd], a
            ret
.q1:        ld a, [g_q]
            and $0F
            ld [g_dir], a
            ldh a, [is_world]
            and a
            jr z, .w0
            ld a, [g_wait]
            and a
            ret z
            ld a, [g_q]
            and a
            jr z, .w0
            ld [g_q + 1], a
            xor a
            ld [g_q], a
            jr .q2a
.w0:        xor a
            ld [g_wait], a
            ret

