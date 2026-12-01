; FF2 native engine: battle, victory (bank BTL4_BANK). Our own code, written from what FF2's victory
; routines do (everything8215/ff2, bank 05: 05/9F09 battle victory, 05/A47C victory updates, 05/A9D3
; monster items, 05/A95C weapon skills, 05/A842 evasion skills, 05/A7E9 HP / MP, 05/A874 and 05/A904
; stats). FF2's tables from a copy of its bank 05 (BD5): monster levels (05/B700), item sets (05/B780,
; 05/B800), gil (05/B9E0), drop chances (05/AA4F), the growth constants (05/AC35-AC43). The sums and
; comparisons keep FF2's 6502 carries (an ADC after an ADC carries in, an SBC after an SBC borrows).

B5_LEVEL   = $7700          ; 05/B700 monster levels
B5_ISET    = $7780          ; 05/B780 item set per monster
B5_ITEMS   = $7800          ; 05/B800 item sets (8 items)
B5_GIL     = $79E0          ; 05/B9E0 gil amounts (16 x 2)
B5_DROP    = $6A4F          ; 05/AA4F drop chances (8)
B5_K       = $6C35          ; 05/AC35-AC43 growth constants

section bank BTL4_BANK, $4000
; ---- 05/9F09
b4_victory: ld a, [b_id]                    ; (the final battle: nothing)
            cp $7E
            ret z
            call b4_level                   ; the monsters' average level
            xor a                           ; their items, their gil (05/A9D3)
.it:        ld [z_00], a
            ld e, a
            ld d, 0
            ld hl, b_slot2
            add hl, de
            ld a, [hl]
            call b4_item
            ld a, [z_00]
            inc a
            cp 8
            jr nz, .it
            ld a, [CF_CODE]                 ; (the code's gil x 2^n, at most 65535)
            and 3
            jr z, .g0
            ld b, a
.gm:        ld hl, b_gil
            sla [hl]
            inc hl
            rl [hl]
            jr nc, .gn
            ld a, $FF
            ld [hl-], a
            ld [hl], a
            jr .g0
.gn:        dec b
            jr nz, .gm
.g0:        ld hl, save_page + $1C          ; gil + found (24 bits), "<gil> Gil obtained"
            ld a, [b_gil]
            add a, [hl]
            ld [hl+], a
            ld a, [b_gil + 1]
            adc a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl], a
            ld a, [b_gil]
            ld l, a
            ld a, [b_gil + 1]
            ld h, a
            FAR BTL2_BANK, bs_gilmsg
            xor a                           ; each member's growth
.m:         ld [z_9E], a
            call b4_grow
            ld a, [z_9E]
            inc a
            cp 4
            jr nz, .m
            FAR BTL2_BANK, bs_loot          ; the items found
            ret

; the monsters' average level (sum of 05/B700 over the battle's monsters / count) -> z_60
b4_level:   ld hl, 0
            ld c, 0
            ld b, 0
.l:         push hl
            ld hl, b_slot2
            ld e, b
            ld d, 0
            add hl, de
            ld a, [hl]
            pop hl
            cp $FF
            jr z, .n
            and $7F
            push hl
            ld e, a
            ld d, 0
            ld hl, B5_LEVEL
            add hl, de
            ld a, BD5
            call far_byte
            pop hl
            add a, l
            ld l, a
            jr nc, .c
            inc h
.c:         inc c
.n:         inc b
            ld a, b
            cp 8
            jr nz, .l
            ld a, c                         ; (FF2's divide: 0 when either is 0)
            and a
            jr z, .z
            ld a, h
            or l
            jr z, .z
            ld b, 0                         ; HL / C
            ld d, 0
.d:         ld a, l
            sub c
            ld e, a
            ld a, h
            sbc a, 0
            jr c, .x
            ld h, a
            ld l, e
            inc d
            jr .d
.x:         ld a, d
.z:         ld [z_60], a
            ret

; A = a monster (bit 7: ran away; $FF none) -> its item into b_slot2 (05/A9D3; gil items add to b_gil
; and leave 0)
b4_item:    bit 7, a
            jr nz, .none
            ld e, a
            ld d, 0
            ld hl, B5_ISET
            add hl, de
            ld a, BD5
            call far_byte
            ld l, a                         ; 05/B800 + 8 set
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, B5_ITEMS
            add hl, de
            push hl
            ld b, 0
            ld a, $63
            call brnd
            ld c, a
            ld e, 7                         ; the last chance >= the roll (from the rarest)
            ld hl, B5_DROP + 7
.p:         ld a, BD5
            call far_byte
            dec hl
            cp c
            jr nc, .pk
            dec e
            bit 7, e
            jr z, .p
.pk:        pop hl
            ld d, 0
            bit 7, e
            jr z, .pd
            dec d
.pd:        add hl, de
            ld a, BD5
            call far_byte
            cp $F0
            jr c, .put
            and $0F                         ; gil: 05/B9E0 + 2 (id & 15)
            add a, a
            ld e, a
            ld d, 0
            ld hl, B5_GIL
            add hl, de
            ld a, BD5
            call far_byte
            ld c, a
            inc hl
            ld a, BD5
            call far_byte
            ld b, a
            ld hl, b_gil
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl], a
.none:      xor a
.put:       ld c, a
            ld a, [z_00]
            ld e, a
            ld d, 0
            ld hl, b_slot2
            add hl, de
            ld [hl], c
            ret

; A = a growth constant (05/AC35 + A) -> A
b4_k:       push hl
            push de
            ld e, a
            ld d, 0
            ld hl, B5_K
            add hl, de
            ld a, BD5
            call far_byte
            pop de
            pop hl
            ret
; A = a message: queued (z_AD)
b4_queue:   push hl
            push de
            push bc
            ld c, a
            ld a, [z_AD]
            cp 20
            jr nc, .x
            ld e, a
            ld d, 0
            ld hl, b_msgq
            add hl, de
            ld [hl], c
            inc a
            ld [z_AD], a
.x:         pop bc
            pop de
            pop hl
            ret
; record pointers: p_7A + A / p_7E + A / p_80 + A -> HL
b4_r1:      ld e, a
            ld d, 0
            ld a, [p_7A]
            ld l, a
            ld a, [p_7A + 1]
            ld h, a
            add hl, de
            ret
b4_r2:      ld e, a
            ld d, 0
            ld a, [p_7E]
            ld l, a
            ld a, [p_7E + 1]
            ld h, a
            add hl, de
            ret

; ---- 05/A53B: member z_9E's growth; its messages shown (name, then each, from the last queued)
b4_grow:    xor a
            ld [z_52], a
            ld [z_52 + 1], a
            ld [z_AD], a
            ld a, [z_9E]
            ld [z_E1], a
            FAR BTL_BANK, bt_ptrs
            GET p_80, 8                     ; any status 1 but bit 0: no growth
            and $FE
            jp nz, .none
            ld a, [z_9E]                    ; weapon skills (05/A55C)
            ld e, a
            ld d, 0
            ld hl, b_patk
            add hl, de
            ld a, [hl]
            and a
            jr z, .spells
            ld b, a
            xor a
            call b4_k
            add a, b
            ld b, a
            ld a, [z_60]
            adc a, b
            ld [z_52], a
            GET p_80, $2F
            ld [z_44 + 1], a
            GET p_80, $2E
            ld [z_44], a
            ld b, a
            ld a, [z_44 + 1]
            or b
            jr nz, .w1
            xor a                           ; (no weapons: bare hands)
            call b4_wskill
            jr .spells
.w1:        ld a, [z_44]
            and a
            call nz, b4_wskill
            ld a, [z_44 + 1]
            and a
            call nz, b4_wskill
.spells:    ld a, [z_60]                    ; spell levels (05/A58E)
            ld b, a
            ld a, 1
            call b4_k
            add a, b
            ld [z_52], a
            xor a
            ld [z_00], a
.sp:        ld a, [z_9E]
            swap a
            ld b, a
            ld a, [z_00]
            add a, b
            ld e, a
            ld d, 0
            ld hl, b_spuse
            add hl, de
            ld a, [hl]
            and a
            jp z, .sn
            ld hl, z_52
            add a, [hl]
            ld [z_52 + 1], a                ; $53 = count + $52
            ld a, [z_00]                    ; level at record 2 + $10 + 2 s
            add a, a
            add a, $10
            ld [z_56], a
            call b4_r2
            ld a, [hl]
            add a, $0A
            ld b, a                         ; $54
            ld a, [z_52 + 1]
            sub b
            jr c, .sn
            ld b, a
            call b4_gmul
            inc hl
            ld a, [hl]
            add a, b
            cp $64
            jr c, .sx
            dec hl                          ; a level more (15 at most), its exp 0, the message:
            ld a, [hl]                      ;   the spell (record 1 + $30 + s, - $C0)
            inc a
            cp $10
            jr c, .sl
            ld a, $0F
.sl:        ld [hl+], a
            push hl
            ld a, [z_00]
            add a, $30
            call b4_r1
            ld a, [hl]
            sub $C0
            call b4_queue
            pop hl
            xor a
.sx:        ld [hl], a
.sn:        ld a, [z_00]
            inc a
            ld [z_00], a
            cp $10
            jp nz, .sp
            ld hl, b_phit                   ; evasion (05/A842: hits taken, level at record 2 + $30)
            ld a, 2
            ld c, $30
            call b4_evade
            ld hl, b_mhit                   ; magic evasion (record 2 + $32)
            ld a, 3
            ld c, $32
            call b4_evade
            xor a
            ld [z_52], a
            ld [z_52 + 1], a
            ld a, [z_9E]                    ; HP (05/A7E9: max HP / HP lost, a roll at least that)
            add a, a
            ld e, a
            ld d, 0
            ld hl, b_hpl
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            or d
            jr z, .mp
            ld a, 4
            call b4_k
            ld c, a
            ld a, $0A
            ld b, $22
            call b4_hpmp
            ld [z_52], a
.mp:        ld a, [z_9E]                    ; MP (max MP / MP lost)
            add a, a
            ld e, a
            ld d, 0
            ld hl, b_mpl
            add hl, de
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            or d
            jr z, .st
            ld a, 5
            call b4_k
            ld c, a
            ld a, $0E
            ld b, $25
            call b4_hpmp
            ld [z_52 + 1], a
.st:        ld hl, b_patk                   ; stats (05/A874): strength from attacks (down: intellect)
            ld a, 6
            ld bc, $1013
            ld d, $0C
            call b4_stat
            ld hl, b_blk                    ; intellect from black magic (down: stamina)
            ld a, 7
            ld bc, $1312
            ld d, $0D
            call b4_stat
            ld hl, b_wht                    ; spirit from white magic (down: strength)
            ld a, 8
            ld bc, $1410
            ld d, $0E
            call b4_stat
            ld a, 9                         ; agility (05/A904): record 1 + $2B / 4
            call b4_k
            ld [z_44], a
            ld a, $2B
            call b4_r1
            ld a, [hl]
            srl a
            srl a
            jr z, .s2
            ld [z_44 + 1], a
            ld a, $11
            call b4_stat2
.s2:        ld a, 10                        ; stamina: from the HP quotient
            call b4_k
            ld [z_44], a
            ld a, [z_52]
            and a
            jr z, .s3
            ld [z_44 + 1], a
            ld a, $12
            call b4_stat2
.s3:        ld a, 11                        ; magic power: from the MP quotient
            call b4_k
            ld [z_44], a
            ld a, [z_52 + 1]
            and a
            jr z, .show
            ld [z_44 + 1], a
            ld a, $15
            call b4_stat2
.show:      ld a, [z_AD]
            and a
            ret z
            FAR BTL2_BANK, bs_growmsg
            ret
.none:      ld a, $FF
            ld [z_E1], a
            ret

; 05/A95C: weapon skill A (its level at record 2 + 2 A): $52 - level - 10 (no borrow) -> + exp;
; 100: a level more (15 at most), the message (the weapon type + $6C)
b4_wskill:  ld [z_56], a
            add a, a
            call b4_r2
            ld a, [z_52]
            sub [hl]
            sbc a, $0A
            ret c
            ld b, a
            call b4_gmul
            inc hl
            ld a, [hl]
            add a, b
            cp $64
            jr c, .x
            dec hl
            ld a, [hl]
            inc a
            cp $10
            jr c, .l
            ld a, $0F
.l:         ld [hl+], a
            ld a, [z_56]
            add a, $6C
            call b4_queue
            xor a
.x:         ld [hl], a
            ret

; 05/A842: HL = the counters, A = the constant's index, C = the level's place in record 2: count +
; average + constant (carried) - level - 10 (borrowed) -> + exp + 1; 100: a level more (no message)
b4_evade:   ld b, a
            ld a, [z_9E]
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            and a
            ret z
            ld e, a
            ld a, b
            call b4_k
            ld d, a
            ld a, [z_60]
            add a, e
            adc a, d                        ; (FF2: CLC, ADC average, ADC constant)
            push af
            ld a, c
            call b4_r2
            pop af
            ccf                             ; (SBC level with ADC's carry as no-borrow)
            sbc a, [hl]
            sbc a, $0A
            ret c
            inc a                           ; (+ 1; the code's growth x 2^n)
            ld b, a
            call b4_gmul
            inc hl
            ld a, b
            add a, [hl]
            cp $64
            jr c, .x
            dec hl
            ld a, [hl]
            inc a
            cp $10
            jr c, .l
            ld a, $0F
.l:         ld [hl+], a
            xor a
.x:         ld [hl], a
            ret

; 05/A7E9: DE = HP (MP) lost, C = the constant, A = max's place in record 1, B = the growth's place:
; quotient = max / lost; a roll 0..C at least the quotient: max + record 1 [B], message HP / MP.
; -> A = the quotient (low byte)
b4_hpmp:    ld [z_56], a
            ld a, b
            ld [z_56 + 1], a
            ld a, c
            ld [z_58], a
            push de
            ld a, [z_56]
            call b4_r1
            ld a, [hl+]
            ld h, [hl]
            ld l, a                         ; HL = max
            pop de
            call b4_div                     ; BC = HL / DE
            ld a, [z_58]
            push bc
            ld b, 0
            call brnd                       ; roll 0..constant
            pop bc
            sub c                           ; roll - quotient (16 bits): no borrow -> grow
            ld a, 0
            sbc a, b
            jr c, .x
            ld a, [z_56 + 1]
            call b4_r1
            ld a, [hl]
            ld [z_58 + 1], a
            ld a, [z_56]
            call b4_r1
            ld a, [z_58 + 1]
            add a, [hl]
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            ld a, [z_56]
            cp $0A
            ld a, $5D                       ; HP / MP
            jr z, .q
            inc a
.q:         call b4_queue
.x:         ld a, c
            ret
; HL / DE -> BC (FF2's divide: 0 when either is 0)
b4_div:     ld bc, 0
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

; 05/A874: HL = the counters, A = the roll's constant, B = the stat (record 1 + B; + $10 modified),
; C = the one that may go down, D = its chance's constant. A roll first; count - roll (no borrow):
; +1 (99 at most), the message; then a roll 0..chance = 0: the other -1 (not below 1), its message
; with bit 7 (went down)
b4_stat:    ld [z_48], a
            ld a, b
            ld [z_48 + 1], a
            ld a, c
            ld [z_4A], a
            ld a, d
            ld [z_4A + 1], a
            ld a, [z_9E]
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl]
            ld [z_46], a                    ; count
            ld a, [z_48]
            call b4_k
            ld b, 0
            call brnd
            ld b, a                         ; roll
            ld a, [z_46]
            and a
            ret z
            sub b
            ret c
            ld a, [z_48 + 1]
            call b4_inc
            ld a, [z_48 + 1]
            add a, $10
            call b4_inc
            ld a, [z_48 + 1]                ; (strength $10, intellect $13, spirit $14)
            sub $13
            ld a, $5F
            jr c, .mq
            ld a, $60
            jr z, .mq
            ld a, $61
.mq:        call b4_queue
            ld a, [z_4A + 1]
            call b4_k
            ld b, 0
            call brnd
            and a
            ret nz
            ld a, [z_4A]                    ; the other: -1 unless it is 1
            call b4_r1
            ld a, [hl]
            cp 1
            ret z
            dec [hl]
            ld a, [z_4A]
            add a, $10
            call b4_r1
            dec [hl]
            ld a, [z_4A]                    ; (stamina $12, strength $10, intellect $13)
            sub $12
            ld a, $5F
            jr c, .dq
            ld a, $63
            jr z, .dq
            ld a, $60
.dq:        or $80
            jp b4_queue
; record 1 + A: + 1, 99 at most
b4_inc:     call b4_r1
            ld a, [hl]
            inc a
            cp $64
            jr c, .i
            ld a, $63
.i:         ld [hl], a
            ret

; 05/A904: z_44 = the roll's top, z_45 = the value, A = the stat (agility $11, stamina $12, magic
; power $15): agility grows when the value >= the roll, the others when it is below; +1 (99 at most)
b4_stat2:   ld c, a
            ld a, [z_44]
            ld b, 0
            call brnd
            ld b, a
            ld a, [z_44 + 1]
            sub b
            ld a, c
            jr nc, .ge
            cp $11
            ret z
            jr .g
.ge:        cp $11
            ret nz
.g:         ld a, c
            call b4_inc
            ld a, c
            add a, $10
            call b4_inc
            ld a, c
            sub $12
            ld a, $62
            jr c, .q
            ld a, $63
            jr z, .q
            ld a, $64
.q:         jp b4_queue

; the code's growth x 2^n: B (a skill's or spell's experience gained) doubled n times, at most 99
b4_gmul:    ld a, [CF_CODE]
            rrca
            rrca
            and 3
            ret z
            ld c, a
.l:         sla b
            ld a, b
            cp 100
            jr c, .n
            ld b, 99
            ret
.n:         dec c
            jr nz, .l
            ret
