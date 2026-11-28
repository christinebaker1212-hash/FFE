; ---- wsel.s (bank CODE13): the world maps' water (water.s): the next list. After a map's load
; (wa_ok 0) the full list of the current step s (WATER_BANK $4010 + 2 s, its bank WATER_BANK +
; [$4090 + s]); else a frame on: every 4 frames the sea's new step s ($4100 + 2 s), 2 frames later
; the rivers' when theirs changes (r = ((s + 2) / 4) & 15: $4180 + 2 r)
wa_sel:     ld a, WATER_BANK
            ldh [wa_bk], a
            ld h, $41
            ldh a, [wa_ok]
            and a
            jr nz, .st
            inc a
            ldh [wa_ok], a
            ldh a, [wa_t]
            rrca
            rrca
            and 63
            ld c, a
            add a, $90
            ld l, a
            ld h, $40
            ld a, WATER_BANK
            call rd_byte
            add a, WATER_BANK
            ldh [wa_bk], a
            ld a, c
            add a, a
            add a, $10
            ld l, a
            ld h, $40
            jr .ptr
.st:        ldh a, [wa_t]
            inc a
            ldh [wa_t], a
            ld b, a
            and 3
            jr z, .sea
            cp 2
            ret nz
            ld a, b
            rrca
            rrca
            add a, 2
            ld c, a
            and 3
            ret nz
            ld a, c
            rrca
            and 30
            add a, $80
            jr .l
.sea:       ld a, b
            rrca
            and 126
.l:         ld l, a
.ptr:       ld a, WATER_BANK
            call rd_byte
            ldh [wa_lo], a
            ld a, WATER_BANK
            call rd_byte
            ldh [wa_hi], a
            ret
