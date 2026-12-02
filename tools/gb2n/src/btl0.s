; FF2 native engine: battle helpers every battle bank uses (bank 0). Our own code.

section bank 0, $3B00
; ---- 0F/FD11: a random number from B to A (FF2's table b_rng, index z_42): B = $FF -> $FF, A = 0 ->
; 0, A = B -> A; else B + round(range x r / 256) as FF2's 16-bit product (range x (256 r + 128),
; byte 2, rounded by byte 1's top bit). Keeps BC, DE, HL
brnd:       push bc
            push de
            push hl
            ld c, a
            ld a, b
            inc a
            jr nz, .a
            dec a                           ; ($FF)
            jr .x
.a:         ld a, c
            and a
            jr z, .x
            cp b
            jr z, .x
            sub b
            ld e, a                         ; E = range
            ld hl, b_rng
            ld a, [z_42]
            ld c, a
            inc a
            ld [z_42], a
            ld a, l
            add a, c
            ld l, a
            jr nc, .r
            inc h
.r:         ld d, [hl]                      ; D = r
            push bc                         ; (bmul8 takes B: the minimum, added at the end)
            push de
            call bmul8                       ; HL = range x r
            pop de
            pop bc
            xor a
            add hl, hl                      ; (2 range r + range + 256) / 512
            rla
            ld c, a
            ld a, l
            add a, e
            ld l, a
            ld a, h
            adc a, 1
            ld h, a
            ld a, c
            adc a, 0
            rra
            ld a, h
            rra
            add a, b
.x:         pop hl
            pop de
            pop bc
            ret

; E x D -> HL (A, B, D changed)
bmul8:       ld hl, 0
            ld a, d
            ld d, 0
            ld b, 8
.l:         add hl, hl
            rla
            jr nc, .n
            add hl, de
.n:         dec b
            jr nz, .l
            ret

; HL x DE -> DEHL (32 bits; BC kept): FF2's 16-bit multiply (0F/FC98)
mul16:      push bc
            ld b, h
            ld c, l
            ld hl, 0
            ld a, 16
            push af
            xor a
            ld [fc_t], a                    ; (the product's top 16 bits in fc_t / fc_t + 1)
            ld [fc_t + 1], a
.l:         add hl, hl                      ; product <<= 1 (32 bits: fc_t:HL)
            ld a, [fc_t]
            rla
            ld [fc_t], a
            ld a, [fc_t + 1]
            rla
            ld [fc_t + 1], a
            sla e                           ; next multiplier bit (DE's top)
            rl d
            jr nc, .n
            add hl, bc
            jr nc, .n
            ld a, [fc_t]
            inc a
            ld [fc_t], a
            jr nz, .n
            ld a, [fc_t + 1]
            inc a
            ld [fc_t + 1], a
.n:         pop af
            dec a
            push af
            jr nz, .l
            pop af
            ld a, [fc_t]
            ld e, a
            ld a, [fc_t + 1]
            ld d, a
            pop bc
            ret

; A = entity (0-3 members, 4-11 monsters) -> HL = its battle record (DE kept)
ent:        push de
            cp 4
            jr nc, .m
            ld hl, btl_recs
            jr .x
.m:         sub 4
            ld hl, BM
.x:         swap a                          ; 48 a = 16 a x 3
            ld e, a
            ld d, 0
            add hl, de
            add hl, de
            add hl, de
            pop de
            ret

; A = bit (0-7) -> A = its mask (B kept)
bit_mask:   push bc
            ld b, a
            ld a, 1
            inc b
.l:         dec b
            jr z, .x
            add a, a
            jr .l
.x:         pop bc
            ret
