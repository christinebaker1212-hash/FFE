; ==== the encounter transition (owner, 2026-12-03: FF1's, tools/gbn/src/loc.s bt_trans2): 8 frames
; of two white flashes, 24 of the map swirling (a rolling ripple) and drawn in towards the party, 16
; of its lines parting (every other one left / right) as the picture folds onto the party's line
; and fades to white (the Super Game Boy: black, as its fades), 5 white; the battle then fades in
; from white (btl2.s bs_open). Per line SCX / SCY from trans.py (bank TR_BANK), written by the STAT
; mode-0 interrupt (core.s stat_rx); each frame's colour level from its table. FF2's own sound with it (0F/DC6A: the music silenced, the
; noise at full volume, its period (frame / 2) | 3).
TR_B0      = $C0            ; frame tables: page n SCX by line, n + 1 SCY (bytes $00-$8F); battle
TR_B1      = $C3            ;   RAM, free while the field hands over (the battle clears it)

section wram, $C4A0         ; (shared) the menus' attribute rows 12-17: no menu while the field hands over
tr_k:       ds 1            ; the frame
tr_x0:      ds 1            ; the field's scroll
tr_y0:      ds 1
tr_px:      ds 1            ; the twist at the party's line, last frame
tr_nx:      ds 1            ; the page shown next
tr_dw:      ds 1            ; the plain Game Boy / SGB: shades to write in this V-Blank
tr_dm:      ds 3            ;   BGP, OBP0, OBP1
tr_sv:      ds 3            ;   the field's

section bank BTL_BANK, $7000
fld_trans:  call bn_off                     ; (the place-name banner down)
            xor a
            ld [gr_cur], a
            ld [gr_next], a
            ld [tr_k], a
            ld [tr_px], a
            ld [tr_dw], a
            ld [tr_wh], a
            ld [fade_lv], a
            inc a
            ld [tr_mute], a                 ; the music held, its pulses and triangle silenced
            di                              ;   ($4015 = $08; the timer's tick not meanwhile)
            ld a, $08
            ld l, $15
            call aw
            ei
            ld a, [scx_v]
            ld [tr_x0], a
            ld a, [scy_v]
            ld [tr_y0], a
            ld a, [dmg_b0]
            ld [tr_sv], a
            ld a, [dmg_o0]
            ld [tr_sv + 1], a
            ld a, [dmg_o1]
            ld [tr_sv + 2], a
            ld hl, oam_buf + 16             ; sprites: the party only (OAM 0-3)
            ld b, 36
.h:         ld [hl], 0
            inc l
            inc l
            inc l
            inc l
            dec b
            jr nz, .h
            call tr_prep                    ; frame 0
            di
            call tr_buf
            ld a, h
            ldh [hrx], a
            ld a, $08                       ; (STAT: mode 0 each line)
            ldh [rSTAT], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ldh a, [rIE]
            or $02
            ldh [rIE], a
            ei
.f:         call tr_buf                     ; line 0's scroll for the V-Blank to write
            ld l, 0
            ld a, [hl]
            ld [scx_v], a
            inc h
            ld a, [hl]
            ld [scy_v], a
            dec h
            ld a, h
            ld [tr_nx], a
            call tr_cols
            call wait_vbl
            ld a, [tr_nx]                   ; (in this V-Blank: line 0's interrupt reads it)
            ldh [hrx], a
            ld a, [tr_dw]
            and a
            jr z, .nd
            xor a
            ld [tr_dw], a
            ld a, [tr_dm]
            ldh [rBGP], a
            ld a, [tr_dm + 1]
            ldh [rOBP0], a
            ld a, [tr_dm + 2]
            ldh [rOBP1], a
.nd:        call tr_noise
            call sgb_tick
            call tr_party
            ld hl, tr_k
            inc [hl]
            ld a, [hl]
            cp TR_FR
            jr nc, .end
            call tr_prep
            jr .f
.end:       call wait_vbl                   ; white
            di
            xor a
            ldh [hrx], a
            ld a, $40
            ldh [rSTAT], a
            ldh a, [rIE]
            and $FD
            ldh [rIE], a
            ldh a, [rIF]
            and $FD
            ldh [rIF], a
            ei
            ld a, [tr_x0]
            ld [scx_v], a
            ldh [rSCX], a
            ld a, [tr_y0]
            ld [scy_v], a
            ldh [rSCY], a
            ld hl, oam_buf
            ld bc, 160
            xor a
            call memset
            ld a, 4
            ld [fade_lv], a
            ldh a, [is_cgb]
            and a
            jr z, .dw
            ld a, $80                       ; (the battle's load and fade-in: white, bs_open)
            ld [tr_wh], a
            call pal_upd
            jr .wt
.dw:        ld a, [sgb_on]                  ; (the plain Game Boy: every shade white; the Super
            and a                           ;   Game Boy black)
            jr z, .dz
            ld a, $FF
.dz:        ldh [rBGP], a
            ldh [rOBP0], a
            ldh [rOBP1], a
.wt:        ld b, 5
.ww:        push bc
            call wait_vbl
            call tr_noise
            pop bc
            dec b
            jr nz, .ww
            xor a                           ; (the noise off)
            ldh [$FF21], a
            ret

; H = frame tr_k's SCX page (L = 0)
tr_buf:     ld a, [tr_k]
            rrca
            ld hl, TR_B0 << 8
            ret nc
            ld hl, TR_B1 << 8
            ret

; frame tr_k's lines: the tables plus the field's scroll
tr_prep:    ld a, [tr_k]                    ; HL = TR_TAB + 288 k
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [tr_k]
            add a, h
            add a, high(TR_TAB)
            ld h, a
            push hl
            call tr_buf
            ld d, h
            ld e, l
            pop hl
            push de
            ld bc, 144
            ld a, TR_BANK
            call far_copy                   ; (HL: past the SCX run)
            pop de
            push de
            inc d
            ld bc, 144
            ld a, TR_BANK
            call far_copy
            pop hl
            ld a, [tr_x0]
            ld d, a
            ld b, 144
.ax:        ld a, [hl]
            add a, d
            ld [hl+], a
            dec b
            jr nz, .ax
            ld l, 0
            inc h
            ld a, [tr_y0]
            ld d, a
            ld b, 144
.ay:        ld a, [hl]
            add a, d
            ld [hl+], a
            dec b
            jr nz, .ay
            ret

; frame tr_k's colours (0 unchanged, 1 the map's own, 2-9 white levels 1-8): the Color through
; pal_upd (tr_wh), the plain Game Boy each shade a step lighter per two levels (the Super Game Boy's
; fold darker: its fades go to black)
tr_cols:    ld a, [tr_k]
            add a, low(TR_LV)
            ld l, a
            ld a, high(TR_LV)
            adc a, 0
            ld h, a
            ld a, TR_BANK
            call far_byte
            and a
            ret z
            dec a
            ld e, a
            ldh a, [is_cgb]
            and a
            jr z, .d
            ld a, e
            ld [tr_wh], a
            jp pal_upd
.d:         srl e
            ld hl, dmg_lite
            ld a, [tr_k]
            cp TR_TW
            jr c, .l
            ld a, [sgb_on]
            and a
            jr z, .l
            ld hl, dmg_dark
.l:         ld a, [tr_sv]
            call .f
            ld [tr_dm], a
            ld a, [tr_sv + 1]
            call .f
            ld [tr_dm + 1], a
            ld a, [tr_sv + 2]
            call .f
            ld [tr_dm + 2], a
            ld a, 1
            ld [tr_dw], a
            ret
.f:         push hl
            push de
            call .j
            pop de
            pop hl
            ret
.j:         jp hl

; FF2's noise (0F/DC6A): full volume, the period (frame / 2) | 3, restarted each frame
tr_noise:   ld a, [tr_k]
            srl a
            or 3
            and 15
            add a, low(S_NZ)
            ld l, a
            ld a, high(S_NZ)
            adc a, 0
            ld h, a
            ld a, MUS_BANK
            call far_byte
            ld b, a
            ld a, $F0
            ldh [$FF21], a
            ld a, b
            ldh [$FF22], a
            ld a, $80
            ldh [$FF23], a
            ret

; the party's sprites follow the twist at its line
tr_party:   call tr_buf
            ld l, TR_CY
            ld a, [tr_x0]
            ld b, a
            ld a, [hl]
            sub b                           ; this frame's offset there
            ld b, a
            ld a, [tr_px]
            ld c, a
            ld a, b
            ld [tr_px], a
            sub c                           ; the change
            ld c, a
            ld hl, oam_buf + 1
            ld b, 4
.s:         ld a, [hl]
            sub c
            ld [hl], a
            ld a, l
            add a, 4
            ld l, a
            dec b
            jr nz, .s
            ret

; ---- pal_upd's white (core.s, the Color): pal_out = pal_buf mixed towards white, each component
; c + (31 - c) w / 8; w = tr_wh (1-8), or fade_lv x 2 when tr_wh is $80 (the battle's fade-in)
tr_white:   ld a, [tr_wh]
            bit 7, a
            jr z, .l0
            ld a, [fade_lv]
            add a, a
.l0:        and $0F
            ldh [tmp + 2], a
            ld a, low(pal_out)
            ldh [tmp], a
            ld a, high(pal_out)
            ldh [tmp + 1], a
            ld hl, pal_buf
            ld b, 64
.c:         push bc
            ld a, [hl+]
            ld e, a                         ; GGGRRRRR
            ld a, [hl+]
            ld d, a                         ; 0BBBBBGG
            push hl
            ld a, e
            and 31
            call .mix
            ld l, a                         ; red
            ld a, d
            rrca
            rrca
            and 31
            call .mix
            ld h, a                         ; blue
            ld a, e
            swap a
            rrca
            and 7
            ld c, a
            ld a, d
            and 3
            add a, a
            add a, a
            add a, a
            or c
            call .mix                       ; green
            ld c, a
            swap a
            add a, a
            and $E0
            or l
            ld e, a
            ld a, c
            rrca
            rrca
            rrca
            and 3
            ld d, a
            ld a, h
            add a, a
            add a, a
            or d
            ld d, a
            ldh a, [tmp]
            ld l, a
            ldh a, [tmp + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld a, l
            ldh [tmp], a
            ld a, h
            ldh [tmp + 1], a
            pop hl
            pop bc
            dec b
            jr nz, .c
            ret
.mix:       push bc                         ; A = c -> c + (31 - c) w / 8
            ld b, a
            cpl
            add a, 32
            ld c, a
            ldh a, [tmp + 2]
            and a
            jr z, .z
            push de
            ld d, a
            xor a
.m:         add a, c
            dec d
            jr nz, .m
            pop de
            rrca
            rrca
            rrca
            and $1F
.z:         add a, b
            pop bc
            ret
