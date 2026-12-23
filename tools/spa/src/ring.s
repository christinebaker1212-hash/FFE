section bank 0, spr_end
; ---- Sonic Pocket Adventure for Game Boy Color: rings. On the NGPC a ring is four plane-1 tiles
; (ids 1-4) animated by rewriting those tiles every 4 game steps (spa.asm DoRingAnimation); a collected
; ring clears its four map entries and sets a bit in a 16 x 16 bitmap that the map drawer checks
; (sub_3986A5, sub_291C85 / sub_291CA3); the player collects at four points around him
; (SomePlrCollChk: (+7, +8), (-7, +8), (+7, -4), (-7, -4)).
; Here a ring cell (a merged cell with a ring tile) shows the current frame (the level's ring bank:
; frames, collected variant); its VRAM slot is kept in RSLOT so every frame step re-uploads them.
; Bitmap: WRAM 5 / 6, bit (y / 16) * (width / 16) + x / 16.

RSLOT      = $D800          ; (WRAM 3) per ring cell: its slot + 1 (2 bytes; 0: none)
RFRM       = $DB00          ; (WRAM 3) per ring cell: the frame its slot has
RPEND      = $DA00          ; (WRAM 3) ring cells to show the next frame (ring_anim)

ring_init:  ld a, [lvl_bank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [$400B]
            ld [lv_ring], a
            ld a, [$4053]
            ld [lv_nring], a
            ld a, [lv_sx]                   ; width / 16 = 2 sx
            ld l, a
            ld a, [lv_sx + 1]
            ld h, a
            add hl, hl
            ld a, l
            ld [rbw], a
            ld a, h
            ld [rbw + 1], a
            xor a
            ld [rings + 1], a
            ld a, [dm_on]                   ; (the title code, scr.s t_code: 50 rings at each start, not in
            and a                           ;   the demo)
            ld a, 0
            jr nz, .r0
            ld a, [ss_emr]
            add a, a
            sbc a                           ; (bit 7: $FF)
            and 50
.r0:        ld [rings], a
            xor a
            ld [ring_fr], a
            ld [ring_t], a
            ld [rp_n], a
            ld a, 5
.b:         ldh [rSVBK], a
            push af
            ld hl, $D000
            ld bc, $1000
            call memclr
            pop af
            inc a
            cp 7
            jr nz, .b
            ld a, 3
            ldh [rSVBK], a
            ld hl, RSLOT
            ld bc, $200
            call memclr
            ld a, 1
            ldh [rSVBK], a
            ret

; the ring number of cell DE -> A ($FF: not a ring); HL kept
ring_k:     push hl
            ld a, [lv_ring]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld h, d
            ld l, e
            add hl, hl
            set 6, h
            ld a, [hl+]
            ld l, [hl]
            inc l
            jr z, .no                       ; ($FFFF)
            pop hl
            ret
.no:        ld a, $FF
            pop hl
            ret

; the bitmap bit of cell (t_wx, t_wy) (8-pixel cells): WRAM bank mapped, HL its byte, A its mask
ring_bit:   ldh a, [t_wy]                   ; (y / 16) x (width / 16) + x / 16
            ld c, a
            ldh a, [t_wy + 1]
            srl a
            rr c                            ; C = row (< 256)
            ld a, [rbw]
            ld e, a
            ld a, [rbw + 1]
            ld d, a
            ld hl, 0
            ld b, 8
.m:         add hl, hl
            sla c
            jr nc, .n
            add hl, de
.n:         dec b
            jr nz, .m
            ldh a, [t_wx]
            ld e, a
            ldh a, [t_wx + 1]
            ld d, a
            srl d
            rr e
            add hl, de                      ; HL = the bit number
            ld a, l
            and 7
            ld b, a
            srl h                           ; HL = the byte
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, h                         ; bank 5 + byte >> 12, $D000 + byte & $FFF
            swap a
            and $0F
            add a, 5
            ldh [rSVBK], a
            ld a, h
            and $0F
            or $D0
            ld h, a
            ld a, 1
            inc b
.s:         dec b
            ret z
            add a, a
            jr .s

; line_put's ring step: cell DE at (t_wx, t_wy) -> DE (the collected variant when collected), t_rk
; = its ring number ($FF: none, or collected)
ring_sub:   ld a, $FF
            ldh [t_rk], a
            call ring_k
            cp $FF
            ret z
            push hl
            push de
            push af
            call ring_bit
            and [hl]
            ld a, 1
            ldh [rSVBK], a
            jr nz, .got
            pop af
            ldh [t_rk], a
            pop de
            pop hl
            ret
.got:       pop af                          ; collected: the variant (ring bank $5000 + 2 k)
            pop de
            ld l, a
            ld h, $28
            add hl, hl                      ; ($5000 + 2 k: k up to 255)
            ld a, [lv_ring]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            pop hl
            ret

; slot_new's ring step: a new slot BC for ring cell t_rk: RSLOT, and the tile from the current frame
; -> A = bank, DE = address (carry clear); not a ring: carry
ring_slot:  ldh a, [t_rk]
            cp 184                          ; (184..: a removable wall's cell, no frames)
            ccf
            ret c
            push bc
            ld l, a
            ld h, 0
            add hl, hl
            ld de, RSLOT
            add hl, de
            ld a, 3
            ldh [rSVBK], a
            inc bc
            ld a, c
            ld [hl+], a
            ld [hl], b
            ldh a, [t_rk]                   ; (its frame: the current one, queued by the caller)
            ld l, a
            ld h, high(RFRM)
            ld a, [ring_fr]
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            pop bc
            ldh a, [t_rk]                   ; $5200 + 64 k + 16 frame
            call ring_src
            and a
            ret
; ring A's frame data -> DE, A = the ring bank
ring_src:   ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, [ring_fr]
            swap a
            add a, l
            ld e, a
            ld a, h
            adc a, $52
            ld d, a
            ld a, [lv_ring]
            ret

; slot_new evicting cell DE from slot BC: a ring cell forgets the slot
ring_evict: call ring_k
            cp $FF
            ret z
            push hl
            ld l, a
            ld h, 0
            add hl, hl
            ld de, RSLOT
            add hl, de
            ld a, 3
            ldh [rSVBK], a
            xor a
            ld [hl+], a
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            pop hl
            ret

ring_mid:
section bank 2, b2_end              ; (ring_anim: game.s calls it by far_call; the fixed bank's room)
; every 4 game steps the next frame: every ring cell with a slot gets it (through the tile queue)
b2_step:    call dm_tick                    ; (bgc.s: the demo's end)
            ld a, [ln_on]                   ; (a palette lent to the rings' colours: still so? objcc.s)
            and a
            jr z, .nl
            ld hl, ln_tick
            ld a, OBJ2B
            call far_call
.nl:
            call bgc_tick                   ; (bgc.s: the level's palette cycles, a step)
ring_anim:  ld hl, ring_t                    ; (each step a quarter of the ring cells looked at:
            inc [hl]                        ;   those with a slot the drawn map uses go on the
            ld a, [hl]                      ;   list; every 4th step the next frame for the list)
            and 3
            ld [ra_q], a
            ld a, [lv_nring]                ; (the level's ring cells only)
            and a
            ret z
            ld [ra_n], a
            ld a, 3
            ldh [rSVBK], a
            ld a, [ra_w]                    ; (the next frame waited a step, ra_late: now, before this step's
            and a                           ;   quarter joins the list)
            jr z, .nw
            xor a
            ld [ra_w], a
            call .adv
.nw:        ld a, [ra_q]                    ; cells q, q + 4, ... (C), RSLOT + 2 q on by 8 (HL)
            ld c, a
            add a, a
            ld l, a
            ld h, high(RSLOT)
            ld a, [ra_n]                    ; B = the cells to look at: (n - 1 - q) / 4 + 1 (none: q past the last)
            dec a
            sub c
            jr c, .sd
            rrca
            rrca
            and $3F
            inc a
            ld b, a
.s:         ld a, [hl+]
            or [hl]
            jr nz, .h
.sn:        ld a, l
            add a, 7
            ld l, a
            jr nc, .s1
            inc h
.s1:        ld a, c
            add a, 4
            ld c, a
            dec b
            jr nz, .s
            jr .sd
.h:         push hl                         ; (a slot: the drawn map uses it? then listed)
            push bc
            ld a, [hl-]
            ld b, a
            ld c, [hl]
            dec bc
            ld a, 2                         ; (only a slot the drawn map uses: the others are
            ldh [rSVBK], a                  ;   brought up to date when they come back, ring_fresh)
            ld hl, SLOT_REF
            add hl, bc
            ld e, [hl]
            ld a, 3
            ldh [rSVBK], a
            pop bc
            ld a, e
            and a
            jr z, .h2
            ld a, [rp_n]
            ld l, a
            ld h, high(RPEND)
            inc a
            ld [rp_n], a
            ld [hl], c
.h2:        pop hl
            jr .sn
.sd:        ld a, [ra_q]
            and a
            jr nz, .x
            ldh a, [vbl_last]               ; the 4th step: the next frame, the list's tiles. A game step that
            ld b, a                         ;   is late already (RA_LATE lines into its second frame) leaves
            ldh a, [vbl_cnt]                ;   them to the next one: the rings turn a step later, in time again
            sub b                           ;   at the frame after
            jr z, .now
            ldh a, [rLY]
            cp 144
            jr nc, .now
            cp RA_LATE
            jr c, .now
            ld a, 1
            ld [ra_w], a
            jr .x
.now:       call .adv
.x:         ld a, 1
            ldh [rSVBK], a
            ret
.adv:       ld a, [ring_fr]
            inc a
            and 3
            ld [ring_fr], a
            ld a, [rp_n]
            and a
            ret z
            ld b, a
            ld hl, RPEND
.u:         ld a, [hl+]
            ldh [t_rk], a
            push hl
            push bc
            ld l, a                         ; (its slot now: it may have gone meanwhile)
            ld h, 0
            add hl, hl
            ld de, RSLOT
            add hl, de
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            ld b, a
            or c
            jr z, .un
            dec bc
            ldh a, [t_rk]                   ; (RFRM: the frame it has)
            ld l, a
            ld h, high(RFRM)
            ld a, [ring_fr]
            ld [hl], a
            ldh a, [t_rk]
            call ring_src
            call tq_add                     ; (slot BC, bank A, address DE; leaves WRAM 1)
            ld a, 3
            ldh [rSVBK], a
.un:        pop bc
            pop hl
            dec b
            jr nz, .u
            xor a
            ld [rp_n], a
            ret
b2_end2:
section bank 0, ring_mid
; ring cell t_rk placed with the slot it has (BC: slot low, attribute): its tile brought up to date
; when the animation went on without it (RFRM); BC, DE, HL kept
ring_fresh: push bc
            push de
            push hl
            ldh a, [t_rk]
            ld l, a
            ld h, high(RFRM)
            ld a, 3
            ldh [rSVBK], a
            ld a, [ring_fr]
            cp [hl]
            jr z, .x
            ld [hl], a
            ld a, b                         ; (the slot: bit 3 of the attribute is its bit 8)
            and 8
            rrca
            rrca
            rrca
            ld b, a
            ldh a, [t_rk]
            call ring_src
            call tq_add
.x:         ld a, 1
            ldh [rSVBK], a
            pop hl
            pop de
            pop bc
            ret

; ---- collecting: the four points (SomePlrCollChk)
ring_coll:  ld a, [death]
            and a
            ret nz
            ld bc, 7
            ld de, 8
            call .pt
            ld bc, -7
            ld de, 8
            call .pt
            ld bc, 7
            ld de, -4
            call .pt
            ld bc, -7
            ld de, -4
.pt:        call cpos                       ; (c_x, c_y = X + BC, Y + DE)
            call wpt
            ret c
            call cell_at                    ; the cell there -> DE (carry: none)
            ret c
            call ring_k
            cp 184                          ; (not a ring, or a wall's cell)
            ret nc
            call ring_bit                   ; collected already?
            ld c, a
            and [hl]
            jr nz, .x
            ld a, c                         ; collect: the bit, the count, the map
            or [hl]
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            ld hl, 1
            call add_rings
            ld hl, $9A                      ; (Ring)
            call snd_play
            call ring_spk
            jr redo4
.x:         ld a, 1
            ldh [rSVBK], a
            ret
; sub_39C924: the sparkle (RingSparkles) on the 16 x 16 the player's centre is in (sub_39CAA3), when
; more than 6 object slots are free (GetRemObjSlots)
ring_spk:   ld a, 4
            ldh [rSVBK], a
            ld hl, OBJS
            ld bc, $80
            ld de, NOBJ << 8
.l:         ld a, [hl+]
            or [hl]
            dec hl
            jr nz, .u
            inc e
.u:         add hl, bc
            dec d
            jr nz, .l
            ld a, e
            cp 7
            jr c, .x
            ld hl, ring_sparkle
            ld a, OBJB
            call obj_new
            jr c, .x
            ld hl, $12
            add hl, de
            ld a, [P_X]
            and $F0
            or 8
            ld [hl+], a
            ld a, [P_X + 1]
            ld [hl], a
            ld hl, $16
            add hl, de
            ld a, [P_Y]
            and $F0
            or 8
            ld [hl+], a
            ld a, [P_Y + 1]
            ld [hl], a
.x:         ld a, 1
            ldh [rSVBK], a
            ret
; the 16 x 16 at point (c_x, c_y): its top-left cell -> t_wx, t_wy; carry: outside the level
wpt:        ldh a, [c_y]                    ; Y >= height: none
            ld e, a
            ldh a, [c_y + 1]
            ld d, a
            ld a, [lv_h]
            ld l, a
            ld a, [lv_h + 1]
            ld h, a
            ld a, e
            sub l
            ld a, d
            sbc h
            ccf
            ret c
            ld a, l                         ; the 16 x 16's top-left cell: x / 8 & ~1,
            sub e                           ;   ((height - 1 - Y) & ~15) / 8
            ld l, a
            ld a, h
            sbc d
            ld h, a
            dec hl
            ld a, l
            and $F0
            ld l, a
            srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            ld a, l
            ldh [t_wy], a
            ld a, h
            ldh [t_wy + 1], a
            ldh a, [c_x]
            ld l, a
            ldh a, [c_x + 1]
            ld h, a
            bit 7, h
            scf
            ret nz
            srl h
            rr l
            srl h
            rr l
            srl h
            rr l
            res 0, l
            ld a, l
            ldh [t_wx], a
            ld a, h
            ldh [t_wx + 1], a
            and a
            ret
; the four cells of the 16 x 16 at (t_wx, t_wy) drawn again
; (queued: rq. The cells are drawn again by rq_run once no copy of the map's mirror is on its way (game.s, after
; the wait in the middle of the step): a mirror cell changed under the H-Blank copy, its tiles done and its
; attributes still to come, showed the old tile in the new colours for a frame: a collected ring's square)
redo4:      ld a, [rq_n]
            cp RQ_N
            call nc, rq_run                 ; (full: the queued ones now)
            ld a, [rq_n]
            ld l, a
            inc a
            ld [rq_n], a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, rq
            add hl, de
            ldh a, [t_wx]
            ld [hl+], a
            ldh a, [t_wx + 1]
            ld [hl+], a
            ldh a, [t_wy]
            ld [hl+], a
            ldh a, [t_wy + 1]
            ld [hl], a
            ret
; the queued squares drawn, when no map copy is running (WRAM 1)
rq_safe:    ld a, [rq_n]
            and a
            ret z
            ld a, [hd_attr]                 ; (its attributes still to start)
            and a
            ret nz
            ldh a, [rHDMA5]
            bit 7, a
            ret z
rq_run:     ld a, [rq_n]
            and a
            ret z
            dec a
            ld [rq_n], a
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, rq
            add hl, de
            ld a, [hl+]
            ldh [t_wx], a
            ld a, [hl+]
            ldh [t_wx + 1], a
            ld a, [hl+]
            ldh [t_wy], a
            ld a, [hl]
            ldh [t_wy + 1], a
            call .four
            jr rq_run
.four:      call row_redo2                  ; (the square: two rows of two cells)
            ldh a, [t_wy]
            add a, 1
            ldh [t_wy], a
            ldh a, [t_wy + 1]
            adc a, 0
            ldh [t_wy + 1], a
; the two cells right from (t_wx, t_wy) drawn again (t_wx, t_wy kept): at once when both are in the drawn region
row_redo2:  ldh a, [t_wx]                   ; dc0 <= x, x + 1 < dc0 + RW
            ld hl, dc0
            sub [hl]
            ld c, a
            ldh a, [t_wx + 1]
            inc hl
            sbc [hl]
            jr nz, .one
            ld a, c
            cp RW - 1
            jr nc, .one
            ld b, 2
            jp cell_redo.row
.one:       call cell_redo                  ; (at the region's edge: each on its own)
            ldh a, [t_wx]
            add a, 1
            ldh [t_wx], a
            ldh a, [t_wx + 1]
            adc a, 0
            ldh [t_wx + 1], a
            call cell_redo
            ldh a, [t_wx]
            sub 1
            ldh [t_wx], a
            ldh a, [t_wx + 1]
            sbc 0
            ldh [t_wx + 1], a
            ret

; ---- the breakable walls' blocks (sub_3986F5 x 4): the 32 x 32 about (HL, DE) removed from plane 1
; (its four 16 x 16 bits set, the cells drawn again); object service (WRAM 4, the caller's bank back)
wall_rm:    push hl
            push de
            call .q                         ; (X, Y)
            pop de
            pop hl
            dec hl
            push hl
            push de
            call .q                         ; (X - 1, Y)
            pop de
            pop hl
            dec de
            push hl
            push de
            call .q                         ; (X - 1, Y - 1)
            pop de
            pop hl
            inc hl
            call .q                         ; (X, Y - 1)
            ld a, 4
            ldh [rSVBK], a
            jp rbank
.q:         call wxy
            call wpt
            ret c
            call ring_bit
            or [hl]
            ld [hl], a
            ld a, 1
            ldh [rSVBK], a
            jr redo4
; sub_291C85: the 16 x 16 at (HL, DE) removed already -> NZ (object service)
wall_chk:   call wxy
            call wpt
            ld a, 0
            jr c, .o
            call ring_bit
            and [hl]
.o:         push af
            ld a, 4
            ldh [rSVBK], a
            pop af
            jp rbank
wxy:        ld a, l
            ldh [c_x], a
            ld a, h
            ldh [c_x + 1], a
            ld a, e
            ldh [c_y], a
            ld a, d
            ldh [c_y + 1], a
            ret

; the cell at (t_wx, t_wy) -> DE; carry: outside the level
cell_at:    ldh a, [t_wy + 1]               ; (rows 0-1023)
            cp 4
            ccf
            ret c
            ld b, a
            ldh a, [t_wy]
            srl b
            rra
            srl b
            rra
            ld c, a
            ldh a, [t_wx]
            ld e, a
            ldh a, [t_wx + 1]
            ld d, a
            srl d
            rr e
            srl d
            rr e
            call blk_ptrc
            ret c
            ldh a, [t_wy]                   ; + 8 (row & 3) + 2 (column & 3)
            and 3
            add a, a
            add a, a
            add a, a
            ld c, a
            ldh a, [t_wx]
            and 3
            add a, a
            add a, c
            add a, l
            ld l, a
            ld a, [hl+]
            ld e, a
            ld d, [hl]
            and a
            ret

; cell (t_wx, t_wy) drawn again when it is in the drawn region (released, then placed: line_put
; finds it collected)
cell_redo:  ldh a, [t_wx]                   ; dc0 <= x < dc0 + RW, dr0 <= y < dr0 + RH
            ld hl, dc0
            sub [hl]
            ld c, a
            ldh a, [t_wx + 1]
            inc hl
            sbc [hl]
            ret nz
            ld a, c
            cp RW
            ret nc
            ld b, 1
.row:       ldh a, [t_wy]                   ; (B cells of the row)
            ld hl, dr0
            sub [hl]
            ld c, a
            ldh a, [t_wy + 1]
            inc hl
            sbc [hl]
            ret nz
            ld a, c
            cp RH
            ret nc
            ldh a, [t_wx]
            ld [vx], a
            ldh a, [t_wx + 1]
            ld [vx + 1], a
            ldh a, [t_wy]
            ld [vy], a
            ldh a, [t_wy + 1]
            ld [vy + 1], a
            ld a, b
            ldh [t_rn], a
            ld a, 1
            call line_out_n
            ldh a, [t_wx]
            push af
            ldh a, [t_wx + 1]
            push af
            ldh a, [t_wy]
            push af
            ldh a, [t_wy + 1]
            push af
            ldh a, [t_rn]
            call fetch_row_n
            ldh a, [t_rn]
            ld b, a
            ld a, 1
            call line_put
            pop af
            ldh [t_wy + 1], a
            pop af
            ldh [t_wy], a
            pop af
            ldh [t_wx + 1], a
            pop af
            ldh [t_wx], a
            ret

; AddRings: HL rings more (0-999); a new hundred: an extra life (not in Chaotic Space)
add_rings:  ld a, [rings]
            ld c, a
            ld a, [rings + 1]
            ld b, a
            push bc
            add hl, bc
            ld de, 1000                     ; at most 999
            ld a, l
            sub e
            ld a, h
            sbc d
            jr c, .s
            ld hl, 999
.s:         ld a, l
            ld [rings], a
            ld a, h
            ld [rings + 1], a
            call .h100
            ld c, a
            pop hl
            call .h100
            cp c
            ret nc
            ld a, [cur_level]               ; (Chaotic Space: level 13)
            add a, LVL_BASE
            cp 13
            ret z
            jp extra_life
.h100:      ld a, 0                         ; HL / 100 -> A
.d:         push af
            ld a, l
            sub 100
            ld l, a
            ld a, h
            sbc 0
            ld h, a
            jr c, .dd
            pop af
            inc a
            jr .d
.dd:        pop af
            ret
; DoExtraLife: one more life (the jingle comes with the sound driver)

ring_end:

section wram, $C0C0
lv_ring:    ds 1
lv_nring:   ds 1
rp_n:       ds 1
ra_q:       ds 1
ra_n:       ds 1
rbw:        ds 2
rings:      ds 2
ring_fr:    ds 1
ring_t:     ds 1
ra_w:       ds 1                            ; (ring_anim: the steps the next frame has waited)

section wram, $C492                 ; (after coll.s's variables; the level's RAM: cleared at each load)
rq_n:       ds 1                            ; (redo4: the squares to draw again, cell x, y: 4 bytes each)
rq:         ds 4 * RQ_N

section hram, $FFE0
t_rk:       ds 1
t_wx:       ds 2
t_wy:       ds 2
t_rn:       ds 1                            ; (cell_redo: the cells of the row)
