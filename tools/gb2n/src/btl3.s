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

; ---- 0C/B3C6: magic and items. The effect (0C/BE8A's 34 routines) from the spell's properties
; (0C/85D9: effect, %, power, parameters); members' black magic (< $14) adds intellect, white (< $28)
; spirit (0C/B551); on all targets the % is halved and the power quartered for the action
z_6C        = z_00 + 8      ; the spell (id - 1)
z_70        = z_00 + 6      ; the attacker's mod. % / power kept
z_5C        = z_58          ; (current / max HP or MP offsets)
z_5D        = z_58 + 1
b3_magic:   xor a
            ld [z_4A], a
            ld [z_4A + 1], a
            ld [z_AE], a
            ld a, $80
            ld [z_AE + 1], a
            ld a, [z_28]
            or $40
            ld [z_28], a
            GET p_9F, $2A
            ld [z_6C], a
            ld [z_5E], a
            ld a, [z_26]
            cp 4
            jr c, .chr
            sub 4                           ; a monster: its spell (chosen with its effect)
            ld e, a
            ld d, 0
            ld hl, b_mspl
            add hl, de
            ld a, [hl]
            add a, $64
            ld [z_E4], a
            GET p_9F, $23                   ; (0C/B3F8: its palette and animation)
            ld [b_apal], a
            GET p_9F, $24
            ld [b_anim], a
            jr .go
.chr:       ld a, [z_6C]                    ; a member: spell id - 1, its properties
            dec a
            ld [z_6C], a
            add a, $64
            ld [z_E4], a
            ld a, [z_6C]
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            ld h, a
            ld de, BD_MAGIC
            add hl, de
            push hl
            ld de, 5                        ; (0C/B457: bytes 5, 6 the palette and animation)
            add hl, de
            ld a, BD12
            call far_byte
            ld [b_apal], a
            inc hl
            ld a, BD12
            call far_byte
            ld [b_anim], a
            pop hl
            ld de, z_00
            ld bc, 5
            ld a, BD12
            call far_copy
            ld a, [z_00]
            ld [z_5E], a
            ld a, [z_00 + 1]                ; % power p1 p2 -> $46-$49 and the record's +$26-$29
            ld [z_46], a
            PUT p_9F, $26
            ld a, [z_00 + 2]
            ld [z_46 + 1], a
            PUT p_9F, $27
            ld a, [z_00 + 3]
            ld [z_48], a
            PUT p_9F, $28
            ld a, [z_00 + 4]
            ld [z_48 + 1], a
            PUT p_9F, $29
            ld a, [z_6C]
            cp $14
            ld c, $12                       ; (intellect)
            jr c, .mod
            cp $28
            jr nc, .go
            ld c, $13                       ; (spirit)
.mod:       call b3_modsp
.go:        GET p_9F, $25                   ; (the spell's level, for its animation)
            ld [b_alv], a
            GET p_A1, 8                     ; a dead target: only Life ($15) and Esuna ($17)
            and $C0
            jr z, .alive
            ld a, [z_6C]
            cp $15
            jr z, .alive
            cp $17
            jp nz, b3_ineff
.alive:     ld a, [z_A6]                    ; all targets: % / 2, power / 4 (kept, put back after)
            and a
            jr z, .one
            GET p_9F, $26
            ld [z_70], a
            srl a
            ld [hl], a
            GET p_9F, $27
            ld [z_70 + 1], a
            srl a
            srl a
            ld [hl], a
.one:       ld a, [z_6C]                    ; black magic: the target's wall
            cp $14
            jr nc, .nw
            GET p_A1, 6
            ld c, a
            GET p_9F, $25
            ld b, a
            ld a, c
            sub b
            jr c, .wl
            ld a, $3A                       ; "Blocked the magic": nothing more
            call b3_queue
            jr .post
.wl:        xor a
            PUT p_A1, 6
.nw:        GET p_9F, $28                   ; an element it absorbs: HP restored
            ld c, a
            GET p_A1, $17
            and c
            jr z, .eff
            call b3_resthp
            jr .post
.eff:       ld a, [z_5E]                    ; the effect
            cp $22
            jr nc, .post
            add a, a
            ld e, a
            ld d, 0
            ld hl, b3_effects
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            call .jp
.post:      GET p_9F, $0A                   ; the attacker at 0 HP: dead
            inc hl
            or [hl]
            jr nz, .al
            ld a, $80
            PUT p_9F, 8
.al:        ld a, [z_A6]
            and a
            jr z, .np
            ld a, [z_70 + 1]
            PUT p_9F, $27
            ld a, [z_70]
            PUT p_9F, $26
.np:        ld a, [z_4A]                    ; (FF2 caps at 34463: its 99999 check)
            ld l, a
            ld a, [z_4A + 1]
            ld h, a
            ld a, l
            sub $9F
            ld a, h
            sbc a, $86
            jr c, .cap
            ld hl, $869F
.cap:       ld a, l
            ld [z_9A], a
            ld [z_AE], a
            ld a, h
            ld [z_9A + 1], a
            ld [z_AE + 1], a
            GET p_A1, $0A                   ; the target at 0 HP: dead, the message
            inc hl
            or [hl]
            jr nz, .dm
            GET p_A1, 8
            PUT p_A1, $2C
            or $80
            PUT p_A1, 8
.dm:        jp b3_deadmsg
.jp:        jp hl

b3_effects: dw b3_mdmg, b3_mdmg, b3_heal2, b3_stat, b3_stat, b3_slow, b3_haste, b3_fear
            dw b3_esuna, b3_esuna, b3_protect, b3_esuna, b3_esuna, b3_dispel, b3_blink, b3_blink
            dw b3_life, b3_sap, b3_swap, b3_drain2, b3_drain2, b3_berserk, b3_wall, b3_remove
            dw b3_quake, b3_garlic, b3_elixir, b3_elixir, b3_ultima, b3_selfd, b3_ether, b3_intspr
            dw b3_imbibe, b3_bow

; 0C/B551: C = the stat (intellect / spirit): mod. % = (stat - penalty, min 0) + %, mod. power =
; stat / 4 + power
b3_modsp:   AT p_9F, 0
            ld e, c
            ld d, 0
            add hl, de
            ld a, [hl]
            ld [z_48], a
            ld c, a
            GET p_9F, $24
            ld b, a
            ld a, c
            sub b
            jr nc, .p
            xor a
.p:         ld hl, z_46
            add a, [hl]
            PUT p_9F, $26
            ld a, [z_48]
            srl a
            srl a
            ld hl, z_46 + 1
            add a, [hl]
            PUT p_9F, $27
            ret

; --- shared pieces
b3_ineff:   ld a, [z_28]                    ; 0C/BE73 "Had no effect", no damage shown
            and $BF
            ld [z_28], a
            ld a, $14
            call b3_queue
b3_nodmg:   xor a                           ; 0C/BE7E
            ld [z_4A], a
            ld a, $80
            ld [z_4A + 1], a
            ret
; 0C/BDE9: magic hits: spell level attempts at the mod. % (blind: halved) -> z_48
b3_mhit:    GET p_9F, $25
            ld [z_46], a
            GET p_9F, $26
            ld c, a
            GET p_9F, 8
            and 2
            ld a, c
            jr z, .b
            srl a
.b:         ld [z_44], a
            xor a
            ld [z_44 + 1], a
            jp b3_hits
; 0C/BE06: magic evasions: the target's m.evade attempts at its m.evade % (blind: halved) -> z_48
b3_mevade:  GET p_A1, 3
            ld [z_46], a
            GET p_A1, 4
            ld c, a
            GET p_A1, 8
            and 2
            ld a, c
            jr z, .b
            srl a
.b:         ld [z_44], a
            xor a
            ld [z_44 + 1], a
            jp b3_hits
; 0C/BE23: hits (strong element: none; weak: all) -> z_52; evasions (strong: all; weak: none) -> z_54
b3_nhits:   call b3_mhit
            call b3_elem
            jr z, .w
            xor a
            ld [z_48], a
            ld [z_48 + 1], a
.w:         call b3_weak
            jr z, .s
            ld a, [z_46]
            ld [z_48], a
            xor a
            ld [z_48 + 1], a
.s:         ld a, [z_48]
            ld [z_52], a
            ld a, [z_48 + 1]
            ld [z_52 + 1], a
            call b3_mevade
            call b3_elem
            jr z, .w2
            ld a, [z_46]
            ld [z_48], a
            xor a
            ld [z_48 + 1], a
.w2:        call b3_weak
            jr z, .s2
            xor a
            ld [z_48], a
            ld [z_48 + 1], a
.s2:        ld a, [z_48]
            ld [z_54], a
            ld a, [z_48 + 1]
            ld [z_54 + 1], a
            ret
b3_elem:    GET p_9F, $28                   ; NZ: the target resists the spell's element
            ld c, a
            GET p_A1, 5
            and c
            ret
b3_weak:    GET p_9F, $28                   ; NZ: weak to it
            ld c, a
            GET p_A1, $16
            and c
            ret
; 0C/B5D0: z_52 = hits - evasions; C: negative (FF2's borrow), Z: zero
b3_net:     ld a, [z_54]
            ld b, a
            ld a, [z_52]
            sub b
            ld [z_52], a
            ld a, [z_54 + 1]
            ld b, a
            ld a, [z_52 + 1]
            sbc a, b
            ld [z_52 + 1], a
            push af
            ld a, [z_52]
            ld b, a
            ld a, [z_52 + 1]
            or b
            ld b, a
            pop af
            ld a, b
            jr c, .neg
            and a                           ; NC; Z from the value
            ret
.neg:       and a
            scf
            ret
; 0C/BD7B: magic damage: hits (min 0) + spell level attacks of the mod. power, no defence; weak x 2,
; strong / 2
b3_mcalc:   call b3_nhits
            call b3_net
            jr nc, .p
            xor a
            ld [z_52], a
            ld [z_52 + 1], a
.p:         GET p_9F, $25
            ld hl, z_52
            add a, [hl]
            ld [z_48], a
            ld a, [z_52 + 1]
            adc a, 0
            ld [z_48 + 1], a
            GET p_9F, $27
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            ld [z_46], a
            ld [z_46 + 1], a
            call b3_damage
            call b3_weak
            jr z, .s
            ld hl, z_4A
            sla [hl]
            inc hl
            rl [hl]
.s:         call b3_elem
            ret z
            ld hl, z_4A + 1
            srl [hl]
            dec hl
            rr [hl]
            ret
; A = offset (HP $0A / MP $0C): the target's - z_4A, min 0 (0C/B579)
b3_subt:    ld c, a
            AT p_A1, 0
            ld e, c
            ld d, 0
            add hl, de
            ld a, [z_4A]
            ld e, a
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [z_4A + 1]
            ld e, a
            ld a, [hl]
            sbc a, e
            ld [hl], a
            ret nc
            xor a
            ld [hl-], a
            ld [hl], a
            ret
; 0C/BD5A: restored HP / MP: (magic hits + %) attacks of the mod. power, no defence -> z_4A
b3_rcalc:   call b3_mhit
            ld a, [z_46]
            ld hl, z_48
            add a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl], a
            GET p_9F, $27
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            ld [z_46], a
            ld [z_46 + 1], a
            jp b3_damage
; 0C/BD1B: the target's field C (HP / MP) + z_4A, capped at field B (its max)
b3_rest:    AT p_A1, 0
            ld a, [z_4A]
            ld [z_00 + 4], a
            ld a, [z_4A + 1]
            ld [z_00 + 5], a
            ld a, b
            ld b, c
            ld c, a
            jp b3_addc
; 0C/BCFB: restore HP, "HP recovered"
b3_resthp:  call b3_rcalc
            ld a, [z_4A]                    ; (the amount, for its popping number: btl2.s bs_show)
            ld [bs_hv], a
            ld a, [z_4A + 1]
            ld [bs_hv + 1], a
            ld a, 1
            ld [bs_hf], a
            ld bc, $0E0A
            call b3_rest
            ld a, $0B                       ; (0C/BD09: the healing sparkle)
            ld [b_anim], a
            ld a, $5D
            call b3_queue
            ld a, $EA
            call b3_queue
            jp b3_nodmg
; 0C/BDC6: restore MP
b3_restmp:  call b3_rcalc
            ld bc, $100C
            call b3_rest
            ld a, $5E
            call b3_queue
            ld a, $EA
            call b3_queue
            jp b3_nodmg
; --- the effects
b3_mdmg:    call b3_mcalc                   ; $00 / $01 magic damage
            ld a, $0A
            jp b3_subt
b3_heal2:   GET p_A1, $15                   ; $02 healing (undead: damage)
            bit 7, a
            jp z, b3_resthp
            jr b3_mdmg
b3_stat:    ld a, [z_5E]                    ; $03 / $04 status 1 / 2
            cp 4
            ld a, 9
            jr z, .s
            ld a, 8
.s:         ld [z_5E], a
            call b3_infl
            ld a, [z_5E]
            cp 8
            ret nz
            GET p_A1, 8                     ; (killed: HP 0)
            bit 7, a
            ret z
            AT p_A1, $0A
            xor a
            ld [hl+], a
            ld [hl], a
            ret
b3_infl:    call b3_nhits                   ; 0C/B5E2: net hits > 0: + parameter 2's bits
            call b3_net
            jp c, b3_ineff
            jp z, b3_ineff
            ld a, [z_5E]
            ld c, a
            AT p_A1, 0
            ld b, 0
            add hl, bc
            ld a, [hl]                      ; previous -> +$2C / +$2D
            push hl
            ld de, $24
            add hl, de
            ld [hl], a
            pop hl
            push hl
            push af
            GET p_9F, $29
            ld c, a
            pop af
            or c
            pop hl
            ld [hl], a
            ld a, [z_5E]
            ld [z_56], a
            ld a, c
            call b3_stmsg
            jp b3_nodmg
b3_slow:    call b3_nhits                   ; $05 slow: modifier 20 - hits, if lower
            call b3_net
            jr c, .no
            ld a, [z_52]
            ld c, a
            ld a, $14
            sub c
            ld c, a
            ld a, 0
            ld hl, z_52 + 1
            sbc a, [hl]
            ld b, a                         ; BC = 20 - hits
            GET p_A1, 7                     ; current - new: borrow -> ineffective
            sub c
            ld a, 0
            sbc a, b
            jr c, .no
            ld a, c
            PUT p_A1, 7
            ld a, $3D
            call b3_queue
            ld a, $BE
            call b3_queue
            jp b3_nodmg
.no:        call b3_ineff
            jp b3_nodmg
b3_haste:   call b3_mhit                    ; $06 haste: modifier 20 + hits, if higher
            ld a, [z_48]
            ld [z_52], a
            ld a, [z_48 + 1]
            ld [z_52 + 1], a
            bit 7, a
            jr nz, .no
            ld a, [z_52]
            add a, $14
            ld c, a
            ld a, [z_52 + 1]
            adc a, 0
            ld b, a
            GET p_A1, 7                     ; current - new: no borrow -> ineffective
            sub c
            ld a, 0
            sbc a, b
            jr nc, .no
            ld a, c
            PUT p_A1, 7
            ld a, $3D
            call b3_queue
            ld a, $BF
            call b3_queue
            jp b3_nodmg
.no:        call b3_ineff
            jp b3_nodmg
b3_fear:    call b3_nhits                   ; $07 fear: fear + hits x power
            call b3_net
            jp c, b3_ineff
            GET p_9F, $27
            ld e, a
            ld d, 0
            ld a, [z_52]
            ld l, a
            ld a, [z_52 + 1]
            ld h, a
            call mul16
            ld b, l
            GET p_A1, $14
            add a, b
            ld [hl], a                      ; (HL from GET: the field)
            jr nc, .ok
            ld [hl], $FF
            jp b3_ineff
.ok:        ld a, $33
            call b3_queue
            jp b3_nodmg
b3_esuna:   call b3_mhit                    ; $08 / $09 / $0B / $0C
            ld a, [z_5E]
            cp $0A
            jp nc, b3_bar
            push af
            GET p_9F, $28                   ; hits + parameter 1
            ld hl, z_48
            add a, [hl]
            ld [hl], a
            pop af
            cp 8
            jr nz, .bas
            ld a, 8                         ; esuna: status 1 bits 0 .. hits cleared
            ld [z_5E], a
            ld a, $2C
            ld [z_5E + 1], a
            ld a, [z_48]
            ld c, a
            jr .clr
.bas:       ld a, 9                         ; basuna: status 2, two bits more
            ld [z_5E], a
            ld a, $2D
            ld [z_5E + 1], a
            ld a, [z_48]
            add a, 2
            ld c, a
.clr:       ld a, [z_5E]                    ; previous kept
            ld e, a
            AT p_A1, 0
            ld d, 0
            add hl, de
            ld a, [hl]
            push hl
            push af
            ld a, [z_5E + 1]
            ld e, a
            AT p_A1, 0
            add hl, de
            pop af
            ld [hl], a
            pop hl
            ld b, a                         ; clear bits 0 .. min(c, 7)
            ld a, c
            cp 8
            jr c, .c7
            ld a, 7
.c7:        ld c, a
.cb:        ld a, c
            call bit_mask
            cpl
            and b
            ld b, a
            dec c
            bit 7, c
            jr z, .cb
            ld [hl], b
            ld a, b
            ld [z_4E], a
            ld a, [z_5E + 1]
            ld e, a
            ld d, 0
            AT p_A1, 0
            add hl, de
            ld a, [hl]
            ld [z_4F], a
            jp b3_rmsg
b3_bar:     push af                         ; barrier / aura: bits 0 .. hits - 1 set, messages
            ld a, $49
            ld [z_5C], a
            ld a, $D1
            ld [z_5D], a
            pop af
            cp $0C
            ld c, $1C
            jr z, .s
            ld a, $40
            ld [z_5C], a
            ld a, $C8
            ld [z_5D], a
            ld c, 5
.s:         AT p_A1, 0
            ld b, 0
            add hl, bc
            ld a, [z_48]
            cp 8
            jr c, .c
            ld a, 7
.c:         dec a
            bit 7, a
            jp nz, b3_ineff
            ld [z_48], a
            ld c, a
            ld b, [hl]
.sb:        ld a, c
            call bit_mask
            or b
            ld b, a
            dec c
            bit 7, c
            jr z, .sb
            ld [hl], b
            xor a
            ld [z_5E + 1], a
.m:         ld a, [z_5C]
            call b3_queue
            ld a, [z_5D]
            call b3_queue
            ld a, [z_48]
            ld hl, z_5E + 1
            cp [hl]
            jp z, b3_nodmg
            inc [hl]
            ld hl, z_5C
            inc [hl]
            jr .m
; 0C/B784: the first status removed (z_4F had it, z_4E has not): its message
b3_rmsg:    ld c, 7
.l:         ld a, c
            call bit_mask
            ld b, a
            ld a, [z_4F]
            and b
            jr z, .n
            ld a, [z_4E]
            and b
            jr z, .got
.n:         dec c
            bit 7, c
            jr z, .l
            jp b3_ineff
.got:       ld a, [z_5E]                    ; $26 + 7 (field - 8) + 7 - bit
            sub 8
            ld b, a
            add a, a
            add a, a
            add a, a
            sub b
            add a, $26
            add a, 7
            sub c
            call b3_queue
            jp b3_nodmg
b3_protect: call b3_mhit                    ; $0A protect: defence + target's power x hits
            GET p_A1, $27
            ld e, a
            ld d, 0
            ld a, [z_48]
            ld l, a
            ld a, [z_48 + 1]
            ld h, a
            call mul16
            ld b, l
            GET p_A1, 2
            add a, b
            ld [hl], a
            jr nc, .ok
            ld [hl], $FF
            jp b3_ineff
.ok:        ld a, $5C
            call b3_queue
            ld a, $E6
            call b3_queue
            jp b3_nodmg
b3_dispel:  call b3_nhits                   ; $0D dispel: resistances 0 .. hits - 1 cleared
            ld a, [z_52]
            dec a
            bit 7, a
            jp nz, b3_ineff
            cp 8
            jr c, .c
            ld a, 7
.c:         ld [z_52], a
            ld c, a
            AT p_A1, 5
            ld b, [hl]
.l:         ld a, c
            call bit_mask
            cpl
            and b
            ld b, a
            dec c
            bit 7, c
            jr z, .l
            ld [hl], b
            ld a, $52
            ld [z_5C], a
            xor a
            ld [z_5E + 1], a
.m:         ld a, [z_5C]
            call b3_queue
            ld a, $DA
            call b3_queue
            ld a, [z_52]
            ld hl, z_5E + 1
            cp [hl]
            jp z, b3_nodmg
            inc [hl]
            ld hl, z_5C
            inc [hl]
            jr .m
b3_blink:   call b3_mhit                    ; $0E blink (evasion) / $0F shell (m.evasion)
            ld a, [z_5E]
            cp $0F
            ld c, 0
            jr nz, .f
            ld c, 3
.f:         ld a, c
            ld [z_5E], a
            AT p_A1, 0
            ld b, 0
            add hl, bc
            ld a, [z_48]
            add a, [hl]
            ld [hl], a
            jr nc, .ok
            ld [hl], $FF
            jp b3_ineff
.ok:        ld a, [z_5E]
            and a
            ld a, $34
            jr z, .m
            inc a
.m:         call b3_queue
            jp b3_nodmg
b3_life:    GET p_A1, $15                   ; $10 life (undead: status)
            bit 7, a
            jp nz, b3_stat
            GET p_A1, 8
            bit 7, a
            jp z, b3_ineff
            call b3_mhit
            ld a, [z_48]
            ld hl, z_48 + 1
            or [hl]
            jp z, b3_ineff
            GET p_A1, 8
            PUT p_A1, $2C
            and $7F
            PUT p_A1, 8
            ld a, $26
            call b3_queue
            ld a, [z_48]                    ; HP = max / (16 - hits) (min 1)
            ld c, a
            ld a, $10
            sub c
            ld e, a
            ld a, 0
            ld hl, z_48 + 1
            sbc a, [hl]
            ld d, a
            or e
            jr nz, .d
            inc e
.d:         GET p_A1, $0E
            push af
            inc hl
            ld a, [hl]
            ld h, a
            pop af
            ld l, a
            call b3_div
            AT p_A1, $0A
            ld [hl], c
            jp b3_nodmg
b3_sap:     call b3_nhits                   ; $11 sap: MP / (net hits + 1)
            call b3_net
            jr nc, .p
            xor a
            ld [z_52], a
            ld [z_52 + 1], a
.p:         ld a, [z_52]
            add a, 1
            ld e, a
            ld a, [z_52 + 1]
            adc a, 0
            ld d, a
            GET p_A1, $0C
            ld l, a
            ld h, 0
            call b3_div
            AT p_A1, $0C
            ld [hl], c
            ld a, $5E
            call b3_queue
            ld a, $B6
            call b3_queue
            jp b3_nodmg
b3_swap:    call b3_nhits                   ; $12 swap HP and MP with the target
            call b3_net
            jp c, b3_ineff
            jp z, b3_ineff
            ld c, $0A
            call .sw
            ld c, $0C
            call .sw
            call b3_att
            ld bc, $0A0E
            call b3_cap
            call b3_tgt
            ld bc, $0A0E
            call b3_cap
            call b3_att
            ld bc, $0C10
            call b3_cap
            call b3_tgt
            ld bc, $0C10
            call b3_cap
            ld a, $37
            call b3_queue
            jp b3_nodmg
.sw:        ld b, 0
            AT p_9F, 0
            add hl, bc
            ld d, h
            ld e, l
            AT p_A1, 0
            add hl, bc
            ld b, 2
.x:         ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .x
            ret
b3_drain2:  ld a, $0A                       ; $13 drain (HP) / $14 osmose (MP)
            ld [z_5C], a
            ld a, $0E
            ld [z_5D], a
            ld a, $5D
            ld [z_60], a
            ld a, [z_5E]
            cp $13
            jr z, .h
            ld a, $5E
            ld [z_60], a
            ld a, $0C
            ld [z_5C], a
            ld a, $10
            ld [z_5D], a
.h:         call b3_mcalc
            GET p_A1, $15
            bit 7, a
            jr nz, .u
            ld a, [z_5C]                    ; from the target to the attacker
            call b3_subt
            ld a, [z_5C]
            ld c, a
            AT p_9F, 0
            ld b, 0
            add hl, bc
            ld a, [z_4A]
            add a, [hl]
            ld [hl+], a
            ld a, [z_4A + 1]
            adc a, [hl]
            ld [hl], a
            ld a, [z_60]
            call b3_queue
            ld a, $E9
            call b3_queue
            jr .v
.u:         ld hl, z_4A                     ; undead: twice, the other way round
            sla [hl]
            inc hl
            rl [hl]
            ld a, [z_5C]
            ld c, a
            ld a, [z_5D]
            ld b, a
            call b3_rest
            ld a, [z_5C]
            ld c, a
            AT p_9F, 0
            ld b, 0
            add hl, bc
            ld a, [z_4A]
            ld e, a
            ld a, [hl]
            sub e
            ld [hl+], a
            ld a, [z_4A + 1]
            ld e, a
            ld a, [hl]
            sbc a, e
            ld [hl], a
            jr nc, .m
            xor a
            ld [hl-], a
            ld [hl], a
.m:         ld a, [z_60]
            call b3_queue
            ld a, $E8
            call b3_queue
.v:         ld a, [z_5C]                    ; both not over their max
            ld b, a
            ld a, [z_5D]
            ld c, a
            push bc
            call b3_att
            call b3_cap
            pop bc
            call b3_tgt
            call b3_cap
            jp b3_nodmg
; HL = record, B = current, C = max offset: current = max when over (0C/B983)
b3_cap:     push hl
            ld a, l
            add a, c
            ld e, a
            ld a, h
            adc a, 0
            ld d, a                         ; DE = max's address
            ld a, l
            add a, b
            ld l, a
            jr nc, .c
            inc h
.c:         ld a, [de]                      ; current - max: no borrow -> max
            ld c, a
            inc de
            ld a, [de]
            ld b, a
            ld a, [hl+]
            sub c
            ld a, [hl-]
            sbc a, b
            jr c, .x
            ld [hl], c
            inc hl
            ld [hl], b
.x:         pop hl
            ret
b3_berserk: call b3_mhit                    ; $15 berserk: attack + power x parameter 1 x hits
            GET p_9F, $27
            ld c, a
            GET p_9F, $28
            ld d, a
            ld e, c
            ld a, [z_48]
            ld l, a
            ld a, [z_48 + 1]
            ld h, a
            call mul16
            ld b, l
            GET p_A1, $1A
            add a, b
            jr nc, .s
            ld a, $FF
.s:         ld [hl], a
            ld a, $5B
            call b3_queue
            ld a, $E6
            call b3_queue
            jp b3_nodmg
b3_wall:    call b3_mhit                    ; $16 wall: level = hits, if higher
            GET p_A1, 6
            ld c, a
            ld a, [z_48]
            ld b, a
            ld a, c
            sub b
            jp nc, b3_ineff
            ld a, b
            PUT p_A1, 6
            ld a, $38
            call b3_queue
            jp b3_nodmg
b3_remove:  call b3_mhit                    ; $17 remove status 1 bits (parameter 2 kept)
            ld a, [z_48]
            ld hl, z_48 + 1
            or [hl]
            jp z, b3_ineff
            GET p_9F, $29
            ld c, a
            GET p_A1, 8
            ld [z_4F], a
            PUT p_A1, $2C
            and c
            PUT p_A1, 8
            ld a, 8                         ; (FF2 compares with z_4E as it was: kept)
            ld [z_5E], a
            jp b3_rmsg
b3_quake:   call b3_mhit                    ; $18 tsunami, quake, cyclone
            ld a, [z_48]
            ld hl, z_46
            add a, [hl]
            ld [z_52], a
            ld a, [z_48 + 1]
            adc a, 0
            ld [z_52 + 1], a                ; (the carry of that add decides below, as FF2's)
            push af
            GET p_9F, $28
            ld c, a
            GET p_A1, $15
            and c
            pop af
            jr nc, .k
            xor a
            ld [z_52], a
            ld [z_52 + 1], a
.k:         call b3_mevade
            ld a, [z_48]
            ld [z_54], a
            ld a, [z_48 + 1]
            ld [z_54 + 1], a
            GET p_9F, $27
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            ld [z_46], a
            ld [z_46 + 1], a
            ld a, [z_52]
            ld [z_48], a
            call b3_damage
            GET p_9F, $29
            ld c, a
            GET p_A1, $15
            and c
            jr z, .s
            ld hl, z_4A
            sla [hl]
            inc hl
            rl [hl]
.s:         ld a, $0A
            jp b3_subt
b3_garlic:  GET p_A1, $15                   ; $19 garlic: undead only
            bit 7, a
            jp nz, b3_mdmg
            jp b3_ineff
b3_elixir:  call b3_resthp                  ; $1A / $1B elixir
            call b3_restmp
            jp b3_nodmg
b3_ultima:  ld a, 1                         ; $1C ultima
            ld [z_46], a
            GET p_9F, $26
            ld c, a
            GET p_9F, 8
            and 2
            ld a, c
            jr z, .b
            srl a
.b:         ld [z_44], a
            xor a
            ld [z_44 + 1], a
            call b3_hits
            ld a, [z_48]
            ld hl, z_46
            add a, [hl]
            ld [z_52], a
            ld a, [z_48 + 1]
            adc a, 0
            ld [z_52 + 1], a
            call b3_mevade
            ld a, [z_48]
            ld [z_54], a
            ld a, [z_48 + 1]
            ld [z_54 + 1], a
            ld a, [z_54]
            ld b, a
            ld a, [z_52]
            sub b
            ld [z_48], a
            ld a, [z_54 + 1]
            ld b, a
            ld a, [z_52 + 1]
            sbc a, b
            ld [z_48 + 1], a
            jr nc, .p
            xor a
            ld [z_48], a
            ld [z_48 + 1], a
.p:         ld hl, z_48
            inc [hl]
            jr nz, .q
            inc hl
            inc [hl]
.q:         GET p_9F, $27
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            ld [z_46], a
            ld [z_46 + 1], a
            call b3_damage
            ld a, $0A
            jp b3_subt
b3_selfd:   xor a                           ; $1D self-destruct: only below max HP
            ld [z_4A], a
            ld [z_4A + 1], a
            GET p_9F, $0A
            ld c, a
            inc hl
            ld b, [hl]
            GET p_9F, $0E
            ld e, a
            inc hl
            ld d, [hl]
            ld a, c
            sub e
            ld a, b
            sbc a, d
            jr nc, .no
            GET p_9F, $25
            ld [z_48], a
            GET p_9F, $27
            ld [z_44], a
            xor a
            ld [z_44 + 1], a
            ld [z_46 + 1], a
            ld a, 2
            ld [b_7fde], a
            GET p_A1, 2
            ld [z_46], a
            call b3_damage
            ld a, $0A
            jp b3_subt
.no:        xor a
            ld [z_E4], a
            jp b3_ineff
b3_ether:   call b3_restmp                  ; $1E ether
            jp b3_nodmg
b3_intspr:  GET p_9F, $29                   ; $1F intellect / spirit: record + $12 + p2 = p1
            add a, $12
            ld c, a
            GET p_9F, $28
            push af
            AT p_A1, 0
            ld b, 0
            add hl, bc
            pop af
            ld [hl], a
            ld a, c
            add a, $4E
            call b3_queue
            ld a, $E6
            call b3_queue
            jp b3_nodmg
b3_imbibe:  AT p_A1, 1                      ; $20 imbibe: evasion % - 1, then berserk
            dec [hl]
            jp b3_berserk
b3_bow:     call b3_mcalc                   ; $21 bow, boulders, meteor
            ld a, $0A
            jp b3_subt

; HL / DE -> BC (FF2's divide: 0 when either is 0)
b3_div:     ld bc, 0
            ld a, h
            or l
            ret z
            ld a, d
            or e
            ret z
            ld b, h
            ld c, l
            ld hl, 0
            ld a, 16
            ld [z_4C], a
.l:         sla c
            rl b
            rl l
            rl h
            ld a, l
            sub e
            ld [z_4C + 1], a
            ld a, h
            sbc a, d
            jr c, .n
            ld h, a
            ld a, [z_4C + 1]
            ld l, a
            inc c
.n:         ld a, [z_4C]
            dec a
            ld [z_4C], a
            jr nz, .l
            ret
