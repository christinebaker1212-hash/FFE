; FF2 native engine: Equip (bank 1). Our own code, FF2's rules from its equip menu (0E/B015-B1A9):
; slots in FF2's order (right hand $611C, head $6119, arms $611B, left hand $611D, body $611A, items
; $611E / $611F); an item fits a slot by FF2's ranges (hands $31-$6F, head $70-$79, arms $8E-$97,
; body $7A-$8D; item slots $0E-$2F, $31-$6F, $98-$BF), a bow ($68+) only with the other hand empty;
; equipping swaps the item with its bag slot (an empty bag slot unequips), then the values are worked
; out again (eq_menu). The list shows only the items that fit, and an empty bag slot to unequip into.
; Left / right: the next / previous member.

EQ_SLOTS   = 7

section wram, $D680
eq_mk:      ds 1            ; member
eq_cur:     ds 1            ; slot under the hand (kept)
eq_n:       ds 1            ; items in the list
eq_lc:      ds 1            ; list hand
eq_list:    ds 33           ; bag slots in the list
eq_slot:    ds 1            ; record offset of the chosen slot

section bank 1, $7600
; A = member: Equip until B
equip_run:  ld [eq_mk], a
.draw:      call eqs_draw
.loop:      call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, b
            and PAD_LEFT | PAD_RIGHT
            jr z, .ud
            ld a, [eq_mk]
            bit 4, b
            jr z, .pv
            call next_member
            jr .mk
.pv:        call prev_member
.mk:        ld [eq_mk], a
            jr .draw
.ud:        ld a, [eq_cur]
            bit 7, b
            jr z, .nd
            inc a
            cp EQ_SLOTS
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, EQ_SLOTS - 1
.nu:        ld [eq_cur], a
            call eqs_hand
            jr .loop
.a:         call eq_choose
            jr .draw

eqs_hand:   ld a, [eq_cur]                  ; slot rows 7 + k
            add a, 7
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 0
            jp hand_at

; record offsets of the slots, FF2's order (0E/B199)
eq_offs:    db $1C, $19, $1B, $1D, $1A, $1E, $1F
; FF2's ranges for slots 0-4 (0E/B1A1 / B1A9)
eqr_lo:     db $31, $70, $8E, $31, $7A
eqr_hi:     db $70, $7A, $98, $70, $8E

; the header (portrait, name, HP, MP; Attack and Defense), the slots: label, item
eqs_draw:   call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 6
            call win
            ld b, 0
            ld c, 6
            ld d, 20
            ld e, 12
            call win
            ld a, [eq_mk]
            ld [st_k], a
            call mem_hdr
            ld hl, eq_ttl
            ld b, 150
            ld c, 1
            ld a, S_GOLD | S_RIGHT
            call tx
            ld hl, eq_att                   ; Attack / Defense ($6118, $6129)
            ld b, 100
            ld c, 2
            ld a, S_DIM | S_COND
            call tx
            ld b, 100
            ld c, 3
            ld a, S_DIM | S_COND
            call tx
            ld a, [eq_mk]
            call rec_k
            push hl
            ld de, $18
            add hl, de
            ld l, [hl]
            ld h, 0
            ld b, 150
            ld c, 2
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            pop hl
            ld de, $29
            add hl, de
            ld l, [hl]
            ld h, 0
            ld b, 150
            ld c, 3
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_num
            ld hl, eq_lbls                  ; slot labels and the items, rows 7-13
            ld c, 7
            xor a
            ld [eq_slot], a
.s:         ld b, 16
            ld a, S_DIM | S_COND
            push bc
            call tx                         ; (HL past the label)
            pop bc
            push hl
            push bc
            ld a, [eq_mk]
            call rec_k
            ld a, [eq_slot]
            ld e, a
            ld d, 0
            push hl
            ld hl, eq_offs
            add hl, de
            ld e, [hl]
            pop hl
            add hl, de
            ld a, [hl]
            pop bc
            push bc
            and a
            jr z, .em
            cp $30                          ; (bare hands: nothing shown)
            jr z, .em
            ld b, 64
            ld d, S_WHITE | S_COND
            call tx_name
.em:        pop bc
            pop hl
            inc c
            ld a, [eq_slot]
            inc a
            ld [eq_slot], a
            cp EQ_SLOTS
            jr nz, .s
            call scr_show
            jp eqs_hand

; the list of items that fit slot eq_cur (window rows 8-17, 8 a page), then the swap
eq_choose:  call eq_build
            ld a, [eq_n]
            and a
            ret z
            xor a
            ld [eq_lc], a
            call eql_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [eq_n]
            ld c, a
            ld a, [eq_lc]
            bit 7, b
            jr z, .nd
            inc a
            cp c
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, c
            dec a
.nu:        ld b, a
            ld a, [eq_lc]
            xor b
            and $F8                         ; (another page of 7: redraw)
            ld a, b
            ld [eq_lc], a
            jr z, .h
            call eql_draw
            jr .l
.h:         call eql_hand
            jr .l
.a:         ld a, [eq_lc]                   ; swap: bag slot <-> the equipment slot
            ld e, a
            ld d, 0
            ld hl, eq_list
            add hl, de
            ld a, [hl]
            call inv_ptr
            push hl
            call eq_slotp
            pop de
            ld a, [de]
            ld b, [hl]
            ld [hl], a
            ld a, b
            ld [de], a
            ld a, [eq_mk]
            jp eq_menu

; HL = the chosen equipment slot of the member
eq_slotp:   ld a, [eq_cur]
            ld e, a
            ld d, 0
            ld hl, eq_offs
            add hl, de
            ld e, [hl]
            ld a, [eq_mk]
            call rec_k
            add hl, de
            ret

; eq_list / eq_n: bag slots whose item fits slot eq_cur, then one empty bag slot (to unequip)
eq_build:   xor a
            ld [eq_n], a
            ld c, 0
.l:         ld a, c
            call inv_ptr
            ld a, [hl]
            and a
            jr z, .nx
            call eq_fits
            jr c, .nx
            call .add
.nx:        inc c
            ld a, c
            cp 32
            jr nz, .l
            call eq_slotp                   ; something equipped (not bare hands): an empty slot
            ld a, [hl]
            and a
            ret z
            cp $30
            ret z
            ld c, 0
.e:         ld a, c
            call inv_ptr
            ld a, [hl]
            and a
            jr z, .add
            inc c
            ld a, c
            cp 32
            jr nz, .e
            ret
.add:       ld a, [eq_n]
            ld e, a
            ld d, 0
            ld hl, eq_list
            add hl, de
            ld [hl], c
            inc a
            ld [eq_n], a
            ret

; A = item: carry unless it fits slot eq_cur of member eq_mk (keeps C)
eq_fits:    ld b, a
            ld a, [eq_cur]
            cp 5
            jr nc, .item
            ld e, a
            ld d, 0
            ld hl, eqr_lo
            add hl, de
            ld a, b
            cp [hl]
            jr c, .no
            ld hl, eqr_hi
            add hl, de
            cp [hl]
            jr nc, .no
            ld a, e                         ; hands: FF2's bow rule (0E/B160)
            and a
            jr z, .hand
            cp 3
            jr nz, .ok
.hand:      push bc
            ld a, [eq_mk]
            call rec_k
            ld de, $1C
            add hl, de
            ld a, [eq_cur]                  ; the other hand: left for the right, right for the left
            and a
            jr nz, .rt
            inc hl
            jr .oh
.rt:        nop
.oh:        ld a, [hl]
            pop bc
            and a
            jr z, .ok
            cp $30
            jr z, .ok
            cp $68
            jr nc, .no
            ld a, b
            cp $68
            jr nc, .no
.ok:        and a
            ret
.no:        scf
            ret
.item:      ld a, b                         ; item slots (0E/B146)
            cp $0E
            jr c, .no
            cp $30
            jr c, .ok
            jr z, .no
            cp $70
            jr c, .ok
            cp $98
            jr c, .no
            cp $C0
            jr nc, .no
            jr .ok

; the list window (rows 8-17), the page of eq_lc (over the slots: an update in place)
eql_draw:   ld b, 0
            ld c, 8
            ld d, 20
            ld e, 10
            call win
            ld a, [eq_lc]
            and $F8
            ld [tmp + 2], a
            ld c, 9
.r:         ld a, [eq_n]
            ld b, a
            ld a, [tmp + 2]
            cp b
            jr nc, .sh
            push bc
            ld e, a
            ld d, 0
            ld hl, eq_list
            add hl, de
            ld a, [hl]
            call inv_ptr
            ld a, [hl]
            pop bc
            push bc
            and a
            jr z, .rm
            ld b, 16
            ld d, S_WHITE
            call tx_name
            jr .nx
.rm:        ld hl, eq_rem
            ld b, 16
            ld a, S_DIM
            call tx
.nx:        pop bc
            ld hl, tmp + 2
            inc [hl]
            inc c
            ld a, c
            cp 17
            jr c, .r
.sh:        ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call scr_show
            ; fall through
eql_hand:   ld a, [eq_lc]
            and 7
            add a, 9
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 0
            jp hand_at

eq_ttl:     db @"Equip", 0
eq_att:     db @"Attack", 0
            db @"Defense", 0
eq_lbls:    db @"Right hand", 0
            db @"Head", 0
            db @"Arms", 0
            db @"Left hand", 0
            db @"Body", 0
            db @"Item", 0
            db @"Item", 0
eq_rem:     db @"(empty)", 0
