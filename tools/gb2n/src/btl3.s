; FF2 native engine: battle, fight and magic (bank BTL3_BANK). Our own code, written from what FF2's
; routines do (everything8215/ff2): 0C/AF85 fight action, 0C/AFBD fight effect, 0C/B125 weapon
; specials (drain HP, drain MP, ripper, heal), 0C/B351 status from a weapon, 0C/BC2C check for hit,
; 0C/BC88 damage. The attacker's record is p_9F, the target's p_A1 (FF2's $9F / $A1).

section bank BTL3_BANK, $4000
; ---- 0C/AF85: fight
b3_fight:   xor a
            ld [z_9C], a
            ld [z_9C + 1], a
            ld [z_9A], a
            ld [z_24], a
            ld a, $80
            ld [z_9A + 1], a
            GET p_A1, 8
            and $C0
            call z, b3_feff
            ld a, [z_9A]
            ld [z_AE], a
            ld a, [z_9A + 1]
            ld [z_AE + 1], a
            ld b, a
            ld a, [z_9A]
            or b
            jr nz, .h
            ld a, [z_28]
            and $BF
            ld [z_28], a
.h:         ld a, [z_9C]
            ld [z_E4], a
            ld a, [z_24]
            and a
            ret z
            ld a, $0D                       ; Critical hit!!
            jp b3_queue

; ---- 0C/AFBD: the fight's effect
b3_feff:    GET p_9F, $18                   ; attempts: hit multiplier + haste/slow - 20, min 1
            ld c, a
            GET p_9F, 7
            add a, c
            ld c, a
            ld a, 0
            adc a, 0
            ld b, a
            ld a, c
            sub $14
            ld c, a
            ld a, b
            sbc a, 0
            jr nc, .a
            ld c, 1
.a:         ld a, c
            ld [z_46], a
            GET p_9F, $19                   ; hit %, halved when blind
            ld c, a
            GET p_9F, 8
            and 2
            ld a, c
            jr z, .b
            srl a
.b:         ld [z_44], a
            call b3_hits
            ld a, [z_48]
            ld [z_52], a
            GET p_A1, 0                     ; the target's evasion: multiplier, % (blind: halved)
            ld [z_46], a
            GET p_A1, 1
            ld c, a
            GET p_A1, 8
            and 2
            ld a, c
            jr z, .e
            srl a
.e:         ld [z_44], a
            call b3_hits
            ld a, [z_48]                    ; hits = hits - evaded, min 0
            ld c, a
            ld a, [z_52]
            sub c
            jr nc, .m
            xor a
.m:         ld [z_9C], a
            xor a
            ld [z_9C + 1], a
            ld a, [z_9C]
            and a
            jr nz, .hit
            ld [z_9A], a
            ld [z_9A + 1], a
            ret
.hit:       ld a, [z_28]
            or $40
            ld [z_28], a
            GET p_9F, $12                   ; every attempt lands: a member hitting a member, a
            and a                           ;   monster hitting a monster, or the target asleep /
            jr z, .ma                       ;   paralyzed
            GET p_9F, $2B
            bit 7, a
            jr z, .all
            jr .sl
.ma:        GET p_9F, $2B
            bit 7, a
            jr nz, .all
.sl:        GET p_A1, 9
            and $48
            jr z, .pw
.all:       GET p_9F, $18
            ld [z_9C], a
            xor a
            ld [z_9C + 1], a
.pw:        GET p_9F, $1A                   ; attack, + 20 against its type or weakness
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            GET p_9F, $1C
            ld c, a
            GET p_A1, $15
            and c
            jr nz, .p20
            GET p_9F, $1B
            ld c, a
            GET p_A1, $16
            and c
            jr z, .df
.p20:       ld a, [z_44]
            add a, $14
            ld [z_44], a
            ld a, [z_44 + 1]
            adc a, 0
            ld [z_44 + 1], a
.df:        GET p_A1, 2                     ; defence
            ld [z_46], a
            xor a
            ld [z_46 + 1], a
            ld a, [z_9C]
            ld [z_48], a
            call b3_damage
            ld a, [z_4A + 1]
            bit 7, a
            jr z, .pos
            xor a
            ld [z_4A], a
            ld [z_4A + 1], a
.pos:       ld a, [z_4A]
            ld [z_9A], a
            ld e, a
            ld a, [z_4A + 1]
            ld [z_9A + 1], a
            ld d, a
            GET p_A1, $0A                   ; HP - damage
            sub e
            ld [hl+], a
            ld c, a
            ld a, [hl]
            sbc a, d
            ld [hl], a
            jr c, .dead
            or c
            jr nz, .sp
.dead:      AT p_A1, $0A
            xor a
            ld [hl+], a
            ld [hl], a
            call b3_deadmsg
            GET p_A1, 8
            PUT p_A1, $2C
            or $80
            PUT p_A1, 8
            ld a, [z_28]
            or $20
            ld [z_28], a
.sp:        GET p_9F, $1D                   ; the weapon's special effect
            and a
            ret z
            ld [z_60], a
            bit 0, a
            jp nz, b3_st1
            bit 1, a
            jp nz, b3_st2
            srl a                           ; bits 2-5: drain HP, drain MP, ripper, heal
            srl a
            ld c, 0
.f:         srl a
            jr c, .j
            inc c
            ld b, a
            ld a, c
            cp 4
            ret z
            ld a, b
            jr .f
.j:         ld a, c
            and a
            jp z, b3_dhp
            dec a
            jp z, b3_dmp
            dec a
            jp z, b3_rip
            jp b3_heal

; ---- 0C/BC2C: z_46 attempts at z_44 % -> z_48 hits (none for a toad or mini attacker; FF2 looks
; at the attacker even for the target's evasion)
b3_hits:    xor a
            ld [z_48], a
            ld [z_48 + 1], a
            GET p_9F, 8
            and $20
            ret nz
            inc hl
            ld a, [hl]
            and $20
            ret nz
            ld a, [z_46]
            ld c, a
.l:         push bc
            ld b, 0
            ld a, $64
            call brnd
            ld hl, z_44
            cp [hl]
            jr nc, .n
            ld hl, z_48
            inc [hl]
.n:         pop bc
            dec c
            jr nz, .l
            ret

; ---- 0C/BC88: damage: attack z_44, defence z_46, z_48 hits -> z_4A (per hit: attack + 0..attack
; - defence, min 0; 5%: a critical, + attack). Cursed attacker: attack halved; cursed target:
; defence halved
b3_damage:  xor a
            ld [z_48 + 1], a
            ld [z_4A], a
            ld [z_4A + 1], a
            GET p_9F, 8
            and 8
            jr z, .a
            ld hl, z_44 + 1
            srl [hl]
            dec hl
            rr [hl]
.a:         GET p_A1, 8
            and 8
            jr z, .d
            ld hl, z_46 + 1
            srl [hl]
            dec hl
            rr [hl]
.d:         ld a, [z_48]
            ld c, a
.l:         push bc
            ld b, 0
            ld a, [z_44]
            call brnd
            ld hl, z_44
            add a, [hl]
            ld e, a
            inc hl
            ld a, 0
            adc a, [hl]
            ld d, a
            ld hl, z_46
            ld a, e
            sub [hl]
            ld e, a
            inc hl
            ld a, d
            sbc a, [hl]
            ld d, a
            jr nc, .p
            ld de, 0
.p:         ld hl, z_4A
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl], a
            ld b, 0
            ld a, $64
            call brnd
            cp 5
            jr nc, .nc
            ld a, 1
            ld [z_24], a
            ld hl, z_4A
            ld a, [z_44]
            add a, [hl]
            ld [hl+], a
            ld a, [z_44 + 1]
            adc a, [hl]
            ld [hl], a
.nc:        pop bc
            dec c
            jr nz, .l
            ret

; ---- weapon specials (0C/B161 ...)
; drain HP (0C/B161): max HP / 16 (min 1) x hits taken from the target (shown with the damage) and
; given to the attacker (capped); an undead target: from the attacker's max HP, the other way round
; (not shown); a record left at 0 HP: status 1 = dead
b3_dhp:     GET p_A1, $15
            bit 7, a
            jr nz, .u
            GET p_A1, $0E
            call b3_drain
            ld hl, z_9A
            ld a, [z_00 + 4]
            add a, [hl]
            ld [hl+], a
            ld a, [z_00 + 5]
            adc a, [hl]
            ld [hl], a
            call b3_att
            ld bc, $0A0E
            call b3_addc
            call b3_tgt
            ld b, $0A
            call b3_subz
            jp b3_zchk
.u:         GET p_9F, $0E
            call b3_drain
            call b3_tgt
            ld bc, $0A0E
            call b3_addc
            call b3_att
            ld b, $0A
            call b3_subz
            jp b3_zchka
; drain MP (0C/B1CC): max MP / 16 x hits, the same way (never shown)
b3_dmp:     GET p_A1, $15
            bit 7, a
            jr nz, .u
            GET p_A1, $10
            call b3_drain
            call b3_tgt
            ld b, $0C
            call b3_subz
            call b3_att
            ld bc, $0C10
            jp b3_addc
.u:         GET p_9F, $10
            call b3_drain
            call b3_tgt
            ld bc, $0C10
            call b3_addc
            call b3_att
            ld b, $0C
            jp b3_subz
; ripper (0C/B214): + 20 x hits to the damage shown
b3_rip:     ld a, [z_9C]
            ld e, a
            ld d, 20
            call bmul8
            ld a, [z_9A]
            add a, l
            ld [z_9A], a
            ld a, [z_9A + 1]
            adc a, h
            ld [z_9A + 1], a
            ret
; heal (0C/B22A): per hit 30-60; the target's HP + it (capped), revived, nothing shown; an undead
; target: only the damage shown grows
b3_heal:    GET p_A1, $15
            bit 7, a
            jr nz, .u
            xor a
            ld [z_9A], a
            ld [z_9A + 1], a
            ld a, [z_9C]
            ld c, a
.h:         call b3_hp30
            dec c
            jr nz, .h
            ld a, [z_9A]
            ld [z_00 + 4], a
            ld a, [z_9A + 1]
            ld [z_00 + 5], a
            call b3_tgt
            ld bc, $0A0E
            call b3_addc
            xor a
            ld [z_9A], a
            ld [z_9A + 1], a
            ld a, [z_28]
            and $DF
            ld [z_28], a
            GET p_A1, 8
            and $7F
            PUT p_A1, 8
            PUT p_A1, $2C
            ld a, $FF
            ld [b_msgq], a
            ret
.u:         ld a, [z_9C]
            ld c, a
.uh:        call b3_hp30
            dec c
            jr nz, .uh
            ret
; 30 + 0..30 into z_9A (0C/B2A4)
b3_hp30:    push bc
            ld b, 0
            ld a, $1E
            call brnd
            add a, $1E
            ld hl, z_9A
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            pop bc
            ret
; A (low), [HL + 1] (high) = a value -> z_00 + 4 = value / 16 (min 1) x hits (0C/B279)
b3_drain:   ld e, a
            inc hl
            ld d, [hl]
            ld b, 4
.s:         srl d
            rr e
            dec b
            jr nz, .s
            ld a, e
            or d
            jr nz, .z
            inc e
.z:         ld a, [z_9C]
            ld l, a
            ld h, 0
            call mul16
            ld a, l
            ld [z_00 + 4], a
            ld a, h
            ld [z_00 + 5], a
            ret
; HL = a record: field B + z_00 + 4, then not over field C (0C/B2C8)
b3_addc:    ld a, c
            ld [z_00 + 6], a
            push hl
            ld e, b
            ld d, 0
            add hl, de
            ld a, [z_00 + 4]
            add a, [hl]
            ld [hl+], a
            ld a, [z_00 + 5]
            adc a, [hl]
            ld [hl-], a
            ld d, a
            ld e, [hl]                      ; DE = the value
            ld b, h
            ld c, l                         ; BC = its address
            pop hl
            ld a, [z_00 + 6]
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, e                         ; value >= the maximum: the maximum
            sub [hl]
            inc hl
            ld a, d
            sbc a, [hl]
            ret c
            ld a, [hl-]
            ld d, a
            ld a, [hl]
            ld [bc], a
            inc bc
            ld a, d
            ld [bc], a
            ret
; HL = a record: field B - z_00 + 4, min 0 (0C/B305)
b3_subz:    ld e, b
            ld d, 0
            add hl, de
            ld a, [z_00 + 4]
            ld e, a
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [z_00 + 5]
            ld e, a
            ld a, [hl]
            sbc a, e
            ld [hl], a
            ret nc
            xor a
            ld [hl-], a
            ld [hl], a
            ret
b3_tgt:     ld a, [p_A1]
            ld l, a
            ld a, [p_A1 + 1]
            ld h, a
            ret
b3_att:     ld a, [p_9F]
            ld l, a
            ld a, [p_9F + 1]
            ld h, a
            ret
b3_zchk:    GET p_A1, $0A                   ; HP 0: status 1 = dead
            inc hl
            or [hl]
            ret nz
            ld a, $80
            PUT p_A1, 8
            ret
b3_zchka:   GET p_9F, $0A
            inc hl
            or [hl]
            ret nz
            ld a, $80
            PUT p_9F, 8
            ret

; ---- 0C/B351: status from a weapon (status 1: bit 0 / status 2: bit 1 of the special): attempts
; z_9C against the target's magic evasion; the status bits are the special's own (mask $FE / $FD)
b3_st1:     ld a, 8
            ld [z_56], a
            ld a, $2C
            ld [z_5E], a
            ld a, $FE
            jr b3_st
b3_st2:     ld a, 9
            ld [z_56], a
            ld a, $2D
            ld [z_5E], a
            ld a, $FD
b3_st:      ld [z_56 + 1], a
            GET p_A1, 3
            ld [z_46], a
            GET p_A1, 4
            ld c, a
            GET p_A1, 8
            and 2
            ld a, c
            jr z, .b
            srl a
.b:         ld [z_44], a
            call b3_hits
            GET p_9F, $1D
            ld c, a
            ld a, [z_56 + 1]
            and c
            ld [z_52], a
            ld a, [z_48]                    ; more hits than evasions: the status
            ld c, a
            ld a, [z_9C]
            sub c
            ret c
            ret z
            ld a, [z_56]
            ld e, a
            ld d, 0
            ld a, [p_A1]
            ld l, a
            ld a, [p_A1 + 1]
            ld h, a
            push hl
            add hl, de
            ld a, [hl]
            pop hl
            push af
            ld a, [z_5E]
            ld e, a
            push hl
            add hl, de
            pop de
            pop af
            ld [hl], a
            ld hl, z_52
            or [hl]
            ld b, a
            ld a, [z_56]
            add a, e
            ld l, a
            ld a, d
            adc a, 0
            ld h, a
            ld [hl], b
            ld a, [z_56]
            cp 8
            jr nz, .m
            bit 7, b                        ; (killed: HP 0)
            jr z, .m
            AT p_A1, $0A
            xor a
            ld [hl+], a
            ld [hl], a
.m:         ld a, [z_52]
            jp b3_stmsg

; ---- 0C/BF5C: the status messages for the bits in A (field z_56: status 1 / 2): messages $19 +
; 7 (field - 8) + bit order ($33 not shown); none: Had no effect
b3_stmsg:   and a
            jr z, .none
            ld b, a
            ld a, [z_56]
            sub 8
            ld c, a
            add a, a
            add a, a
            add a, a
            sub c                           ; x 7
            add a, $18
            ld c, a
            ld d, 8
.l:         inc c
            sla b
            jr nc, .n
            ld a, c
            cp $33
            jr z, .n
            call b3_queue
.n:         dec d
            jr nz, .l
            ret
.none:      ld a, $14
            ; fall through
; A = a message: added to the queue
b3_queue:   push hl
            push de
            push bc
            ld c, a
            ld a, [z_AD]
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld [hl], c
            inc a
            ld [z_AD], a
            pop bc
            pop de
            pop hl
            ret
; 0C/BF9A: the target at 0 HP:  was defeated! (a monster) /  was slain! (a member), unless Had
; no effect is first
b3_deadmsg: ld a, [b_msgq]
            cp $14
            ret z
            GET p_A1, $0A
            inc hl
            or [hl]
            ret nz
            GET p_A1, $12
            and a
            ld a, $15
            jr z, .m
            inc a
.m:         jp b3_queue

; ---- 0C/B3C6: magic and items (next)
b3_magic:   xor a
            ld [z_AE], a
            ld a, $80
            ld [z_AE + 1], a
            ld a, $13                       ; Did nothing (for now)
            jp b3_queue
