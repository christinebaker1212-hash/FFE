; ---- cfgs.s (bank CODE10): Config's settings in cart RAM (moved out of cfg.s: CODE11 is full)
; ---- cart RAM (bank 0 $AD00): the settings, checked
cfg_save:   call cf_on
            ld hl, CF_AT
            ld a, $A5
            ld [hl+], a
            ld de, CF_SRC
            ld b, CF_N
            ld c, 0
.l:         push hl
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld a, [hl]
            pop hl
            ld [hl+], a
            add a, c
            ld c, a
            dec b
            jr nz, .l
            ld a, c
            cpl
            ld [hl], a
            jr cf_off
; at boot (main.s, after cfg.s cf_defs): the settings from cart RAM, else the defaults; then in effect
; (the volume)
cfg_load:   ld a, 7
            ld [opt_bgm], a
            call cf_on
            ld hl, CF_AT
            ld a, [hl+]
            cp $A5
            jr nz, .x
            push hl                         ; (the sum + its complement: $FF)
            ld b, CF_N
            ld c, 0
.s:         ld a, [hl+]
            add a, c
            ld c, a
            dec b
            jr nz, .s
            ld a, [hl]
            add a, c
            pop hl
            cp $FF
            jr nz, .x
            ld de, CF_SRC
            ld b, CF_N
.c:         ld a, [hl+]
            ld c, a
            push hl
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld [hl], c
            pop hl
            dec b
            jr nz, .c
.x:         call cf_off
            ld a, [opt_bgm]
            and 7
            ld [opt_bgm], a
            ld b, a
            swap a
            or b
            ldh [rNR50], a
            ret
cf_on:      xor a
            ld [$4000], a
            ld a, $0A
            ld [$0000], a
            ret
cf_off:     xor a
            ld [$0000], a
            ret
CF_SRC:     dw opt_txt, opt_bgm, opt_dash, opt_curm, win_r, win_g, win_b, opt_grad

