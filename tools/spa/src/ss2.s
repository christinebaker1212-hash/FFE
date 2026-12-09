section bank SS2B, $4000
; ---- the special stage's objects (SpcStgSonic, SpcStgPlrShadow; special_stage_objects.c), their sprites,
; the tube's projection (SSGetScrPos: DoSineLookup, SSTubeBend, SSProjectPos). Run from ss.s through far_call
; (bank SS2B): ssp_init at SpcStg_Spawn, ssp_step each step after.
; Objects in WRAM 4's slots (OBJS, 128 bytes, the original's offsets; +00 our routine; +50-+79 do_anim's
; table, never used here). Their positions (+12, +16) are the NGPC's screen's; the sprites 4 lines up (the
; tube's pictures start at its line 4).
ss_sine:    incbin_bytes SS_SINE            ; ($4000: SineVals, 320 words, the cosine from +$80)
ss_acos:    incbin_bytes SS_ACOS            ; (SqrVals: 257 bytes)
ss_pals:    incbin_bytes SS_PALS            ; (the OBJ palettes' colours: ss.s ss_opb; then palette 7, Sonic's last)

SON        = OBJS                   ; Sonic
SHD        = OBJS + $80             ; his shadow

; ---- begun (SpcStg_Spawn: CurSSRings 0, Sonic added)
ssp_init:   ld a, 4
            ldh [rSVBK], a
            ld hl, OBJS
            ld bc, NOBJ * $80
            call memclr
            ld hl, SSPV
            ld bc, sspv_end - SSPV
            call memclr
            xor a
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

; ---- each step: the stage's own (SpcStg_EachFrm, before the others), the objects, their sprites
ssp_step:   ldh a, [fc_tick]
            inc a
            ldh [fc_tick], a
            call read_pad
            ld hl, pad_ngp
            ld a, 1
            call far_call
            ld hl, ssp_p7                   ; CHG 0, (word_6906 + 1)
            inc [hl]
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
            ld hl, OBJS
.o:         ld a, [hl+]
            ld e, a
            ld a, [hl-]
            ld d, a
            or e
            jr z, .n
            ld a, l
            ldh [oz], a
            ld a, h
            ldh [oz + 1], a
            push hl
            ld hl, .r
            push hl
            push de
            ret                             ; (to the object's routine)
.r:         ld a, 4
            ldh [rSVBK], a
            pop hl
.n:         ld de, $80
            add hl, de
            ld a, h
            cp high(OBJS + NOBJ * $80)
            jr c, .o
            ld a, [sprq_n]                  ; the requests' frames asked for now (fc_get: uploaded in the next
            and a                           ;   V-Blank; the OAM made after it, ssp_oam)
            ret z
            ld b, a
            ld hl, SPRQ
.f:         push bc
            push hl
            ld a, 4
            ldh [rSVBK], a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            call fc_get_r
            pop hl
            pop bc
            ld a, l
            add a, 8
            ld l, a
            dec b
            jr nz, .f
            ld a, 4
            ldh [rSVBK], a
            ret

; the requests into the OAM, the nearer first (the key +0E: larger in front); the OAM shadow up in the next
; V-Blank (ss.s: after the V-Blank between two steps, their frames up)
ssp_oam:    xor a
            ld [ss_oam], a
            ld a, [sprq_n]
            and a
            jr z, .sd
            ld b, a                         ; insertion sort of the request numbers by key, larger first
            ld c, 1                         ;   (equal ones in their order)
            xor a
            ld [ssp_ord], a
            ld h, high(ssp_key)
.i:         ld a, c
            cp b
            jr nc, .sd
            add a, a
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]                      ; DE = the key of request C
            ld a, c
            add a, low(ssp_ord)
            ld l, a
.j:         ld a, l
            cp low(ssp_ord)
            jr z, .put
            dec a
            ld l, a
            ld a, [hl]
            push hl
            add a, a
            ld l, a
            ld a, [hl+]
            sub e
            ld a, [hl]
            sbc a, d
            pop hl
            jr nc, .pt1
            ld a, [hl+]
            ld [hl-], a
            jr .j
.pt1:       inc l
.put:       ld [hl], c
            inc c
            jr .i
.sd:        ld de, OAMBUF
            ld a, [sprq_n]
            and a
            jr z, .h
            ld b, a
            ld c, 0
.q:         push bc
            ld a, c
            add a, low(ssp_ord)
            ld l, a
            ld h, high(ssp_ord)
            ld a, [hl]
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld a, 1
            call spr_q_r
            pop bc
            inc c
            dec b
            jr nz, .q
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
            ld [ss_oam], a
            ret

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
.d:         ld hl, do_anim
            call b0_call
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

; the rings he drops (SSSonic_DropRng: the lost rings, with the rings' objects)
son_drop:   ret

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
ss_proj:    push hl
            push de
            call ss_sc
            pop de
            ld a, e
            ld [pj_d], a
            ld a, d
            ld [pj_d + 1], a
            pop de                          ; DoSineLookup: x = cos x r >> 8, y = sin x r >> 8
            push de
            ld a, [pj_c]
            ld l, a
            ld a, [pj_c + 1]
            ld h, a
            call s2mul
            ld a, l
            ld [pj_x], a
            ld a, h
            ld [pj_x + 1], a
            pop de
            ld a, [pj_s]
            ld l, a
            ld a, [pj_s + 1]
            ld h, a
            call s2mul
            ld a, l
            ld [pj_y], a
            ld a, h
            ld [pj_y + 1], a
            ld a, [ss_cdir]                 ; SSTubeBend
            and $F0
            cp $10
            call z, bend1
            cp $20
            call z, bend2
            cp $30
            call z, bend3
            cp $40
            call z, bend4
            ; SSProjectPos: x x 50 / (300 - depth) + 80; 64 - (y + 20) x 50 / (300 - depth)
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
            push bc
            ld a, [pj_x]
            ld l, a
            ld a, [pj_x + 1]
            ld h, a
            ld de, 50
            call s2mul
            pop bc
            push bc
            call s2div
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
            ld de, 50
            call s2mul
            pop bc
            call s2div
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
            ld bc, 284
            ld de, 170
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
            ld bc, 284
            ld de, 170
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
            ld bc, 304
            ld de, 200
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
            ld bc, 304
            ld de, 190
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
            cpl
            inc a
            ld l, a
            ld h, 0
            ld de, $4A
            call s2mul
            ld a, [mq + 1]
            sub 10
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
            ld l, a
            ld a, [pj_c + 1]
            ld h, a
            call s2mul
            ld a, l
            ld [pj_r1], a
            ld a, h
            ld [pj_r1 + 1], a
            ld a, [pj_r2]
            ld e, a
            ld a, [pj_r2 + 1]
            ld d, a
            ld a, [pj_s]
            ld l, a
            ld a, [pj_s + 1]
            ld h, a
            call s2mul
            ld a, l
            ld [pj_r2], a
            ld a, h
            ld [pj_r2 + 1], a
            ret
; the depth: HL - pj_r2 x DE / BC
bd_dep:     push hl
            push bc
            ld a, [pj_r2]
            ld l, a
            ld a, [pj_r2 + 1]
            ld h, a
            call s2mul
            pop bc
            call s2div
            ld d, h
            ld e, l
            pop hl
            ld a, l
            sub e
            ld [pj_d], a
            ld a, h
            sbc a, d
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

section wram, $CF00                 ; (in MAPT, as ss.s's: the special stage's own)
SSPV:
ssp_key:    ds 60                           ; the requests' keys (page-aligned), their order
ssp_ord:    ds 30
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
sspv_end:
