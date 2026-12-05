; ---- cfgs.s (bank CODE10): Config's settings in cart RAM (moved out of cfg.s: CODE11 is full)
; ---- cart RAM (bank 0 $AD00): the settings, checked
CF_AT      = $AD00              ; cart RAM bank 0: $A5, the settings (CF_N), their sum
CF_N       = 8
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


; (main.s start) both VRAM banks cleared with the LCD on (a soft reset, a suspend, the boot ROM's
; logo: on the Color an LCD turned off shows white): BG only and every palette black in a V-Blank,
; then 1 KB a V-Blank by DMA from cleared WRAM (WRAM 2 $D000); interrupts are off here
boot_misc:  ld hl, dma_rom                  ; OAM DMA routine to HRAM
            ld de, hram_dma
            ld b, dma_end - dma_rom
.cd:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cd
            ld hl, dma_rom                  ; (the 8 x 16 sprite mode's: OAM from WRAM 5 $D000)
            ld de, hram_dma16
            ld b, dma_end - dma_rom
.cd2:       ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cd2
            ld a, high(S16_OAM)
            ldh [hram_dma16 + 1], a
            ld hl, win_attr                 ; dialogue box attributes: BG palette 3, priority
            ld b, 32 * WIN_ROWS
            ld a, $83
.wa:        ld [hl+], a
            dec b
            jr nz, .wa
            ld a, 4                         ; (facing down)
            ld [facing], a
            ret
; the sound's boot (snd.s snd_init), then FF1's zombie-mode test [19]: volume changes inside a note
; are "zombie mode" writes (snd.s out_pulse); the Color and accurate emulators do them, some emulators
; do not (mGBA 0.10). A test note at volume 1 (nothing to the speakers), PCM12 read, one $08 write,
; read again: 1 then 2 = it works; 1 then 1 = not (volume changes restart the note); anything else
; (PCM12 unreadable): zombie mode, as the hardware
boot_snd:   call snd_init
            ld a, 1
            ld [snd_zmb], a
            ldh a, [rNR51]
            push af
            xor a
            ldh [rNR51], a                  ; (nothing to the speakers)
            ld a, $80
            ldh [rNR11], a
            ld a, $18
            ldh [rNR12], a                  ; volume 1, up, no envelope steps
            ld a, $C0
            ldh [rNR13], a
            ld a, $87
            ldh [rNR14], a                  ; frequency $7C0, restart
            call .wt                        ; (the hardware ignores a write until the envelope
            call .mx                        ;   clock's first tick, 1/64 s)
            ld d, b                         ; D = the level before
            ld a, $08
            ldh [rNR12], a                  ; zombie: + 1
            call .mx
            ld e, b                         ; E = after the step up
            ld a, $F7                       ; a step down as FF3 does it (snd.s out_pulse: $F7,
            ldh [rNR12], a                  ;   $F8 - the hardware's and accurate emulators'
            ld a, $F8                       ;   rule; some emulators add 1 instead, and every
            ldh [rNR12], a                  ;   fading note then rose: owner, 2026-12-03, the
            call .mx                        ;   prelude's note ends): B = back to 1?
            xor a
            ldh [rNR12], a                  ; (channel 1 off again)
            pop af
            ldh [rNR51], a
            ld a, d
            cp 1
            ret nz                          ; (PCM12 unreadable: as the hardware)
            ld a, e
            cp 1
            jr z, .no                       ; (1 then 1: no zombie mode)
            cp 2
            ret nz
            ld a, b
            cp 1
            ret z                           ; (the two-write step works)
            ld a, 3                         ; zombie mode, steps down as 16 - n steps up
            ld [snd_zmb], a
            ret
.no:        xor a
            ld [snd_zmb], a
            ret
.wt:        ld de, $8000                    ; (~55 ms at double speed)
.w:         dec de
            ld a, d
            or e
            jr nz, .w
            ret
.mx:        ld bc, 0                        ; B = the highest level of 256 reads
.r:         ldh a, [$FF76]
            and $0F
            cp b
            jr c, .n
            ld b, a
.n:         dec c
            jr nz, .r
            ret
boot_vclr:  ldh a, [rLCDC]
            bit 7, a
            jr z, .go
            call .vb
            ld a, $81                       ; (LCD and BG on: no sprites, no window)
            ldh [rLCDC], a
            ld a, $80
            ldh [rBCPS], a
            ldh [rOCPS], a
            ld b, 64
            xor a
.p:         ldh [rBCPD], a
            ldh [rOCPD], a
            dec b
            jr nz, .p
.go:        ld a, 2
            ldh [rSVBK], a
            ld c, 0                         ; C = VRAM bank, B = 1 KB chunk
.bk:        ld a, c
            ldh [rVBK], a
            ld b, 0
.ch:        ldh a, [rLCDC]
            bit 7, a
            call nz, .vb
            ld a, $D0
            ldh [rHDMA1], a
            xor a
            ldh [rHDMA2], a
            ld a, b
            add a, a
            add a, a
            add a, $80
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA4], a
            ld a, 63                        ; (64 blocks: 1 KB)
            ldh [rHDMA5], a
            inc b
            ld a, b
            cp 8
            jr nz, .ch
            inc c
            ld a, c
            cp 2
            jr nz, .bk
            xor a
            ldh [rVBK], a
            inc a
            ldh [rSVBK], a
            ret
.vb:        ldh a, [rLY]                    ; a V-Blank's first line
            cp 144
            jr z, .vb
.v1:        ldh a, [rLY]
            cp 144
            jr nz, .v1
            ret

; ---- the open passages (event.s ev_pass, FF3 3B/B8A6): the first $5B / $5C (pass_b) in the map
; becomes +2, drawn at once and logged; main.s load_map (pass_re) puts the logged ones back when the
; same map is loaded again - the battle's reload (FF3 reloads the map after a battle and closed
; them: owner, the passage by the rightmost flame did not stay open); another map clears the log
pass_ev:    ld a, [pass_b]
            ld b, a
            ld hl, M_LAY
            ld de, $0400
.s:         ld a, [hl]
            cp b
            jr z, .f
            inc hl
            dec de
            ld a, d
            or e
            jr nz, .s
            ret
.f:         add a, 2
            ld [hl], a
            ld c, a
            push hl
            ld a, [cur_map]                 ; (the log: this map's)
            ld b, a
            ld a, [pass_k]
            cp b
            jr nz, .new
            ld a, [cur_grp]
            ld b, a
            ld a, [pass_k + 1]
            cp b
            jr z, .lg
.new:       xor a                           ; (cfgs.s pass_re keeps the key)
            ld [pass_n], a
            ld a, [cur_map]
            ld [pass_k], a
            ld a, [cur_grp]
            ld [pass_k + 1], a
.lg:        ld a, [pass_n]
            cp 4
            jr nc, .nl
            ld e, a
            add a, a
            add a, e
            add a, low(pass_l)
            ld e, a
            ld d, high(pass_l)
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            ld hl, pass_n
            inc [hl]
.nl:        pop hl
            ld a, l                         ; (x = offset & 31, y = offset / 32)
            and $1F
            ld e, a
            ld a, h
            sub high(M_LAY)
            ld d, a
            ld a, l
            rlca
            rlca
            rlca
            and 7
            ld b, a
            ld a, d
            add a, a
            add a, a
            add a, a
            or b
            ld d, a
            jp q_mt
; load_map: the passages, then the map's npcs - but a battle's reload keeps them as they are
; (fix:E7F8 has no load npcs: an event's moved / shown / hidden objects stay; far_call's bank back)
pass_np:    ld a, [pass_bt]
            push af
            call pass_re
            pop af
            and a
            ret nz
            jp load_npcs
pass_re:    ld a, [pass_bt]                 ; (only a battle's reload keeps them: leaving the map
            and a                           ;   closes them, as in FF3)
            jr z, .clr
            xor a
            ld [pass_bt], a
            ld a, [cur_map]
            ld b, a
            ld a, [pass_k]
            cp b
            jr nz, .clr
            ld a, [cur_grp]
            ld b, a
            ld a, [pass_k + 1]
            cp b
            jr nz, .clr
            ld a, [pass_n]
            and a
            ret z
            ld b, a
            ld de, pass_l
.p:         ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld a, [de]
            inc de
            ld [hl], a
            dec b
            jr nz, .p
            ret
.clr:       xor a
            ld [pass_n], a
            ld a, [cur_map]
            ld [pass_k], a
            ld a, [cur_grp]
            ld [pass_k + 1], a
            ret
