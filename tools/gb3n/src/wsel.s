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

; ---- the towns' water (twater.py; owner, 2026-12-03: FF1's town water): the list of step s = (wa_t / 4) & 63
; (every list draws all the town's water tiles at that step): after a map's load at once, else every 4
; frames. Tables: bank [M_ENT + 14], pointers at $4000 + [M_ENT + 15] + 2 s
wt_sel:     ld a, [M_ENT + 14]
            ldh [wa_bk], a
            ldh a, [wa_ok]
            and a
            jr nz, .st
            inc a
            ldh [wa_ok], a
            xor a                           ; (after a map's load the tiles are as drawn, which is
            ldh [wa_t], a                   ;   step 0 of every picture: start there, nothing jumps)
            jr .go
.st:        ldh a, [wa_t]
            inc a
            ldh [wa_t], a
            ld b, a
            and 3
            ret nz
            ld a, b
.go:        call wt_ptr
            ldh a, [wa_lo]
            ld l, a
            ldh a, [wa_hi]
            ld h, a
; the list at HL staged in WRAM 1 (its tiles at TW_STG, aligned for the DMA; their addresses at TW_DST), then
; wa_hi = 1: sent by the next V-Blank (reflv.s tw_vbl, early in the handler: a whole step in one V-Blank - copied
; after the handler, from lines 146-150, a step of 5 tiles ran out of the V-Blank and showed split over two frames)
tw_stage:   xor a
            ld [tw_n], a
.r:         ld a, [tw_n]
            add a, a
            add a, low(TW_DST)
            ld e, a
            ld d, high(TW_DST)
            ld bc, 2
            ldh a, [wa_bk]
            call rd_copy                    ; (the address + 1; 0: the end)
            dec de
            ld a, [de]
            ld b, a
            dec de
            ld a, [de]
            or b
            jr z, .dn
            ld a, [de]
            dec a
            ld [de], a
            ld a, [tw_n]
            swap a
            add a, low(TW_STG)
            ld e, a
            ld d, high(TW_STG)
            ld bc, 16
            ldh a, [wa_bk]
            call rd_copy
            ld a, [tw_n]
            inc a
            ld [tw_n], a
            cp TW_MAX
            jr c, .r
.dn:        ld a, [M_ENT + 14]              ; (the map it is for: tw_vbl sends it only there)
            ld [tw_b], a
            ld a, [M_ENT + 15]
            ld [tw_o], a
            ld a, 1
            ldh [wa_hi], a
            ret

wt_ptr:     rrca                            ; (A = wa_t: the list of step (wa_t / 4) & 63 -> wa_lo / wa_hi)
            rrca
            and 63
            add a, a
            ld b, a
            ld a, [M_ENT + 15]
            add a, b
            ld l, a
            ld h, $40
            ldh a, [wa_bk]
            call rd_byte
            ldh [wa_lo], a
            ldh a, [wa_bk]
            call rd_byte
            ldh [wa_hi], a
            ret

; (ui.s u_closeb, the screen black) the town's water at the current step at once, a record at a time: into
; WRAM (RF_REC), then two bytes in each line's H-Blank (not by H-Blank DMA: its source must be 16-byte
; aligned, a record's bytes are not). The menu's pool covered some of its tiles and the field's reload drew
; them as step 0, the others kept theirs - now all alike before the field fades in (by the V-Blanks alone:
; after its fade, ~20 frames)
wt_now:     ld a, [M_ENT + 14]
            and a
            ret z
            ldh [wa_bk], a
            ld a, 1
            ldh [wa_ok], a
            ldh a, [wa_t]
            call wt_ptr
            ld l, a
            ldh a, [wa_lo]
            ld h, l
            ld l, a
            xor a
            ldh [wa_hi], a                  ; (nothing left for wa_cp)
            ld [rVBK], a
.r:         ld de, RF_REC                   ; a record: the address (+ 1), 16 bytes
            ld bc, 18
            ldh a, [wa_bk]
            call rd_copy
            push hl
            ld hl, RF_REC
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            or e
            jr z, .x
            dec e
            ld b, 8
.l:         ldh a, [rLCDC]
            add a, a
            jr nc, .c
            di
.w3:        ldh a, [rSTAT]                  ; (a line's drawing, then its H-Blank's start)
            and 3
            cp 3
            jr nz, .w3
.w0:        ldh a, [rSTAT]
            and 3
            jr nz, .w0
.c:         ld a, [hl+]
            ld [de], a
            inc de
            ld a, [hl+]
            ld [de], a
            inc de
            ei
            dec b
            jr nz, .l
            pop hl
            jr .r
.x:         pop hl
            ret
