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
            call rd_byte
            ld c, a                         ; (never below FF3's own: more forgiving, nothing lost
            call mpx_ffmax                  ;   going to Adjusted)
            cp c
            ret nc
            ld a, c
            ret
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
; a file or suspend point just loaded (FF1's [68]): impossible records mended silently, by FF3's
; limits - a job id past 21 (the Onion Knight), a level past 99, a job level past 99 (its count past
; 99), max HP past 9999, HP past max, Dead with HP left (0), HP 0 but not Dead or Stone (Dead), a
; level's charges past its max (max 99) - then MP within its mode's max (mpx_clampall)
sv_mend:    xor a
.m:         push af                         ; (A = the member's offset, $40 m)
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl]                      ; job
            cp 22
            jr c, .j
            ld [hl], 0
.j:         inc l
            ld a, [hl]                      ; level - 1
            cp 99
            jr c, .lv
            ld [hl], 98
.lv:        ld a, l
            add a, $10 - 1                  ; the job level, its count ($6110 / $6111)
            ld l, a
            call .jl
            ld a, l
            add a, $0E - $11                ; max HP: 9999 at most (HL at the job level's count)
            ld l, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            ld a, c
            sub low(10000)
            ld a, b
            sbc high(10000)
            jr c, .mx
            ld [hl], high(9999)
            dec l
            ld [hl], low(9999)
            inc l
            ld bc, 9999
.mx:        ld a, l
            sub $0F - $0C                   ; HP: max at most
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            ld a, c
            sub e
            ld a, b
            sbc d
            jr nc, .hp
            ld [hl], b
            dec l
            ld [hl], c
            inc l
            ld d, b
            ld e, c
.hp:        ld a, l
            and $C0
            or 2
            ld l, a                         ; (status)
            ld a, d
            or e
            jr z, .h0
            bit 7, [hl]                     ; Dead with HP left: HP 0
            jr z, .mp
            ld a, l
            add a, $0C - 2
            ld l, a
            xor a
            ld [hl+], a
            ld [hl], a
            jr .mp
.h0:        ld a, [hl]                      ; HP 0, not Dead or Stone: Dead
            and $C0
            jr nz, .mp
            set 7, [hl]
.mp:        ld a, l
            and $C0
            or $30
            ld l, a
            ld b, 8
.c:         ld a, [hl+]                     ; a level's charges: max 99, cur at most max
            ld c, a
            ld a, [hl]
            cp 100
            jr c, .c1
            ld a, 99
            ld [hl], a
.c1:        cp c
            jr nc, .c2
            dec l
            ld [hl+], a
.c2:        inc l
            dec b
            jr nz, .c
            pop af                          ; (the job levels of all 22 jobs: $6210 + $40 m + 2 j)
            push af
            or $10
            ld l, a
            inc h
            ld b, 22
.k:         call .jl
            inc l
            dec b
            jr nz, .k
            pop af
            add a, $40
            jr nz, .m
            jp mpx_clampall
.jl:        ld a, [hl]                      ; HL: a job level (99 at most), then its count
            cp 100                          ;   (99 at most); HL at the count
            jr c, .j1
            ld [hl], 99
.j1:        inc l
            ld a, [hl]
            cp 100
            ret c
            ld [hl], 99
            ret
; the whole party: mpx_fill / mpx_clamp
mpx_fillall: ld hl, mpx_fill
            jr mpx_all
mpx_clampall: ld a, [MP_MODE]                ; (a save from before the modes, or a damaged byte:
            cp 3                            ;   Classic)
            jr c, .m
            xor a
            ld [MP_MODE], a
.m:         ld hl, mpx_clamp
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
.f1:        ldh [mp_v], a                   ; (mp_v: mpx_eff uses mp_t)
            ldh a, [mp_s]                   ; levels under the new mode: max x f / 64, rounded
            ld [MP_MODE], a
            xor a
            ldh [mp_l], a
.fp:        ldh a, [mp_m]
            call mpx_eff
            ld c, a
            ldh a, [mp_v]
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

; ---- far_call entries (far_call returns neither A nor flags): mp_m = member offset, mp_s = spell,
; mp_l = level; results in mp_v
mpf_fill:   ldh a, [mp_m]
            jp mpx_fill
mpf_clamp:  ldh a, [mp_m]
            jp mpx_clamp
mpf_spend:  ldh a, [mp_s]                   ; Modern: pay spell mp_s; mp_v = 1 when short (nothing paid)
            call mpx_spend
            ld a, 0
            rla
            ldh [mp_v], a
            ret
mpf_short:  ldh a, [mp_s]                   ; Modern: mp_v = 1 when member mp_m can't pay spell mp_s
            call mpx_short
            ld a, 0
            rla
            ldh [mp_v], a
            ret
mpf_cost:   ldh a, [mp_s]                   ; mp_v = spell mp_s's Modern cost
            call mpx_cost
            ldh [mp_v], a
            ret
mpf_eff:    ldh a, [mp_m]                   ; mp_v = member mp_m's level mp_l max as the mode has it
            call mpx_eff
            ldh [mp_v], a
            ret
mpf_pmax:   ldh a, [mp_m]                   ; mp_v = member mp_m's pool max
            jp mpx_pmax
mpf_mode:   ldh a, [mp_s]                   ; the mode mp_s, the party converted
            jp mpx_mode
; mn_buf = member mp_m's level mp_l as "cur/max" (FF3's charges, Adjusted's max, Modern's pool), 0-ended
mpf_frac:   ld a, [MP_MODE]
            cp 2
            jr z, .pool
            call mpx_lvadr
            ld e, [hl]
            ld d, 0
            push de
            ldh a, [mp_m]
            call mpx_eff
            ld e, a
            ld d, 0
            pop bc
            jr .out
.pool:      call mpx_padr
            ld c, [hl]
            inc hl
            ld b, [hl]
            push bc
            ldh a, [mp_m]
            call mpx_pmax
            ldh a, [mp_v]
            ld e, a
            ldh a, [mp_v + 1]
            ld d, a
            pop bc
.out:       push de                         ; BC = cur, DE = max
            ld hl, mn_buf
            ld d, b
            ld e, c
            call mpx_dec
            ld [hl], $C7
            inc hl
            pop de
            call mpx_dec
            ld [hl], 0
            ret
; DE (< 1000) as digits ($80-) at HL, no leading zeros; HL after them
mpx_dec:    ld b, 0                         ; (B: a digit written)
            ld c, 100
            call .d
            ld c, 10
            call .d
            ld a, e
            add a, $80
            ld [hl+], a
            ret
.d:         ld a, $80 - 1
.l:         inc a
            push af
            ld a, e
            sub c
            ld e, a
            ld a, d
            sbc 0
            ld d, a
            jr c, .u
            pop af
            jr .l
.u:         ld a, e
            add a, c
            ld e, a
            ld a, d
            adc 0
            ld d, a
            pop af
            cp $80
            jr nz, .w
            bit 0, b
            ret z
.w:         ld [hl+], a
            ld b, 1
            ret
