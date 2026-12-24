section bank SS2B, $4000
; ---- the special stage's objects (SpcStgSonic, SpcStgPlrShadow; special_stage_objects.c), their sprites,
; the tube's projection (SSGetScrPos: DoSineLookup, SSTubeBend, SSProjectPos). Run from ss.s through far_call
; (bank SS2B): ssp_init at SpcStg_Spawn, ssp_pre, ssp_objs, ssp_son each step after.
; Objects in WRAM 4's slots (OBJS, 128 bytes, the original's offsets; +00 our routine; +50-+79 do_anim's
; table, never used here). Their positions (+12, +16) are the NGPC's screen's; the sprites 4 lines up (the
; tube's pictures start at its line 4).
ss_qsq:     incbin_bytes SS_QSQ             ; ($4000: n^2 / 4 for n = 0 .. 511, the low bytes, then the high)
ss_xy:      incbin_bytes SS_XY              ; ($4400: radii $68, $62, $7A: cos x r >> 8 (low, high), sin x r >> 8 (low,
                                            ;   high), 256 angles each, as ss_proj's s2mvr)
ss_bend:    incbin_bytes SS_BEND            ; ($5000: the turns' angles by the depth's low byte (bd_a1), then for bend 1-2,
                                            ;   3, 4 min(n x E / N, 255) for n = 0 .. 511 (bd_dep), two pages each)
ss_sine:    incbin_bytes SS_SINE            ; ($5700: SineVals, 320 words, the cosine from +$80)
ss_acos:    incbin_bytes SS_ACOS            ; (SqrVals: 257 bytes)
ss_pals:    incbin_bytes SS_PALS            ; (the OBJ palettes' colours: ss.s ss_opb; then palette 7, Sonic's last)
ss_osz:     incbin_bytes SS_OSZ             ; (SSObjSizes)
ss_ring:    incbin_bytes SS_RING            ; (AniScr_3CA1F2's sprites: 4 phases x 5 sizes)
ss_bomb:    incbin_bytes SS_BOMB            ; (AniScr_3CA27B's sprites: 5 sizes)
ss_hide:    incbin_bytes SS_HIDE            ; (SSHideSide, SSHideDown)
ss_rang:    incbin_bytes SS_RANG            ; (SSRingAngles)
ss_osh:     incbin_bytes SS_OSH             ; (Plr_ShadowPtrs: 16 angles x (flags, the 5 sizes' sprites))
ss_digs:    incbin_bytes SS_DIGS            ; (BigRingNumOfs)
ss_ricon:   incbin_bytes SS_RICON           ; (the ring beside the count)
ss_msg:     incbin_bytes SS_MSG             ; (the messages' tables, signs: build.py ss_msg_data)
ss_epal:    incbin_bytes SS_EPAL            ; (SSEmeraldPals: the emerald's palette by stage)

SON        = OBJS                   ; Sonic
SHD        = OBJS + $80             ; his shadow
SSPFC      = $D000                  ; (WRAM 4: the level's object flags, cleared at each level's start) the
SSPOW      = SSPFC + $80            ; (WRAM 4) the step's requests' makers (their object's slot: ss_rq0, ssp_draw;
SSPLK      = SSPFC + $A0            ;   the counter's digits and ring 28-33), then by maker its last ready frame: the
SSPLM      = SSPFC + $C8            ;   step (fc_tick), the entry (ssq: shown a step more while the new one waits)
                                    ;   pre-pass's sprite and entry per request position (4 bytes each)
SSLT       = CK8                    ; the message letters (ssm_*)
SSLN       = 12
SSM_MK     = 40                     ; (their maker: none of SSPLK / SSPLM's, no fallback frame)
SSQRAM     = $C500                  ; (ssq's copy: the level's work RAM, cleared at each load; IDBUF, HBL)

; ---- begun (SpcStg_Spawn: CurSSRings 0, Sonic added)
ssp_init:   ld hl, ssc                      ; the OAM builder's cell loop into RAM
            ld de, SSQRAM
            ld bc, ssc_end - ssc
            call memcpy
            ld a, 4
            ldh [rSVBK], a
            ld hl, SSPFC                    ; (the frame cache, the objects)
            ld bc, OBJS - SSPFC + NOBJ * $80
            call memclr
            ld hl, SSPLM                    ; (no maker's frame yet)
            ld b, 34
            ld a, $FF
.m:         ld [hl+], a
            dec b
            jr nz, .m
            ld hl, SSPV
            ld bc, sspv_end - SSPV
            call memclr
            ld hl, SSLT                     ; (no letters)
            ld bc, SSLN * 9
            call memclr
            xor a
            ld [ssp_dgk], a                 ; (the count of the cleared digits: 0)
            ld [ssp_dgk + 1], a
            ld [so_mid], a
            ld a, 3
            ld [ssp_c3], a
            ld hl, son_init
            ld a, l
            ld [SON], a
            ld a, h
            ld [SON + 1], a
            ld hl, ss_pals                  ; the palettes (faded in ss.s ss_opal)
            ld de, ss_opb
            ld b, 64
.p:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .p
            ld a, 1
            ld [ss_opr], a
            ret

; ---- each step: the stage's own (SpcStg_EachFrm, before the others), then (ss.s) its script; ssp_objs the
; objects it made (linked after it: the newest first) and the ring count, ss.s the tube, ssp_son Sonic, the rings
; he dropped (linked after him) and his shadow; their frames asked for at the end
#if T_SSPROF
; (--ssprof) the time: vbl_cnt x 154 + LY -> HL
ssp_tn:     ldh a, [vbl_cnt]
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl                      ; x 2
            push hl
            add hl, hl
            add hl, hl                      ; x 8
            push hl
            add hl, hl                      ; x 16
            push hl
            add hl, hl
            add hl, hl
            add hl, hl                      ; x 128
            pop de
            add hl, de
            pop de
            add hl, de
            pop de
            add hl, de
            ldh a, [rLY]
            ld e, a
            ld d, 0
            add hl, de
            ret
ssp_tb:     push af
            push bc
            push de
            push hl
            call ssp_tn
            ld a, l
            ld [$C41A], a
            ld a, h
            ld [$C41B], a
            pop hl
            pop de
            pop bc
            pop af
            ret
; acc[A] ($C410 + 2 A) += now - start (flags, BC, DE, HL kept)
ssp_te:     push bc
            push de
            push hl
            push af
            call ssp_tn
            ld a, [$C41A]
            ld e, a
            ld a, [$C41B]
            ld d, a
            ld a, l
            sub e
            ld e, a
            ld a, h
            sbc a, d
            ld d, a
            pop af
            push af
            add a, a
            add a, $E0
            ld l, a
            ld h, $CF
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            pop af
            pop hl
            pop de
            pop bc
            ret
#endif

ssp_pre:    ldh a, [fc_tick]
            inc a
            ldh [fc_tick], a
            call read_pad
            ld hl, pad_ngp
            ld a, 1
            call far_call
            ld hl, ssp_p7                   ; CHG 0, (word_6906 + 1)
            ld a, [hl]
            xor 1
            ld [hl], a
            ld hl, ssp_c3                   ; byte_6908: a step every third step (0-3)
            dec [hl]
            jr nz, .c
            ld [hl], 3
            ld a, [ssp_68]
            inc a
            and 3
            ld [ssp_68], a
.c:         ld a, 4
            ldh [rSVBK], a
            xor a
            ld [sprq_n], a
            dec a
            ldh [oi], a                     ; (no object number: an_put's half move, o_hd, skipped)
            ret

ssp_objs:   ld a, 4
            ldh [rSVBK], a
            ld hl, ssl_a
            call ss_runl
            call ssm_cnt
            call ssp_prune
            call ssm_run
            jp ssp_cnt

; the stage's objects keep SSP_RES requests free for the counter, Sonic and his shadow, and the step's messages
; theirs: past that the farthest (lowest key) go first, the last request moved into its place (key, sprite, maker)
SSP_RES    = 7
ssp_prune:  ld a, 4
            ldh [rSVBK], a
.again:     ld a, [ssm_c]
            ld b, a
            ld a, SPRQ_MAX - SSP_RES + 1
            sub b
            ld b, a
            ld a, [sprq_n]
            cp b
            ret c
            ld b, a                         ; (find the lowest key: C its index)
            ld hl, ssp_key
            ld de, $FFFF
            ld c, 0
            ld a, 0
.f:         push af
            ld a, [hl+]
            sub e
            ld a, [hl]
            sbc a, d
            jr nc, .nl
            dec l
            ld e, [hl]
            inc l
            ld d, [hl]
            pop af
            ld c, a
            push af
.nl:        inc l
            pop af
            inc a
            cp b
            jr c, .f
            dec b                           ; (B: the last; C: the lowest)
            ld a, b
            ld [sprq_n], a
            cp c
            jr z, .again
            ld a, b                         ; key
            add a, a
            ld l, a
            ld h, high(ssp_key)
            ld a, [hl+]
            ld d, [hl]
            ld e, a
            ld a, c
            add a, a
            ld l, a
            ld [hl], e
            inc l
            ld [hl], d
            ld a, b                         ; maker
            add a, low(SSPOW)
            ld l, a
            ld h, high(SSPOW)
            ld e, [hl]
            ld a, c
            add a, low(SSPOW)
            ld l, a
            ld [hl], e
            ld a, b                         ; sprite (8 bytes)
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, high(SPRQ)
            ld a, c
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld b, 8
.c:         ld a, [de]
            inc e
            ld [hl+], a
            dec b
            jr nz, .c
            jr .again

ssp_son:    ld a, 4
            ldh [rSVBK], a
            ld hl, SON
            call ss_call
            ld hl, ssl_b
            call ss_runl
            ld hl, SHD
            call ss_call
            ld a, 4
            ldh [rSVBK], a
            ld a, [sprq_n]                  ; the requests' frames asked for now (fc_get: uploaded in the next
            and a                           ;   V-Blank; the OAM made after it, ssp_oam)
            ret z
            ld b, a                         ; (from the last: Sonic, his shadow, the counter first in the
            dec a                           ;   V-Blank's uploads, the stage's objects after)
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
.f:         push bc                         ; (each position's sprite and entry of the step before, SSPFC: the
            push hl                         ;   same objects come in the same order; the entry still that
            ld a, 4                         ;   sprite's: only stamped, as fc_get's hit)
            ldh [rSVBK], a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            dec l
            srl l                           ; (8 i -> 4 i)
            ld h, high(SSPFC)
            ld a, [hl+]
            cp e
            jr nz, .get
            ld a, [hl+]
            cp d
            jr nz, .get
            ld a, [hl]
            ld c, a                         ; (the entry)
            ld a, 6
            ldh [rSVBK], a
            ld a, c
            call fc_ent
            ld a, [hl+]
            cp e
            jr nz, .get
            ld a, [hl+]
            cp d
            jr nz, .get
            inc hl
            bit 7, [hl]                     ; (+3 bit 7: ready; +4 the stamp)
            jr z, .get
            inc hl
            ldh a, [fc_tick]
            ld [hl], a
            ld a, c
            jr .fr
.get:       call fc_get_r
            jr nc, .gf
            ld a, $FF                       ; (not ready: ssq asks again)
.gf:        ld c, a
            ld a, 4
            ldh [rSVBK], a
            pop hl
            push hl
            push hl
            srl l
            ld h, high(SSPFC)
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld [hl], c
            pop hl
            ld a, c
.fr:        pop hl
            ld c, a
            ld a, l                         ; ssp_fe: the frame's entry
            rrca
            rrca
            rrca
            and $1F
            add a, low(ssp_fe)
            ld e, a
            ld d, high(ssp_fe)
            ld a, c
            ld [de], a
            inc c                           ; (ready: the maker's frame and the step, SSPLM / SSPLK, for ssq's
            jr z, .nr                       ;   fallback)
            dec c
            ld a, 4
            ldh [rSVBK], a
            ld a, e
            sub low(ssp_fe) - low(SSPOW)
            ld e, a
            ld d, high(SSPOW)
            ld a, [de]
            cp SSM_MK
            jr nc, .nr
            add a, low(SSPLM)
            ld e, a
            ld a, c
            ld [de], a
            ld a, e
            sub SSPLM - SSPLK
            ld e, a
            ldh a, [fc_tick]
            ld [de], a
.nr:        pop bc
            ld a, l
            sub 8
            ld l, a
            dec b
            jr nz, .f
            ld a, 4
            ldh [rSVBK], a
            ret

; run the object in slot HL (its routine at +00, none: 0)
ss_call:    ld a, [hl+]
            ld e, a
            ld a, [hl-]
            ld d, a
            or e
            ret z
            ld a, l
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            push de
            ret

; HL = slot C
ss_slot:    ld a, c
            rrca
            and $80
            ld l, a
            ld a, c
            srl a
            add a, high(OBJS)
            ld h, a
            ret

; run the objects of list HL (a count, then slot numbers) in its order; one that removed itself leaves it
ss_runl:    ld a, l
            ld [ssl_p], a
            ld a, h
            ld [ssl_p + 1], a
            xor a
            ld [ssl_i], a
.l:         call .e
            ld a, [ssl_i]
            cp b
            ret nc
            call ss_slot
            call ss_call
            ld a, 4
            ldh [rSVBK], a
            call .e
            call ss_slot
            ld a, [hl+]
            or [hl]
            jr z, .rm
            ld hl, ssl_i
            inc [hl]
            jr .l
.rm:        ld a, [ssl_i]                   ; (out of the list: the ones after it down)
            inc a
            ld c, a
            ld a, b
            dec a
            ld [de], a
            sub c
            add a, 2
            ld b, a                         ; (n - i - 1 moved, +1 for the loop's first test)
            ld a, e
            add a, c
            ld l, a
            ld h, d
.m:         dec b
            jr z, .l
            inc l
            ld a, [hl-]
            ld [hl+], a
            jr .m
.e:         ld a, [ssl_p]                   ; DE = the list, B = its count, C = entry ssl_i's slot
            ld e, a
            ld a, [ssl_p + 1]
            ld d, a
            ld a, [de]
            ld b, a
            ld a, [ssl_i]
            inc a
            add a, e
            ld l, a
            ld h, d
            ld c, [hl]
            ret

; a free slot (2 .. NOBJ - 1), +00 .. +4F cleared (+50 .. +79: do_anim's table), its routine DE, at the front of
; list HL -> carry, HL = the slot; no carry: none free (the original's NoObject: the command does nothing)
ss_new:     ld a, l
            ld [ssl_w], a
            ld a, h
            ld [ssl_w + 1], a
            ld c, 2
.f:         ld a, c
            cp NOBJ
            ret nc
            call ss_slot
            ld a, [hl+]
            or [hl]
            jr z, .got
            inc c
            jr .f
.got:       dec hl
            push hl
            ld b, $50 / 8                   ; (8 a pass)
            xor a
.z:         ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            ld [hl+], a
            dec b
            jr nz, .z
            pop hl
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl-], a
            push hl
            ld a, [ssl_w]
            ld l, a
            ld a, [ssl_w + 1]
            ld h, a
            ld a, [hl]
            inc [hl]
            ld b, a
            add a, l
            ld l, a
.s:         ld a, b
            and a
            jr z, .i
            ld a, [hl+]
            ld [hl-], a
            dec l
            dec b
            jr .s
.i:         inc l
            ld [hl], c
            pop hl
            scf
            ret

; HL = the object's (oz) byte A
sso_f:      ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ret

; the object's routine HL from its next step
sso_set:    ld a, l
            ld e, h
            push af
            xor a
            call sso_f
            pop af
            ld [hl+], a
            ld [hl], e
            ret

; KillObjectTree
sso_kill:   xor a
            call sso_f
            xor a
            ld [hl+], a
            ld [hl], a
            ret

; ---- a ring, bomb, emerald or flower (SpcStg_Object; ss.s's script adds them: ssp_add, B the type: 0 ring,
; 1 bomb, 2 emerald, 3 flower; E the angle round the tube)
ssp_add:    ld a, 4
            ldh [rSVBK], a
            push bc
            push de
            ld hl, ssl_a
            ld de, sso_init
            call ss_new
            pop de
            pop bc
            ret nc
            ld a, l
            or $43
            ld l, a
            ld [hl], e
            inc l
            ld [hl], b
            ret

sso_init:   ld a, $45
            call sso_f
            ld [hl], 0
            ldh a, [oz]                       ; (AddObjPalette 0, C 1: palette 0, the shadows')
            or $28
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 0
            ldh a, [oz]
            or $0E
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, low(1000)
            ld [hl+], a
            ld [hl], high(1000)
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], $18
            ldh a, [oz]
            or $44
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp 1
            jr z, .bomb
            cp 3
            jr z, .flw
            cp 2
            jr z, .emr
            ld b, 2                         ; a ring: AniScr_3CA1F2, palette $9D
            ld hl, $A1F2
            jr .st
.bomb:      ld b, 3                         ; a bomb: AniScr_3CA27B, palette $9C
            ld hl, $A27B
.st:        push bc
            ld b, $3C
            call ssp_scr
            pop bc
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], b
            ld de, $06AA                    ; ssobj_SetStart: depth $32, speed $6AA, radius $68
            ld b, $68
            jr .set
.flw:       ld a, [cur_level]               ; a flower (none in a stage from the Game Option: SpcStg +3B;
            rla                             ;   opt.s: bit 7)
            jp c, sso_kill
            ld hl, $A2AD                    ; AniScr_3CA2AD, palette $9E
            ld b, $3C
            call ssp_scr
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 4
            ld de, $06AA
            ld b, $62
            jr .set
.emr:       ld hl, $A294                    ; the emerald: AniScr_3CA294, the stage's palette (SSEmeraldPals; in
            ld b, $3C                       ;   slot 3: the bombs are gone)
            call ssp_scr
            ld a, [ss_stg]
            add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, ss_epal
            add hl, de
            ld de, ss_opb + 24
            ld c, 8
.ep:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .ep
            ld a, 1
            ld [ss_opr], a
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 3
            ld de, $0355
            ld b, $62
.set:       ld a, $3A
            call sso_f
            ld a, $32
            ld [hl+], a
            xor a
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            xor a
            ld [hl+], a
            ld [hl], a
            ldh a, [oz]
            or $18
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, b
            ld [hl+], a
            ld [hl], 0
            ldh a, [oz]                       ; Param: word_6906's low byte, which the objects toggle
            or $0D
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [ssp_p6]
            ld [hl], a
            xor 1
            ld [ssp_p6], a
            ld hl, sso_main
            call sso_set
            ; (fall through)
; ssobj_Main: down the tube, gone out of its range, hidden by the turn, placed by its size, touching Sonic
sso_main:   ld a, $3C                       ; ssobj_Approach: depth (+38, 32 bits) += speed << 8
            call sso_f
            ld e, [hl]
            inc l
            ld d, [hl]
            ld a, d
            rla
            sbc a, a
            ld c, a
            ld a, l
            xor $3D ^ $39
            ld l, a
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl+], a
            ld a, [hl]
            adc a, c
            ld [hl-], a
            ld d, a
            ld e, [hl]                      ; DE = the depth (+3A)
            ldh a, [oz]
            or $44
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp 2
            jr nz, .ne
            ld a, d                         ; the emerald stops at $E0
            and a
            jr nz, .es
            ld a, e
            cp $E0
            jr c, .ne
.es:        ld a, $3A
            call sso_f
            ld a, $E0
            ld [hl+], a
            ld [hl], 0
            ldh a, [oz]
            or $45
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 4
            ld de, $E0
            call sso_pos
            ld hl, sso_drw
            call sso_set
            jp sso_drw
.ne:        ld a, d                         ; gone below depth $0A or past $FA
            and a
            jp nz, sso_kill
            ld a, e
            cp $0A
            jp c, sso_kill
            cp $FB
            jp nc, sso_kill
            ldh a, [oz]                       ; hidden by the turn: not drawn
            or $43
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld b, [hl]
            call sso_hid
            ret c
            push de
            call sso_pos
            ld a, [pj_d]                    ; its size by the depth as bent
            ld e, a
            ld a, [pj_d + 1]
            ld d, a
            call sso_size
            ld b, a
            ldh a, [oz]
            or $45
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], b
            pop de
            ldh a, [oz]
            or $44
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp 2
            jp z, sso_drw
            ld a, [SON + $40]               ; ssobj_ChkSonic: within 8 of his depth, 16 px of him
            ld c, a
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc a, 0
            ld d, a
            bit 7, d
            jr z, .p
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc a, d
            ld d, a
.p:         ld a, d
            and a
            jp nz, sso_drw
            ld a, e
            cp 9
            jp nc, sso_drw
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld de, SON + $12
            call sso_nr
            jp nc, sso_drw
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld de, SON + $16
            call sso_nr
            jp nc, sso_drw
            ldh a, [oz]
            or $44
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp 1
            jr z, .bomb
            cp 3
            jr z, .flw
            call rng_next                   ; a ring: its sparkle flipped and moved at random
            ld d, h
            ld e, l
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            and $3F
            bit 0, e
            jr z, .f1
            or $80
.f1:        bit 0, d
            jr z, .f2
            or $40
.f2:        ld [hl], a
            ld a, e
            and 15
            sub 8
            ld c, a
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            call sso_adds
            ld a, d
            and 15
            sub 8
            ld c, a
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            call sso_adds
            call sso_k5dc
            ld hl, $A364                    ; AniScr_3CA364: the sparkle
            ld b, $3C
            call ssp_scr
            ld hl, $009A
            call snd_play
            ld hl, ssp_rng                  ; CurSSRings + 1
            inc [hl]
            jr nz, .r1
            inc hl
            inc [hl]
.r1:        jr .end
.bomb:      ld a, [ssp_f10]                 ; ssobj_HurtSonic: not while in the air or blinking
            and 6
            jp nz, sso_drw
            ld hl, ssp_f11
            set 1, [hl]
            call sso_k5dc
            ld hl, $A381                    ; AniScr_3CA381: the explosion, palette $15C
            ld b, $3C
            call ssp_scr
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 7
            jr .end
.flw:       call sso_k5dc                   ; a flower: the sparkle, palette $9D, a continue
            ld hl, $A364
            ld b, $3C
            call ssp_scr
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 2
            ld a, 1
            ld [ssp_flw], a
            ld hl, $00C5
            call snd_play
.end:       ld hl, sso_end
            call sso_set
; ssobj_Sparkle, ssobj_EndAnim: the script to its end, then gone
sso_end:    call ssp_draw
            ret nc
            jp sso_kill

; a ring drawn (AniScr_3CA1F2: the sprite by +46 and +45, no offset): its flags +14, palette +27, key +0E
sso_ring:   ld a, $46
            call sso_f
            ld a, [hl-]
            ld c, a
            add a, a
            add a, a
            add a, c                        ; (x 5)
            add a, [hl]
            add a, a
            ld e, a
            ld d, 0
            ld hl, ss_ring
            add hl, de
sso_rqs:    ld a, [hl+]
            ld [ssr_s], a
            ld a, [hl]
            ld [ssr_s + 1], a
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [ssr_f], a
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [ssr_p], a
            ldh a, [oz]
            or $0E
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [ssr_k], a
            ld a, [hl]
            ld [ssr_k + 1], a
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld h, d
            ld l, e
            jp ss_rq

; a bomb drawn (AniScr_3CA27B: the sprite by +45, flags +14, palette +27, key +0E, as the ring)
sso_bomb:   ld a, $45
            call sso_f
            ld a, [hl]
            add a, a
            add a, low(ss_bomb)
            ld l, a
            ld a, high(ss_bomb)
            adc a, 0
            ld h, a
            jp sso_rqs

; the key $5DC
sso_k5dc:   ld a, $0E
            call sso_f
            ld a, low($5DC)
            ld [hl+], a
            ld [hl], high($5DC)
            ret

; [HL] (16 bits) += C (signed)
sso_adds:   ld a, c
            rla
            sbc a, a
            ld b, a
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
            ret

; carry: |[DE] - [HL]| <= $10 (16 bits)
sso_nr:     ld a, [de]
            sub [hl]
            ld c, a
            inc de
            inc l
            ld a, [de]
            sbc a, [hl]
            ld b, a
            bit 7, b
            jr z, .p
            xor a
            sub c
            ld c, a
            ld a, 0
            sbc a, b
            ld b, a
.p:         ld a, b
            and a
            ret nz
            ld a, c
            cp $11
            ret

; SSGetScrPos at the angle +43, depth DE, radius +18 -> +12, +16
sso_pos:    ld a, $18
            call sso_f
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            ldh a, [oz]
            or $43
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            pop hl
            call ss_proj
            ld d, h
            ld e, l
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc l
            ld [hl], d
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], c
            inc l
            ld [hl], b
            ret

; ssobj_GetSize: the size (0-4) for the depth DE (SSObjSizes)
sso_size:   ld hl, ss_osz
.l:         ld a, [hl+]
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, c
            sub e
            ld a, b
            sbc a, d
            bit 7, a
            jr z, .y
            inc hl
            inc hl
            jr .l
.y:         ld a, [hl]
            ret

; ssobj_ChkHidden: carry when the angle B at the depth E (0-255) is behind the turn (SSCurTubeDir)
sso_hid:    ld a, [ss_cdir]
            and $F0
            cp $10
            jr z, .s
            cp $20
            jr z, .s2
            cp $40
            jr z, .dn
            and a
            ret
.s2:        ld a, b                         ; (the other side: -(angle + $40) - $40)
            add a, $40
            cpl
            inc a
            sub $40
            ld b, a
.s:         ld hl, ss_hide
            jr .t
.dn:        ld hl, ss_hide + 16
.t:         ld a, b
            swap a
            and 15
            add a, l
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
            ld a, e
            cp [hl]
            ret

; sub_3CA002: drawn (its key by the depth, the phase for the ring's turning), its shadow every other step
sso_drw:    ld a, $3A
            call sso_f
            ld a, [hl+]
            ld d, [hl]
            add a, low(1000)
            ld e, a
            ld a, d
            adc a, high(1000)
            ld d, a
            ldh a, [oz]
            or $0E
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc l
            ld [hl], d
            ld a, [ssp_68]
            ld b, a
            ldh a, [oz]
            or $46
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], b
            ldh a, [oz]
            or $44
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            cp 3
            jr nz, .d
            ldh a, [oz]                       ; (the flower's palette blinks: $9E / $EF)
            or $3E
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld b, 0                         ;   (one flower in each stage's script: palette slot 4's colours
            bit 1, [hl]                     ;   rewritten, slot 5 is the messages')
            jr z, .pl
            inc b
.pl:        ld a, [ssp_f4]
            cp b
            jr z, .p3
            ld a, b
            ld [ssp_f4], a
            ld hl, ss_pals + 32
            and a
            jr z, .pc
            ld hl, ss_pals + 72
.pc:        ld de, ss_opb + 32
            ld c, 8
.pcl:       ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .pcl
            ld a, 1
            ld [ss_opr], a
.p3:        ld a, 3
.d:         and a                           ; a ring: its script picks ss_ring[phase +46][size +45] each step
            jr z, .rg
            dec a                           ; a bomb: AniScr_3CA27B, ss_bomb[size +45] (its wait for ever re-picks
            jr nz, .an                      ;   the frame each step, as the ring's)
            call sso_bomb
            jr .dn
.rg:        call sso_ring
            jr .dn
.an:        call ssp_draw
.dn:        ld a, $3E
            call sso_f
            inc [hl]
            jr nz, .i
            inc l
            inc [hl]
.i:         ld a, $43
            call sso_f
            ld a, [hl]
            sub 8
            cp $70
            ret c                           ; (high on the tube: no shadow)
            ldh a, [oz]
            or $0D
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [ssp_p7]
            cp [hl]
            ret nz                          ; (every other step, by its parity)
            ldh a, [oz]
            or $43
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            swap a
            and 15
            ld c, a                         ; Plr_ShadowPtrs[angle >> 4]: ss_osh + 11 x
            add a, a
            add a, a
            add a, c
            add a, a
            add a, c
            ld c, a
            ld b, 0
            ld hl, ss_osh
            add hl, bc
            ld a, [hl+]
            or $18
            ld [ssr_f], a
            push hl
            ldh a, [oz]
            or $45
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            add a, a
            pop hl
            add a, l
            ld l, a
            ld a, h
            adc a, 0
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            or h
            ret z
            ld a, l
            ld [ssr_s], a
            ld a, h
            ld [ssr_s + 1], a
            ldh a, [oz]
            or $28
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld [ssr_p], a
            ld a, low($320)
            ld [ssr_k], a
            ld a, high($320)
            ld [ssr_k + 1], a
            ldh a, [oz]
            or $3A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld e, [hl]
            inc l
            ld d, [hl]
            ldh a, [oz]
            or $43
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ld hl, $7A
            call ss_proj
            jp ss_rq

; ---- AddSpriteObject: sprite ssr_s at X HL, Y BC (the NGPC's screen), flags ssr_f, palette slot ssr_p, key
; ssr_k; none hidden, far off the screen (X + $40 > $120, Y + $40 > $118) or with the list full
ss_rq:
#if T_SSPROF
            call ssp_tb
            call ss_rq0
            ld a, 2
            jp ssp_te
#endif
ss_rq0:     ld a, [ssr_f]
            and $18
            ret z
            ld a, l                         ; X + $40 < $121, Y + $40 < $119
            add a, $40
            ld e, a
            ld a, h
            adc a, 0
            jr z, .xo
            dec a
            ret nz
            ld a, e
            cp $21
            ret nc
.xo:        ld a, c
            add a, $40
            ld e, a
            ld a, b
            adc a, 0
            jr z, .yo
            dec a
            ret nz
            ld a, e
            cp $19
            ret nc
.yo:
            ld a, [sprq_n]
            cp SPRQ_MAX
            ret nc
            ld e, a
            inc a
            ld [sprq_n], a
            push hl
            ld a, e                         ; (the maker: the object's slot)
            add a, low(SSPOW)
            ld l, a
            ld h, high(SSPOW)
            ldh a, [oz + 1]
            sub high(OBJS)
            add a, a
            ld d, a
            ldh a, [oz]
            rlca
            and 1
            or d
            ld [hl], a
            ld a, e
            add a, a
            ld l, a
            ld h, high(ssp_key)
            ld a, [ssr_k]
            ld [hl+], a
            ld a, [ssr_k + 1]
            ld [hl], a
            ld a, e
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            pop de
            ld a, [ssr_s]
            ld [hl+], a
            ld a, [ssr_s + 1]
            ld [hl+], a
            ld a, e
            ld [hl+], a
            ld a, d
            ld [hl+], a
            ld a, c                         ; (4 lines up)
            sub 4
            ld [hl+], a
            ld a, b
            sbc a, 0
            ld [hl+], a
            ld a, [ssr_f]
            ld [hl+], a
            ld a, [ssr_p]
            or $F8
            ld [hl], a
            ret
.cmp:       ld a, l                         ; carry: HL < DE
            sub e
            ld a, h
            sbc a, d
            ret

; ---- the ring count (SSRingCnt_Main): in big digits, placed by its number of digits, the ring beside it
ssp_cnt:    ld a, [ssp_on]
            and a
            ret z
            ld a, 6                         ; (palette 8)
            ld [ssr_p], a
            ld a, $18
            ld [ssr_f], a
            ld a, low($7D0)
            ld [ssr_k], a
            ld a, high($7D0)
            ld [ssr_k + 1], a
            ld a, [ssp_rng]
            ld l, a
            ld a, [ssp_rng + 1]
            ld h, a
            ld e, $34                       ; DrawDecNumber's X: $34 (< 10), $38, $3C (100 and more)
            ld a, h
            and a
            jr nz, .x3
            ld a, l
            cp 10
            jr c, .x1
            cp 100
            jr c, .x2
.x3:        ld e, $3C
            jr .x1
.x2:        ld e, $38
.x1:        ld a, e
            ld [ssr_x], a
            ld a, [ssp_dgk]                 ; (the digits made again only when the count changed)
            cp l
            jr nz, .ch
            ld a, [ssp_dgk + 1]
            cp h
            jr z, .dd
.ch:        ld a, l
            ld [ssp_dgk], a
            ld a, h
            ld [ssp_dgk + 1], a
            ld de, ssp_dg + 5               ; its five digits, the last first
            ld c, 5
.dv:        push bc
            push de
            ld c, 10
            call s2d8
            pop de
            dec de
            ld [de], a
            pop bc
            dec c
            jr nz, .dv
.dd:        ld b, 5                         ; from the first: leading zeros not drawn (the last always)
            ld c, 0
            ld hl, ssp_dg
.dg:        ld a, [hl+]
            push hl
            push bc
            and a
            jr nz, .dw
            ld e, a
            ld a, b
            cp 2
            jr c, .dw0
            ld a, c
            and a
            jr z, .dn
.dw0:       ld a, e
.dw:        add a, a
            ld e, a
            ld d, 0
            ld hl, ss_digs
            add hl, de
            ld a, [hl+]
            ld [ssr_s], a
            ld a, [hl]
            ld [ssr_s + 1], a
            pop bc                          ; (the maker: each digit's place its own, 28-32: oz as slot 27 + B's)
            push bc
            ld a, 27
            add a, b
            srl a
            push af
            add a, high(OBJS)
            ldh [oz + 1], a
            pop af
            ld a, 0
            rra
            ldh [oz], a
            ld a, [ssr_x]
            ld l, a
            ld h, 0
            ld bc, $18
            call ss_rq
            pop bc
            ld c, 1
            push bc
.dn:        ld hl, ssr_x
            ld a, [hl]
            add a, 8
            ld [hl], a
            pop bc
            pop hl
            dec b
            jr nz, .dg
            ld a, high(OBJS) + 16           ; (the ring's maker: 33)
            ldh [oz + 1], a
            ld a, $80
            ldh [oz], a
            ld a, [ss_ricon]
            ld [ssr_s], a
            ld a, [ss_ricon + 1]
            ld [ssr_s + 1], a
            ld hl, $50
            ld bc, $10
            jp ss_rq

; HL / C (8 bits) -> HL, the remainder A
s2d8:       xor a
            ld b, 16
.l:         add hl, hl
            rla
            jr c, .s
            cp c
            jr c, .n
.s:         sub c
            inc l
.n:         dec b
            jr nz, .l
            ret

; the requests into the OAM, the nearer first (the key +0E: larger in front); the OAM shadow up in the next
; V-Blank (ss.s: after the V-Blank between two steps, their frames up)
ssp_oam:    xor a
            ld [ss_oam], a
            ld a, [sprq_n]
            and a
            jr z, .sd
            ld a, $FF                       ; the requests by key, larger first, equal ones in their order, linked
            ld [ssp_ord], a                 ;   in their order (ssp_ord: the links, +30 the first, +31 the last):
            xor a                           ;   one not larger than the last after it, else before the first not
            ld [ssp_ord + 30], a            ;   as large from the start (the keys rise but for the shadows': both
            ld [ssp_ord + 31], a            ;   at once)
            ld [ssp_r], a
            ld c, a
.i:         inc c
            ld a, [sprq_n]
            cp c
            jr z, .sd
            jr c, .sd
            ld h, high(ssp_key)
            ld a, c
            add a, a
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]                      ; DE = the key of request C
            ld a, [ssp_r]                   ; (a key equal to ssp_r's, the last placed of its key: right after
            add a, a                        ;   it, as the walk would place it; rows of objects share a depth)
            ld l, a
            ld a, [hl+]
            cp e
            jr nz, .ne
            ld a, [hl]
            cp d
            jr nz, .ne
            ld a, [ssp_r]
            add a, low(ssp_ord)
            ld l, a
            ld h, high(ssp_ord)
            ld a, [hl]
            ld [hl], c
            ld b, a
            ld a, c
            add a, low(ssp_ord)
            ld l, a
            ld [hl], b
            ld a, c
            ld [ssp_r], a
            inc b
            jr nz, .i
            ld [ssp_ord + 31], a            ; (it was the last)
            jr .i
.ne:
            ld a, [ssp_ord + 31]
            add a, a
            ld l, a
            ld a, [hl+]
            sub e
            ld a, [hl]
            sbc a, d
            jr c, .hd                       ; (the last's key smaller)
            ld a, [ssp_ord + 31]
            add a, low(ssp_ord)
            ld l, a
            ld h, high(ssp_ord)
            ld [hl], c
            ld a, c
            ld [ssp_ord + 31], a
            add a, low(ssp_ord)
            ld l, a
            ld [hl], $FF
            jr .i
.hd:        ld b, low(ssp_ord) + 30         ; (B: the link to change; a smaller key comes before the end)
.w:         ld h, high(ssp_ord)
            ld l, b
            ld a, [hl]
            add a, a
            ld l, a
            ld h, high(ssp_key)
            ld a, [hl+]
            sub e
            ld a, [hl]
            sbc a, d
            jr c, .ins                      ; (that key smaller)
            srl l
            ld a, l
            add a, low(ssp_ord)
            ld b, a
            jr .w
.ins:       ld a, c
            ld [ssp_r], a
            ld h, high(ssp_ord)
            ld l, b
            ld a, [hl]
            ld [hl], c
            ld e, a
            ld a, c
            add a, low(ssp_ord)
            ld l, a
            ld [hl], e
            jr .i
.sd:        ld de, OAMBUF
            ld a, [sprq_n]
            and a
            call nz, ssq
.h:         ld a, e                         ; the rest hidden
            cp 160
            jr nc, .x
            xor a
            ld [de], a
            ld a, e
            add a, 4
            ld e, a
            jr .h
.x:         ld a, 1
            ldh [rSVBK], a
            call ssp_o2
            ld a, 1
            ld [ss_oam], a
            ret

; OAMMID (WRAM 2): the OAM with the messages' cells (palette slot 5) in reverse order, shown every other frame (ss.s
; ss_vbl): the Color shows 10 sprites a line, a message's row has up to 19 cells: each shows every other frame at least
ssp_o2:     xor a
            ld [ss_o2], a
            ld a, [ssm_c]
            and a
            ret z
            ld a, 2
            ldh [rSVBK], a
            ld hl, OAMBUF
            ld de, OAMMID
            ld b, 160
.cp:        ld a, [hl+]
            ld [de], a
            inc e
            dec b
            jr nz, .cp
            ld b, 0                         ; (B the first's offset, C the last's: swapped, moved in)
            ld c, 156
            ld h, high(OAMBUF)
.f:         ld a, b
            cp c
            jr nc, .x
            ld l, b
            call .is
            jr z, .bk
            ld a, b
            add a, 4
            ld b, a
            jr .f
.bk:        ld a, c
            cp b
            jr z, .x
            jr c, .x
            ld l, c
            call .is
            jr z, .sw
            ld a, c
            sub 4
            ld c, a
            jr .bk
.sw:        ld d, high(OAMMID)
            ld l, c
            ld e, b
            call .c4
            ld l, b
            ld e, c
            call .c4
            ld a, 1
            ld [ss_o2], a
            ld a, b
            add a, 4
            ld b, a
            ld a, c
            sub 4
            ld c, a
            jr .f
.x:         ld a, 1
            ldh [rSVBK], a
            ret
.is:        ld a, [hl]                      ; (entry L shown, palette 5: Z)
            and a
            jr z, .nz
            inc l
            inc l
            inc l
            ld a, [hl]
            and 7
            cp 5
            ret
.nz:        inc a
            ret
.c4:        ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl]
            ld [de], a
            ret

; ---- the step's sprites into OAM (DE): the requests in ssp_ord's order, as ospr.s spr_q (without its picture
; between), the frames the pre-pass found (ssp_fe: the entry, $FF: fc_get again); the cells by ssc (in RAM)
ssq:        ld de, OAMBUF
            ld a, [ssp_ord + 30]
.q:         cp $FF
            ret z
            ld b, a                         ; (the OAM full: the rest not shown, their frames not needed)
            ld a, e
            cp 160
            ret nc
            ld a, b
            ld [ssq_i], a
            push de                         ; (the OAM pointer)
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld a, 4
            ldh [rSVBK], a
            ld a, [hl+]                     ; the sprite
            ldh [s_spr], a
            ld a, [hl+]
            ldh [s_spr + 1], a
            ld a, [hl+]                     ; X -> BC, Y -> DE
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]                     ; flags: H (bit 7), V (bit 6)
            ldh [s_fl], a
            ld a, [hl]                      ; the palette (into bit 4 when 8 or more)
            and $0F
            cp 8
            jr c, .pp
            add a, 8
.pp:        ldh [s_attr], a
            ld hl, 64                       ; (more than 64 px off the screen: nothing to show, no
            add hl, bc                      ;   frame to load: X + 64 >= 160 + 128)
            ld a, h
            and a
            jr z, .xo
            dec a
            jr nz, .off
            ld a, l
            cp 32
            jr nc, .off
.xo:        ld hl, 64
            add hl, de
            ld a, h
            and a
            jr z, .yo
            dec a
            jr nz, .off
            ld a, l
            cp 16
            jr nc, .off
.yo:        ldh a, [s_fl]                   ; the cells' bases: Y + 16 + dy, or Y + 1 + ~dy (V);
            bit 6, a                        ;   X + 8 + dx, or X + 1 + ~dx (H)
            ld hl, 16
            ld a, 0
            jr z, .v
            ld l, 1
            dec a
.v:         ldh [s_ym], a
            add hl, de
            ld a, l
            ldh [s_yl], a
            ld a, h
            ldh [s_yh], a
            ldh a, [s_fl]
            bit 7, a
            ld hl, 8
            ld a, 0
            jr z, .hf
            ld l, 1
            dec a
.hf:        ldh [s_xm], a
            add hl, bc
            ld a, l
            ldh [s_xl], a
            ld a, h
            ldh [s_xh], a
            ld a, [ssq_i]                   ; the frame: the pre-pass's entry, or fc_get again
            add a, low(ssp_fe)
            ld l, a
            ld h, high(ssp_fe)
            ld a, 6
            ldh [rSVBK], a
            ld a, [hl]
            cp $FF
            jr nz, .got
            ldh a, [s_spr]
            ld e, a
            ldh a, [s_spr + 1]
            ld d, a
            call fc_get_r
            jr nc, .got
            call ssq_fb                     ; (still not up: the maker's frame of the step before, a step more)
            jr c, .off
.got:       pop de
            call SSQRAM                     ; (ssc)
            jr .nx
.off:       ld a, 1
            ldh [rSVBK], a
            pop de
.nx:        ld a, [ssq_i]
            add a, low(ssp_ord)
            ld l, a
            ld h, high(ssp_ord)
            ld a, [hl]
            jr .q

; request ssq_i's maker's last frame -> A (carry: none, or not from the step before or this one: it may be another
; sprite's now; not ready); stamped
ssq_fb:     ld a, 4
            ldh [rSVBK], a
            ld a, [ssq_i]
            add a, low(SSPOW)
            ld l, a
            ld h, high(SSPOW)
            ld a, [hl]
            cp SSM_MK
            jr nc, .no
            add a, low(SSPLK)
            ld l, a
            ldh a, [fc_tick]
            sub [hl]
            ld b, a
            ld a, l
            add a, SSPLM - SSPLK
            ld l, a
            ld c, [hl]
            ld a, 6
            ldh [rSVBK], a
            ld a, b
            cp 2
            ccf
            ret c
            ld a, c
            cp FC_N
            ccf
            ret c
            call fc_ent
            inc l
            inc l
            inc l
            bit 7, [hl]
            scf
            ret z
            inc l
            ldh a, [fc_tick]
            ld [hl], a
            ld a, c
            and a
            ret
.no:        ld a, 6
            ldh [rSVBK], a
            scf
            ret

; the frame A's cells into OAM at DE (as ospr.s spr_q; WRAM 6 mapped; ssc .. ssc_end copied to SSQRAM by ssp_init:
; it maps the frame's bank itself; relative jumps only); ROM bank SS2B back
ssc:
            call fc_ent                     ; (WRAM 6) the frame: cell, count, bank, address
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            and $7F
            ldh [s_cnt], a
            inc hl
            ld a, [hl+]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ldh a, [s_attr]                 ; the attribute: palette, flips (H: bit 5, V: bit 6),
            ld b, a                         ;   VRAM bank
            ldh a, [s_fl]
            bit 7, a
            jr z, .a1
            set 5, b
.a1:        bit 6, a
            jr z, .a2
            set 6, b
.a2:
            ld a, c                         ; tile: cell < 64: 2 c (bank 0), else 2 (c - 64) + 32
            cp 64
            jr c, .t0
            sub 64 - 16
            set 3, b
.t0:        add a, a
            ldh [s_tile], a
            ld a, b
            ldh [s_attr], a
            ld a, 1
            ldh [rSVBK], a
            ld a, e
            ldh [m_st], a
.c:         ld a, e
            cp 160
            jr nc, .nx
            ldh a, [s_ym]                   ; y = base + (dy ^ mask): 1-159
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_yl]
            add a, c
            ld b, a
            ldh a, [s_yh]
            adc a, 0
            bit 7, c
            jr z, .y1
            dec a
.y1:        jr nz, .sk1
            ld a, b
            dec a
            cp 159
            jr nc, .sk1
            ld a, b
            ld [de], a
            ldh a, [s_xm]                   ; x = base + (dx ^ mask): 1-167
            xor [hl]
            inc hl
            ld c, a
            ldh a, [s_xl]
            add a, c
            ld b, a
            ldh a, [s_xh]
            adc a, 0
            bit 7, c
            jr z, .x1
            dec a
.x1:        jr nz, .sk
            ld a, b
            dec a
            cp 167
            jr nc, .sk
            inc e
            ld a, b
            ld [de], a
            inc e
            ldh a, [s_tile]
            ld [de], a
            inc e
            ldh a, [s_attr]
            ld [de], a
            inc e
            jr .sk
.sk1:       inc hl
.sk:        ldh a, [s_tile]                 ; the next cell (cell 64: VRAM bank 1, tile 32)
            add a, 2
            cp 128
            jr nz, .t
            ldh a, [s_attr]
            set 3, a
            ldh [s_attr], a
            ld a, 32
.t:         ldh [s_tile], a
            ldh a, [s_cnt]
            dec a
            ldh [s_cnt], a
            jr nz, .c
.nx:        ld a, SS2B
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ret
ssc_end:

; DoAnimScript for the object at oz (its sprites 4 lines up), the requests with its key; none while hidden
; (+14 bits 3-4 clear); carry: the script ended
ssp_draw:   ld a, [sprq_n]
            ld [ssp_q0], a
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            push hl
            ld a, [hl]
            sub 4
            ld [hl+], a
            jr nc, .d
            dec [hl]
.d:
#if T_SSPROF
            call ssp_tb
#endif
            ld hl, do_anim
            call b0_call
#if T_SSPROF
            push af
            ld a, 1
            call ssp_te
            pop af
#endif
            pop hl
            push af
            ld a, [hl]
            add a, 4
            ld [hl+], a
            jr nc, .u
            inc [hl]
.u:         ld a, l
            and $80
            or $14
            ld l, a
            ld a, [hl]
            and $18
            jr nz, .v
            ld a, [ssp_q0]
            ld [sprq_n], a
            pop af
            ret
.v:         ld a, l
            xor $14 ^ $0E
            ld l, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]                      ; BC = the key
            ld a, [ssp_q0]
            ld e, a
            ld a, [sprq_n]
            sub e
            jr z, .x
            ld d, a
            ld a, e
            add a, a
            ld l, a
            ld h, high(ssp_key)
.k:         ld [hl], c
            inc l
            ld [hl], b
            inc l
            dec d
            jr nz, .k
            ld a, [sprq_n]                  ; (their maker, as ss_rq0's: SSPOW)
            sub e
            ld d, a
            ld a, e
            add a, low(SSPOW)
            ld l, a
            ld h, high(SSPOW)
            ldh a, [oz + 1]
            sub high(OBJS)
            add a, a
            ld c, a
            ldh a, [oz]
            rlca
            and 1
            or c
            ld [hl+], a
            dec d
            jr z, .x
            add a, 34                       ; (its second layer a maker of its own, slots 0-5 at 34-39: Sonic's was
            cp SSM_MK                       ;   shown with his first one's frame for a step; more: no fallback)
            jr c, .o
            ld a, SSM_MK
.o:         ld [hl+], a
            ld a, SSM_MK
            dec d
            jr nz, .o
.x:         pop af
            ret

; set_script for the object at oz: B:HL
ssp_scr:    jp set_script

; ---- Sonic (SpcStgSonic, its states loc_3CA3DA ..)
son_set:    ld a, l
            ld [SON], a
            ld a, h
            ld [SON + 1], a
            ret
son_init:   xor a
            ld [SON + $38], a
            ld [SON + $39], a
            ld [SON + $3C], a
            ld [SON + $41], a
            ld [SON + $26], a               ; (the palettes: #0 slot 0, #1 slot 1)
            ld [SON + $27], a
            inc a
            ld [SON + $28], a
            ld a, $C0
            ld [SON + $3B], a
            ld a, $E1
            ld [SON + $40], a
            ld hl, $A997                    ; AniScr_3CA997: walking
            ld b, $3C
            call ssp_scr
            ld hl, $04C9
            ld a, l
            ld [SON + $0E], a
            ld a, h
            ld [SON + $0F], a
            ld a, $18
            ld [SON + $14], a
            ld hl, shd_init                 ; the shadow (AddObjToGblList SpcStgPlrShadow)
            ld a, l
            ld [SHD], a
            ld a, h
            ld [SHD + 1], a
            ld a, low(SON)
            ld [SHD + 8], a
            ld a, high(SON)
            ld [SHD + 9], a
            ld hl, son_idle
            jp son_set

; the held keys, none while the controls are locked (SSSonic_GetPad)
son_pad:    ld a, [ssp_f10]
            rrca
            ld a, 0
            ret c
            ld a, [jhold]
            ret

; loc_3CA3DA: a short wait, then he slides down from high on the tube
son_idle:   ld a, 20
            ld [SON + $3E], a
            ld hl, son_stand
            call son_set
son_stand:  ld a, [ssp_f10]
            bit 3, a
            jp nz, son_tobs
            ld hl, SON + $38                ; his speed dies down: += (0 - speed) >> 2
            xor a
            sub [hl]
            ld e, a
            inc hl
            ld a, 0
            sbc a, [hl]
            ld d, a
            sra d
            rr e
            sra d
            rr e
            ld a, d
            or e
            dec hl
            jr nz, .a
            ld [hl+], a
            ld [hl], a
            jr .t
.a:         ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
.t:         ld hl, SON + $3E
            dec [hl]
            bit 7, [hl]
            jp z, son_com
            ld [hl], 0
            ld a, [SON + $3B]               ; (near the bottom: $A8-$D8, he stays)
            cp $D9
            jr nc, .s
            cp $A8
            jp nc, son_com
.s:         ld hl, son_slips
            call son_set
            jp son_com

; loc_3CA421: running round the tube
son_run:    ld hl, son_runp
            call son_set
son_runp:   call son_pad
            ld b, a
            ld de, $00C0
            bit 3, a
            jr nz, .a
            ld de, -$00C0
            bit 2, a
            jr nz, .a
            ld de, 0
.a:         ld hl, SON + $38
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld e, a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ld d, a                         ; DE = the speed: at most $600 either way
            bit 7, d
            jr nz, .ng
            ld a, e
            sub $01
            ld a, d
            sbc a, $06
            jr c, .cl
            ld de, $0600
            jr .cs
.ng:        ld a, e
            sub $00
            ld a, d
            sbc a, $FA
            jr nc, .cl
            ld de, -$0600
.cs:        ld a, e
            ld [SON + $38], a
            ld a, d
            ld [SON + $39], a
.cl:        ld a, b
            and $0C
            jr nz, .k
            ld hl, son_idle
            call son_set
.k:         ld a, [SON + $3B]
            sub $18
            cp $51
            jp nc, son_com
            ld a, [SON + $38]               ; |speed| < $100: SlipSet
            ld e, a
            ld a, [SON + $39]
            ld d, a
            bit 7, d
            jr z, .p
            xor a
            sub e
            ld a, 0
            sbc a, d
            ld d, a
.p:         ld a, d
            and a
            jp nz, son_com
            ; (fall through)
; loc_3CA4CF: SlipSet: no speed; high on the tube he falls off, else slides
son_slips:  xor a
            ld [SON + $1A], a
            ld [SON + $1B], a
            ld [SON + $1C], a
            ld [SON + $1D], a
            ld a, [SON + $3B]
            sub $18
            cp $51
            jp c, son_fall
            ld hl, son_slip
            call son_set
son_slip:   ld a, [ssp_f10]
            bit 3, a
            jp nz, son_tobs
            bit 4, a
            jp nz, son_com
            ld a, [SON + $3B]               ; speed = (-cos x $180) >> 8
            call ss_sc
            ld a, [pj_c]
            cpl
            add a, 1
            ld l, a
            ld a, [pj_c + 1]
            cpl
            adc a, 0
            ld h, a
            ld de, $0180
            call s2mul
            ld a, l
            ld [SON + $38], a
            ld a, h
            ld [SON + $39], a
            jp son_com

; loc_3CA51C: to the bottom (byte_6910 bit 3)
son_tobs:   ld hl, son_tob
            call son_set
son_tob:    ld a, [SON + $3B]
            sub $C0
            bit 7, a
            jr z, .p
            cpl
            inc a
.p:         cp 3
            jr nc, .m
            ld a, $C0
            ld [SON + $3B], a
            xor a
            ld [SON + $38], a
            ld [SON + $39], a
            jp son_com
.m:         ld a, [SON + $3B]
            sub $40
            ld hl, $0200
            bit 7, a
            jr z, .s
            ld hl, -$0200
.s:         ld a, l
            ld [SON + $38], a
            ld a, h
            ld [SON + $39], a
            jp son_com

; loc_3CA556: hit by a bomb
son_hurt:   ld hl, ssp_f11
            res 1, [hl]
            ld hl, ssp_f10
            ld a, [hl]
            or $15
            ld [hl], a
            xor a
            ld [SON + $38], a
            ld [SON + $39], a
            call son_drop
            ld a, 10                        ; SubSSRings
            call ssp_subr
            ld hl, $AB1B                    ; AniScr_3CAB1B: hurt
            ld b, $3C
            call ssp_scr
            ld a, 30
            ld [SON + $3E], a
            ld hl, son_hitw
            call son_set
son_hitw:   ld hl, SON + $3E
            dec [hl]
            jp nz, son_drw
            ld hl, ssp_f10
            res 4, [hl]
            res 0, [hl]
            ld hl, son_idle
            call son_set
            jp son_com

; SSSonic_DropRng: up to six of his rings (CurSSRings' low byte) fly out at SSRingAngles about his angle, with
; the ring loss sound; linked after him (run after him, the newest first)
son_drop:   ld a, [ssp_rng]
            and a
            ret z
            cp 7
            jr c, .n
            ld a, 6
.n:         ld [ssp_dn], a
.l:         ld hl, ssl_b
            ld de, slr_init
            call ss_new
            jr nc, .nx
            ld a, l
            or $12
            ld l, a
            ld a, [SON + $12]
            ld [hl+], a
            ld a, [SON + $13]
            ld [hl], a
            ld a, l
            xor $13 ^ $16
            ld l, a
            ld a, [SON + $16]
            ld [hl+], a
            ld a, [SON + $17]
            ld [hl], a
            ld a, l
            xor $17 ^ $3A
            ld l, a
            ld a, [ssp_dn]                  ; its flicker's phase: (n mod 2) + 1
            and 1
            inc a
            ld [hl], a
            push hl
            ld a, [ssp_dn]                  ; its angle: SSRingAngles[n - 1] + his
            dec a
            ld e, a
            ld d, 0
            ld hl, ss_rang
            add hl, de
            ld a, [SON + $3B]
            add a, [hl]
            call ss_sc
            ld a, [pj_c]                    ; speed: cos x $200 >> 8, sin x -$600 >> 8
            ld l, a
            ld a, [pj_c + 1]
            ld h, a
            ld de, $0200
            call s2mul
            pop bc
            ld a, c
            xor $3A ^ $1A
            ld c, a
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
            inc c
            push bc
            ld a, [pj_s]
            ld l, a
            ld a, [pj_s + 1]
            ld h, a
            ld de, $FA00
            call s2mul
            pop bc
            ld a, l
            ld [bc], a
            inc c
            ld a, h
            ld [bc], a
.nx:        ld hl, ssp_dn
            dec [hl]
            jr nz, .l
            ld hl, $0088
            jp snd_play

; ---- a ring he dropped (SSLostRing): flies out and falls, flickering; gone after 120 steps or off the screen
slr_init:   ld a, $45
            call sso_f
            ld [hl], 4
            ld hl, $A18A                    ; AniScr_3CA18A, palette $9D, key $4B0
            ld b, $3C
            call ssp_scr
            ldh a, [oz]
            or $0E
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, low($4B0)
            ld [hl+], a
            ld [hl], high($4B0)
            ldh a, [oz]
            or $27
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], 2
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], $18
            ldh a, [oz]
            or $38
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, 120
            ld [hl+], a
            ld [hl], 0
            ld hl, slr_fly
            call sso_set
slr_fly:    ld a, $38
            call sso_f
            ld a, [hl]
            sub 1
            ld [hl+], a
            ld e, a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            or e
            jp z, sso_kill
            ldh a, [oz]                       ; off the screen: X + $10 >= $C0, Y + $20 >= $D8
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, $10
            add hl, de
            ld a, h
            and a
            jp nz, sso_kill
            ld a, l
            cp $C0
            jp nc, sso_kill
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld de, $20
            add hl, de
            ld a, h
            and a
            jp nz, sso_kill
            ld a, l
            cp $D8
            jp nc, sso_kill
            ldh a, [oz]                       ; speed Y + $60, then moved
            or $1C
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            add a, $60
            ld [hl+], a
            jr nc, .y
            inc [hl]
.y:         ld a, $1A
            call sso_f
            ld d, h
            ld e, l
            ldh a, [oz]
            or $11
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            call son_addv
            ldh a, [oz]
            or $1C
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, h
            ld e, l
            ldh a, [oz]
            or $15
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            call son_addv
            ldh a, [oz]                       ; seen one step in two
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            and $E7
            ld [hl], a
            ldh a, [oz]
            or $3A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            dec [hl]
            jr nz, .d
            ld [hl], 2
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            or $18
            ld [hl], a
.d:         call ssp_draw
            ret

; SubSSRings: A rings fewer (not below 0)
ssp_subr:   ld e, a
            ld hl, ssp_rng
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            ret nc
            xor a
            ld [hl-], a
            ld [hl], a
            ret

; loc_3CA5AC: the emerald got
son_emr:    ld hl, son_emr1
            call son_set
son_emr1:   ld a, low(-$0100)
            ld [SON + $38], a
            ld a, high(-$0100)
            ld [SON + $39], a
            ld a, 10
            ld [SON + $3E], a
            ld hl, son_emr2
            call son_set
son_emr2:   ld hl, SON + $3E
            dec [hl]
            jp nz, son_com
            xor a
            ld [SON + $38], a
            ld [SON + $39], a
            ld hl, $AB65                    ; AniScr_3CAB65: got the emerald
            ld b, $3C
            call ssp_scr
            call ssp_pal7
            ld hl, son_drw
            call son_set
            jp son_drw

; his palette slot 1: palette 7 (RemoveObjPal 1, AddObjPalette 7)
ssp_pal7:   ld hl, ss_pals + 64
            ld de, ss_opb + 8
            ld b, 8
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, 1
            ld [ss_opr], a
            ret

; loc_3CA5F3: off the tube's top: falling
son_fall:   xor a
            ld [SON + $3F], a
            ld hl, ssp_f10
            set 1, [hl]
son_air0:   xor a                           ; loc_3CA5FB
            ld [SON + $38], a
            ld [SON + $39], a
            ld hl, son_air
            call son_set
son_air:    call son_pad
            ld b, a
            ld hl, SON + $1A
            bit 3, b
            jr z, .l
            ld a, [hl]
            add a, $40
            ld [hl+], a
            jr nc, .l0
            inc [hl]
.l0:        dec hl
.l:         bit 2, b
            jr z, .u
            ld a, [hl]
            sub $40
            ld [hl+], a
            jr nc, .u
            dec [hl]
.u:         call son_upr
            ld hl, SON + $1C                ; SSSonic_Fall: gravity, then Obj_AddSpeedXY
            ld a, [hl]
            add a, $B0
            ld [hl+], a
            jr nc, .g
            inc [hl]
.g:         ld de, SON + $1C
            ld hl, SON + $15
            call son_addv
            ld de, SON + $1A
            ld hl, SON + $11
            call son_addv
            call son_land
            jr c, .air
            ld hl, ssp_f10
            res 1, [hl]
            ld a, [SON + $3F]
            and a
            jr z, .n
            ld hl, $A997
            ld b, $3C
            call ssp_scr
.n:         ld a, [SON + $12]               ; SSSonic_SetAngl: the angle of his place from the tube's centre
            sub $50
            ld l, a
            ld a, [SON + $13]
            sbc a, 0
            ld h, a
            ld a, [SON + $16]
            sub $2C
            ld e, a
            ld a, [SON + $17]
            sbc a, 0
            ld d, a
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc a, d
            ld d, a
            call o_atan
            ld [SON + $3B], a
            jp son_idle
.air:       xor a
            ld [SON + $3D], a
            jp son_drw

; a speed (8.8 at DE) onto a position (8.16 at HL: the fraction, the 16-bit whole)
son_addv:   inc de
            ld a, [de]
            ld c, a
            rla
            sbc a, a
            ld b, a                         ; (the high byte's sign)
            dec de
            ld a, [de]
            add a, [hl]
            ld [hl+], a
            ld a, c
            adc a, [hl]
            ld [hl+], a
            ld a, b
            adc a, [hl]
            ld [hl], a
            ret

; SSSonic_Upright: his angle toward $C000 by $A00
son_upr:    ld hl, SON + $3A
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, d
            cp $C0
            jr z, .set
            ld hl, $4000
            add hl, de
            bit 7, h
            jr nz, .ng
            ld de, -$0A00
            add hl, de
            bit 7, h
            jr nz, .set
            ld a, h
            or l
            jr z, .set
            jr .st
.ng:        ld de, $0A00
            add hl, de
            bit 7, h
            jr z, .set
.st:        ld de, -$4000
            add hl, de
            ld a, l
            ld [SON + $3A], a
            ld a, h
            ld [SON + $3B], a
            ret
.set:       xor a
            ld [SON + $3A], a
            ld a, $C0
            ld [SON + $3B], a
            ret

; SSSonic_ChkLand: carry while in the air (above the centre's line, or inside the circle of $2059)
son_land:   ld a, [SON + $16]
            sub $2C
            ld e, a
            ld a, [SON + $17]
            sbc a, 0
            ld d, a
            bit 7, d
            scf
            ret nz
            ld h, d
            ld l, e
            call s2mul
            ld hl, mq
            ld de, ssp_sq
            ld b, 4
.c:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .c
            ld a, [SON + $12]
            sub $50
            ld l, a
            ld e, a
            ld a, [SON + $13]
            sbc a, 0
            ld h, a
            ld d, a
            call s2mul
            ; the sum, then - $2059: carry while below
            ld hl, mq
            ld de, ssp_sq
            ld a, [de]
            add a, [hl]
            ld [hl+], a
            inc de
            ld a, [de]
            adc a, [hl]
            ld [hl+], a
            inc de
            ld a, [de]
            adc a, [hl]
            ld [hl+], a
            inc de
            ld a, [de]
            adc a, [hl]
            ld [hl], a
            ld hl, mq
            ld a, [hl+]
            sub $59
            ld a, [hl+]
            sbc a, $20
            ld a, [hl+]
            sbc a, 0
            ld a, [hl]
            sbc a, 0
            ret

; loc_3CA486: the jump (from the angle: away from the tube)
son_jump:   ld hl, ssp_f10
            set 1, [hl]
            ld a, [SON + $3B]
            call ss_sc
            ld a, [pj_c]
            ld l, a
            ld a, [pj_c + 1]
            ld h, a
            ld de, $0600
            call s2mul
            xor a
            sub l
            ld [SON + $1A], a
            ld a, 0
            sbc a, h
            ld [SON + $1B], a
            ld a, [pj_s]
            ld l, a
            ld a, [pj_s + 1]
            ld h, a
            ld de, $0C00
            call s2mul
            ld a, l
            ld [SON + $1C], a
            ld a, h
            ld [SON + $1D], a
            ld hl, $AB03                    ; AniScr_3CAB03: jumping
            ld b, $3C
            call ssp_scr
            ld a, 1
            ld [SON + $3F], a
            ld hl, $0085                    ; PlaySound $85
            call snd_play
            jp son_air0

; loc_3CA64B: what every state ends with
son_com:    ld a, [SON + $3B]
            add a, $FA
            cp $74
            ld a, 0
            jr c, .c
            inc a
.c:         ld [SON + $3D], a
            ld a, [ssp_f11]
            bit 1, a
            jp nz, son_hurt
            ld a, [ssp_f10]
            bit 0, a
            jr nz, .lk
            ld a, [jhold]
            and $0C
            jr z, .np
            ld hl, son_run
            call son_set
.np:        ld a, [jpress]
            and $30
            jp nz, son_jump
            jr .pos
.lk:        ld hl, ssp_f11
            bit 2, [hl]
            jr z, .l3
            res 2, [hl]
            push hl
            ld hl, son_emr
            call son_set
            pop hl
.l3:        bit 3, [hl]
            jr z, .pos
            res 3, [hl]
            ld hl, $AB6F                    ; AniScr_3CAB6F: no emerald
            ld b, $3C
            call ssp_scr
            call ssp_pal7
.pos:       ld a, [ssp_f10]                 ; SSSonic_Turn
            bit 4, a
            jr nz, .nt
            ld hl, SON + $3A
            ld a, [SON + $38]
            add a, [hl]
            ld [hl+], a
            ld a, [SON + $39]
            adc a, [hl]
            ld [hl], a
.nt:        ld a, [SON + $40]               ; SSGetScrPos: his angle, his depth, radius $68
            ld e, a
            ld d, 0
            ld hl, $68
            ld a, [SON + $3B]
            call ss_proj
            ld a, l
            ld [SON + $12], a
            ld a, h
            ld [SON + $13], a
            ld a, c
            ld [SON + $16], a
            ld a, b
            ld [SON + $17], a
            ; (fall through)
; loc_3CA6D5: drawn (blinking while hurt)
son_drw:    ld a, [ssp_f10]                 ; SSSonic_HurtTmr
            bit 2, a
            jr z, .f
            ld hl, SON + $41
            ld a, [hl]
            and a
            jr nz, .d
            ld [hl], 60
.d:         dec [hl]
            jr nz, .f
            ld hl, ssp_f10
            res 2, [hl]
.f:         ld hl, SON + $14
            ld a, [hl]
            or $18
            res 6, a
            ld [hl], a
            ld a, [ssp_f10]
            bit 2, a
            jr z, .s
            ld a, [ssp_p7]
            rrca
            jr c, .s
            ld a, [hl]
            and ~$18
            ld [hl], a
.s:         ld a, [SON + $3B]               ; his picture's direction: (angle + $10) >> 5
            add a, $10
            swap a
            rrca
            and 7
            ld [SON + $3C], a
            jp ssp_draw

; ---- his shadow (SpcStgPlrShadow)
shd_init:   ld a, $C0
            ld [SHD + $3B], a
            ld hl, $AB9B                    ; AniScr_3CAB9B: the shadow
            ld b, $3C
            call ssp_scr
            xor a
            ld [SHD + $26], a
            ld [SHD + $27], a
            ld [SHD + $28], a
            ld a, $84
            ld [SHD + $0E], a
            ld a, $03
            ld [SHD + $0F], a
            ld a, $18
            ld [SHD + $14], a
            ld hl, shd_main
            ld a, l
            ld [SHD], a
            ld a, h
            ld [SHD + 1], a
shd_main:   ld a, [SON + $3D]               ; (low on the tube: at Sonic's place)
            ld [SHD + $3D], a
            and a
            jr nz, .cp
            ld a, [SON + $12]               ; else below him on the tube: the angle of acos((X - $50) / $5B)
            sub $50
            ld l, a
            ld a, [SON + $13]
            sbc a, 0
            ld h, a
            call ss_acs
            ld b, a
            add a, $10
            swap a
            rrca
            and 7
            ld [SHD + $3C], a
            xor a
            sub b
            push af
            ld a, [SON + $40]
            add a, 5
            ld e, a
            ld a, 0
            adc a, 0
            ld d, a
            ld hl, $77
            pop af
            call ss_proj
            ld a, l
            ld [SHD + $12], a
            ld a, h
            ld [SHD + $13], a
            ld a, c
            ld [SHD + $16], a
            ld a, b
            ld [SHD + $17], a
            jp ssp_draw
.cp:        ld hl, SON + $12
            ld de, SHD + $12
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ld hl, SON + $16
            ld de, SHD + $16
            ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl]
            ld [de], a
            ld a, [SON + $3C]
            ld [SHD + $3C], a
            jp ssp_draw

; sub_3CA962: HL (signed) / $5B through SqrVals -> A (an angle 0-$80)
ss_acs:     ld a, h
            ld [ssp_t], a                   ; (the sign)
            bit 7, h
            jr z, .p
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
.p:         xor a                           ; (|HL| << 8) / $5B
            ld [mq], a
            ld a, l
            ld [mq + 1], a
            ld a, h
            ld [mq + 2], a
            ld bc, $5B
            call s2udv
            ld a, [mq + 2]                  ; (above $100: $100)
            and a
            jr nz, .cl
            ld a, [mq + 1]
            cp 1
            jr c, .lo
            jr nz, .cl
            ld a, [mq]
            and a
            jr nz, .cl
            ld a, 1
.lo:        ld h, a
            ld a, [mq]
            ld l, a
            jr .t
.cl:        ld hl, $0100
.t:         ld de, ss_acos
            add hl, de
            ld a, [ssp_t]
            bit 7, a
            ld a, [hl]
            ret z
            ld b, a
            ld a, $80
            sub b
            ret

; ---- the tube's projection
; ss_proj (SSGetScrPos): angle A, depth DE, radius HL -> HL = screen X, BC = Y (the NGPC's); pj_d the depth
ss_proj:
#if T_SSPROF
            push af
            call ssp_tb
            pop af
            call ss_proj0
            push af
            ld a, 0
            call ssp_te
            pop af
            ret
#endif
#if T_PJCHK
; --pjchk: every projection made twice, with the tables (pj_force 0) and without (1): differences counted at pk_n
pk_a = $C400
pk_hl = $C401
pk_de = $C403
pk_o = $C405
pj_force = $C40F
pk_n = $C410
pk_t = $C412
            ld [pk_a], a
            ld a, l
            ld [pk_hl], a
            ld a, h
            ld [pk_hl + 1], a
            ld a, e
            ld [pk_de], a
            ld a, d
            ld [pk_de + 1], a
            xor a
            ld [pj_force], a
            ld a, [pk_a]
            call ss_proj0
            ld a, l
            ld [pk_o], a
            ld a, h
            ld [pk_o + 1], a
            ld a, c
            ld [pk_o + 2], a
            ld a, b
            ld [pk_o + 3], a
            ld a, [pj_d]
            ld [pk_o + 4], a
            ld a, [pj_d + 1]
            ld [pk_o + 5], a
            ld a, 1
            ld [pj_force], a
            ld a, [pk_hl]
            ld l, a
            ld a, [pk_hl + 1]
            ld h, a
            ld a, [pk_de]
            ld e, a
            ld a, [pk_de + 1]
            ld d, a
            ld a, [pk_a]
            call ss_proj0
            push hl
            push hl
            ld hl, pk_t
            inc [hl]
            jr nz, .t0
            inc hl
            inc [hl]
.t0:        pop hl
            ld a, [pk_o]
            cp l
            jr nz, .bad
            ld a, [pk_o + 1]
            cp h
            jr nz, .bad
            ld a, [pk_o + 2]
            cp c
            jr nz, .bad
            ld a, [pk_o + 3]
            cp b
            jr nz, .bad
            ld hl, pk_o + 4
            ld a, [pj_d]
            cp [hl]
            jr nz, .bad
            inc hl
            ld a, [pj_d + 1]
            cp [hl]
            jr nz, .bad
            pop hl
            ret
.bad:       ld a, [pk_n]                    ; (the first difference kept: inputs and the table's results at
            and a                           ;   $C414, the slow path's at $C420)
            jr nz, .b1
            pop hl
            push hl
            ld a, l
            ld [$C420], a
            ld a, h
            ld [$C421], a
            ld a, c
            ld [$C422], a
            ld a, b
            ld [$C423], a
            ld a, [pj_d]
            ld [$C424], a
            ld a, [pj_d + 1]
            ld [$C425], a
            push bc
            ld hl, pk_a
            ld de, $C414
            ld c, 11
.bc:        ld a, [hl+]
            ld [de], a
            inc de
            dec c
            jr nz, .bc
            pop bc
.b1:        ld hl, pk_n
            inc [hl]
            jr nz, .b0
            inc hl
            inc [hl]
.b0:        pop hl
            ret
#endif
ss_proj0:   ld [pj_r], a                    ; (the angle)
            ld a, e
            ld [pj_d], a
            ld a, d
            ld [pj_d + 1], a
            ld a, h                         ; the objects' radii: x, y from ss_xy (made at build time as below)
            and a
            jr nz, .gen
            ld a, l
            ld b, high(ss_xy)
            cp $68
            jr z, .tab
            ld b, high(ss_xy) + 4
            cp $62
            jr z, .tab
            ld b, high(ss_xy) + 8
            cp $7A
            jr nz, .gen
.tab:       ld a, [pj_r]
            ld l, a
            ld h, b
            ld a, [hl]
            ld [pj_x], a
            inc h
            ld a, [hl]
            ld [pj_x + 1], a
            inc h
            ld a, [hl]
            ld [pj_y], a
            inc h
            ld a, [hl]
            ld [pj_y + 1], a
            jr .bend
.gen:       push hl
            ld a, [pj_r]
            call ss_sc
            pop de                          ; DoSineLookup: x = cos x r >> 8, y = sin x r >> 8
            push de
            ld a, [pj_c]
            ld c, a
            ld a, [pj_c + 1]
            ld b, a
            call s2mvr
            ld a, l
            ld [pj_x], a
            ld a, h
            ld [pj_x + 1], a
            pop de
            ld a, [pj_s]
            ld c, a
            ld a, [pj_s + 1]
            ld b, a
            call s2mvr
            ld a, l
            ld [pj_y], a
            ld a, h
            ld [pj_y + 1], a
.bend:      ld a, [ss_cdir]                 ; SSTubeBend
            and $F0
            jr z, .pj
            cp $50
            jr nc, .pj
            ld b, a                         ; (a depth < 256, the coordinate in -128..127: the turn from its
            ld a, [pj_d + 1]                ;   table, ss.s bd_tl; bend2 is bend1 mirrored)
            and a
            jr nz, .bs
#if T_PJCHK
            ld a, [pj_force]
            and a
            jr nz, .bs
#endif
            ld hl, pj_x
            ld a, b
            cp $30
            jr c, .bx
            ld hl, pj_y
.bx:        ld a, [hl+]
            ld e, a
            ld c, [hl]
            rla
            sbc a, a
            cp c
            jr nz, .bs
            ld a, b
            cp $20
            jr nz, .b1
            ld a, e
            cpl
            inc a
            ld e, a
            cp $80
            jr z, .bs
.b1:        push hl
            push bc
            ld a, [pj_d]                    ; the table's row (512 bytes): bend 1 / 2 the turn's angle + 10 (ss_bend's
            ld l, a                         ;   first page), 3 and 4: 80 and 144 + (-d & 255) >> 2 (d's angle)
            ld a, b
            sub $30
            jr nc, .t1
            ld h, high(ss_bend)
            ld a, [hl]
            add a, 10
            jr .t3
.t1:        ld a, 80
            jr z, .t4
            ld a, 144
.t4:        ld c, a
            xor a
            sub l
            rrca
            rrca
            and 63
            add a, c
.t3:        ld d, a                         ; C = the bank, HL = $4000 + (row & 31) x 512 + e x 2
            swap a
            rrca
            and 7
            add a, SS_BDB
            ld c, a
            ld a, d
            and 31
            add a, a
            or $40
            ld h, a
            ld a, e
            add a, a
            ld l, a
            jr nc, .t2
            inc h
.t2:        ld a, c
            call BDRAM
            pop bc
            pop hl
            ld a, e                         ; the new depth
            inc a
            jr z, .bs
            ld a, d                         ; the new coordinate
            cp $80
            jr z, .bs
            ld a, b
            cp $20
            ld a, d
            jr nz, .b2
            cpl
            inc a
.b2:        dec hl                          ; (HL was the coordinate's high byte)
            ld [hl+], a
            rla
            sbc a, a
            ld [hl], a
            ld a, e
            ld [pj_d], a
            jr .pj
.bs:        ld a, b
            cp $10
            call z, bend1
            cp $20
            call z, bend2
            cp $30
            call z, bend3
            cp $40
            call z, bend4
.pj:        ; SSProjectPos: x x 50 / (300 - depth) + 80; 64 - (y + 20) x 50 / (300 - depth)
            ld a, [pj_d]
            ld e, a
            ld a, [pj_d + 1]
            ld d, a
            ld hl, 300
            ld a, l
            sub e
            ld c, a
            ld a, h
            sbc a, d
            ld b, a
            ld a, c
            ld [pj_dd], a
            ld a, b
            ld [pj_dd + 1], a
            ld a, [pj_d + 1]                ; (depth < 256, |x| and |y + 20| < 256: both quotients from the
            and a                           ;   table, ss.s pj_tl; C: their signs)
            jr nz, .slow
#if T_PJCHK
            ld a, [pj_force]
            and a
            jr nz, .slow
            xor a
#endif
            ld c, a
            ld a, [pj_x + 1]
            and a
            jr z, .xp
            inc a
            jr nz, .slow
            ld a, [pj_x]
            cpl
            inc a
            jr z, .slow
            ld d, a
            set 0, c
            jr .xd
.xp:        ld a, [pj_x]
            ld d, a
.xd:        ld a, [pj_y]
            add a, 20
            ld e, a
            ld a, [pj_y + 1]
            adc a, 0
            jr z, .yp
            inc a
            jr nz, .slow
            ld a, e
            cpl
            inc a
            jr z, .slow
            ld e, a
            set 1, c
.yp:        push bc
            ld a, [pj_d]
            call PJRAM
            pop bc
            ld l, d                         ; x: +-q + 80
            ld h, 0
            bit 0, c
            jr z, .xq
            xor a
            sub d
            ld l, a
            sbc a, a
            ld h, a
.xq:        ld a, l
            add a, 80
            ld l, a
            ld [pj_x], a
            ld a, h
            adc a, 0
            ld h, a
            ld [pj_x + 1], a
            bit 1, c                        ; y: 64 - +-q
            jr z, .yq
            ld a, e
            add a, 64
            ld c, a
            ld a, 0
            adc a, 0
            ld b, a
            ret
.yq:        ld a, 64
            sub e
            ld c, a
            sbc a, a
            ld b, a
            ret
.slow:      ld a, [pj_x]
            ld l, a
            ld a, [pj_x + 1]
            ld h, a
            call s2m50
            call s2sd
            ld de, 80
            add hl, de
            ld a, l
            ld [pj_x], a
            ld a, h
            ld [pj_x + 1], a
            ld a, [pj_y]
            add a, 20
            ld l, a
            ld a, [pj_y + 1]
            adc a, 0
            ld h, a
            call s2m50
            ld a, [pj_dd]
            ld c, a
            ld a, [pj_dd + 1]
            ld b, a
            call s2sd
            ld a, 64
            sub l
            ld c, a
            ld a, 0
            sbc a, h
            ld b, a
            ld a, [pj_x]
            ld l, a
            ld a, [pj_x + 1]
            ld h, a
            ret

; the turns (SSTubeBend; A kept): 1 / 2 sideways (x and the depth), 3 / 4 up and down (y and the depth)
bend1:      ld hl, 300                      ; r1 = 300 - x, r2 = 180 - x
            ld de, 180
            call bd_sub
            call bd_a1
            call bd_xz
            ld b, high(ss_bend) + 1
            ld hl, 255 - 30
            call bd_dep
            ld hl, 300                      ; x = 300 - (cos x r1 >> 8)
            call bd_rsub
            ld a, l
            ld [pj_x], a
            ld a, h
            ld [pj_x + 1], a
            ld a, $10
            ret
bend2:      ld hl, 300
            ld de, 180
            call bd_add
            call bd_a1
            call bd_xz
            ld b, high(ss_bend) + 1
            ld hl, 255 - 30
            call bd_dep
            ld hl, -300                     ; x = (cos x r1 >> 8) - 300
            call bd_radd
            ld a, l
            ld [pj_x], a
            ld a, h
            ld [pj_x + 1], a
            ld a, $20
            ret
bend3:      ld hl, 250                      ; r1 = 250 - y, r2 = 200 - y
            ld de, 200
            call bd_suby
            call bd_a3
            call bd_xz
            ld b, high(ss_bend) + 3
            ld hl, 255 - 10
            call bd_dep
            ld hl, 250
            call bd_rsub
            ld a, l
            ld [pj_y], a
            ld a, h
            ld [pj_y + 1], a
            ld a, $30
            ret
bend4:      ld hl, 275
            ld de, 200
            call bd_addy
            call bd_a3
            call bd_xz
            ld b, high(ss_bend) + 5
            ld hl, 255 - 10
            call bd_dep
            ld hl, -275
            call bd_radd
            ld a, l
            ld [pj_y], a
            ld a, h
            ld [pj_y + 1], a
            ld a, $40
            ret
; r1 = HL - x, r2 = DE - x (bd_add: + x; bd_suby / bd_addy: y)
bd_sub:     ld bc, pj_x
            jr bd_s
bd_suby:    ld bc, pj_y
bd_s:       ld a, [bc]
            push af
            inc bc
            ld a, [bc]
            ld b, a
            pop af
            ld c, a
            ld a, l
            sub c
            ld [pj_r1], a
            ld a, h
            sbc a, b
            ld [pj_r1 + 1], a
            ld a, e
            sub c
            ld [pj_r2], a
            ld a, d
            sbc a, b
            ld [pj_r2 + 1], a
            ret
bd_add:     ld bc, pj_x
            jr bd_a
bd_addy:    ld bc, pj_y
bd_a:       ld a, [bc]
            push af
            inc bc
            ld a, [bc]
            ld b, a
            pop af
            ld c, a
            add hl, bc
            ld a, l
            ld [pj_r1], a
            ld a, h
            ld [pj_r1 + 1], a
            ld h, d
            ld l, e
            add hl, bc
            ld a, l
            ld [pj_r2], a
            ld a, h
            ld [pj_r2 + 1], a
            ret
; the turn's angle from the depth: ((256 - depth) & $FF) x $4A >> 8 - 10 (bd_a3: x $40 >> 8)
bd_a1:      ld a, [pj_d]
            ld l, a
            ld h, high(ss_bend)
            ld a, [hl]
            jp ss_sc
bd_a3:      ld a, [pj_d]
            cpl
            inc a
            srl a
            srl a
            jp ss_sc
; pj_r1 = cos x r1 >> 8, pj_r2 = sin x r2 >> 8
bd_xz:      ld a, [pj_r1]
            ld e, a
            ld a, [pj_r1 + 1]
            ld d, a
            ld a, [pj_c]
            ld c, a
            ld a, [pj_c + 1]
            ld b, a
            call s2mvr
            ld a, l
            ld [pj_r1], a
            ld a, h
            ld [pj_r1 + 1], a
            ld a, [pj_r2]
            ld e, a
            ld a, [pj_r2 + 1]
            ld d, a
            ld a, [pj_s]
            ld c, a
            ld a, [pj_s + 1]
            ld b, a
            call s2mvr
            ld a, l
            ld [pj_r2], a
            ld a, h
            ld [pj_r2 + 1], a
            ret
; the depth: HL - pj_r2 x E / N (DIVS: toward 0), the quotients from ss_bend's pages B, B + 1 (|r2| < 512)
bd_dep:     ld a, [pj_r2 + 1]
            ld e, a
            ld d, a
            ld a, [pj_r2]
            bit 7, d
            jr z, .p
            cpl
            add a, 1
            ld c, a
            ld a, d
            cpl
            adc a, 0
            ld d, a
            ld a, c
.p:         ld c, a
            ld a, d
            and 1
            add a, b
            ld b, a
            ld a, [bc]
            ld c, a
            bit 7, e
            jr nz, .n
            ld a, l
            sub c
            ld [pj_d], a
            ld a, h
            sbc a, 0
            ld [pj_d + 1], a
            ret
.n:         ld a, l
            add a, c
            ld [pj_d], a
            ld a, h
            adc a, 0
            ld [pj_d + 1], a
            ret
; HL - pj_r1, HL + pj_r1 -> HL
bd_rsub:    ld a, [pj_r1]
            ld e, a
            ld a, [pj_r1 + 1]
            ld d, a
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            ret
bd_radd:    ld a, [pj_r1]
            ld e, a
            ld a, [pj_r1 + 1]
            ld d, a
            add hl, de
            ret

; ---- fast arithmetic for the projection
; A x E (unsigned 8 bits) -> HL, by quarter squares: f(a + b) - f(|a - b|), f(n) = n^2 / 4 (D, E kept)
s2m8:       ld c, a
            add a, e
            ld l, a
            ld a, high(ss_qsq)
            adc a, 0
            ld h, a
            ld a, c
            sub e
            jr nc, .p
            cpl
            inc a
.p:         ld c, a
            ld a, [hl]
            inc h
            inc h
            ld b, [hl]
            ld l, c
            ld h, high(ss_qsq)
            sub [hl]
            ld c, a
            inc h
            inc h
            ld a, b
            sbc a, [hl]
            ld h, a
            ld l, c
            ret

; v BC (a sine table entry, -256 .. 256) x r DE (|r| < 1024) >> 8 -> HL (as MULS and its bits 8-23: rounded down)
s2mvr:        ld a, b
            xor d
            ld [pj_sg], a                   ; (the product's sign)
            bit 7, b
            jr z, .v
            xor a
            sub c
            ld c, a
            ld a, 0
            sbc a, b
            ld b, a
.v:         bit 7, d
            jr z, .r
            xor a
            sub e
            ld e, a
            ld a, 0
            sbc a, d
            ld d, a
.r:         ld a, b                         ; |v| = 256: P = |r| << 8
            and a
            jr z, .m
            ld h, e
            ld c, d
            ld l, 0
            jr .s
.m:         ld a, c                         ; P = |v| x lo(r) + |v| x hi(r) << 8 (X:H:L)
            ld [pj_t], a
            call s2m8
            ld c, 0
            ld a, d
            and a
            jr z, .s
            ld b, a
            ld a, [pj_t]
            ld e, a
.a:         ld a, h
            add a, e
            ld h, a
            jr nc, .a1
            inc c
.a1:        dec b
            jr nz, .a
.s:         ld a, [pj_sg]                   ; >= 0: P >> 8; < 0: -((P + 255) >> 8)
            bit 7, a
            jr nz, .n
            ld l, h
            ld h, c
            ret
.n:         ld a, l
            and a
            ld l, h
            ld h, c
            jr z, .ng
            inc hl
.ng:        xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
            ret

; HL x 50 (16 bits)
s2m50:        add hl, hl
            ld d, h
            ld e, l                         ; x 2
            add hl, hl
            add hl, hl
            add hl, hl                      ; x 16
            push hl
            add hl, hl                      ; x 32
            pop bc
            add hl, bc
            add hl, de
            ld a, [pj_dd]
            ld c, a
            ld a, [pj_dd + 1]
            ld b, a
            ret

; HL (signed) / BC (> 0) -> HL, toward 0 (DIVS)
s2sd:       bit 7, h
            jr z, s2ud
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
            call s2ud
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
            ret

; HL / BC (unsigned, BC > 0) -> HL, rounded down: the quotient below 256 (H < BC), else 255 (the projection
; and the turns: off the screen there; the turns' quotients stay below 231)
s2ud:       ld a, b
            and a
            jr nz, .w
            ld a, h
            cp c
            jr nc, .cl
            sla l
            rla
            jr c, .s0
            cp c
            jr c, .n0
.s0:        sub c
            inc l
.n0:
            sla l
            rla
            jr c, .s1
            cp c
            jr c, .n1
.s1:        sub c
            inc l
.n1:
            sla l
            rla
            jr c, .s2
            cp c
            jr c, .n2
.s2:        sub c
            inc l
.n2:
            sla l
            rla
            jr c, .s3
            cp c
            jr c, .n3
.s3:        sub c
            inc l
.n3:
            sla l
            rla
            jr c, .s4
            cp c
            jr c, .n4
.s4:        sub c
            inc l
.n4:
            sla l
            rla
            jr c, .s5
            cp c
            jr c, .n5
.s5:        sub c
            inc l
.n5:
            sla l
            rla
            jr c, .s6
            cp c
            jr c, .n6
.s6:        sub c
            inc l
.n6:
            sla l
            rla
            jr c, .s7
            cp c
            jr c, .n7
.s7:        sub c
            inc l
.n7:
            ld h, 0
            ret
.cl:        ld hl, 255
            ret
.w:         ld d, 0                         ; (BC >= 256: the rest 16 bits)
            ld e, h
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m0
            ld d, a
            ld e, h
            inc l
.m0:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m1
            ld d, a
            ld e, h
            inc l
.m1:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m2
            ld d, a
            ld e, h
            inc l
.m2:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m3
            ld d, a
            ld e, h
            inc l
.m3:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m4
            ld d, a
            ld e, h
            inc l
.m4:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m5
            ld d, a
            ld e, h
            inc l
.m5:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m6
            ld d, a
            ld e, h
            inc l
.m6:
            sla l
            rl e
            rl d
            ld a, e
            sub c
            ld h, a
            ld a, d
            sbc a, b
            jr c, .m7
            ld d, a
            ld e, h
            inc l
.m7:
            ld h, 0
            ret

; the sine table's entries for angle A -> pj_s (sin), pj_c (cos)
ss_sc:      ld l, a
            ld h, 0
            add hl, hl
            ld a, h
            add a, high(ss_sine)
            ld h, a
            ld a, [hl+]
            ld [pj_s], a
            ld a, [hl-]
            ld [pj_s + 1], a
            ld a, l
            add a, $80
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl+]
            ld [pj_c], a
            ld a, [hl]
            ld [pj_c + 1], a
            ret

; ---- arithmetic
; HL x DE (signed) -> mq (32 bits), HL = its bits 8-23 (MULS, then LD A, W / LD W, QA)
s2mul:       ld b, h
            ld c, l
            push de
            ld hl, 0
            ld a, 16
.l:         add hl, hl
            rl e
            rl d
            jr nc, .n
            add hl, bc
            jr nc, .n
            inc de
.n:         dec a
            jr nz, .l
            ld a, l
            ld [mq], a
            ld a, h
            ld [mq + 1], a
            pop hl
            bit 7, b
            jr z, .a
            ld a, e
            sub l
            ld e, a
            ld a, d
            sbc a, h
            ld d, a
.a:         bit 7, h
            jr z, .b
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc a, b
            ld d, a
.b:         ld a, e
            ld [mq + 2], a
            ld a, d
            ld [mq + 3], a
            ld a, [mq + 1]
            ld l, a
            ld h, e
            ret
; mq (signed, |mq| < 2^24) / BC (1-$7FFF) -> HL (DIVS: toward 0)
s2div:       ld a, [mq + 3]
            push af
            bit 7, a
            jr z, .p
            ld hl, mq
            xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc a, [hl]
            ld [hl+], a
            ld a, 0
            sbc a, [hl]
            ld [hl], a
.p:         call s2udv
            ld a, [mq]
            ld l, a
            ld a, [mq + 1]
            ld h, a
            pop af
            bit 7, a
            ret z
            xor a
            sub l
            ld l, a
            ld a, 0
            sbc a, h
            ld h, a
            ret
; mq (24 bits) / BC (1-$7FFF) -> mq (24 bits); HL the rest
s2udv:       ld hl, 0
            ld a, [mq + 2]
            call .b
            ld [mq + 2], a
            ld a, [mq + 1]
            call .b
            ld [mq + 1], a
            ld a, [mq]
            call .b
            ld [mq], a
            ret
.b:         ld e, a
            ld d, 8
.l:         sla e
            rl l
            rl h
            ld a, l
            sub c
            ld a, h
            sbc a, b
            jr c, .n
            ld h, a
            ld a, l
            sub c
            ld l, a
            inc e
.n:         dec d
            jr nz, .l
            ld a, e
            ret

; ---- the messages (special_stage_messages.c): the letters of SSMsg_AddLtrs' tables (SSLtr_*), the checkpoint
; sign (DoSSCheckpoint, SSChkpt_*), the clear signs (SSClrMsg1_*, SSClrMsg2_*). The letters live in SSLT (the
; level's collision cache, free here): 9 bytes each: +0 the state (bits 0-1: 1 sliding in, 2 waiting, 3 flying off;
; bit 5 kind A (in place at once, key $9C4, radius $800), bits 6-7 the flips), +1 the wait, +2 X (16.8: fraction,
; low, high), +5 Y (8.8: fraction, the line, signed), +7 its table entry (kind, angle, Y, X (2), sprite (2)).
; Drawn in palette slot 5 ($7D: build.py), maker SSM_MK (no fallback frame: ssq_fb). The stage's part (ss.s ss_spc)
; adds them; ssm_cnt counts this step's sprites before the stage's objects are pruned, ssm_run moves and draws.
ssm_o      = ss_msg + SS_MSGO                ; (the clear signs' and the checkpoint sign's sprites)

; the letters of table A (0 Start, 1 Goal3, 2 Goal2, 3-12 Tens0-9, 13-14 Hundred1-2) added (SSMsg_AddLtrs; SSLtr_InitA:
; in place, 30 steps; SSLtr_InitB: from line 0, 45 steps)
ssm_add:    add a, a
            ld l, a
            ld h, 0
            ld de, ss_msg
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, de
.l:         ld a, [hl]
            inc a
            ret z
            ld de, SSLT                     ; (a free place; none: the letter not added)
            ld b, SSLN
.f:         ld a, [de]
            and a
            jr z, .g
            ld a, e
            add a, 9
            ld e, a
            dec b
            jr nz, .f
            jr .nx
.g:         push hl
            ld a, [hl+]                     ; the kind: the flips (bits 0-1 -> 6-7), A or B
            ld c, a
            and 3
            rrca
            rrca
            ld b, a
            inc hl                          ; (the angle)
            ld a, [hl+]
            ld [ssm_y], a
            bit 7, c
            ld a, b
            ld c, 45
            jr z, .b
            or $22
            ld c, 31
            jr .k
.b:         or 1
            push af
            xor a
            ld [ssm_y], a
            pop af
.k:         ld [de], a
            inc e
            ld a, c
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            ld a, [hl+]
            ld [de], a
            inc e
            xor a
            ld [de], a
            inc e
            ld a, [ssm_y]
            ld [de], a
            inc e
            pop hl
            ld a, l
            ld [de], a
            inc e
            ld a, h
            ld [de], a
.nx:        ld bc, 7
            add hl, bc
            jr .l

; (from ss.s by far_call: the argument in B)
ssm_addb:   ld a, b
            jp ssm_add
ssm_goalb:  ld a, b
            jp ssm_goal
ssm_signb:  ld a, b
            jp ssm_sign

; the goal message for A rings (SSMsg_GoalInit: Goal2, or Goal3 and Hundred1 / 2 from 100; the tens' digit)
ssm_goal:   ld c, 0
            ld b, a
            cp 100
            jr c, .t
            inc c
            sub 100
            ld b, a
            cp 100
            jr c, .h
            inc c
            sub 100
            ld b, a
.h:         push bc
            ld a, 1
            call ssm_add
            pop bc
            jr .d
.t:         push bc
            ld a, 2
            call ssm_add
            pop bc
.d:         ld a, b                         ; (the tens: B / 10)
            ld e, 0
.q:         sub 10
            jr c, .qd
            inc e
            jr .q
.qd:        push bc
            ld a, e
            add a, 3
            call ssm_add
            pop bc
            ld a, c
            and a
            ret z
            add a, 12
            jp ssm_add

; the checkpoint sign: A 1 passed, 0 failed (DoSSCheckpoint: its sound; X $50, Y $30, speed Y -$FF, 32 steps)
ssm_sign:   ld [sg_ps], a
            ld hl, $00C4
            and a
            jr z, .s
            ld l, $84
.s:         call snd_play
            ld a, 1
            ld [sg_st], a
            ld a, 32
            ld [sg_t], a
            xor a
            ld [sg_yf], a
            ld a, $30
            ld [sg_y], a
            ld a, low(-$FF)
            ld [sg_vy], a
            ld a, high(-$FF)
            ld [sg_vy + 1], a
            ret

; the first clear sign (SSClrMsg1_Init: X $D0, Y $40, speed X -8), the second (SSClrMsg2_Show: X $50, Y $38, 60 steps)
ssm_clr1:   ld a, 1
            ld [cl_st], a
            xor a
            ld [cl_xf], a
            ld [cl_x + 1], a
            ld a, $D0
            ld [cl_x], a
            ret
ssm_clr2:   ld a, 4
            ld [cl_st], a
            ld a, 60
            ld [cl_t], a
            ld a, $50
            ld [cl_x], a
            xor a
            ld [cl_x + 1], a
            ret

; the letters alive -> ssm_n (the stage's part: ChkNextIsChild), and this step's message sprites -> ssm_c
ssm_cnt:    ld hl, SSLT
            ld bc, SSLN << 8
.l:         ld a, [hl]
            and 3
            jr z, .n
            inc c
.n:         ld a, l
            add a, 9
            ld l, a
            dec b
            jr nz, .l
            ld a, c
            ld [ssm_n], a
            ld a, [sg_st]                   ; (the sign: its flag and its line while shaking and shown)
            dec a
            cp 2
            jr nc, .c
            inc c
            inc c
.c:         ld a, [cl_st]
            and a
            jr z, .d
            inc c
.d:         ld a, c
            ld [ssm_c], a
            ret

; each step (after the stage's objects were pruned): the letters, the checkpoint sign, the clear signs
ssm_run:    ld a, [ssm_n]                   ; (the letters, the signs: the sign's last state draws nothing)
            ld hl, sg_st
            or [hl]
            ld hl, cl_st
            or [hl]
            ret z
            ld hl, SSLT
            ld b, SSLN
.l:         ld a, [hl]
            and 3
            jr z, .n
            push bc
            push hl
            call ssm_lt
            pop hl
            pop bc
.n:         ld a, l
            add a, 9
            ld l, a
            dec b
            jr nz, .l
            ld a, [sg_st]
            and a
            call nz, ssm_sg
            ld a, [cl_st]
            and a
            ret z
            jp ssm_cl

; letter HL (A: its state)
ssm_lt:     dec a
            jr nz, .w
            ld a, l                         ; SSLtr_SlideIn: 3 lines down, drawn; at its line: waiting
            add a, 6
            ld e, a
            ld d, h
            ld a, [de]
            add a, 3
            ld [de], a
            push hl
            call ssm_ld
            pop hl
            ld a, l
            add a, 7
            ld e, a
            ld d, h
            ld a, [de]
            ld c, a
            inc e
            ld a, [de]
            ld b, a
            inc bc
            inc bc
            ld a, [bc]                      ; (its line)
            ld c, a
            ld a, l
            add a, 6
            ld e, a
            ld a, [de]
            cp c
            ret c
            ld a, c
            ld [de], a
            ld a, [hl]
            xor 3
            ld [hl], a
            ret
.w:         dec a
            jr nz, .fly
            inc l                           ; (SSLtr_InitA: its first step, the one it is added in, neither drawn
            ld a, [hl-]                     ;   nor counted: the wait 31 for its 30)
            cp 31
            jr z, .wt
            push hl                         ; SSLtr_Wait: drawn; its wait over: flying off
            call ssm_ld
            pop hl
.wt:        inc l
            dec [hl]
            ld a, [hl-]
            and a
            ret nz
            set 0, [hl]
            ret
.fly:       push hl                         ; SSLtr_FlyOff: its angle and radius (DoSineLookup): X += cos x r >> 8,
            ld a, l                         ;   Y -= sin x r >> 8; drawn; gone off the screen (X < 0, > $A0, Y < 0)
            add a, 7
            ld l, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            inc hl
            ld a, [hl]
            call ss_sc
            pop hl
            push hl
            ld de, $600
            bit 5, [hl]
            jr z, .r
            ld d, $08
.r:         push de
            ld a, [pj_c]
            ld c, a
            ld a, [pj_c + 1]
            ld b, a
            call s2mvr
            ld b, h
            ld c, l
            pop de
            pop hl
            push hl
            push de
            inc l
            inc l
            ld a, [hl]                      ; X (16.8) += BC (8.8)
            add a, c
            ld [hl+], a
            ld a, b
            rla
            sbc a, a
            ld d, a
            ld a, [hl]
            adc a, b
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            pop de
            ld a, [pj_s]
            ld c, a
            ld a, [pj_s + 1]
            ld b, a
            call s2mvr
            ld d, h
            ld e, l
            pop hl
            push hl
            ld a, l
            add a, 5
            ld l, a
            ld a, [hl]                      ; Y (8.8) -= the product
            sub e
            ld [hl+], a
            ld a, [hl]
            sbc a, d
            ld [hl], a
            pop hl
            push hl
            call ssm_ld
            pop hl
            push hl
            inc l
            inc l
            inc l
            ld a, [hl+]                     ; X (16 bits) in 0 .. $A0
            ld c, a
            ld a, [hl+]
            and a
            jr nz, .gone
            ld a, c
            cp $A1
            jr nc, .gone
            inc l
            bit 7, [hl]
            jr nz, .gone
            pop hl
            ret
.gone:      pop hl
            ld [hl], 0
            ret

; letter HL drawn: its sprite at X, Y, its flips, key $9C4 (kind A) or $7D0
ssm_ld:     ld a, [hl]
            ld c, a
            and $C0
            or $18
            ld [ssm_y], a
            ld de, $9C4
            bit 5, c
            jr nz, .k
            ld de, $7D0
.k:         ld a, e
            ld [ssr_k], a
            ld a, d
            ld [ssr_k + 1], a
            inc l
            inc l
            inc l
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            inc l
            ld a, [hl+]                     ; (Y, signed)
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push de
            ld de, 5
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop hl
            ld a, [ssm_y]
            ; (on)
; a message sprite: sprite DE at X HL, Y BC (the NGPC's screen), flags A, key ssr_k: palette slot 5, maker SSM_MK
ssm_rq:     ld [ssr_f], a
            ld a, e
            ld [ssr_s], a
            ld a, d
            ld [ssr_s + 1], a
            ld a, 5
            ld [ssr_p], a
            ld a, high(OBJS) + SSM_MK / 2
            ldh [oz + 1], a
            xor a
            ldh [oz], a
            ld a, 4
            ldh [rSVBK], a
            jp ss_rq

; the checkpoint sign (SSChkpt_Shake: Y += its speed, the speed turned every 4th step, drawn, 32 steps; _Show: drawn
; 3 steps; _End: 30 steps, then the stage told)
ssm_sg:     dec a
            jr nz, .s2
            ld hl, sg_yf
            ld a, [sg_vy]
            add a, [hl]
            ld [hl+], a
            ld a, [sg_vy + 1]
            adc a, [hl]
            ld [hl], a
            ld a, [sg_t]
            and 3
            jr nz, .d1
            ld hl, sg_vy
            xor a
            sub [hl]
            ld [hl+], a
            ld a, 0
            sbc a, [hl]
            ld [hl], a
.d1:        call .drw
            ld hl, sg_t
            dec [hl]
            ret nz
            ld a, $30
            ld [sg_y], a
            ld [hl], 3
            ld a, 2
            ld [sg_st], a
            ret
.s2:        dec a
            jr nz, .s3
            call .drw
            ld hl, sg_t
            dec [hl]
            ret nz
            ld [hl], 30
            ld a, 3
            ld [sg_st], a
.s3:        ld hl, sg_t
            dec [hl]
            ret nz
            xor a
            ld [sg_st], a
            inc a
            ld [ss_sig], a
            ret
.drw:       ld a, $FF                       ; (the flag by AniScr_3D448E / 3D4496, then the line at X $50, Y $48)
            ld [ssr_k], a
            ld [ssr_k + 1], a
            ld hl, ssm_o + 8 + 5
            ld a, [sg_ps]
            and a
            jr z, .f
            ld l, low(ssm_o + 8)
            ld h, high(ssm_o + 8)
.f:         ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            push af
            ld a, [hl+]                     ; X: $50 + dx
            ld c, a
            rla
            sbc a, a
            ld b, a
            ld a, [hl]
            push bc
            ld c, a                         ; Y: the sign's + dy
            rla
            sbc a, a
            ld b, a
            ld a, [sg_y]
            add a, c
            ld c, a
            ld a, b
            adc a, 0
            ld b, a
            pop hl
            push de
            ld de, $50
            add hl, de
            pop de
            pop af
            call ssm_rq
            ld a, $FF
            ld [ssr_k], a
            ld [ssr_k + 1], a
            ld hl, ssm_o + 6
            ld a, [sg_ps]
            and a
            jr z, .t
            ld hl, ssm_o + 4
.t:         ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld hl, $50
            ld bc, $48
            ld a, $18
            jp ssm_rq

; the clear signs: 1-3 the first (SSClrMsg1_Fly: X -= 8, drawn, at X < $50 there, 30 steps; _Exit: X -= 8, drawn,
; at X <= -$30 the stage told), 4 the second (drawn 60 steps, then the stage told); key 0
ssm_cl:     cp 4
            jr z, .c2
            cp 2
            jr z, .w
            ld hl, cl_x                     ; (fly / exit: the fraction stays)
            ld a, [hl]
            sub 8
            ld [hl+], a
            ld a, [hl]
            sbc a, 0
            ld [hl], a
            call .d1
            ld a, [cl_st]
            cp 3
            jr z, .ex
            ld a, [cl_x + 1]
            and a
            ret nz
            ld a, [cl_x]
            cp $50
            ret nc
            ld a, $50
            ld [cl_x], a
            ld a, 30
            ld [cl_t], a
            ld a, 2
            ld [cl_st], a
            ret
.ex:        ld a, [cl_x]                    ; (X > -$30: on)
            sub low(-$30) + 1
            ld a, [cl_x + 1]
            sbc a, high(-$30)
            jr z, .x0
            rla
            ret nc
            jr .tell
.x0:        ret
.w:         call .d1
            ld hl, cl_t
            dec [hl]
            ret nz
            ld a, 3
            ld [cl_st], a
            ret
.c2:        ld hl, ssm_o + 2
            ld bc, $38
            call .dr
            ld hl, cl_t
            dec [hl]
            ret nz
.tell:      xor a
            ld [cl_st], a
            inc a
            ld [ss_sig], a
            ret
.d1:        ld hl, ssm_o
            ld bc, $40
.dr:        xor a
            ld [ssr_k], a
            ld [ssr_k + 1], a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, [cl_x]
            ld l, a
            ld a, [cl_x + 1]
            ld h, a
            ld a, $18
            jp ssm_rq

section wram, ssv_end                ; (after ss.s's variables)
ssp_fe:     ds SPRQ_MAX                     ; the requests' frames (the pre-pass's fc_get: the entry, $FF)
ssq_i:      ds 1
ssp_r:      ds 1                            ; (ssp_oam: the last request placed by its key)
ssp_dgk:    ds 2                            ; the count ssp_dg's digits are of (ssp_init: 0, as the digits)
ssp_fend:
section wram, $CF00                 ; (in MAPT, as ss.s's: the special stage's own)
SSPV:
ssp_key:    ds 60                           ; the requests' keys (page-aligned), their order
ssp_ord:    ds 32
ssp_q0:     ds 1
ssp_f10:    ds 1                            ; byte_6910, byte_6911
ssp_f11:    ds 1
ssp_p7:     ds 1                            ; word_6906 + 1 (bit 0: every other step)
ssp_c3:     ds 1                            ; SpcStg +46, byte_6908
ssp_68:     ds 1
ssp_rng:    ds 2                            ; CurSSRings
ssp_t:      ds 1
ssp_sq:     ds 4
mq:         ds 4
pj_s:       ds 2
pj_c:       ds 2
pj_x:       ds 2
pj_y:       ds 2
pj_d:       ds 2
pj_r1:      ds 2
pj_r2:      ds 2
pj_r:       ds 1
pj_sg:      ds 1
pj_t:       ds 1
pj_dd:      ds 2
ssl_a:      ds 28                           ; the run lists: the stage's (before the tube), Sonic's (after him)
ssl_b:      ds 28
ssl_p:      ds 2
ssl_i:      ds 1
ssl_w:      ds 2
ssr_s:      ds 2                            ; ss_rq's sprite, flags, palette, key; the count's X, digits
ssr_f:      ds 1
ssr_p:      ds 1
ssr_k:      ds 2
ssr_x:      ds 1
ssp_dg:     ds 5
ssp_p6:     ds 1                            ; word_6906's low byte (the objects' parity)
ssp_flw:    ds 1                            ; SpcStg's Angle: a flower got (a continue)
ssp_on:     ds 1                            ; byte_6909: the ring count shown
ssp_dn:     ds 1
ssm_n:      ds 1                            ; the message letters alive, this step's message sprites (ssm_cnt)
ssm_c:      ds 1
ssm_y:      ds 1
sg_st:      ds 1                            ; the checkpoint sign: its state (1 shaking, 2 shown, 3 waiting), steps,
sg_t:       ds 1                            ;   passed, Y (8.8), its speed
sg_ps:      ds 1
sg_yf:      ds 1
sg_y:       ds 1
sg_vy:      ds 2
cl_st:      ds 1                            ; the clear signs: the state (1-3 the first, 4 the second), steps, X (16.8)
cl_t:       ds 1
cl_xf:      ds 1
cl_x:       ds 2
ssp_f4:     ds 1                            ; palette slot 4 now: 0 $9E, 1 $EF (the flower's blink)
ss_o2:      ds 1                            ; OAMMID: the OAM with the messages' cells reversed (ssp_oam)
sspv_end:
