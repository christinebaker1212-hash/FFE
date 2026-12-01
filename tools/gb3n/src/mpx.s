; ---- mpx.s (bank CODE15): the MP modes (owner, 2026-12-01). The save's byte $6012 (GS + $12, unused by
; FF3): 0 Classic (FF3's charges), 1 Adjusted (FF3's charges a level, each level's max from the DS remake's
; job tables: ds_mp.py; jobs without one keep FF3's), 2 Modern (one pool a member, $6030 + 2 i (unused by
; FF3), spells costing FF1's Dawn of Souls MP: modern_mp3.py). FF3's own max charges ($6131 + 2 level)
; stay what FF3 makes them in every mode (job changes and level ups as FF3), so a mode can be left
; again: Adjusted's max and Modern's pool max are worked out from them when needed. Data in MPD_BANK:
; $4000 the 56 spell costs ($C8-$FF), $4038 the 8 level weights, $4040 the DS table of each job (32:
; $FF none), $4060 the tables (99 levels x 8, the build's interpolation of the guide's rows).
; (MP_MODE, MP_POOL, MPD_*, mp_*: main.s, assembled before this bank)

; A = member offset, mp_l = level 0-7 -> A = that level's max as the mode has it
mpx_eff:    ldh [mp_m], a
            ld a, [MP_MODE]
            cp 1
            jr nz, mpx_ffmax
            ldh a, [mp_m]                   ; the job's DS table
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl+]
            and $1F
            ld e, a
            ld a, [hl]                      ; (the level byte: level - 1)
            cp 99
            jr c, .lv
            ld a, 98
.lv:        ldh [mp_t], a
            ld a, e
            add a, low(MPD_JOB)
            ld l, a
            ld h, high(MPD_JOB)
            ld a, MPD_BANK
            call rd_byte
            cp $FF
            jr z, mpx_ffmax
            ld de, MPD_TAB                  ; DE = $4060 + 792 index
            and a
            jr z, .t0
            ld b, a
.ti:        ld a, e
            add a, low(99 * 8)
            ld e, a
            ld a, d
            adc a, high(99 * 8)
            ld d, a
            dec b
            jr nz, .ti
.t0:        ldh a, [mp_t]                   ; + 8 level + mp_l
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            ldh a, [mp_l]
            add a, l
            ld l, a
            jr nc, .t1
            inc h
.t1:        add hl, de
            ld a, MPD_BANK
            jp rd_byte
; A = FF3's max for member mp_m, level mp_l
mpx_ffmax:  call mpx_lvadr
            inc l
            ld a, [hl]
            ret
; HL = member mp_m's level mp_l current MP (GS + $130 + m + 2 l; the max at + 1)
mpx_lvadr:  ldh a, [mp_l]
            add a, a
            ld l, a
            ldh a, [mp_m]
            add a, l
            add a, $30
            ld l, a
            ld h, high(GS + $100)
            ret
; HL = member mp_m's pool
mpx_padr:   ldh a, [mp_m]
            rlca
            rlca
            rlca                            ; (offset $40 i -> 2 i)
            add a, low(MP_POOL)
            ld l, a
            ld h, high(MP_POOL)
            ret

; A = member offset -> mp_v = Modern's pool max: FF3's max charges x the level weights, at most 999
mpx_pmax:   ldh [mp_m], a
            xor a
            ldh [mp_v], a
            ldh [mp_v + 1], a
            ldh [mp_l], a
.l:         call mpx_ffmax
            ld c, a                         ; C x the weight -> + mp_v
            ldh a, [mp_l]
            add a, low(MPD_W)
            ld l, a
            ld h, high(MPD_W)
            ld a, MPD_BANK
            call rd_byte
            ld e, a
            call mpx_mul8                   ; HL = C x E
            ldh a, [mp_v]
            add a, l
            ldh [mp_v], a
            ldh a, [mp_v + 1]
            adc a, h
            ldh [mp_v + 1], a
            ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .l
            ldh a, [mp_v + 1]               ; at most 999
            cp high(999)
            jr c, .ok
            jr nz, .cap
            ldh a, [mp_v]
            cp low(999) + 1
            jr c, .ok
.cap:       ld a, low(999)
            ldh [mp_v], a
            ld a, high(999)
            ldh [mp_v + 1], a
.ok:        ret
; C x E -> HL
mpx_mul8:   ld hl, 0
            ld d, 0
            ld b, 8
.l:         srl c
            jr nc, .n
            add hl, de
.n:         sla e
            rl d
            dec b
            jr nz, .l
            ret
; HL / DE -> HL (DE > 0), BC the remainder
mpx_div16:  ld b, h
            ld c, l
            ld hl, 0
            ld a, 16
.l:         push af
            sla c
            rl b
            rl l
            rl h
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .n
            ld a, l
            sub e
            ld l, a
            ld a, h
            sbc d
            ld h, a
            inc c
.n:         pop af
            dec a
            jr nz, .l
            push hl
            ld h, b
            ld l, c
            pop bc
            ret

; A = spell ($C8-$FF) -> A = its Modern cost
mpx_cost:   sub $C8
            add a, low(MPD_COST)
            ld l, a
            ld h, high(MPD_COST)
            ld a, MPD_BANK
            jp rd_byte

; Modern: member mp_m pays spell A: carry when its pool is short (nothing paid)
mpx_spend:  call mpx_cost
            ld c, a
            call mpx_padr
            ld a, [hl+]
            sub c
            ld e, a
            ld a, [hl]
            sbc 0
            ret c
            ld [hl-], a
            ld [hl], e
            and a
            ret
; Modern: carry when member mp_m's pool is short of spell A's cost
mpx_short:  call mpx_cost
            ld c, a
            call mpx_padr
            ld a, [hl+]
            sub c
            ld a, [hl]
            sbc 0
            ret

; A = member offset: every level (and Modern's pool) to its max (an inn, an Elixir, the event $D5)
mpx_fill:   ldh [mp_m], a
            xor a
            ldh [mp_l], a
.l:         ldh a, [mp_m]
            call mpx_eff
            push af
            call mpx_lvadr
            pop af
            ld [hl], a
            ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .l
            ld a, [MP_MODE]
            cp 2
            ret nz
            ldh a, [mp_m]
            call mpx_pmax
            call mpx_padr
            ldh a, [mp_v]
            ld [hl+], a
            ldh a, [mp_v + 1]
            ld [hl], a
            ret
; A = member offset: each level at most its max as the mode has it; Modern: the levels full (the pool
; is what counts), the pool at most its max (after a level up, a job change, a load)
mpx_clamp:  ldh [mp_m], a
            xor a
            ldh [mp_l], a
.l:         ldh a, [mp_m]
            call mpx_eff
            ld c, a
            call mpx_lvadr
            ld a, [MP_MODE]
            cp 2
            jr z, .set
            ld a, [hl]
            cp c
            jr c, .n
.set:       ld [hl], c
.n:         ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .l
            ld a, [MP_MODE]
            cp 2
            ret nz
            ldh a, [mp_m]
            call mpx_pmax
            call mpx_padr
            ld a, [hl+]
            ld c, a
            ld a, [hl-]
            ld b, a
            ldh a, [mp_v]
            sub c
            ldh a, [mp_v + 1]
            sbc b
            ret nc
            ldh a, [mp_v]
            ld [hl+], a
            ldh a, [mp_v + 1]
            ld [hl], a
            ret
; the whole party: mpx_fill / mpx_clamp
mpx_fillall: ld hl, mpx_fill
            jr mpx_all
mpx_clampall: ld hl, mpx_clamp
mpx_all:    xor a
.l:         push af
            push hl
            call .jp
            pop hl
            pop af
            add a, $40
            jr nz, .l
            ret
.jp:        jp hl

; A = the new mode: each member's MP converted in proportion (nothing lost), then the mode set
mpx_mode:   ld b, a
            ld a, [MP_MODE]
            cp b
            ret z
            ld c, a
            ld a, b
            ldh [mp_s], a                   ; (mp_s: the new mode, C the old)
            xor a
.m:         ldh [mp_m], a
            ld a, c
            push bc
            cp 2
            jr z, .fromp
            ldh a, [mp_s]
            cp 2
            jr z, .top
            call .levels                    ; Classic <-> Adjusted: each level cur x new max / old max
            jr .nx
.top:       call .topool                    ; levels -> pool: the charges x the weights
            jr .nx
.fromp:     call .frompool                  ; pool -> levels: each level's max x pool / pool max
.nx:        pop bc
            ldh a, [mp_m]
            add a, $40
            jr nz, .m
            ldh a, [mp_s]
            ld [MP_MODE], a
            xor a
.c:         push af                         ; (and each in range under the new mode)
            call mpx_clamp
            pop af
            add a, $40
            jr nz, .c
            ret
; (old mode C, new mp_s; member mp_m) Classic <-> Adjusted: each level cur x new max / old max, rounded
.levels:    xor a
            ldh [mp_l], a
.lv:        push bc                         ; (C = the old mode)
            ld a, c
            ld [MP_MODE], a
            ldh a, [mp_m]
            call mpx_eff
            push af                         ; (the old max)
            ldh a, [mp_s]
            ld [MP_MODE], a
            ldh a, [mp_m]
            call mpx_eff
            ld c, a                         ; C = the new max
            pop af
            ldh [mp_t], a                   ; mp_t = the old max
            call mpx_lvadr
            ldh a, [mp_t]
            and a
            jr z, .full
            push hl
            ld e, [hl]
            call mpx_mul8                   ; HL = new max x cur
            ldh a, [mp_t]
            srl a
            add a, l
            ld l, a
            jr nc, .r0
            inc h
.r0:        ldh a, [mp_t]
            ld e, a
            ld d, 0
            call mpx_div16
            ld a, l
            pop hl
            ld [hl], a
            jr .lvn
.full:      ld [hl], c                      ; (no old max: the new one, full)
.lvn:       pop bc
            ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .lv
            ret
.topool:    ld a, c
            ld [MP_MODE], a
            xor a
            ldh [mp_v], a
            ldh [mp_v + 1], a
            ldh [mp_l], a
.tp:        call mpx_lvadr
            ld c, [hl]
            ldh a, [mp_l]
            add a, low(MPD_W)
            ld l, a
            ld h, high(MPD_W)
            ld a, MPD_BANK
            push bc
            call rd_byte
            pop bc
            ld e, a
            call mpx_mul8
            ldh a, [mp_v]
            add a, l
            ldh [mp_v], a
            ldh a, [mp_v + 1]
            adc a, h
            ldh [mp_v + 1], a
            ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .tp
            call mpx_padr                   ; (mpx_clamp caps it later)
            ldh a, [mp_v]
            ld [hl+], a
            ldh a, [mp_v + 1]
            ld [hl], a
            ret
.frompool:  ldh a, [mp_m]                   ; f = pool x 64 / pool max (0-64)
            call mpx_pmax
            call mpx_padr
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ldh a, [mp_v]
            ld e, a
            ldh a, [mp_v + 1]
            ld d, a
            or e
            jr z, .f0
            call mpx_div16
            ld a, l
            cp 65
            jr c, .f1
.f0:        ld a, 64
.f1:        ldh [mp_t], a
            ldh a, [mp_s]                   ; levels under the new mode: max x f / 64, rounded
            ld [MP_MODE], a
            xor a
            ldh [mp_l], a
.fp:        ldh a, [mp_m]
            call mpx_eff
            ld c, a
            ldh a, [mp_t]
            ld e, a
            call mpx_mul8
            ld de, 32
            add hl, de
            add hl, hl
            add hl, hl                      ; (/ 64: the high byte after x 4)
            ld a, h
            push af
            call mpx_lvadr
            pop af
            ld [hl], a
            ldh a, [mp_l]
            inc a
            ldh [mp_l], a
            cp 8
            jr nz, .fp
            ret
