; ---- Sonic Pocket Adventure for Game Boy Color: the trials' name entry (NameEnt_*, in English). The letters: 0-$2F, 16 a row
; (the second row ends at $19, $2A is empty), then $5B DELETE, $5C OK. Its screen: screens.py name_entry.

section bank TROOMB, trm_end
ne_c       = PZV + 0               ; the place chosen (+3Eh)
ne_co      = PZV + 1               ;   the column left for the buttons (+43h)
ne_n       = PZV + 2               ; the letters typed (+3Ch)
ne_nm      = PZV + 3               ;   they (their places; 5)
ne_pr      = PZV + 8               ; a button pressed: steps left (+44h)
ne_bc      = PZV + 9               ; the blink: its count, on (+40h, +41h)
ne_bo      = PZV + 10
ne_rc      = PZV + 11              ; the keys' repeat (SetJoypadMask): its count, the keys held all along
ne_rh      = PZV + 12
ne_bs      = PZV + 13              ; the buttons as shown
ne_ky      = PZV + 14              ; the keys pressed, the repeated ones too
ne_kr      = PZV + 15
ne_s       = PZV + 16              ; the name (16)

; -> carry: left without one
ne_main:    ld hl, PZV
            ld bc, 32
            call memclr
            ld a, 6
            ld [ne_bc], a
            ld de, SCRT_NAM
            ld hl, scr_ldde
            call bd_scr
            ld a, low(SCRR_NAM)
            ld [sv_rv], a
            ld a, high(SCRR_NAM)
            ld [sv_rv + 1], a
            ld a, 1
            call .fade
.l:         call ne_step
            call ne_keys
            ld a, c
            cp 2
            jr c, .l
            push af
            ld a, -1
            call .fade
            pop af
            cp 2
            scf
            ret z
            ld a, [ne_n]                    ; none: SONIC
            and a
            ld de, sv_son
            jr z, .sv
            ld b, a
            ld hl, ne_nm
            ld de, ne_s
.c:         ld a, [hl+]
            push hl
            ld c, a
            ld a, b
            ld b, 0
            ld hl, ne_al
            add hl, bc
            ld b, a
            ld a, [hl]
            pop hl
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld de, ne_s
.sv:        ld hl, sav_nam
            call tm_far
            and a
            ret
.fade:      ld b, 15
.f:         push bc
            push af
            ld hl, sv_lvl
            add a, [hl]
            ld [hl], a
            ld hl, fade_set
            call bd_scr
            call ne_step
            pop af
            pop bc
            dec b
            jr nz, .f
            ret

; a step: the sprites, the buttons, two frames; the keys
ne_step:    call ne_oam
            ld a, [ne_pr]                   ; (a button's look: pressed for six steps)
            and a
            ld b, 0
            jr z, .b
            ld a, [ne_c]
            sub $5A
            jr c, .b
            ld b, a
.b:         ld a, [ne_bs]
            cp b
            jr z, .k
            ld a, b
            ld [ne_bs], a
            ld [sv_gs], a
            ld b, 0
            ld hl, scr_grpb
            call bd_scr
.k:         ld hl, scr_tick
            call bd_scr
            ld hl, scr_step
            call bd_scr
            ld a, [sv_sp]
            ld [ne_ky], a
            ld b, a
            ldh a, [pad]                    ; held for the whole of the last six steps: again
            ld hl, ne_rh
            and [hl]
            ld [hl-], a
            inc [hl]
            ld a, [hl]
            cp 6
            jr c, .n
            ld [hl], 0
            inc hl
            ld a, [hl]
            ld [hl], $FF
            or b
            ld b, a
.n:         ld a, b
            ld [ne_kr], a
            ld hl, ne_pr
            ld a, [hl]
            and a
            jr z, .bl
            dec [hl]
.bl:        ld hl, ne_bc
            ld a, [hl]
            and a
            jr z, .t
            dec [hl]
            ret
.t:         ld [hl], 6
            inc hl
            ld a, [hl]
            xor 1
            ld [hl], a
            ret

; NameEnt_Main's keys -> C: 0, 2 left, 3 OK
ne_keys:    ld a, [ne_kr]
            and $0F
            jr z, .btn
            ld hl, $82
            call snd_play
            ld a, [ne_kr]
            rrca
            push af
            call c, .rt
            pop af
            rrca
            push af
            call c, .lf
            pop af
            rrca
            rrca
            push af
            call c, .dn
            pop af
            rlca                            ; (up: bit 2)
            rlca
            jr nc, .btn
            call .up
.btn:       ld a, [ne_ky]
            ld b, a
            bit 4, b
            jr nz, .a
            bit 5, b
            jr nz, .del
.end:       ld a, [ne_n]                    ; five, or START: on OK
            cp 5
            jr z, .ok
            ld a, [ne_ky]
            rlca
            ld c, 0
            ret nc
.ok:        ld a, $5C
            ld [ne_c], a
            ld c, 0
            ret
.a:         ld hl, $CA
            call snd_play
            ld a, 6
            ld [ne_pr], a
            ld a, [ne_c]
            cp $5B
            jr z, .del
            cp $5C
            jr z, .go
            ld hl, ne_n
            ld a, [hl]
            cp 5
            jr z, .end
            inc [hl]
            ld e, a
            ld d, 0
            ld hl, ne_nm
            add hl, de
            ld a, [ne_c]
            ld [hl], a
            jr .end
.go:        ld hl, $80
            call snd_play
            ld c, 3
            ret
.del:       ld hl, ne_n
            ld a, [hl]
            and a
            jr z, .out
            dec [hl]
            ld hl, $C7
            call snd_play
            jr .end
.out:       ld hl, $81
            call snd_play
            ld c, 2
            ret
; the place's row, column -> D, E (A, HL: it)
.rc:        ld hl, ne_c
            ld a, [hl]
            ld e, a
            and $0F
            ld d, a
            ld a, e
            ld e, d
            swap a
            and $0F
            ld d, a
            ld a, [hl]
            ret
.rt:        call .rc
            cp $5C
            jr z, .rt5
            cp $19                          ; (the second row's end)
            jr z, .rt9
            ld a, e
            cp $0F
            jr nz, .rt1
            ld a, [hl]
            sub $0F
            ld [hl], a
            ret
.rt5:       ld [hl], $5B
            ret
.rt9:       ld [hl], $10
            ret
.rt1:       inc [hl]
            ld a, [hl]
            cp $2A
            jr z, .rt1
            ret
.lf:        call .rc
            cp $5B
            jr z, .lf5
            ld a, e
            and a
            jr z, .lf0
.lf1:       dec [hl]
            ld a, [hl]
            cp $2A
            jr z, .lf1
            ret
.lf5:       ld [hl], $5C
            ret
.lf0:       ld a, d
            dec a
            ld a, $0F
            jr nz, .lfw
            ld a, 9
.lfw:       add a, [hl]
            ld [hl], a
            ret
.dn:        call .rc
            cp $30
            jr nc, .dnk
            cp $0A
            jr z, .tok
            ld a, d
            cp 2
            jr z, .tok
.dn1:       ld a, [hl]
            add a, $10
            ld [hl], a
            call .gap
            jr c, .dn1
            ret
.dnk:       ld a, [ne_co]
            ld [hl], a
            ret
.tok:       ld a, e
            ld [ne_co], a
            ld [hl], $5B
            ret
.up:        call .rc
            cp $30
            jr nc, .upk
            ld a, d
            and a
            jr z, .tok
.up1:       ld a, [hl]
            sub $10
            ld [hl], a
            call .gap
            jr c, .up1
            ret
.upk:       ld a, [ne_co]
            ld [hl], a
            cp $0A
            ret z
            add a, $20
            ld [hl], a
            ret
; carry: A in $1B-$1F
.gap:       cp $1B
            ccf
            ret nc
            cp $20
            ret

; ---- the sprites: the letters typed, the line or the hand
ne_oam:     ld de, OAMBUF
            ld hl, ne_nm
            ld c, 0
.l:         ld a, [ne_n]
            dec a
            cp c                            ; (typed: C < n)
            ld a, [ne_ys]
            jr nc, .y
            xor a
.y:         ld b, a
            ld a, [ne_n]
            and a
            jr nz, .z
            ld b, a
.z:         ld a, b
            ld [de], a
            inc e
            ld a, c                         ; (cells 8-12)
            add a, 9
            add a, a
            add a, a
            add a, a
            ld [de], a
            inc e
            ld a, [hl+]
            add a, a
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
            inc c
            ld a, c
            cp 5
            jr nz, .l
            ld a, [ne_c]
            cp $30
            jr nc, .h
            ld c, a                         ; the line: every other six steps
            swap a
            and $0F
            add a, low(ne_ys + 1)
            ld l, a
            ld a, high(ne_ys + 1)
            adc a, 0
            ld h, a
            ld a, [ne_bo]
            and a
            jr z, .o
            ld a, [hl]
.o:         ld [de], a
            inc e
            ld a, c
            and $0F
            add a, a
            add a, a
            add a, a
            add a, NE_X0
            ld [de], a
            inc e
            ld a, NE_LT
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
.c:         ld a, e                         ; (no hand)
            cp 160
            ret nc
            xor a
            ld [de], a
            ld a, e
            add a, 4
            ld e, a
            jr .c
.h:         sub $5B                         ; the hand
            ld c, a
            ld b, 0
            ld hl, ne_kx
            add hl, bc
            ld c, [hl]
            ld hl, ne_hnd
            ld b, [hl]
            inc hl
.hl:        ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            add a, c
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, 1
            ld [de], a
            inc e
            dec b
            jr nz, .hl
            jr .c
ne_al:      incbin_bytes NE_ALPHA
ne_ys:      incbin_bytes NE_YS
ne_kx:      incbin_bytes NE_KX
ne_hnd:     incbin_bytes NE_HAND
ne_end:
