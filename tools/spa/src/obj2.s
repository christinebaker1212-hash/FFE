section bank 0, obj_end
; ---- the objects (2): animation scripts (DoAnimScript, AniScriptJmpTbl), sprites (AddSpriteObject),
; palettes (AddObjPalette / RemoveObjPal), hit boxes (CheckCollision, GetHitBoxCoords, Coll_*),
; the player hit (Plr_TakeHit), BadnikDestroy.

; ---- scripts: +1E the script (original address, 4 bytes), +22 the timer (word: high byte frames),
; +24 the speed ($100)
; set_script: B:HL = the script (SetAniScriptObj)
set_script: push hl
            push bc
            ld a, $1E
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop bc
            pop de
            ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            inc hl
            ld [hl], 0
            inc hl
            xor a
            ld [hl+], a                     ; +22 timer 0
            ld [hl+], a
            ld [hl+], a                     ; +24 speed $100
            ld [hl], 1
            ret

; DoSpriteAnimat: the script run with the object's screen position (X - camera X,
; camera Y + 151 - Y) in +12 / +16, then the position back; carry when the script ended
do_sprite_anim:
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld a, [hl-]
            ld d, a                         ; DE = X (kept)
            push de
            ld a, [ncam_x]
            ld c, a
            ld a, e
            sub c
            ld [hl+], a
            ld a, [ncam_x + 1]
            ld c, a
            ld a, d
            sbc c
            ld [hl+], a                     ; +12 = X - camera X
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl-]
            ld b, a                         ; BC = Y (kept)
            push bc
            ld a, [ncam_y]
            add a, 151
            ld e, a
            ld a, [ncam_y + 1]
            adc a, 0
            ld d, a
            ld a, e
            sub c
            ld [hl+], a
            ld a, d
            sbc b
            ld [hl], a                      ; +16 = camera Y + 151 - Y
            call do_anim
            pop bc
            pop de
            push af
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            inc hl
            inc hl
            ld a, c
            ld [hl+], a
            ld [hl], b
            pop af
            ret

; DoAnimScript: the script at +1E; carry when it ended
do_anim:    xor a
            ldh [an_drew], a
            ld a, $22                       ; timer += speed
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            inc hl
            ld a, [hl+]
            add a, c
            ld c, a
            ld a, [hl]
            adc a, b
            ld b, a
            ld a, $22
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            inc hl
            ld [hl], b
            ld a, $1E                       ; the script -> an_p (original address), mapped
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [an_p], a
            ld a, [hl+]
            ld [an_p + 1], a
            ld a, [hl]
            ld [an_p + 2], a
an_next:    call an_fill
            ld a, [AN_CMD]
            cp 15
            jr c, .ok
            scf                             ; (an unknown command: ended)
            ret
.ok:        add a, a
            ld l, a
            ld h, 0
            ld de, an_tab
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jp hl
an_tab:     dw an_end, an_sprw, an_jump, an_wait, an_sprfp, an_cp1, an_cp2, an_cp4, an_frame
            dw an_call, an_cond, an_sound, an_plr, an_pal, an_sprf
; the script pointer an_p mapped -> HL
an_map:     ld a, [an_p + 2]               ; (the last mapping kept while an_p is the same)
            ld b, a
            ld a, [an_p]
            ld l, a
            ld a, [an_p + 1]
            ld h, a
            ld a, [an_ck]
            cp l
            jr nz, .m
            ld a, [an_ck + 1]
            cp h
            jr nz, .m
            ld a, [an_ck + 2]
            cp b
            jr nz, .m
            ld a, [an_cb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh [dbank], a
            ld a, [an_ch]
            ld l, a
            ld a, [an_ch + 1]
            ld h, a
            ret
.m:         ld a, l
            ld [an_ck], a
            ld a, h
            ld [an_ck + 1], a
            ld a, b
            ld [an_ck + 2], a
            call ngp_map
            ldh a, [dbank]
            ld [an_cb], a
            ld a, l
            ld [an_ch], a
            ld a, h
            ld [an_ch + 1], a
            ret
; the command at an_p: its first 8 bytes -> AN_CMD (an_b reads them; BC, DE kept)
an_fill:    push bc
            push de
            call an_map
            ld de, AN_CMD
            ld a, h                         ; (inside the chunk: straight; else across it)
            cp $7F
            jr nz, .f
            ld a, l
            cp $F8
            jr nc, .s
.f:            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            pop de
            pop bc
            ret
.s:         ld c, 8
.c:         call ngp_rd
            ld [de], a
            inc e
            dec c
            jr nz, .c
            pop de
            pop bc
            ret
; the command's byte A (offset 0-7) -> A (BC, DE kept)
an_b:       add a, low(AN_CMD)
            ld l, a
            ld h, high(AN_CMD)
            ld a, [hl]
            ret
; an_p += A
an_adv:     ld hl, an_p
            add a, [hl]
            ld [hl+], a
            ret nc
            inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret
; the script offset stored (+1E = an_p)
an_store:   ld a, $1E
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [an_p]
            ld [hl+], a
            ld a, [an_p + 1]
            ld [hl+], a
            ld a, [an_p + 2]
            ld [hl], a
            ret
; the timer's frames (+23) -> A
an_tw:      ld a, $23
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ret
an_twset:   push af
            ld a, $23
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop af
            ld [hl], a
            ret

an_end:     scf
            ret
; 01 dd ssss: the sprite, then wait dd frames (0: for ever)
an_sprw:    ld a, 1
            call an_b
            and a
            jr z, .show
            ld b, a
            call an_tw
            cp b
            jr z, .eq
            jr c, .show
            sub b                           ; more: on to the next
            call an_twset
            ld a, 4
            call an_adv
            call an_store
            jp an_next
.show:      call an_store
            ld a, $10                       ; (the sprite, default flags and palette)
            ld [an_f], a
            call an_sprite_def
            and a
            ret
.eq:        sub b
            call an_twset
            call an_sprite_def
            ld a, 4
            call an_adv
            call an_store
            call an_map
            ld a, [hl]
            and a
            ret nz                          ; (carry clear)
            scf
            ret
; the sprite of the command at an_p (offset 2-3), the object's flags and palette +26
an_sprite_def:
            ldh a, [an_drew]
            and a
            ret nz
            ld a, 2
            call an_b
            ld e, a
            ld a, 3
            call an_b
            ld d, a
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [an_f], a
            ld a, $26
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [an_pl], a
            xor a
            ld [an_dx], a
            ld [an_dy], a
            jp an_put
; 02 aaaaaa: continue there
an_jump:    call an_store
            ld a, 1
            call an_b
            ld e, a
            ld a, 2
            call an_b
            ld d, a
            ld a, 3
            call an_b
            ld [an_p + 2], a
            ld a, e
            ld [an_p], a
            ld a, d
            ld [an_p + 1], a
            jp an_next
; 03 dd: wait (0: for ever)
an_wait:    ld a, 1
            ldh [an_drew], a
            ld a, 1
            call an_b
            and a
            ret z                           ; (carry clear)
            ld b, a
            call an_tw
            cp b
            jr c, .no
            jr z, .eq
            sub b
            call an_twset
            ld a, 2
            call an_adv
            call an_store
            jp an_next
.no:        and a
            ret
.eq:        sub b
            call an_twset
            ld a, 2
            call an_adv
            call an_store
            call an_map
            ld a, [hl]
            and a
            ret nz
            scf
            ret
; 04 ff ssss xx yy: the sprite at an offset (mirrored with the flags)
an_sprfp:   call an_sfp
            ld a, 6
            call an_adv
            jp an_next
an_sfp:     ldh a, [an_drew]
            and a
            ret nz
            ld a, 1                         ; flags = object flags xor (ff & $C0)
            call an_b
            ld c, a
            and $C0
            ld b, a
            ld a, c
            and 1                           ; the palette: +27 + (ff & 1)
            ld c, a
            push bc
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop bc
            ld a, [hl]
            xor b
            ld [an_f], a
            ld a, $27
            add a, c
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [an_pl], a
            ld a, 4
            call an_b
            ld [an_dx], a
            ld a, 5
            call an_b
            ld [an_dy], a
            ld a, 2
            call an_b
            ld e, a
            ld a, 3
            call an_b
            ld d, a
            ld a, [an_f]                    ; (mirrored: the offsets negated)
            bit 7, a
            jr z, .h
            ld a, [an_dx]
            cpl
            inc a
            ld [an_dx], a
.h:         ld a, [an_f]
            bit 6, a
            jr z, an_put
            ld a, [an_dy]
            cpl
            inc a
            ld [an_dy], a
            jp an_put
; 05 oo vv / 06 oo vvvv / 07 oo vvvvvvvv: to the object's RAM
an_cp1:     ld b, 1
            jr an_cp
an_cp2:     ld b, 2
            jr an_cp
an_cp4:     ld b, 4
an_cp:      ld a, b
            ld [an_n], a
            ld a, 1
            call an_b
            ld [an_o], a
            ld c, 2
.c:         ld a, c
            push bc
            call an_b
            pop bc
            push af
            ld a, [an_o]
            add a, c
            sub 2
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop af
            ld [hl], a
            inc c
            ld a, [an_n]
            add a, 2
            cp c
            jr nz, .c
            ld a, [an_n]
            add a, 2
            call an_adv
            call an_store
            jp an_next
; 08 oo nn + nn commands: [obj + oo] < nn: draw command number [obj + oo] (0E: 4 bytes, else 04:
; 6 bytes), then past them all
an_frame:   ld a, 1
            call an_b
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            ld a, 2
            call an_b
            ld [an_n], a
            ld a, 3
            call an_b
            ld b, 6
            cp $0E
            jr nz, .s
            ld b, 4
.s:         ld a, b
            ld [an_o], a
            ld a, [an_n]
            ld c, a
            ld a, e
            cp c
            jr nc, .past
            ld hl, 0                        ; 3 + A x size
            ld d, 0
.m:         ld a, e
            and a
            jr z, .mm
            ld a, [an_o]
            add a, l
            ld l, a
            dec e
            jr .m
.mm:        ld a, [an_p]                    ; (an_p saved: the entry drawn, then back)
            ld [an_sv], a
            ld a, [an_p + 1]
            ld [an_sv + 1], a
            ld a, [an_p + 2]
            ld [an_sv + 2], a
            ld a, l
            add a, 3
            call an_adv
            call an_fill                    ; (the entry's bytes for an_b)
            ld a, [an_o]
            cp 4
            jr z, .e
            call an_sfp
            jr .bk
.e:         call an_sf
.bk:        ld a, [an_sv]
            ld [an_p], a
            ld a, [an_sv + 1]
            ld [an_p + 1], a
            ld a, [an_sv + 2]
            ld [an_p + 2], a
.past:      ld a, [an_n]                    ; past: 3 + nn x size
            ld c, a
            ld a, 3
.p:         dec c
            bit 7, c
            jr nz, .pd
            ld hl, an_o
            add a, [hl]
            jr .p
.pd:        call an_adv
            jp an_next
; 09 aaaaaa: our routine for that address (none: skipped)
an_call:    call an_store
            ld a, 1
            call an_b
            ld e, a
            ld a, 2
            call an_b
            ld d, a
            ld a, 3
            call an_b
            ld b, a
            ld h, d
            ld l, e
            call code_find
            jr c, .s
            call far_call                   ; (HL in bank A)
.s:         ld a, 4
            call an_adv
            call an_store
            jp an_next
; 0A oo op vv aaaaaa: [obj + oo] op vv: continue at aaaaaa
an_cond:    ld a, 1
            call an_b
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            ld a, 3
            call an_b
            ld d, a
            ld a, 2
            call an_b
            call cmp_op                     ; E op D -> carry: true
            jr nc, .no
            ld a, 4
            call an_b
            ld e, a
            ld a, 5
            call an_b
            ld d, a
            ld a, 6
            call an_b
            ld [an_p + 2], a
            ld a, e
            ld [an_p], a
            ld a, d
            ld [an_p + 1], a
            call an_store
            jp an_next
.no:        ld a, 7
            call an_adv
            jp an_next
; E op D (op A: 0 >, 1 >=, 2 <, 3 <=, 4-7 the same unsigned, 8 ==, 9 !=) -> carry when true
cmp_op:     cp 8
            jr z, .eq
            cp 9
            jr z, .ne
            cp 4
            jr nc, .u
            push af                         ; signed: flip the signs, compare unsigned
            ld a, e
            xor $80
            ld e, a
            ld a, d
            xor $80
            ld d, a
            pop af
            add a, 4
.u:         sub 4
            jr z, .gt
            dec a
            jr z, .ge
            dec a
            jr z, .lt
            ld a, d                         ; E <= D
            cp e
            ccf
            ret
.gt:        ld a, d                         ; E > D
            cp e
            ret
.ge:        ld a, e
            cp d
            ccf
            ret
.lt:        ld a, e
            cp d
            ret
.eq:        ld a, e
            cp d
            scf
            ret z
            and a
            ret
.ne:        ld a, e
            cp d
            scf
            ret nz
            and a
            ret
; 0B ssss: a sound
an_sound:   ld a, 1                         ; (asB_PlaySound: the word after it)
            call an_b
            ld l, a
            ld a, 2
            call an_b
            ld h, a
            call snd_play
            ld a, 3
            call an_adv
            jp an_next
; 0C: the player's sprite (not for objects)
an_plr:     ld a, 4
            call an_adv
            jp an_next
; 0D pp iiii: palette slot pp: palette iiii
an_pal:     ld a, 1
            call an_b
            push af
            call pal_rem
            ld a, 2
            call an_b
            ld l, a
            ld a, 3
            call an_b
            ld h, a
            pop af
            call pal_add
            ld a, 4
            call an_adv
            jp an_next
; 0E ff ssss: the sprite with flags (and palette slot ff & 1)
an_sprf:    call an_sf
            ld a, 4
            call an_adv
            jp an_next
an_sf:      ldh a, [an_drew]
            and a
            ret nz
            ld a, 1
            call an_b
            ld c, a
            and $C0
            ld b, a
            ld a, c
            and 1
            ld c, a
            push bc
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop bc
            ld a, [hl]
            xor b
            ld [an_f], a
            ld a, $27
            add a, c
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [an_pl], a
            xor a
            ld [an_dx], a
            ld [an_dy], a
            ld a, 2
            call an_b
            ld e, a
            ld a, 3
            call an_b
            ld d, a
            ; (fall through)
; a sprite request: sprite DE at the object's screen position (+12 / +16 hold it while the script
; runs) + an_dx / an_dy, flags an_f, palette an_pl
an_put:     ld a, [sprq_n]
            cp SPRQ_MAX
            ret nc
            push de                         ; (the sprite)
            ld a, $12                       ; x = +12 + dx -> an_x, y = +16 + dy -> BC
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            inc hl
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, [an_dx]
            ld l, a
            rla
            sbc a, a
            ld h, a
            add hl, de
            ld a, l
            ld [an_x], a
            ld a, h
            ld [an_x + 1], a
            ld de, 64                       ; (more than 64 px off the screen: no request; spr_q's
            add hl, de                      ;   own test, made before the queue)
            ld a, h
            and a
            jr z, .xo
            dec a
            jr nz, .off
            ld a, l
            cp 32
            jr nc, .off
.xo:        ld a, [an_dy]
            ld l, a
            rla
            sbc a, a
            ld h, a
            add hl, bc
            ld b, h
            ld c, l
            add hl, de
            ld a, h
            and a
            jr z, .yo
            dec a
            jr nz, .off
            ld a, l
            cp 16
            jr nc, .off
.yo:        ld a, [sprq_n]
            inc a
            ld [sprq_n], a
            dec a
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            pop de
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld a, [an_x]
            ld [hl+], a
            ld a, [an_x + 1]
            ld [hl+], a
            ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ld a, [an_f]
            ld [hl+], a
            ld a, [an_pl]
            ld [hl], a
            ret
.off:       pop de
            ret

; ---- program lookup: B:HL an original address -> HL our routine, A its bank (carry: none). NGP_CODE
; (build.py): entries of 6 bytes sorted by address: address (3), routine (2), bank
code_find:  ld a, l
            ld [cf_a], a
            ld a, h
            ld [cf_a + 1], a
            ld a, b
            ld [cf_a + 2], a
            ld hl, ngp_code
.l:         ld a, [hl]                      ; (linear: the table ends with $FF)
            cp $FF
            jr nz, .c
            inc hl
            ld a, [hl]
            dec hl
            cp $FF
            jr nz, .c
            scf
            ret
.c:         push hl
            ld de, cf_a
            ld b, 3
.m:         ld a, [de]
            cp [hl]
            jr nz, .x
            inc hl
            inc de
            dec b
            jr nz, .m
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            pop hl
            ld h, d
            ld l, e
            and a
            ret
.x:         pop hl
            ld de, 6
            add hl, de
            jr .l
; call HL in bank A, the caller's bank back (hbank)
far_call:   ld c, a                         ; (HL routine, A bank; returns its A, flags, BC, DE)
            ldh a, [hbank]
            push af
            ld a, c
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            call .go
            push af
            ld hl, sp + 3
            ld a, [hl]
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            pop hl
            ret
.go:        jp hl

; ---- palettes: GBC OBJ palettes 4-7 shared by the objects, by original palette id (refcount);
; +27 / +28 the object's slots 0 / 1 (the GBC palette, $FF none), +26 the default
; pal_add: HL = the palette id, A = the slot (AddObjPalette)
pal_add:    ld [pa_s], a
            ld a, l
            ld [pa_id], a
            ld a, h
            ld [pa_id + 1], a
            ld a, [pa_s]
            add a, $27
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp $FF
            ret nz
            push hl
            ld a, [pa_id]
            ld l, a
            ld a, [pa_id + 1]
            ld h, a
            ld b, 4                         ; the id already loaded?
            ld de, pal_ids
.f:         ld a, [de]
            cp l
            jr nz, .n
            inc de
            ld a, [de]
            dec de
            cp h
            jr z, .got
.n:         inc de
            inc de
            inc de
            dec b
            jr nz, .f
            ld b, 4                         ; a free one
            ld de, pal_ids + 2
.g:         ld a, [de]
            and a
            jr z, .new
            inc de
            inc de
            inc de
            dec b
            jr nz, .g
            call pal_near                   ; (none free: the loaded palette nearest in colour,
            pop hl                          ;   borrowed: bit 7, so pal_rem leaves its owners alone)
            or $80
            ld [hl], a
            ld c, a
            ld a, $26
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            ret
.new:       dec de
            dec de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            dec de
            push de
            call pal_load                   ; (HL id -> GBC palette 4 + (DE - pal_ids) / 3)
            pop de
.got:       inc de                          ; count + 1
            inc de
            ld a, [de]
            inc a
            ld [de], a
            ld a, e
            sub low(pal_ids) + 2
            ld c, 0
.dv:        sub 3
            jr c, .dd
            inc c
            jr .dv
.dd:        ld a, c
            add a, 4
            pop hl
            ld [hl], a
            ld c, a
            ld a, $26
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            ret
; the loaded palette (GBC OBJ 4-7) nearest to palette id pa_id -> A: the sum over its 3 colours of the
; RGB555 components' differences, least
pal_near:   ld a, [pa_id]
            ld l, a
            ld a, [pa_id + 1]
            ld h, a
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            add hl, hl
            ld de, PALCOLL & $FFFF
            add hl, de
            ld b, PALCOLL >> 16
            call ngp_map
            ld de, pn_c
            ld b, 3
.c:         call ngp_rd
            ld c, a
            call ngp_rd
            push hl
            push bc
            call c12_15
            pop bc
            pop hl
            dec b
            jr nz, .c
            ld a, $FF
            ld [pn_best], a
            ld a, 4
            ld [pn_s], a
            ld b, 0                         ; B: the slot (0-3)
.s:         ld a, b
            add a, a
            add a, a
            add a, a
            add a, low(pal_buf) + 2
            ld l, a
            ld a, high(pal_buf)
            adc 0
            ld h, a
            ld de, pn_c
            ld c, 0                         ; C: the error (saturating at 255)
.k:         push bc
            ld a, [de]                      ; wanted: E:D-like word in (pn_c), loaded at (HL)
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            inc de
            push de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            push hl
            call .diff                      ; A = |dr| + |dg| + |db|
            pop hl
            pop de
            pop bc
            add a, c
            jr nc, .ok
            ld a, $FF
.ok:        ld c, a
            ld a, e
            sub low(pn_c) + 6
            jr nz, .k
            ld a, [pn_best]
            cp c
            jr c, .n
            jr z, .n
            ld a, c
            ld [pn_best], a
            ld a, b
            add a, 4
            ld [pn_s], a
.n:         inc b
            ld a, b
            cp 4
            jr nz, .s
            ld a, [pn_s]
            ret
; BC, DE two RGB555 colours -> A = the sum of their components' differences
.diff:      ld a, c                         ; red: bits 0-4
            and 31
            ld h, a
            ld a, e
            and 31
            call .ad
            ld l, a
            ld a, c                         ; green: bits 5-9
            srl b
            rr c
            srl d
            rr e
            ld a, c
            srl a
            srl a
            srl a
            srl a
            and 31
            ld h, a
            ld a, e
            srl a
            srl a
            srl a
            srl a
            and 31
            call .ad
            add a, l
            ld l, a
            ld a, b                         ; blue: bits 10-14 (now 9-13: B bits 1-5)
            srl a
            and 31
            ld h, a
            ld a, d
            srl a
            and 31
            call .ad
            add a, l
            ret
.ad:        sub h                           ; |A - H|
            ret nc
            cpl
            inc a
            ret
; pal_rem: slot A given back (RemoveObjPal)
pal_rem:    ld c, a
            ld a, $27
            add a, c
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [hl], $FF
            cp $FF
            ret z
            sub 4
            ret c
            cp 4                            ; (a borrowed one, bit 7: not ours to give back)
            ret nc
            ld c, a
            add a, a
            add a, c
            add a, 2
            ld l, a
            ld h, 0
            ld de, pal_ids
            add hl, de
            ld a, [hl]
            and a
            ret z
            dec [hl]
            ret
; the palette id HL into GBC OBJ palette 4 + n (DE = its pal_ids entry): the palette collection's
; 3 colours (12-bit) as RGB555, colour 0 transparent; queued for the V-Blank
pal_load:   ld a, e
            sub low(pal_ids)
            ld c, 0
.dv:        sub 3
            jr c, .dd
            inc c
            jr .dv
.dd:        ld a, c
            add a, 4
            ld [pa_slot], a
            ld d, h                         ; PALCOLL + 6 id
            ld e, l
            add hl, hl
            add hl, de
            add hl, hl
            ld de, PALCOLL & $FFFF
            add hl, de
            ld b, PALCOLL >> 16
            call ngp_map
            ld a, [pa_slot]                 ; pal_buf + 8 (slot - 4)
            sub 4
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            push hl
            ld hl, pal_buf
            add hl, de
            ld d, h
            ld e, l
            pop hl
            inc de                          ; (colour 0: transparent, left)
            inc de
            ld b, 3
.c:         call ngp_rd                     ; 12-bit -> 15-bit
            ld c, a
            call ngp_rd
            push hl
            push bc
            call c12_15
            pop bc
            pop hl
            dec b
            jr nz, .c
            ld a, [pa_slot]                 ; the slot to load in the V-Blank
            sub 4
            ld c, a
            ld a, 1
            inc c
.s:         dec c
            jr z, .m
            add a, a
            jr .s
.m:         ld hl, pal_dirty
            or [hl]
            ld [hl], a
            ret
; C = the colour's low byte (g << 4 | r), A = high (b) -> [DE] (RGB555, 2 bytes), DE += 2
c12_15:     and $0F
            call .v5
            ld h, a                         ; b5
            ld a, c
            and $0F
            call .v5
            ld l, a                         ; r5
            ld a, c
            swap a
            and $0F
            call .v5
            ld c, a                         ; g5
            and 7
            swap a
            add a, a
            or l
            ld [de], a
            inc de
            ld a, c
            srl a
            srl a
            srl a
            ld c, a
            ld a, h
            add a, a
            add a, a
            or c
            ld [de], a
            inc de
            ret
.v5:        ld b, a                         ; v x 2 + v >> 3
            srl b
            srl b
            srl b
            add a, a
            add a, b
            ret
; in the V-Blank: changed object palettes into GBC OBJ palettes 4-7
pal_vbl:    ld a, [pal_dirty]
            and a
            ret z
            ld c, a
            xor a
            ld [pal_dirty], a
            ld hl, pal_buf
            ld b, 4
            ld a, $80 | 32
.p:         srl c
            jr nc, .n
            ldh [rOCPS], a
            push af
            ld e, 8
.w:         ld a, [hl+]
            ldh [rOCPD], a
            dec e
            jr nz, .w
            pop af
            jr .nn
.n:         push de
            ld de, 8
            add hl, de
            pop de
.nn:        add a, 8
            dec b
            jr nz, .p
            ret

; ---- hit boxes (CheckCollision): two lists of boxes (x, y signed starts; w, h sizes; $8080 ends),
; each at a position (Y bottom-up) with mirroring flags; carry when any two overlap
; in: hb_a (box list, original address, 3 bytes), hb_ax / hb_ay, hb_af; hb_b..., the same
hb_check:   ld a, [hb_a + 2]
            and a
            ret z                           ; (no box: carry clear)
            ld a, [hb_b + 2]
            and a
            ret z
            ld hl, hb_a                     ; (far apart: no overlap; the lists' radii, hb_rad)
            call hb_rad
            ld a, d
            ld [hb_rr], a
            ld a, e
            ld [hb_rr + 1], a
            ld a, l                         ; (its cache entry: box count, single box)
            ld [hb_ea], a
            ld a, h
            ld [hb_ea + 1], a
            ld a, l                         ; (A's entry kept while B is looked up)
            and $F8
            ld [hb_keep], a
            ld hl, hb_b
            call hb_rad
            ld a, HB_NOKEEP
            ld [hb_keep], a
            ld a, l
            ld [hb_eb], a
            ld a, h
            ld [hb_eb + 1], a
            ld a, [hb_rr]
            ld b, a
            push de
            ld hl, hb_ax
            call .far
            pop de
            ret nc
            ld a, [hb_rr + 1]
            ld b, a
            ld d, e
            ld hl, hb_ax + 2
            call .far
            ret nc
            ld a, [hb_ea]                   ; one box each, radii known: relative 8-bit intervals
            ld l, a                         ;   (both entries in the cache: not the same slot)
            ld a, [hb_eb]
            cp l
            jr z, .go
            ld e, a
            ld a, [hb_ea + 1]
            ld h, a
            ld a, [hb_eb + 1]
            ld d, a
            ld a, [hl]
            dec a
            ld b, a
            ld a, [de]
            dec a
            or b
            jr nz, .go
            ld a, [hb_rr]
            inc a
            jr z, .go
            ld a, [hb_rr + 1]
            inc a
            jr z, .go
            ld a, [hb_ax + 4]               ; X: A's interval -> hb_iv, B's -> DE
            rla
            call .pa
            inc hl
            call hb_ivx
            call .kiv
            ld a, [hb_bx + 4]
            rla
            call .pb
            inc hl
            call hb_ivx
            ld hl, hb_ax
            call hb_ovl
            ret nc
            ld a, [hb_ax + 4]               ; Y (mirrored: bit 6)
            rla
            rla
            call .pa
            inc hl
            inc hl
            call hb_ivy
            call .kiv
            ld a, [hb_bx + 4]
            rla
            rla
            call .pb
            inc hl
            inc hl
            call hb_ivy
            ld hl, hb_ax + 2
            jp hb_ovl
.kiv:       ld a, d                         ; (A's interval kept)
            ld [hb_iv], a
            ld a, e
            ld [hb_iv + 1], a
            ret
.pa:        push af                         ; HL = A's / B's entry (flags kept)
            ld a, [hb_ea]
            ld l, a
            ld a, [hb_ea + 1]
            ld h, a
            pop af
            ret
.pb:        push af
            ld a, [hb_eb]
            ld l, a
            ld a, [hb_eb + 1]
            ld h, a
            pop af
            ret
; |[HL] - [HL + 8]| <= B + D (radii; $FF: unknown): carry (they may overlap)
.far:       ld a, b
            cp $FF
            jr z, .yes
            ld a, d
            cp $FF
            jr z, .yes
            add a, b
            ld b, a                         ; B = the sum (<= 254)
            ld a, [hl+]
            ld e, a
            ld d, [hl]                      ; DE = A's
            ld a, l
            add a, 7
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = B's
            ld a, e
            sub l
            ld e, a
            ld a, d
            sbc h
            jr nc, .pos
            cpl                             ; (negative: negate)
            ld d, a
            ld a, e
            cpl
            ld e, a
            inc de
            ld a, d
.pos:       and a
            ret nz                          ; (256 or more apart: carry clear)
            ld a, b
            cp e                            ; (sum < distance: carry, then clear)
            ccf
            ret
.yes:       scf
            ret
.go:        ld a, [hb_a]
            ld [hb_pa], a
            ld a, [hb_a + 1]
            ld [hb_pa + 1], a
            ld a, [hb_a + 2]
            ld [hb_pa + 2], a
.a:         ld hl, hb_pa                    ; box of A -> hb_r1 (x0, x1, y0, y1)
            ld de, hb_ax
            ld bc, hb_r1
            call hb_box
            ret nc                          ; (the list's end: no overlap)
            ld a, [hb_b]
            ld [hb_pb], a
            ld a, [hb_b + 1]
            ld [hb_pb + 1], a
            ld a, [hb_b + 2]
            ld [hb_pb + 2], a
.b:         ld hl, hb_pb
            ld de, hb_bx
            ld bc, hb_r2
            call hb_box
            jr nc, .na
            call hb_over
            ret c
            ld hl, hb_pb
            call hb_next
            jr .b
.na:        ld hl, hb_pa
            call hb_next
            jr .a
; the list pointer at [HL] += 4
hb_next:    ld a, [hl]
            add a, 4
            ld [hl+], a
            ret nc
            inc [hl]
            ret
; X interval of the box at [HL] (start, size at [HL + 2]), carry = mirrored -> D = lo, E = hi
; (GetHitBoxCoords: [s, s + w - 1], mirrored [-s - w, -s - 1])
hb_ivx:     ld b, [hl]
            inc hl
            inc hl
            ld c, [hl]
            jr c, .m
            ld a, b
            ld d, a
            add a, c
            dec a
            ld e, a
            jr hb_ivs
.m:         ld a, b
            cpl
            ld e, a
            sub c
            inc a
            ld d, a
            jr hb_ivs
; Y interval: [s, s + h - 1], mirrored [2 - s - h, 1 - s]
hb_ivy:     ld b, [hl]
            inc hl
            inc hl
            ld c, [hl]
            jr c, .m
            ld a, b
            ld d, a
            add a, c
            dec a
            ld e, a
            jr hb_ivs
.m:         ld a, b
            cpl
            inc a
            inc a
            ld e, a
            sub c
            inc a
            ld d, a
hb_ivs:     ret
; A's interval (hb_iv) at [HL], B's (DE) at [HL + 8]: they overlap -> carry
; (a0 - b1 <= pB - pA <= a1 - b0)
hb_ovl:     ld a, [hl+]
            ld c, a
            ld b, [hl]                      ; BC = pA
            ld a, l
            add a, 7
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = pB
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a                         ; HL = pB - pA
            push hl
            ld a, [hb_iv]                   ; HL - a0 + b1 >= 0
            call .sub
            ld a, e
            call .add
            pop bc
            bit 7, h
            jr z, .o1
            and a
            ret
.o1:            ld a, [hb_iv + 1]               ; a1 - b0 - (pB - pA) >= 0
            ld l, a
            rla
            sbc a, a
            ld h, a
            ld a, d
            call .sub
            ld a, l
            sub c
            ld l, a
            ld a, h
            sbc b
            ld h, a
            bit 7, h
            scf
            ret z
            and a
            ret
.sub:       push de                         ; HL -= sext(A)
            ld e, a
            rla
            sbc a, a
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            pop de
            ret
.add:       push de                         ; HL += sext(A)
            ld e, a
            rla
            sbc a, a
            ld d, a
            add hl, de
            pop de
            ret
; a box list's radii (HL = its 3-byte address) -> D (X), E (Y): every box of the list lies within
; the radius of the position either way, mirrored or not; $FF when over 125 (2-way cache at HBL)
hb_rad:     ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld a, e                         ; (12 sets of 2 entries, 8 bytes each, in HBL's page)
            rrca
            rrca
            xor d
            xor b
            and 15
            cp 12
            jr c, .s
            sub 4
.s:         swap a
            add a, low(HBL)
            ld l, a
            ld c, a                         ; C = the set
            ld h, high(HBL)
            ld a, [hl+]
            cp e
            jr nz, .w2
            ld a, [hl+]
            cp d
            jr nz, .w2
            ld a, [hl+]
            cp b
            jr nz, .w2
.hit:       ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld e, a
            ret                             ; (HL: the box count, 0: not kept)
.w2:        ld a, c
            or 8
            ld l, a
            ld a, [hl+]
            cp e
            jr nz, .miss
            ld a, [hl+]
            cp d
            jr nz, .miss
            ld a, [hl+]
            cp b
            jr z, .hit
.miss:      ld a, [hb_keep]                 ; (hb_check's side A kept: its entry stays put; 4: none)
            sub c
            jr z, .in1                      ;   (A in way 0: the new one into way 1)
            cp 8
            jr z, .in0                      ;   (A in way 1: the new one over way 0)
            ld l, c                         ; way 0 moves to way 1, the new one into way 0
            ld a, [hl+]
            ld [hb_t], a
            ld a, [hl+]
            ld [hb_t + 1], a
            ld a, [hl+]
            ld [hb_t + 2], a
            push bc
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, l
            or 8
            ld l, a
            dec l
            ld a, c
            ld [hl-], a
            ld a, b
            ld [hl-], a
            ld a, [hb_t + 2]
            ld [hl-], a
            ld a, [hb_t + 1]
            ld [hl-], a
            ld a, [hb_t]
            ld [hl], a
            pop bc
.in0:       ld l, c
            jr .wr
.in1:       ld a, c
            or 8
            ld l, a
.wr:        ld [hl], e
            inc hl
            ld [hl], d
            inc hl
            ld [hl], b
            inc hl
            push hl
            ld h, d
            ld l, e
            call ngp_map
            xor a
            ld [hb_rx], a
            ld [hb_ry], a
            ld a, 16
            ld [hb_rn], a
.l:         ld de, hb_t
            ld c, 4
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            ld a, [hb_t]
            cp $80
            jr nz, .b
            ld a, [hb_t + 1]
            cp $80
            jr z, .done
.b:         push hl
            ld a, [hb_t]
            ld b, a
            ld a, [hb_t + 2]
            ld c, a
            call .r
            ld hl, hb_rx
            cp [hl]
            jr c, .x
            ld [hl], a
.x:         ld a, [hb_t + 1]
            ld b, a
            ld a, [hb_t + 3]
            ld c, a
            call .r
            ld hl, hb_ry
            cp [hl]
            jr c, .y
            ld [hl], a
.y:         pop hl
            ld a, [hb_rn]
            dec a
            ld [hb_rn], a
            jr nz, .l
            ld a, $FF                       ; (a long list: unknown)
            ld [hb_rx], a
            ld [hb_ry], a
.done:      pop hl
            ld a, [hb_rx]
            ld [hl+], a
            ld d, a
            ld a, [hb_ry]
            ld [hl+], a
            ld e, a
            ld [hl], 0                      ; (the count: the single-box fast path not used)
            ret
; B = start (signed), C = size -> A = max(|s|, |s + w|) + 2, $FF when over 125
.r:         ld a, b
            bit 7, a
            jr z, .p
            ld a, c                         ; (s < 0: s + w = w - |s|; carry: >= 0)
            add a, b
            jr c, .pp
            cpl
            inc a
.pp:        ld e, a                         ; E = |s + w|
            ld a, b
            cpl
            inc a                           ; A = |s|
            cp e
            jr nc, .m3
            ld a, e
            jr .m3
.p:         add a, c                        ; (s >= 0: s + w >= s)
            jr c, .big
.m3:        cp 126
            jr nc, .big
            add a, 2
            ret
.big:       ld a, $FF
            ret
; GetHitBoxCoords: the box at the pointer [HL], position / flags [DE] (x 2, y 2, flags) -> [BC]:
; x0, x1, y0, y1 (16 bits each); carry clear at the end ($8080)
hb_box:     push bc
            push de
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld b, [hl]
            ld a, e                         ; (a cache of 16 decoded boxes: key the pointer)
            rrca
            rrca
            xor d
            and $0F
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(HBC)
            ld a, [hl+]
            cp e
            jr nz, .miss
            ld a, [hl+]
            cp d
            jr nz, .miss
            ld a, [hl+]
            cp b
            jr nz, .miss
            inc hl
            ld de, hb_t
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            jr .got
.miss:      ld a, l
            and $F8
            ld l, a
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld [hl], b
            inc l
            inc l
            push hl
            ld h, d
            ld l, e
            call ngp_map
            ld de, hb_t
            ld c, 4
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            pop hl
            ld a, [hb_t]
            ld [hl+], a
            ld a, [hb_t + 1]
            ld [hl+], a
            ld a, [hb_t + 2]
            ld [hl+], a
            ld a, [hb_t + 3]
            ld [hl], a
.got:       pop de
            pop bc
            ld a, [hb_t]
            cp $80
            jr nz, .ok
            ld a, [hb_t + 1]
            cp $80
            jr nz, .ok
            and a
            ret
.ok:        push bc                         ; the position
            ld a, [de]
            ld l, a
            inc de
            ld a, [de]
            ld h, a
            inc de
            ld a, [de]
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            inc de
            ld a, [de]
            ld [hb_fl], a
            push hl                         ; (X)
            ld a, [hb_t + 1]                ; Y: start sy, size h-1
            ld l, a
            rla
            sbc a, a
            ld h, a
            ld a, [hb_t + 3]
            dec a
            ld e, a
            ld d, 0
            ld a, [hb_fl]
            bit 6, a
            jr nz, .vm
            add hl, bc                      ; y0 = Y + sy, y1 = y0 + h - 1
            ld b, h
            ld c, l
            add hl, de
            jr .ys
.vm:        push de                         ; mirrored: y1 = Y - sy + 1... (Y + 1 - sy), y0 = y1 - h + 1
            ld a, c
            sub l
            ld e, a
            ld a, b
            sbc h
            ld d, a
            inc de
            ld h, d
            ld l, e
            pop de
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc d
            ld b, a
.ys:        ld a, l
            ld [hb_y1], a
            ld a, h
            ld [hb_y1 + 1], a
            ld a, c
            ld [hb_y0], a
            ld a, b
            ld [hb_y0 + 1], a
            pop bc                          ; (X)
            ld a, [hb_t]                    ; X: start sx, size w-1
            ld l, a
            rla
            sbc a, a
            ld h, a
            ld a, [hb_t + 2]
            dec a
            ld e, a
            ld d, 0
            ld a, [hb_fl]
            bit 7, a
            jr nz, .hm
            add hl, bc                      ; x0 = X + sx, x1 = x0 + w - 1
            ld b, h
            ld c, l
            add hl, de
            jr .xs
.hm:        push de                         ; mirrored: x1 = X - 1 - sx + ... (X - 1 - sx), x0 = x1 - (w - 1)
            ld a, c
            sub l
            ld e, a
            ld a, b
            sbc h
            ld d, a
            dec de
            ld h, d
            ld l, e
            pop de
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc d
            ld b, a
.xs:        pop de                          ; [out] x0, x1, y0, y1
            ld a, c
            ld [de], a
            inc de
            ld a, b
            ld [de], a
            inc de
            ld a, l
            ld [de], a
            inc de
            ld a, h
            ld [de], a
            inc de
            ld a, [hb_y0]
            ld [de], a
            inc de
            ld a, [hb_y0 + 1]
            ld [de], a
            inc de
            ld a, [hb_y1]
            ld [de], a
            inc de
            ld a, [hb_y1 + 1]
            ld [de], a
            scf
            ret
; hb_r1 and hb_r2 overlap -> carry (x0a <= x1b, x0b <= x1a, y0b <= y1a, y0a <= y1b; signed)
hb_over:    ld hl, hb_r1
            ld de, hb_r2 + 2
            call s16gt
            jr c, .no
            ld hl, hb_r2
            ld de, hb_r1 + 2
            call s16gt
            jr c, .no
            ld hl, hb_r2 + 4
            ld de, hb_r1 + 6
            call s16gt
            jr c, .no
            ld hl, hb_r1 + 4
            ld de, hb_r2 + 6
            call s16gt
            jr c, .no
            scf
            ret
.no:        and a
            ret
; [HL] > [DE] (signed 16) -> carry, carry flipped by the caller: here carry = greater
s16gt:      inc hl                          ; (the high bytes' signs flipped first: an xor
            inc de                          ;   between the sub and the sbc loses the borrow)
            ld a, [hl]
            xor $80
            ld b, a
            ld a, [de]
            xor $80
            ld c, a
            dec hl
            dec de
            ld a, [de]
            sub [hl]
            ld a, c
            sbc b                           ; ([DE] - [HL]): borrow when [HL] > [DE]
            ret

; the object's box (+2E body / +32 attack) and position into side A or B: A = the box offset,
; DE = hb_a or hb_b (box 3 bytes, x 2, y 2, flags; laid out as hb_a, hb_ax..)
hb_obj:     push de
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            push de
            ld a, $12
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld c, [hl]                      ; (+14 flags)
            inc hl
            inc hl
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            ret
; the player's box (+2E / +32 of PL) into side B
hb_plr:     ld l, a
            ld h, high(PL)
            ld de, hb_b
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            ld hl, P_X
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ld c, [hl]
            ld hl, P_Y
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            inc de
            ld a, c
            ld [de], a
            ret
; Coll_TouchPlr: object body vs player body; Coll_AtkByPlr: object body vs player attack box;
; Coll_AtkPlrHurt: object attack box vs player body (then Plr_TakeHit)
coll_touch: ld a, $2E
            ld c, $2E
            jr coll_gen
coll_atkby: ld a, $2E
            ld c, $32
            jr coll_gen
coll_atkhurt:
            ld a, $32
            ld c, $2E
            call coll_gen
            ret nc
            jp plr_hit
; the object's list at +A against the player's at PL + C: carry when they overlap. Far apart (the
; positions further than the two lists' radii either way): no copies, no box walk
coll_gen:   ld [hb_po], a
            ld b, a
            ld a, c
            ld [hb_po + 1], a
            ldh a, [oz]
            or b
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            inc hl
            inc hl
            ld a, [hl-]
            and a
            ret z                           ; (no box)
            dec hl
            call hb_rad
            ld a, d
            ld [hb_rr], a
            ld a, e
            ld [hb_rr + 1], a
            ld a, l
            and $F8
            ld [hb_keep], a
            ld a, [hb_po + 1]
            ld l, a
            ld h, high(PL)
            inc hl
            inc hl
            ld a, [hl-]
            and a
            jr z, .no
            dec hl
            call hb_rad
            ld a, HB_NOKEEP
            ld [hb_keep], a
            push de                         ; (D, E: the player's radii)
            ld a, [hb_rr]                   ; X: |object - player| <= the radii's sum
            ld b, a
            ld c, d
            ld a, $12
            ld de, P_X
            call .near
            pop de
            ret nc
            ld a, [hb_rr + 1]
            ld b, a
            ld c, e
            ld a, $16
            ld de, P_Y
            call .near
            ret nc
            ld a, [hb_po]                   ; near: the full test
            ld de, hb_a
            call hb_obj
            ld a, [hb_po + 1]
            call hb_plr
            jp hb_check
.no:        ld a, HB_NOKEEP
            ld [hb_keep], a
            and a
            ret                             ; (carry clear)
; B, C: the radii ($FF unknown); the object's coordinate at +A, the player's at [DE]: carry when near
.near:
hb_near:    ld l, a
            ld a, b
            inc a
            jr z, .yes
            ld a, c
            inc a
            jr z, .yes
            ld a, b
            add a, c
            ld b, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [de]
            ld c, a
            inc de
            ld a, [hl+]
            sub c
            ld c, a
            ld a, [de]
            ld e, a
            ld a, [hl]
            sbc e
            jr nc, .p
            ld h, a                         ; (negative: negate H:C)
            xor a
            sub c
            ld c, a
            ld a, 0
            sbc h
.p:         and a
            ret nz                          ; (256 or more apart)
            ld a, b
            cp c
            ccf
            ret
.yes:       scf
            ret

FLICKYPAL  = $39F78D               ; FlickyPals (4 words) / FlickySprs (4 pointers)
FLICKYSPR  = $39F77D
; ---- BadnikDestroy: the player bounces when coming down onto it; then the explosion
badnik_destroy:
            ld a, [P_FL]                    ; in the air and above it: rebound
            bit 1, a
            jr z, .x
            ld a, $16
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [P_Y]
            sub e
            ld a, [P_Y + 1]
            sbc d
            jr c, .x
            ld hl, P_FL
            set 3, [hl]
.x:         ld a, 1
            call pal_rem
            xor a
            call pal_rem
            ld a, $2E                       ; (no more hits)
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld b, 8
.z:         ld [hl+], a
            dec b
            jr nz, .z
            call st_read                    ; the structure's +8 -> +0D (bit 2: an animal inside)
            ld a, [t_st + 8]
            ld e, a
            ld a, $0D
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            bit 2, e
            jr z, .ex
            ld hl, 100                      ; (sub_39CCEB: 100 points)
            call add_score
            call rng_next                   ; a Flicky: FlickyPals / FlickySprs [RNG & 3]
            ld a, l
            and 3
            add a, a
            push af
            ld hl, FLICKYPAL & $FFFF
            ld b, FLICKYPAL >> 16
            call ngp_get_w
            ld a, 1
            call pal_add
            pop af
            add a, a
            ld hl, FLICKYSPR & $FFFF
            ld b, FLICKYSPR >> 16
            call ngp_get_w
            ld a, $3A
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            ld a, $18
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a                     ; (+1A)
            ld [hl+], a
            ld a, $80                       ; (+1C: up at $480)
            ld [hl+], a
            ld [hl], $04
.ex:        ld hl, EXPLODE & $FFFF          ; the explosion's script (AniScr_39F768), palette $89
            ld b, EXPLODE >> 16
            call set_script
            ld hl, $89
            xor a
            call pal_add
            ld hl, $99                      ; (object destroyed)
            call snd_play
            ld hl, .run
            xor a
            jp obj_setprg
.run:       call .fl
            call do_sprite_anim
            ret nc
            ld a, $0D
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            bit 2, [hl]
            jr z, .end
            ld a, $10                       ; the animal 20 steps more
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 20
            ld hl, .fly
            xor a
            jp obj_setprg
.fly:       call .fl
            ld a, $10
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            dec [hl]
            ret nz
.end:       call obj_deact_gone
            jp obj_kill
.fl:        ld a, $0D                       ; the animal: +18 (8.8 height) += +1C, +1C - $40
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            bit 2, [hl]
            ret z
            ld a, $1C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, $18
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ld e, a                         ; (the height's whole part, unsigned)
            ld a, $1C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            sub $40
            ld [hl+], a
            ld a, [hl]
            sbc 0
            ld [hl], a
            push de
            call o_scr
            pop de
            ld a, [o_sy]                    ; (up: the screen Y - height)
            sub e
            ld [o_sy], a
            ld a, [o_sy + 1]
            sbc 0
            ld [o_sy + 1], a
            ld a, $28
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld c, [hl]
            ld a, $3A
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            inc hl
            ld d, [hl]
            ld a, $14
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            jp o_putspr
; the word at B:HL + A (original data) -> DE
ngp_get_w:  add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         push bc
            call ngp_map
            call ngp_rd
            ld e, a
            call ngp_rd
            ld d, a
            pop bc
            ret
; sub_39CCEB: score + HL
add_score:  ld a, [score]
            add a, l
            ld [score], a
            ld a, [score + 1]
            adc a, h
            ld [score + 1], a
            ret nc
            ld hl, score + 2
            inc [hl]
            ret nz
            inc hl
            inc [hl]
            ret
; SomeObjDestruct: a level object loads again later (LvlObjFlags bit 0 off) unless its structure's +8
; bit 0 is clear: then never again (bit 2)
obj_deact_gone:
            ld a, $3C
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            cp $FE
            ret nc
            ld c, a
            ld a, [hl]
            cpl
            cp c
            ret nz
            ld l, c
            ld h, high(LVLOBJF)
            res 0, [hl]
            push hl
            call st_read
            pop hl
            ld a, [t_st + 8]                ; (st_read maps another bank: the caller's back)
            bit 0, a
            jr nz, .x
            set 2, [hl]
.x:         jp rbank

; ---- Plr_TakeHit: nothing while invulnerable / invincible / dead; a shield is lost; with no rings
; the player dies, else the rings are lost (ScatterRings: later) and Plr_Hurt; 150 frames
; invulnerable; carry when hurt
plr_hit:    ld a, [death]
            and a
            ret nz
            ld a, [P_INV]
            ld b, a
            ld a, [P_INV + 1]
            or b
            ret nz
            ld hl, P_FL
            bit 6, [hl]
            ret nz
            bit 5, [hl]
            jr z, .r
            res 5, [hl]
            ld hl, $87                      ; (Plr_LoseShield)
            call snd_play
            jr .hurt
.r:         ld a, [rings]
            ld b, a
            ld a, [rings + 1]
            or b
            jr nz, .lose
            ld hl, $87                      ; (Plr_Death)
            call snd_play
            ld a, 1                         ; (DoDeath 1)
            ld [death], a
            ld hl, p_death
            ld a, 1
            call far_call
            and a
            ret
.lose:      xor a
            ld [rings], a
            ld [rings + 1], a
            ld hl, $88                      ; (ScatterRings: Ring Loss)
            call snd_play
.hurt:      ld hl, p_hurt
            ld a, l
            ld [P_STATE], a
            ld a, h
            ld [P_STATE + 1], a
            ld a, 150
            ld [P_INV], a
            xor a
            ld [P_INV + 1], a
            scf
            ret

chunkmap:   incbin_bytes CHUNKMAP
lvlobjs:    incbin_bytes LVLOBJS
ngp_code:   incbin_bytes NGPCODE

obj2_end:

section wram, $C640
score:      ds 4                            ; the score (sub_39CCEB)
an_p:       ds 3
an_ck:      ds 3
an_cb:      ds 1
an_ch:      ds 2
an_f:       ds 1
an_pl:      ds 1
an_dx:      ds 1
an_dy:      ds 1
an_n:       ds 1
an_o:       ds 1
an_t:       ds 1
an_sv:      ds 3
cf_a:       ds 3
pa_s:       ds 1
pa_slot:    ds 1
pa_t:       ds 1
pal_ids:    ds 12
pa_id:      ds 2
pal_dirty:  ds 1
pal_buf:    ds 32
hb_rr:      ds 2
hb_rc:      ds 1
hb_keep:    ds 1
hb_po:      ds 2
an_x:       ds 2
hb_r1b:     ds 4
hb_ea:      ds 2
hb_eb:      ds 2
hb_iv:      ds 2
hb_rx:      ds 1
hb_ry:      ds 1
hb_rn:      ds 1
hb_a:       ds 3
hb_ax:      ds 5
hb_b:       ds 3
hb_bx:      ds 5
hb_pa:      ds 3
hb_pb:      ds 3
hb_t:       ds 4
hb_fl:      ds 1
hb_y0:      ds 2
hb_y1:      ds 2

section hram, $FFEC
an_drew:    ds 1

section wram, $C0EE                 ; (after game.s's opt_apo)
pn_c:       ds 6
pn_best:    ds 1
pn_s:       ds 1

section wram, $C1EC                 ; (after game.s's prof_t: the $C640 section had run 6 bytes into ospr.s's)
hb_r1:      ds 8
hb_r2:      ds 8
