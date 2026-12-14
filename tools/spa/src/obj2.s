section bank 0, obj_end
; ---- the objects (2): animation scripts (DoAnimScript, AniScriptJmpTbl), sprites (AddSpriteObject),
; palettes (AddObjPalette / RemoveObjPal), hit boxes (CheckCollision, GetHitBoxCoords, Coll_*),
; the player hit (Plr_TakeHit), BadnikDestroy.

; ---- scripts: +1E the script (original address, 4 bytes), +22 the timer (word: high byte frames),
; +24 the speed ($100)
; set_script: B:HL = the script (SetAniScriptObj)
set_script: push hl
            push bc
            ldh a, [oz]
            or $1E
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
            ld a, [scam_x]
            ld c, a
            ld a, e
            sub c
            ld [hl+], a
            ld a, [scam_x + 1]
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
            ld a, [scam_y]
            add a, 151
            ld e, a
            ld a, [scam_y + 1]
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
            ldh [an_tf], a
            ldh a, [oz]
            or $22                          ; timer += speed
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
            ldh a, [oz]
            or $22
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            inc hl
            ld [hl], b
            ; what the script does from its place kept (an_keep; the same for every object there), and the step's
            ; case the kept one (the wait lasting, or just over; the condition's outcome): from the table, nothing
            ; read from the script
            ldh a, [oz]
            or $1E
            ld e, a
            ldh a, [oz + 1]
            ld d, a                         ; DE = +1E
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            inc e
            ld a, [de]                      ; (no script: the original reads its command at address 0, the I/O
            and a                           ;   page: 00, ended)
            jr z, .null
            ; the ROM's table first (anitab.py: every case of every script place, made when the ROM is built):
            ; the directory by the place's low 10 bits, then that bucket's entries one after the other
            ld a, b
            and 3
            ld h, a
            ld l, c
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            set 6, h
            ld a, 1                         ; (the table's banks: 256 and up; cur_rbh: the interrupts' way back)
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, ANI_BANK
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            and a
            jr z, .rno
            ld e, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld a, e
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh a, [oz + 1]
            ld d, a
.rl:        ld a, [hl]
            cp c
            jr nz, .rno
            push hl
            call .try
            pop hl
            jr nc, .hit
            ld a, l                         ; (6 entries a page)
            add a, 42
            ld l, a
            cp 252
            jr nz, .rl
            inc h
            ld l, 0
            jr .rl
.rno:       xor a                           ; not there (a script the table's maker could not follow): the
            ldh [an_tf], a                  ;   table in RAM, kept as the scripts run
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ldh a, [oz + 1]
            ld d, a
            call an_ent
            push hl
            call .try
            pop hl
            jr nc, .hit
            ld a, l                         ; (the other of the pair: the cases with the wait just over)
            xor $80
            ld l, a
            push hl
            call .try
            pop hl
            jp c, .slow
.hit:       ld a, l                         ; (HL: the entry)
            add a, 5
            ld l, a
            ldh a, [oz + 1]
            ld d, a
            ldh a, [oz]
            or $1E
            ld e, a
            ld a, [hl+]                     ; +1E: where the script is after it
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc l                           ; (+9: the writes' number in bits 4-5)
            ld a, [hl]
            swap a
            and 3
            jr z, .nw
            ld b, a
            push hl
            ld a, l
            add a, 21
            ld l, a                         ; (+30)
.kw:        ldh a, [oz]
            or [hl]
            inc l
            ld e, a
            ld a, [hl+]
            ld c, a
.kwc:       ld a, [hl+]
            ld [de], a
            inc e
            dec c
            jr nz, .kwc
            dec b
            jr nz, .kw
            pop hl
.nw:        ldh a, [an_tg]
            ld c, a                         ; C = the kind
            bit 7, c
            jr z, .nt
            ldh a, [oz]                     ; (the wait over: the timer's frames from 0)
            or $23
            ld e, a
            xor a
            ld [de], a
.nt:        inc l
            inc l                           ; (+11: the bounds)
            push hl
            ld a, [hl]
            and a
            jr z, .kv                       ; (none)
            ldh a, [oz]
            or $12
            ld e, a
            call .far
            jr c, .kv
            inc e
            inc e
            inc e
            call .far
.kv:        pop hl
            jr c, .koff                     ; no piece near the screen: nothing to show
            ld a, l
            add a, 4
            ld l, a                         ; (+15: the sprites)
            ld a, c
            and 7
            cp 4
            jr z, .k1
            ld b, a
.kp:        push bc
            ld de, AN_CMD + 1               ; (ff, the sprite, the offsets)
            ld b, 5
.kc:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .kc
            push hl
            ld a, [AN_CMD + 1]
            bit 1, a
            jr nz, .ke
            call an_sfp
            jr .kn
.ke:        call an_sf
.kn:        pop hl
            pop bc
            dec b
            jr nz, .kp
.koff:      ld a, c
            and 7
            cp 4
            jr z, .kx
            ld a, 1                         ; (as an_wait leaves it)
            ldh [an_drew], a
.kx:        xor a                           ; (the banks below 256 again)
            ldh [cur_rbh], a
            ld [MBC5_BANKH], a
            ld a, c                         ; (carry: the script ended there)
            rlca
            rlca
            ret
.k1:        inc l                           ; (01 dd ssss)
            ld a, [hl+]
            ld [AN_CMD + 2], a
            ld a, [hl]
            ld [AN_CMD + 3], a
            push bc
            call an_sprite_def
            pop bc
            jr .kx
.null:      scf
            ret
; the entry at HL for the place BC (D: the object's page): carry when it is not this step's case. The kind -> an_tg
.try:       ld a, [hl+]
            cp c
            jr nz, .tm
            ld a, [hl+]
            cp b
            jr nz, .tm
            ldh a, [oz]
            or $20
            ld e, a
            ld a, [de]
            cp [hl]
            jr nz, .tm
            inc l
            ld a, [hl+]                     ; (the kind; 0: none)
            and a
            jr z, .tm
            ldh [an_tg], a
            inc e
            inc e
            inc e                           ; (+23: the timer's frames)
            rlca                            ; (bit 7: the wait just over)
            ld a, [hl+]                     ; (the wait)
            jr c, .teq
            and a
            jr z, .tg                       ; (for ever)
            push bc
            ld b, a
            ld a, [de]
            cp b
            pop bc
            jr c, .tg
.tm:        scf
            ret
.teq:       push bc
            ld b, a
            ld a, [de]
            cp b
            pop bc
            jr nz, .tm
.tg:        ldh a, [an_tg]                  ; the condition met on the way: the same outcome?
            and $20
            ret z                           ; (none: carry clear)
            push bc
            inc l
            inc l
            inc l                           ; (+8: oo, op, vv)
            ldh a, [oz]
            or [hl]
            inc l
            ld e, a
            ld a, [de]
            ld e, a
            ld a, [hl+]
            and $0F
            ld d, [hl]
            call cmp_op
            sbc a, a
            ld b, a
            ldh a, [oz + 1]
            ld d, a
            ldh a, [an_tg]
            swap a
            xor b
            pop bc
            rrca                            ; (bit 4 against the outcome: carry when they differ)
            ret nc
            ld a, 1                         ; (the place and the wait as kept, the other outcome: an_tf, for .slow)
            ldh [an_tf], a
            scf
            ret
; carry clear... the entry at HL: Z when its place is BC
.km:        ld a, [hl+]
            cp c
            ret nz
            ld a, [hl]
            cp b
            ret
; the coordinate at [DE] + the bound at [HL] (its reach + 64, then 2 x reach + the screen's extent - 256):
; carry when no piece can be within 64 px of the screen
.far:       ld a, [de]
            inc e
            add a, [hl]
            inc l
            ld b, a
            ld a, [de]
            adc a, 0
            jr z, .fn                       ; (0-255: near)
            dec a
            jr nz, .ff
            ld a, b
            cp [hl]
            inc l
            ccf
            ret
.fn:        inc l
            and a
            ret
.ff:        inc l
            scf
            ret
            ; (BC: the place, HL: the pair's second entry.) The step is noted for the table (an_keep) only when it
            ; may be kept: the place seen the step before (left there below), or its other case kept. A kept case's
            ; other outcome: one step in four (two objects taking turns would write it again every step). A place
            ; new here: left in the pair's first entry, nothing noted
.slow:      ldh a, [an_tf]
            and a
            jr nz, .s4
            push hl
            call .km
            pop hl
            jr z, .sn0
            ld a, l
            xor $80
            ld l, a
            push hl
            call .km
            pop hl
            jr z, .sn0
            ld a, c
            ld [hl+], a
            ld a, b
            ld [hl+], a
            ldh a, [oz + 1]
            ld d, a
            ldh a, [oz]
            or $20
            ld e, a
            ld a, [de]
            ld [hl+], a
            ld [hl], 0
            jr .sff
.s4:        ldh a, [fc_tick]
            and 3
            jr z, .sn0
.sff:       ld a, $FF
            jr .sn1
.sn0:       xor a
.sn1:       ld [an_rec], a
            xor a
            ld [an_wd], a
            ld [an_wn], a
            ld [an_gf], a
            ldh a, [oz]
            or $1E                          ; the script -> an_p (original address), mapped; an_k: this step's place
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [an_p], a
            ld [an_k], a
            ld a, [hl+]
            ld [an_p + 1], a
            ld [an_k + 1], a
            ld a, [hl]
            ld [an_p + 2], a
            ld [an_k + 2], a
            xor a
            ld [an_ok], a
an_next:    call an_fill
            ld a, [AN_CMD]
            cp 15
            jr c, .ok
            scf                             ; (an unknown command: ended)
            ret
.ok:        cp 8                            ; (an_keep: only writes to the object, sprites and their wait from
            jr c, .rk                       ;   the script's place are kept; any other command: not this time)
            cp 14
            jr z, .rk
            cp 10
            jr z, .rk
            ld b, a
            ld a, $FF
            ld [an_rec], a
            ld a, b
.rk:        add a, a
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
; the script pointer an_p mapped -> HL (BC clobbered). The mapping is kept while the pointer only moves on
; (an_adv moves it along; an_ok 0: an_p was set anew, or it left the chunk)
an_map:     ld a, [an_ok]
            and a
            jr z, .m
            ld a, [an_cb]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ldh [dbank], a
            ld hl, an_ch
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
.m:         ld hl, an_p
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, [hl]
            ld h, a
            ld l, c
            call ngp_map
            ldh a, [dbank]
            ld [an_cb], a
            ld a, l
            ld [an_ch], a
            ld a, h
            ld [an_ch + 1], a
            ld a, 1
            ld [an_ok], a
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
; an_p += A (C clobbered); the mapping with it
an_adv:     ld c, a
            ld hl, an_p
            add a, [hl]
            ld [hl+], a
            jr nc, .k
            inc [hl]
            jr nz, .k
            inc hl
            inc [hl]
.k:         ld hl, an_ok
            ld a, [hl+]
            and a
            ret z
            ld a, c                         ; (an_ch follows an_ok)
            add a, [hl]
            ld [hl+], a
            ret nc
            inc [hl]
            bit 7, [hl]
            ret z
            xor a                           ; (over the chunk's end: mapped anew)
            ld [an_ok], a
            ret
; the script offset stored (+1E = an_p)
an_store:   ldh a, [oz]
            or $1E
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
an_tw:      ldh a, [oz]
      or $23
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ret
an_twset:   push af
            ldh a, [oz]
            or $23
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            pop af
            ld [hl], a
            ret

; ---- what a script does in a step, kept (the script is ROM: what was decoded for a place holds for good, and for
; every object there). Kept: a step that from its place (jumps 02, writes to the object 05 / 06 / 07 and one
; condition 0A on the way) comes to one sprite command 01, or to 1-3 sprite commands 04 / 0E and their wait 03, with
; the wait lasting or just over. The table: NOBJ entries in the object slots' unused bytes +50..+79, in pairs
; found by the place's low word (an_ent: the cases with the wait lasting; the other of the pair, slot ^ 1: those
; with the wait just over): +0 the place (3; the script pointer at the step's start), +3 the kind (bits 0-2: the
; sprite commands 1-3, 4 the command 01; bit 7 the wait just over, bit 6 and the script ended there; bit 5 a
; condition, bit 4 its outcome; 0: none), +4 the wait, +5 the script pointer after the step, +8 the condition (oo,
; op, vv; the writes' number in op's bits 4-5), +11 the sprites' reach for do_anim's off-screen test (X: reach +
; 64 (0: none), 2 x reach + 32; Y: reach + 64, 2 x reach + 16), +15 the sprite commands (5 bytes each: ff with bit
; 1 for 0E, the sprite, the offsets), +30 the writes (offset, length, bytes). When an object's script is at a
; place kept, in the case kept, do_anim works from the entry.
; the place BC (low word) -> its entry HL
an_ent:     ld a, c
            rrca
            rrca
            xor c
            xor b
            and 31
            cp NOBJ
            jr c, .k
            sub 14
.k:         srl a
            ld h, a
            ld a, $50
            jr nc, .l
            ld a, $D0
.l:         ld l, a
            ld a, h
            add a, high(OBJS)
            ld h, a
            ret
; a sprite command (04 / 0E) of this step noted (an_rb), when only such ones came before it
an_recp:    ld a, [an_rec]
            cp 3
            jr nc, .bad
            ld l, a
            add a, a
            add a, l
            add a, a
            add a, low(an_rb)
            ld l, a
            ld h, high(an_rb)
            ld de, AN_CMD
            ld b, 6
.c:         ld a, [de]
            ld [hl+], a
            inc e
            dec b
            jr nz, .c
            ld hl, an_rec
            inc [hl]
            ret
.bad:       ld a, $FF
            ld [an_rec], a
            ret
; kept: B = the kind (1-3 sprite commands 04 / 0E, 4 the command 01; bit 7: its wait just over, bit 6: and the
; script ended there); the place: an_k (objs.s an_keep_b)
an_keep:    ld hl, an_keep_b
            ld a, OBJB
            jp far_call

an_end:     scf
            ret
; 01 dd ssss: the sprite, then wait dd frames (0: for ever)
an_sprw:    ld a, [AN_CMD + 1]
            and a
            jr z, .show
            ld b, a
            call an_tw
            cp b
            jr z, .eq
            jr c, .show
            sub b                           ; more: on to the next
            call an_twset
            ld a, $FF
            ld [an_rec], a
            ld a, 4
            call an_adv
            call an_store
            jp an_next
.show:      call an_store
            ld a, [an_rec]                  ; (no sprite before it this step: kept, an_keep)
            and a
            ld b, 4
            call z, an_keep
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
            ld b, $84
            jr nz, .e1
            ld b, $C4
.e1:        ld a, [an_rec]
            and a
            jr nz, .e2
            push bc
            call an_keep
            pop bc
.e2:        ld a, b                         ; (carry: the script ended, bit 6)
            rlca
            rlca
            ret
; the sprite of the command at an_p (offset 2-3), the object's flags and palette +26
an_sprite_def:
            ldh a, [an_drew]
            and a
            ret nz
            ld a, [AN_CMD + 2]
            ld e, a
            ld a, [AN_CMD + 3]
            ld d, a
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [an_f], a
            ldh a, [oz]
            or $26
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
            ld a, [AN_CMD + 1]
            ld e, a
            ld a, [AN_CMD + 2]
            ld d, a
            ld a, [AN_CMD + 3]
            ld [an_p + 2], a
            ld a, e
            ld [an_p], a
            ld a, d
            ld [an_p + 1], a
            xor a
            ld [an_ok], a
            jp an_next
; 03 dd: wait (0: for ever)
an_wait:    ld a, 1
            ldh [an_drew], a
            ld a, [AN_CMD + 1]
            and a
            jr z, .no                       ; (for ever)
            ld b, a
            call an_tw
            cp b
            jr c, .no
            jr z, .eq
            sub b
            call an_twset
            ld a, $FF
            ld [an_rec], a
            ld a, 2
            call an_adv
            call an_store
            jp an_next
.no:        ld a, [an_rec]                  ; (1-3 sprites before this wait: kept)
            ld b, a
            dec a
            cp 3
            call c, an_keep
            and a
            ret
.eq:        sub b
            call an_twset
            ld a, 2
            call an_adv
            call an_store
            call an_map
            ld a, [hl]
            and a
            ld b, $80
            jr nz, .e1
            ld b, $C0
.e1:        ld a, [an_rec]
            ld c, a
            dec a
            cp 3
            jr nc, .e2
            ld a, b
            or c
            ld b, a
            push bc
            call an_keep
            pop bc
.e2:        ld a, b
            rlca
            rlca
            ret
; 04 ff ssss xx yy: the sprite at an offset (mirrored with the flags)
an_sprfp:   call an_recp
            call an_sfp
            ld a, 6
            call an_adv
            jp an_next
an_sfp:     ldh a, [an_drew]
            and a
            ret nz
            ld a, [AN_CMD + 1]                         ; flags = object flags xor (ff & $C0)
            ld c, a
            and $C0
            ld b, a
            ld a, c
            and 1                           ; the palette: +27 + (ff & 1)
            ld c, a
            push bc
            ldh a, [oz]
            or $14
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
            ld a, [AN_CMD + 4]
            ld [an_dx], a
            ld a, [AN_CMD + 5]
            ld [an_dy], a
            ld a, [AN_CMD + 2]
            ld e, a
            ld a, [AN_CMD + 3]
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
            ld a, [an_rec]                  ; (noted for an_keep, when the step may be kept)
            inc a
            jr z, .nq
            ld hl, an_note_b
            ld a, OBJB
            call far_call
.nq:
            ld a, [AN_CMD + 1]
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
an_frame:   ld a, [AN_CMD + 1]
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            ld a, [AN_CMD + 2]
            ld [an_n], a
            ld a, [AN_CMD + 3]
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
            xor a
            ld [an_ok], a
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
            ld a, [AN_CMD + 1]
            ld e, a
            ld a, [AN_CMD + 2]
            ld d, a
            ld a, [AN_CMD + 3]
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
an_cond:    ld a, [AN_CMD + 1]
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            ld a, [AN_CMD + 3]
            ld d, a
            ld a, [AN_CMD + 2]
            call cmp_op                     ; E op D -> carry: true
            sbc a, a
            ld b, a
            push bc
            ld a, [an_rec]                  ; (noted for an_keep, when the step may be kept)
            inc a
            jr z, .nq
            ld hl, an_gnote_b
            ld a, OBJB
            call far_call
.nq:        pop bc
            inc b
            jr nz, .no
            ld a, [AN_CMD + 4]
            ld e, a
            ld a, [AN_CMD + 5]
            ld d, a
            ld a, [AN_CMD + 6]
            ld [an_p + 2], a
            ld a, e
            ld [an_p], a
            ld a, d
            ld [an_p + 1], a
            xor a
            ld [an_ok], a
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
an_sound:   ld a, [AN_CMD + 1]                         ; (asB_PlaySound: the word after it)
            ld l, a
            ld a, [AN_CMD + 2]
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
an_pal:     ld a, [AN_CMD + 1]
            push af
            call pal_rem
            ld a, [AN_CMD + 2]
            ld l, a
            ld a, [AN_CMD + 3]
            ld h, a
            pop af
            call pal_add
            ld a, 4
            call an_adv
            jp an_next
; 0E ff ssss: the sprite with flags (and palette slot ff & 1)
an_sprf:    call an_recp
            call an_sf
            ld a, 4
            call an_adv
            jp an_next
an_sf:      ldh a, [an_drew]
            and a
            ret nz
            ld a, [AN_CMD + 1]
            ld c, a
            and $C0
            ld b, a
            ld a, c
            and 1
            ld c, a
            push bc
            ldh a, [oz]
            or $14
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
            ld a, [AN_CMD + 2]
            ld e, a
            ld a, [AN_CMD + 3]
            ld d, a
            ; (fall through)
; a sprite request: sprite DE at the object's screen position (+12 / +16 hold it while the script
; runs) + an_dx / an_dy, flags an_f, palette an_pl
an_put:     ld a, [sprq_n]
            cp SPRQ_MAX
            ret nc
            push de                         ; (the sprite)
            ldh a, [oz]
            or $12                          ; x = +12 + dx -> an_x, y = +16 + dy -> BC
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
            ld a, [an_pl]                   ; (the object in bits 3-7; its half move: oapi.s o_hd)
            and 7
            ld c, a
            ldh a, [oi]
            add a, a
            add a, a
            add a, a
            or c
            ld [hl], a
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, [hl]
            ld a, l
            add a, 4
            ld l, a
            ld e, [hl]
            jp o_hd
.off:       pop de
            ret

; ---- program lookup: B:HL an original address -> HL our routine, A its bank (carry: none). The search and its
; table are in the objects' bank (objs.s code_find_b: the fixed bank's room); the caller's bank (hbank) mapped after
code_find:  ld a, l
            ld [cf_a], a
            ld a, h
            ld [cf_a + 1], a
            ld a, b
            ld [cf_a + 2], a
            ld hl, code_find_b
            ld a, OBJB
            call far_call
            ld h, d
            ld l, e
            ret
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
            call pal_son                    ; (colours equal to one of Sonic's palettes: his, no slot taken)
            jr nc, .ns
            pop hl
            jr .bw
.ns:        ld b, 4                         ; the id already loaded?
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
            ld hl, pal_steal                ; (none free: in an arena one whose owners are far off screen,
            ld a, OBJB                      ;   objs.s)
            call far_call
            jr nc, .nst
            ld a, [pa_id]
            ld l, a
            ld a, [pa_id + 1]
            ld h, a
            jr .new
.nst:       call pal_near                   ; (none free: the loaded palette nearest in colour, borrowed:
            call pal_cnt                    ;   bit 7; counted, so the slot is not given to another id while
            pop hl                          ;   the borrower shows it: its colours changed under it at speed)
.bw:        or $80
            ld [hl], a
            ld c, a
            ldh a, [oz]
            or $26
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
            ldh a, [oz]
            or $26
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            ret
; a borrower of slot A (bit 7 ignored) counted in the slot's count when it is one of the objects' (4-7); A kept
pal_cnt:    push af
            and $7F
            sub 4
            jr c, .x
            ld c, a
            add a, a
            add a, c
            add a, low(pal_ids) + 2
            ld e, a
            ld a, high(pal_ids)
            adc 0
            ld d, a
            ld a, [de]
            inc a
            ld [de], a
.x:         pop af
            ret
; the loaded palette (GBC OBJ 4-7) nearest to palette id pa_id -> A: the sum over its 3 colours of the
; RGB555 components' differences, least
pal_near:   ld hl, pal_nearc                ; (objs.s: the answers kept while the same palettes are loaded)
            ld a, OBJB
            jp far_call
; pal_near's colours of pa_id -> pn_c (from the objects' bank: the bank given back by rbank)
pal_ncol:   ld a, [pa_id]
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
            jp rbank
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
            and $7F                         ; (owners and borrowers both counted; Sonic's 0-3 never)
            sub 4
            ret c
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
            ldh a, [oz]
            or $12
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
; ---- BadnikDestroy (objs.s bd_go, the objects' bank: the fixed bank's room)
badnik_destroy:
            ld a, OBJB
            ldh [hbank], a
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            jp bd_go
; (for code in a bank of its own: a routine that leaves the data's bank mapped cannot return there; these map
; the caller's bank, hbank, again. build.py bank_check refuses the plain calls in banked code)
st_read_r:  call st_read
            jp rbank
ngp_get_w_r: call ngp_get_w
            jp rbank
; the byte at B:HL (original data) -> A
ngp_byte:   call ngp_map
            ld a, [hl]
            jp rbank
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
            ldh a, [oz]
            or $3C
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
; the player dies, else the rings are lost (ScatterRings, objcc.s ls_scatter) and Plr_Hurt; 150 frames
; invulnerable; carry when hurt
plr_hit:    ld hl, plr_hit_b                ; (in the player's bank: plr.s)
            ld a, 1
            jp far_call

chunkmap:   incbin_bytes CHUNKMAP

obj2_end:

section wram, $C640
score:      ds 4                            ; the score (sub_39CCEB)
an_p:       ds 3
an_ok:      ds 1                            ; (an_map: the mapping below is an_p's)
an_ch:      ds 2                            ;   (the mapped address; after an_ok: an_adv)
an_cb:      ds 1                            ;   (its bank)
            ds 2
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

section wram, $C0FD                 ; (after spr.s's sp_rc)
pn_x:       ds 1                            ; (objs.s pal_mkf: the slot pal_near2 leaves out, + 1; 0 none)

section wram, $C6DB                 ; (after ospr.s's variables)
an_rec:     ds 1                            ; (an_keep: the sprite commands noted this step; $FF: not kept)
an_rb:      ds 18                           ;   (they: 3 x 6 bytes)
an_k:       ds 3                            ; (the script's place at the step's start)
an_wn:      ds 1                            ; (the writes noted: their number,
an_wd:      ds 1                            ;   their bytes,
an_wb:      ds 12                           ;   they: offset, length, bytes)

section wram, $C159                 ; (after main.s's variables)
an_gf:      ds 1                            ; (an_keep: the condition met this step: $20 | $10 its outcome; 0 none)
an_g:       ds 3                            ;   (oo, op, vv)
an_kt:      ds 1                            ; (objs.s an_keep_b: the kind,
an_rx:      ds 1                            ;   the sprites' reach)
an_ry:      ds 1

section hram, $FF98
an_tg:      ds 1                            ; (do_anim: the kept entry's kind)
an_tf:      ds 1                            ; (do_anim .try: a kept case met with the other outcome)

section wram, $C6C0                 ; (after the $C640 section, to ospr.s's at $C6C8)
pnc_ids:    ds 8                            ; (objs.s pal_nearc: pal_ids' ids when its answer was kept)

section wram, $C1FE                 ; (the level's RAM, cleared at each load)
hud_gone:   ds 1                            ; RemoveHUD (byte_67C6 = 0: the HUD object goes, objs.s)

section wram, $C4CC                 ; (the level's RAM, cleared at each load)
pnc_tab:    ds 3                            ; (objs.s pal_nearc: the id, the answer | $80; 0 none)
cp_done:    ds 1                            ; Game_ClearPose done (plr.s plr_frame)

section wram, $C1EC                 ; (after game.s's prof_t: the $C640 section had run 6 bytes into ospr.s's)
hb_r1:      ds 8
hb_r2:      ds 8
