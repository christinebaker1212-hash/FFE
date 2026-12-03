; reflv.s (CODE10, from the V-Blank: uflush.s uf_vbe, after the OAM): the reflection's tiles made in the
; frame before (refl.s) sent into their set by general-purpose DMA (4 blocks), the set shown from now on; then
; the towns' water step staged in the frame before (wsel.s tw_stage), a DMA per tile. Neither while an H-Blank
; DMA runs (a general one written now would stop it): then the next V-Blank
rf_vbl:     ldh a, [rHDMA5]
            add a, a
            ret nc
            ldh a, [rSVBK]
            ld b, a
            ld a, 1
            ldh [rSVBK], a
            ld a, [rf_pend]
            and a
            jr z, .x
            dec a
            ld [rf_cur], a
            ld c, $80                       ; (set 0: tiles $F8-$FB, set 1: $FC-$FF)
            jr z, .s
            ld c, $C0
.s:         ld a, high(RF_STG)
            ldh [rHDMA1], a
            ld a, low(RF_STG)
            ldh [rHDMA2], a
            ld a, $8F
            ldh [rHDMA3], a
            ld a, c
            ldh [rHDMA4], a
            ld a, 1
            ldh [rVBK], a
            ld a, 3
            ldh [rHDMA5], a
            xor a
            ldh [rVBK], a
            ld [rf_pend], a
.x:         ldh a, [wa_hi]                  ; the towns' water: a step staged, on a town's field, for this
            and a                           ;   map, early enough in the V-Blank
            jr z, .y
            ldh a, [is_world]
            and a
            jr nz, .y
            ld a, [bv_on]
            ld c, a
            ld a, [menu_on]
            or c
            jr nz, .y
            ld a, [M_ENT + 14]
            ld c, a
            ld a, [tw_b]
            cp c
            jr nz, .y
            ld a, [M_ENT + 15]
            ld c, a
            ld a, [tw_o]
            cp c
            jr nz, .y
            ldh a, [rLY]
            cp 150
            jr nc, .y
            xor a
            ldh [rVBK], a
            ld a, [tw_n]
            and a
            jr z, .d
            ld e, a
            ld hl, TW_DST
            ld d, low(TW_STG)
.t:         ld a, high(TW_STG)
            ldh [rHDMA1], a
            ld a, d
            ldh [rHDMA2], a
            ld a, [hl+]
            ldh [rHDMA4], a
            ld a, [hl+]
            ldh [rHDMA3], a
            xor a
            ldh [rHDMA5], a                 ; (one block)
            ld a, d
            add a, 16
            ld d, a
            dec e
            jr nz, .t
.d:         xor a
            ldh [wa_hi], a
.y:         ld a, b
            ldh [rSVBK], a
            ret
