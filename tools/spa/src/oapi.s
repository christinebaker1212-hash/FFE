section bank 0, ospr_end
; ---- the objects' push boxes (spa.asm PushPlrOutOfBox, sub_39BF02 / sub_39BEBF / sub_39BF45 /
; sub_39BF88): an object near the player puts its body box on a list of up to 10 each step, with
; solidity flags (bit 0 top, 1 bottom, 2 left side, 3 right side; mirrored with the object); the
; player's collision scans fall back to the list when the background has nothing in range, and the
; list is cleared after the player's step (sub_39BE0E). A record (11 bytes): x0, x1, y1 (top), y0
; (bottom) (16 bits each), the object (2), the flags.
; Bank-0 services called from object code in another bank give it back (hbank).

PB_N       = 10

; carry: HL < DE (signed); BC kept
cps:        push bc
            ld a, d
            xor $80
            ld b, a
            ld a, h
            xor $80
            ld c, a
            ld a, l
            sub e
            ld a, c
            sbc b
            pop bc
            ret
; the caller's bank back (flags kept)
rbank:      push af
            ldh a, [hbank]
            ldh [cur_rb], a
            ld [MBC5_BANKL], a
            pop af
            ret

; PushPlrOutOfBox for the current object: its body box (+2E) at its position (+12, +16) with its
; flags (+14); A = the solidity flags (pb_add2: B = the box's offset, +2E or +32)
pb_add:     ld b, $2E
pb_add2:    ld c, a
            ld a, b
            ld [pb_box], a
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            ret z
            ld a, [pb_n]
            cp PB_N
            ret nc
            push bc                         ; (the player beyond 64 px of the box's radius either
            dec hl                          ;   way: no record; the box not decoded)
            dec hl
            call hb_rad
            call rbank
            push de
            ld b, d
            ld c, 64
            ld a, $12
            ld de, P_X
            call hb_near
            pop de
            jr nc, .far
            ld b, e
            ld c, 64
            ld a, $16
            ld de, P_Y
            call hb_near
.far:       pop bc
            ret nc
            ldh a, [oz]
            or $14
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld b, [hl]
            bit 7, b                        ; mirrored: left / right sides swap
            jr z, .h
            ld a, c
            and $0C
            jr z, .h
            cp $0C
            jr z, .h
            ld a, c
            xor $0C
            ld c, a
.h:         bit 6, b                        ; flipped: top / bottom swap
            jr z, .v
            ld a, c
            and $03
            jr z, .v
            cp $03
            jr z, .v
            ld a, c
            xor $03
            ld c, a
.v:         ld a, c
            ld [pb_c], a
            ld a, b
            ld [pb_pos + 4], a
            ldh a, [oz]
            or $12
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [pb_pos], a
            ld a, [hl]
            ld [pb_pos + 1], a
            ldh a, [oz]
            or $16
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl+]
            ld [pb_pos + 2], a
            ld a, [hl]
            ld [pb_pos + 3], a
            ld a, [pb_box]
            ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld de, pb_pos
            ld bc, pb_t
            call hb_box
            call rbank
            ret nc
            ld a, [P_X]                     ; the player within 64 px of it
            add a, 64
            ld l, a
            ld a, [P_X + 1]
            adc a, 0
            ld h, a
            ld a, [pb_t]
            ld e, a
            ld a, [pb_t + 1]
            ld d, a
            call cps                        ; X + 64 < x0: no
            ret c
            ld a, [P_X]
            sub 64
            ld e, a
            ld a, [P_X + 1]
            sbc 0
            ld d, a
            ld a, [pb_t + 2]
            ld l, a
            ld a, [pb_t + 3]
            ld h, a
            call cps                        ; x1 < X - 64: no
            ret c
            ld a, [P_Y]
            add a, 64
            ld l, a
            ld a, [P_Y + 1]
            adc a, 0
            ld h, a
            ld a, [pb_t + 4]
            ld e, a
            ld a, [pb_t + 5]
            ld d, a
            call cps                        ; Y + 64 < y0: no
            ret c
            ld a, [P_Y]
            sub 64
            ld e, a
            ld a, [P_Y + 1]
            sbc 0
            ld d, a
            ld a, [pb_t + 6]
            ld l, a
            ld a, [pb_t + 7]
            ld h, a
            call cps                        ; y1 < Y - 64: no
            ret c
            ld a, [pb_n]                    ; the record: x0, x1, y1, y0, object, flags
            ld c, a
            inc a
            ld [pb_n], a
            ld a, c
            add a, a
            ld b, a
            add a, a
            add a, a
            add a, b
            add a, c                        ; 11 n
            ld l, a
            ld h, 0
            ld de, pb_list
            add hl, de
            ld de, pb_t
            ld b, 4
.c4:        ld a, [de]
            ld [hl+], a
            inc de
            dec b
            jr nz, .c4
            ld a, [pb_t + 6]
            ld [hl+], a
            ld a, [pb_t + 7]
            ld [hl+], a
            ld a, [pb_t + 4]
            ld [hl+], a
            ld a, [pb_t + 5]
            ld [hl+], a
            ldh a, [oz]
            ld [hl+], a
            ldh a, [oz + 1]
            ld [hl+], a
            ld a, [pb_c]
            ld [hl], a
            ret

; (the checks, pb_l / pb_r / pb_d / pb_u: plr.s, bank 1)

; ---- small services for the object programs (any bank)
; the object's word at offset A -> HL: og16 (main.s)
; the object's word at offset A <- DE (BC kept)
os16:       ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            inc hl
            ld [hl], d
            ret
; the object's byte at offset A -> A (BC, DE kept)
og8:        ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld a, [hl]
            ret
; the object's byte at offset A <- E (BC, DE kept)
os8:        ld l, a
            ldh a, [oz]
            or l
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld [hl], e
            ret
; the level entry (+2A) -> t_ent (10 bytes)
o_ent:      ldh a, [oz]
      or $2A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ld d, h
            ld e, l
            call ngp_ld
            call ngp_map
            ld de, t_ent
            ld c, 10
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            jp rbank
; the structure (+38) -> t_st (13 bytes)
o_st:       call st_read
            jp rbank
o_anim:     call do_sprite_anim
            jp rbank
; a routine that switches banks (HL), then the caller's bank back
b0_call:    call .j
            jp rbank
.j:         jp hl
o_pal:      call pal_add
            jp rbank
o_touch:    call coll_touch
            jp rbank
pal_ld_r:   call pal_load                   ; (for code in a bank of its own)
            jp rbank
o_atkby:    call coll_atkby
            jp rbank
o_hurt:     call coll_atkhurt
            jp rbank
; Coll_AtkPlr: the object's attack box (+32) on the player's body
o_atkplr:   ld a, $32
            ld c, $2E
            call coll_gen
            jp rbank
o_script:   call set_script
            jp rbank
; a pointer (24 bits) from the original table at B:HL + 4 A -> B:HL
o_ptr4:     add a, a
            add a, a
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         call ngp_map
            call ngp_rd
            ld e, a
            call ngp_rd
            ld d, a
            call ngp_rd
            ld b, a
            ld h, d
            ld l, e
            jp rbank
; a word from the original table at B:HL + 2 A -> HL
o_word2:    add a, a
            add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         call ngp_map
            call ngp_rd
            ld e, a
            call ngp_rd
            ld h, a
            ld l, e
            jp rbank
; DoSineLookup: angle A, radius DE -> HL = cos x r, DE = sin x r (/ 256)
o_sine:     ld [sn_ang], a
            ld a, e
            ld [sn_f], a
            ld a, d
            ld [sn_f + 1], a
            ld hl, sine_far
            ld a, 1
            call far_call
            ld a, [sn_s]
            ld e, a
            ld a, [sn_s + 1]
            ld d, a
            ld a, [sn_c]
            ld l, a
            ld a, [sn_c + 1]
            ld h, a
            ret
; sub_2915B7: the angle of (HL, DE) -> A
o_atan:     ld a, l
            ld [at_x], a
            ld a, h
            ld [at_x + 1], a
            ld a, e
            ld [at_y], a
            ld a, d
            ld [at_y + 1], a
            ld hl, atan
            ld a, 1
            jp far_call
; ConvertToScrPos: the object's position -> o_sx, o_sy (screen)
o_scr:      ld a, $12
            call og16
            ld a, [scam_x]
            ld e, a
            ld a, [scam_x + 1]
            ld d, a
            ld a, l
            sub e
            ld [o_sx], a
            ld a, h
            sbc d
            ld [o_sx + 1], a
            ld a, $16
            call og16
            ld d, h
            ld e, l
            ld a, [scam_y]
            add a, 151
            ld l, a
            ld a, [scam_y + 1]
            adc a, 0
            ld h, a
            ld a, l
            sub e
            ld [o_sy], a
            ld a, h
            sbc d
            ld [o_sy + 1], a
            ret
; AddSpriteObject: sprite DE at (o_sx, o_sy), flags A, GBC palette C
o_putspr:   ld b, a
            ld a, b
            and $18
            ret z
            ld a, [sprq_n]
            cp SPRQ_MAX
            ret nc
            inc a
            ld [sprq_n], a
            dec a
            add a, a
            add a, a
            add a, a
            ld l, a
            ld h, high(SPRQ)
            ld [hl], e
            inc l
            ld [hl], d
            inc l
            ld a, [o_sx]
            ld [hl+], a
            ld d, a
            ld a, [o_sx + 1]
            ld [hl+], a
            ld a, [o_sy]
            ld [hl+], a
            ld e, a
            ld a, [o_sy + 1]
            ld [hl+], a
            ld [hl], b
            inc l
            ld a, c                         ; the palette, the object in bits 3-7 (ospr.s spr_q)
            and 7
            ld c, a
            ldh a, [oi]
            add a, a
            add a, a
            add a, a
            or c
            ld [hl], a
            ; (fall through)
; the object's half move on screen for the picture between two steps (main.s pres_mid), once a step from
; its first request: D, E = that one's screen x, y (low bytes). Record +7A the step's stamp, +7B / +7C
; the position then, +7D / +7E the half move (x, y); +7F set: a part of the boss in the background, which
; shows a V-Blank later (the whole move, less the camera's half). A new object, a jump: as what stands still.
o_hd:       ldh a, [oi]
            cp NOBJ
            ret nc
            ldh a, [oz]
            or $7A
            ld l, a
            ldh a, [oz + 1]
            ld h, a
            ldh a, [fstep]
            cp [hl]
            ret z
            ld b, [hl]
            ld [hl+], a
            ldh a, [fprev]
            cp b
            jr nz, .new
            ld a, d
            sub [hl]
            ld [hl], d
            inc l
            ld b, a
            ld a, e
            sub [hl]
            ld [hl], e
            inc l
            ld c, a                         ; B, C = the moves
            inc l
            inc l
            ld a, [hl]
            dec l
            dec l
            and a
            jr nz, .att
            ld a, b
            add a, 32
            cp 64
            jr nc, .st
            ld a, b
            sra a
            ld b, a
            ld a, c
            add a, 32
            cp 64
            jr nc, .st
            ld a, c
            sra a
            ld [hl], b
            inc l
            ld [hl], a
            ret
.att:       ld a, [ha_x]
            add a, b
            ld [hl+], a
            ld a, [ha_y]
            add a, c
            ld [hl], a
            ret
.new:       ld [hl], d
            inc l
            ld [hl], e
            inc l
.st:        ld a, [hs_x]
            ld [hl+], a
            ld a, [hs_y]
            ld [hl], a
            ret

; 4 bytes of original data at B:HL -> pt_buf (any bank's caller)
ngp_get4:   call ngp_map
            ld de, pt_buf
            ld c, 4
.c:         call ngp_rd
            ld [de], a
            inc de
            dec c
            jr nz, .c
            jp rbank

; AddObjToGblList from an object: program HL (this bank) -> DE the new one (carry: none)
o_new:                                      ; (as the original's, always after its maker: it runs in this step
o_newa:     ldh a, [hbank]                  ;   already; an earlier slot only when no later one is free)
            jp obj_newa


; ---- the puzzle parts (PuzzleMemory: a byte per part, $FF not found, $FE found; WRAM 7 $D000; the
; save keeps it, with the sound driver's task S9)
PUZMEM     = $D000
; SetRNGState HL (0: $1999)
rng_seed:   ld a, h
            or l
            jr nz, .s
            ld hl, $1999
.s:         ld a, l
            ld [rng_s1], a
            ld a, h
            ld [rng_s1 + 1], a
            add hl, hl
            ld a, l
            ld [rng_s2], a
            ld a, h
            ld [rng_s2 + 1], a
            ret
; AdvanceRNG -> HL: s1, s2 = rotl16(s1 + s2), s1 (BC kept)
rng_next:   ld a, [rng_s1]
            ld e, a
            ld a, [rng_s1 + 1]
            ld d, a
            ld a, [rng_s2]
            ld l, a
            ld a, [rng_s2 + 1]
            ld h, a
            add hl, de
            ld a, e
            ld [rng_s2], a
            ld a, d
            ld [rng_s2 + 1], a
            add hl, hl
            jr nc, .n
            inc l
.n:         ld a, l
            ld [rng_s1], a
            ld a, h
            ld [rng_s1 + 1], a
            ret
; after a general DMA's start: until it is done (HDMA5 reads $FF) before VRAM's bank changes (the
; instruction after the HDMA5 write can run before the copy)
dma_wait:   ldh a, [rHDMA5]
            inc a
            jr nz, dma_wait
            ret

; palette id HL: colours equal to one of Sonic's GBC OBJ palettes 0-3 -> carry, A that palette; else HL (and pa_id)
; the lowest id with the same colours (palettes alike share a GBC slot: the four shared ones are few), no carry.
; (bgc.s pal_canon: build.py pal_canon's table)
pal_son:    ld a, l
            ld [pa_id], a
            ld a, h
            ld [pa_id + 1], a
            ld hl, pal_canon
            ld a, 2
            call far_call
            push af
            ld a, [pa_id]
            ld l, a
            ld a, [pa_id + 1]
            ld h, a
            pop af
            ret

oapi_end:

section wram, $C200
pb_n:       ds 1
pb_k:       ds 1
pb_box:     ds 1
pb_c:       ds 1
pb_pos:     ds 5
pb_t:       ds 8
pb_x:       ds 2
pb_y:       ds 2
pb_obj:     ds 2
pb_list:    ds 110
sn_ang:     ds 1
pt_buf:     ds 4
ln_on:      ds 1                            ; (objcc.s ln_get) the GBC palette (4-7) lent to the rings' colours; 0 none
ln_id:      ds 2                            ;   its owners' palette id; bit 15: the power-up's colours ($9B), not the rings' ($1B)
pw_on:      ds 1                            ; (objcc.s pw_main) the power-up object is there
o_sx:       ds 2
o_sy:       ds 2

section wram, $C0F6                 ; (after obj2.s's pn_s; outside the level's RAM, cleared at each load: the
rng_s1:     ds 2                    ;   generator's state lasts the whole game, as the original's)
rng_s2:     ds 2
