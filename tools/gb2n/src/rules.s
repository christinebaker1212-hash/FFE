; FF2 native engine: game rules shared by the menus and battle (bank 1). Our own code, written from
; what FF2's routines do (everything8215/ff2), with the same results.
;
; eq_update (00/98A2, 'update character equipment'): a member's derived values from its stats and
; equipment, into record 1 and its battle record:
;   armour (helmet, body, gloves: 0C/8000, 6 bytes, index item - $6F, 0 = none): defence (byte 0),
;   weight (1), magic weight (2), elements (3), stat boost (4: stat id, +10 from the base, not
;   stacking; bit 7 none), magic defence (5);
;   modified stats $6120-$6124 = base $6110-$6114 (magic power $6125 is left as it is), then boosts;
;   weapons (0C/80F6, 9 bytes, index item - $30, $30 = bare hands, written into an empty hand): the
;   main hand is the one with a weapon (left-handed members swap first); hits = its skill level + 1
;   ($6116 / off hand $6126), accuracy = mod. strength (/ 2 off hand) + byte 1, capped at 99 ($6117 /
;   $6127); attack ($6118 / $6128): two weapons str / 4 + byte 2 and str / 8 + byte 2, one weapon
;   str / 2 + byte 2, none fist level x 8 + str / 2; bytes 5-7 to the battle record;
;   defence $6129 = sum of armour byte 0 (8 bits); evade hits $612A = evade level + 1; evade %
;   $612B = main byte 3 x (main skill + 2) [+ off byte 3 x (off skill + 2)] + mod. agility - armour
;   weight, 0 if negative, capped at 99; magic evade hits $612C = level + 1; magic evade % $612D =
;   ((mod. stamina + mod. magic power) & $FF) / 2 + armour byte 5, capped at 99; elements $612E =
;   armour byte 3 OR the shields' byte 5 (weapon index 1-9); spell penalty $612F = armour byte 2 +
;   main byte 4 + off byte 4 (16 bits, $FF when over).

PROP_BANK  = 5              ; bank with FF2's equipment tables (build.py: ROM bank 12 $8000-$8359)
PR_ARMOR   = $4000          ;   armour, 6 bytes each
PR_WEAPON  = $40F6          ;   weapons, 9 bytes each

section wram, $D800
eq_k:       ds 1            ; member
eq_r1:      ds 2            ; its record 1 / record 2 / battle record
eq_r2:      ds 2
eq_br:      ds 2
eq_ar:      ds 3 * 6        ; the three armour entries
eq_wm:      ds 9            ; main hand weapon entry
eq_wo:      ds 9            ; off hand
eq_im:      ds 1            ; main / off weapon index ($6C / $6D)
eq_io:      ds 1
eq_lm:      ds 1            ; main / off skill level + 1 ($5C / $5D)
eq_lo:      ds 1
eq_str:     ds 1            ; mod. strength, agility, stamina, magic power ($6E-$71)
eq_agi:     ds 1
eq_sta:     ds 1
eq_mag:     ds 1
eq_t:       ds 2
btl_recs:   ds 4 * 48       ; battle records (the NES's $7D7A + 48 k)
eq_done:    ds 1            ; (test builds: $A5 when the equipment test ran)

section bank 1, $7000
; A = member: eq_update as the menus call it (00/9880 with bit 7 clear): then bare hands ($30) back to 0
eq_menu:    call eq_update
            call r1
            ld de, $1C
            add hl, de
            ld a, [hl]
            cp $30
            jr nz, .r
            ld [hl], 0
.r:         inc hl
            ld a, [hl]
            cp $30
            ret nz
            ld [hl], 0
            ret
; A = member: eq_update
eq_update:  ld [eq_k], a
            call rec_k
            ld a, l
            ld [eq_r1], a
            ld a, h
            ld [eq_r1 + 1], a
            inc h
            ld a, l
            ld [eq_r2], a
            ld a, h
            ld [eq_r2 + 1], a
            ld a, [eq_k]                    ; battle record: btl_recs + 48 k
            swap a
            ld e, a
            add a, a
            add a, e
            ld e, a
            ld d, 0
            ld hl, btl_recs
            add hl, de
            ld a, l
            ld [eq_br], a
            ld a, h
            ld [eq_br + 1], a
            call r1                         ; off-hand values cleared ($6126-$6128)
            ld de, $26
            add hl, de
            xor a
            ld [hl+], a
            ld [hl+], a
            ld [hl], a
            call br                         ; battle record +$1E-$23 cleared
            ld de, $1E
            add hl, de
            ld b, 6
.c:         ld [hl+], a
            dec b
            jr nz, .c
            call eq_armour
            call r1                         ; modified stats = base ($6110-$6114)
            ld de, $10
            add hl, de
            ld b, 5
.m:         ld a, [hl]
            push hl
            ld de, $10
            add hl, de
            ld [hl], a
            pop hl
            inc hl
            dec b
            jr nz, .m
            ld hl, eq_ar                    ; armour boosts: +10 from the base
            call .boost
            ld hl, eq_ar + 6
            call .boost
            ld hl, eq_ar + 12
            call .boost
            call r1
            ld de, $20
            add hl, de
            ld a, [hl+]
            ld [eq_str], a
            ld a, [hl+]
            ld [eq_agi], a
            ld a, [hl+]
            ld [eq_sta], a
            inc hl
            inc hl
            ld a, [hl]
            ld [eq_mag], a
            call r1                         ; weapons
            ld de, $1C
            add hl, de
            push hl
            call eq_hand                    ; right hand -> index, entry
            ld [eq_im], a
            ld de, eq_wm
            call eq_wcopy
            pop hl
            inc hl
            call eq_hand                    ; left hand
            ld [eq_io], a
            ld de, eq_wo
            call eq_wcopy
            call r1                         ; left-handed: swap
            bit 7, [hl]
            call nz, eq_swap
            ld a, [eq_im]                   ; no weapon in the main hand: swap
            and a
            call z, eq_swap
            call br                         ; weapon types to the battle record +$2E / +$2F
            ld de, $2E
            add hl, de
            ld a, [eq_wm]
            ld [hl+], a
            ld a, [eq_wo]
            ld [hl], a
            ld a, [eq_wm]                   ; skill levels + 1
            call eq_skill
            ld [eq_lm], a
            call r1
            ld de, $16
            add hl, de
            ld [hl], a                      ; hits ($6116)
            call br
            ld de, $18
            add hl, de
            ld [hl], a
            ld a, [eq_io]
            and a
            jr z, .no1
            ld a, [eq_wo]
            call eq_skill
            ld [eq_lo], a
            call r1
            ld de, $26
            add hl, de
            ld [hl], a
            call br
            ld de, $1E
            add hl, de
            ld [hl], a
.no1:       ld a, [eq_str]                  ; accuracy: str + byte 1, max 99
            ld b, a
            ld a, [eq_wm + 1]
            add a, b
            call max99
            call r1
            ld de, $17
            add hl, de
            ld [hl], a
            call br
            ld de, $19
            add hl, de
            ld [hl], a
            ld a, [eq_io]
            and a
            jr z, .no2
            ld a, [eq_str]
            srl a
            ld b, a
            ld a, [eq_wo + 1]
            add a, b
            call max99
            call r1
            ld de, $27
            add hl, de
            ld [hl], a
            call br
            ld de, $1F
            add hl, de
            ld [hl], a
.no2:       ld a, [eq_im]                   ; attack
            ld b, a
            ld a, [eq_io]
            or b
            jr z, .fist
            ld a, [eq_io]
            and a
            jr z, .one
            ld a, [eq_str]                  ; two weapons: str / 4 + byte 2, str / 8 + byte 2
            srl a
            srl a
            ld b, a
            ld a, [eq_wm + 2]
            add a, b
            call .att_m
            ld a, [eq_str]
            srl a
            srl a
            srl a
            ld b, a
            ld a, [eq_wo + 2]
            add a, b
            call r1
            ld de, $28
            add hl, de
            ld [hl], a
            call br
            ld de, $20
            add hl, de
            ld [hl], a
            jr .att
.one:       ld a, [eq_str]                  ; one weapon: str / 2 + byte 2
            srl a
            ld b, a
            ld a, [eq_wm + 2]
            add a, b
            call .att_m
            jr .att
.fist:      call r2                         ; bare hands: fist level x 8 + str / 2
            ld a, [hl]
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, [eq_str]
            srl a
            add a, b
            call .att_m
.att:       call br                         ; weapon bytes 5-7 -> battle record +$1B / +$21
            ld de, $1B
            add hl, de
            ld a, [eq_wm + 5]
            ld [hl+], a
            ld a, [eq_wm + 6]
            ld [hl+], a
            ld a, [eq_wm + 7]
            ld [hl], a
            ld a, [eq_io]
            and a
            jr z, .no3
            call br
            ld de, $21
            add hl, de
            ld a, [eq_wo + 5]
            ld [hl+], a
            ld a, [eq_wo + 6]
            ld [hl+], a
            ld a, [eq_wo + 7]
            ld [hl], a
.no3:       call eq_armour                  ; (the armour reloaded, as the NES does)
            ld a, 0                         ; defence: byte 0 summed with the 6502's carry chain
            call eq_sum3
            call r1
            ld de, $29
            add hl, de
            ld [hl+], a                     ; ($6129; HL -> $612A)
            push hl
            call br
            inc hl
            inc hl
            ld [hl], a
            call r2                         ; evade hits: level + 1
            ld de, $30
            add hl, de
            ld a, [hl]
            inc a
            pop hl
            ld [hl], a
            call br
            ld [hl], a
            ld a, [eq_lm]                   ; evade %: main byte 3 x (level + 2) ...
            inc a
            ld c, a
            ld a, [eq_wm + 3]
            ld b, a
            call mul8
            push hl
            ld a, [eq_io]
            and a
            jr z, .no4
            ld a, [eq_lo]                   ; ... + off byte 3 x (level + 2)
            inc a
            ld c, a
            ld a, [eq_wo + 3]
            ld b, a
            call mul8
            pop de
            add hl, de
            push hl
.no4:       pop hl
            ld a, [eq_agi]                  ; + agility
            ld e, a
            ld d, 0
            add hl, de
            push hl
            ld a, 1                         ; - armour weight (carry chain, 9 bits)
            call eq_sum3
            ld e, a
            ld d, 0
            jr nc, .w2
            inc d
.w2:        pop hl
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc a, d
            jr nc, .w3
            ld l, 0                         ; (negative: the low byte 0, as the NES)
.w3:        ld a, l
            call max99
            call r1
            ld de, $2B
            add hl, de
            ld [hl+], a                     ; ($612B; HL -> $612C)
            push hl
            call br
            inc hl
            ld [hl], a
            call r2                         ; magic evade hits: level + 1
            ld de, $32
            add hl, de
            ld a, [hl]
            inc a
            pop hl
            ld [hl+], a                     ; ($612C; HL -> $612D)
            push hl
            call br
            inc hl
            inc hl
            inc hl
            ld [hl], a
            ld a, [eq_sta]                  ; magic evade %: ((sta + mag) & $FF) / 2 + byte 5
            ld b, a
            ld a, [eq_mag]
            add a, b
            srl a
            ld l, a
            ld h, 0
            ld a, 5                         ; + byte 5 (carry chain, 9 bits)
            call eq_sum3
            push af
            call .add16
            pop af
            jr nc, .m9
            inc h
.m9:        ld a, h
            and a
            ld a, l
            jr z, .me
            ld a, 99
.me:        call max99
            pop hl
            ld [hl+], a                     ; ($612D; HL -> $612E)
            push hl
            call br
            ld de, 4
            add hl, de
            ld [hl], a
            ld a, [eq_ar + 3]               ; elements: armour byte 3 | shields' byte 5
            ld b, a
            ld a, [eq_ar + 9]
            or b
            ld b, a
            ld a, [eq_ar + 15]
            or b
            ld b, a
            ld a, [eq_im]
            and a
            jr z, .e1
            cp 10
            jr nc, .e1
            ld a, [eq_wm + 5]
            or b
            ld b, a
.e1:        ld a, [eq_io]
            and a
            jr z, .e2
            cp 10
            jr nc, .e2
            ld a, [eq_wo + 5]
            or b
            ld b, a
.e2:        ld a, b
            pop hl
            ld [hl+], a                     ; ($612E; HL -> $612F)
            push hl
            call br
            ld de, 5
            add hl, de
            ld [hl], a
            ld hl, 0                        ; spell penalty: armour byte 2 (carry chain) +
            ld a, 2                         ;   (main byte 4 + off byte 4)
            call eq_sum3
            ld l, a
            jr nc, .s1
            inc h
.s1:        ld a, [eq_wo + 4]
            ld b, a
            ld a, [eq_wm + 4]
            add a, b
            push af
            call .add16
            pop af
            jr nc, .s2
            inc h
.s2:        ld a, h
            and a
            ld a, l
            jr z, .sp
            ld a, $FF
.sp:        pop hl
            ld [hl], a
            call br
            ld de, $24
            add hl, de
            ld [hl], a
            call r1                         ; intellect / spirit to the battle record
            ld de, $23
            add hl, de
            ld a, [hl+]
            ld b, [hl]
            call br
            ld de, $12
            add hl, de
            ld [hl+], a
            ld [hl], b
            ret
.add16:     add a, l
            ld l, a
            ret nc
            inc h
            ret
.att_m:     push af                         ; main attack -> $6118, battle +$1A
            call r1
            ld de, $18
            add hl, de
            pop af
            ld [hl], a
            push af
            call br
            ld de, $1A
            add hl, de
            pop af
            ld [hl], a
            ret
; HL = an armour entry: its boost (byte 4: stat id, bit 7 none): mod = base + 10 (0E/BF13)
.boost:     ld de, 4
            add hl, de
            ld a, [hl]
            bit 7, a
            ret nz
            ld e, a
            call r1
            ld a, $10
            add a, e
            add a, l
            ld l, a
            jr nc, .b1
            inc h
.b1:        ld a, [hl]
            add a, 10
            ld de, $10
            add hl, de
            ld [hl], a
            ret

; A = byte offset: the three armour entries' byte summed as the 6502 does (CLC, LDA, ADC, ADC):
; A = the low byte, carry = the last carry (a first carry counts 1). Keeps HL.
eq_sum3:    push hl
            ld hl, eq_ar
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld b, [hl]
            ld de, 6
            add hl, de
            ld c, [hl]
            add hl, de
            ld d, [hl]
            pop hl
            ld a, b
            add a, c
            adc a, d
            ret
; A = weapon type -> its skill level + 1 (record 2 + 2 type: 0E/BFD2)
eq_skill:   add a, a
            push af
            call r2
            pop af
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl]
            inc a
            ret

; HL = a hand slot: A = weapon index (item - $30; an empty hand gets $30, bare hands)
eq_hand:    ld a, [hl]
            and a
            jr nz, .w
            ld a, $30
            ld [hl], a
.w:         sub $30
            ret
; A = weapon index: its 9-byte entry -> DE
eq_wcopy:   push de
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de                      ; 9 x index
            ld de, PR_WEAPON
            add hl, de
            pop de
            ld bc, 9
            ld a, PROP_BANK
            jp far_copy
; swap the hands (entries and indexes: 00/9B8B)
eq_swap:    ld hl, eq_wm
            ld de, eq_wo
            ld b, 9
.l:         ld a, [de]
            ld c, [hl]
            ld [hl+], a
            ld a, c
            ld [de], a
            inc de
            dec b
            jr nz, .l
            ld a, [eq_im]
            ld b, a
            ld a, [eq_io]
            ld [eq_im], a
            ld a, b
            ld [eq_io], a
            ret
; the three armour entries (helmet $6119, body $611A, gloves $611B) -> eq_ar (00/BEC0)
eq_armour:  call r1
            ld de, $19
            add hl, de
            ld de, eq_ar
            ld b, 3
.l:         push bc
            push hl
            push de
            ld a, [hl]
            and a
            jr z, .z
            sub $6F                         ; (index item - $6F; none: 0)
.z:         ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            add hl, hl                      ; 6 x index
            ld de, PR_ARMOR
            add hl, de
            pop de
            push de
            ld bc, 6
            ld a, PROP_BANK
            call far_copy
            pop de
            ld hl, 6
            add hl, de
            ld d, h
            ld e, l
            pop hl
            inc hl
            pop bc
            dec b
            jr nz, .l
            ret
max99:      cp 100
            ret c
            ld a, 99
            ret
r1:          push af                         ; (A kept)
            ld a, [eq_r1]
            ld l, a
            ld a, [eq_r1 + 1]
            ld h, a
            pop af
            ret
r2:          push af                         ; (A kept)
            ld a, [eq_r2]
            ld l, a
            ld a, [eq_r2 + 1]
            ld h, a
            pop af
            ret
br:          push af                         ; (A kept)
            ld a, [eq_br]
            ld l, a
            ld a, [eq_br + 1]
            ld h, a
            pop af
            ret
