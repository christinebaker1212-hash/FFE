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
eq_n:       ds 1            ; items in the list
eq_lc:      ds 1            ; list hand
eq_list:    ds 33           ; bag slots in the list
eq_slot:    ds 1            ; record offset of the chosen slot
eq_sv:      ds 4            ; the display list as eq_choose found it (dl_n, heap_p, wl_n): each list
                            ;   drawing (a page, after a description) starts again from there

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
            bit 3, b                        ; START: Optimize (FF1's, FF2's values; SELECT until
            jr z, .nst                      ;   the owner asked for descriptions there, 2026-12-03)
            call eq_opt
            ld a, 2                         ; (in place)
            ld [scr_quiet], a
            jr .draw
.nst:       bit 2, b                        ; SELECT: the equipped item's description (owner,
            jr z, .ns                       ;   2026-12-03; an empty slot: the error sound)
            call eq_slotp
            ld a, [hl]
            and a
            jr z, .se
            cp $30                          ; (bare hands)
            jr z, .se
            call it_desc
            jr z, .loop
            jr .draw
.se:        call snd_err
            jr .loop
.ns:        ld a, b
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
            ld a, 2                         ; (back from the list in place: the Equip screen fades only
            ld [scr_quiet], a               ;   coming in, going out and to another member; owner,
            jr .draw                        ;   2026-12-03)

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
            ld hl, eq_sel                   ; (START: Optimize)
            ld b, 150
            ld c, 4
            ld a, S_DIM | S_COND | S_RIGHT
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
            ld a, [dl_n]
            ld [eq_sv], a
            ld a, [heap_p]
            ld [eq_sv + 1], a
            ld a, [heap_p + 1]
            ld [eq_sv + 2], a
            ld a, [wl_n]
            ld [eq_sv + 3], a
            call eql_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            bit 2, b                        ; SELECT: the item's description (the list again after)
            jr nz, .ds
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
.ds:        ld a, [eq_lc]
            ld e, a
            ld d, 0
            ld hl, eq_list
            add hl, de
            ld a, [hl]
            call inv_ptr
            ld a, [hl]
            and a
            jr z, .l
            call it_desc
            jr z, .l
            call eql_draw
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
eql_draw:   ld a, [eq_sv]                   ; (from the display list eq_choose found: no texts
            ld [dl_n], a                    ;   piling up on the heap page after page)
            ld a, [eq_sv + 1]
            ld [heap_p], a
            ld a, [eq_sv + 2]
            ld [heap_p + 1], a
            ld a, [eq_sv + 3]
            ld [wl_n], a
            ld b, 0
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

eq_sel:     db @"START Optimize", 0
; ---- Optimize (FF1's convenience, FF2's rules decide): member eq_mk's slots filled from the bag by
; FF2's own values (eq_menu): the right hand the weapon of the worn one's skill with the most Attack
; (FF2's weapon skills grow by use; a bow only for a bow, as it takes both hands), then the left hand
; (shields, beside a one-handed weapon), head, body and arms the piece with the most Defense + Evasion %
; (FF2's armour weight lowers evasion, so the heaviest piece is not always best); a tie keeps what is
; worn. An item leaves the bag for its slot and the worn one takes its place in the bag.
eq_opt:     ld a, $1C                       ; right hand: the worn weapon's skill (FF2's skills grow
            ld [eq_slot], a                 ;   by use: Optimize keeps the kind of weapon); a bow
            call .rp                        ;   only for a bow; bare hands: any one-handed weapon
            ld a, [hl]
            ld e, $FF
            ld b, $3A
            ld c, $68
            cp $3A
            jr c, .rh
            push af
            call .wtype
            ld e, a
            pop af
            cp $68
            jr c, .rh
            ld b, $68
            ld c, $70
.rh:        ld a, e
            ld [eq_list + 3], a
            ld a, $1C
            call .slot
            ld a, $FF
            ld [eq_list + 3], a
            ld a, $1D                       ; left hand: shields $31-$39 (with a one-handed weapon)
            ld b, $31
            ld c, $3A
            call .slot
            ld a, $19                       ; head $70-$79
            ld b, $70
            ld c, $7A
            call .slot
            ld a, $1A                       ; body $7A-$8D
            ld b, $7A
            ld c, $8E
            call .slot
            ld a, $1B                       ; arms $8E-$97
            ld b, $8E
            ld c, $98
            call .slot
            ld a, SFX_OK
            ld [sfx_req], a
            ld a, [eq_mk]
            jp eq_menu
; slot A (record 1 offset), items B .. C - 1: the best bag item swapped in (if better than the worn)
.slot:      ld [eq_slot], a
            ld a, b
            ld [eq_lc], a                   ; (the range: eq_lc .. eq_n - 1 for the moment)
            ld a, c
            ld [eq_n], a
            ld a, [eq_slot]                 ; the left hand: a shield or nothing, beside a one-handed
            cp $1D                          ;   weapon or none (a bow keeps it free; a second weapon
            jr nz, .go                      ;   held there stays: FF2's two-weapon fighting)
            call .rp
            ld a, [hl]
            cp $3A
            ret nc
            dec hl                          ; (the right hand's item)
            ld a, [hl]
            cp $68
            jr c, .go
            cp $70
            ret c
.go:        call .score                     ; the worn piece's score
            ld [eq_list], a                 ; best score
            ld a, $FF
            ld [eq_list + 1], a             ; best bag slot ($FF: the worn)
            xor a
.b:         ld [eq_list + 2], a             ; bag slot i
            ld hl, save_page + $60
            add a, l
            ld l, a
            jr nc, .b1
            inc h
.b1:        ld a, [hl]
            ld e, a
            ld a, [eq_lc]
            dec a
            cp e
            jr nc, .nx
            ld a, [eq_n]
            dec a
            cp e
            jr c, .nx
            ld a, [eq_list + 3]             ; (the right hand: the same skill only)
            cp $FF
            jr z, .ty
            ld d, a
            ld a, e
            call .wtype
            cp d
            jr nz, .nx
.ty:        call .swap                      ; try it
            call .score
            ld e, a
            call .swap                      ; back
            ld a, [eq_list]
            cp e
            jr nc, .nx
            ld a, e
            ld [eq_list], a
            ld a, [eq_list + 2]
            ld [eq_list + 1], a
.nx:        ld a, [eq_list + 2]
            inc a
            cp 32
            jr nz, .b
            ld a, [eq_list + 1]             ; the best: in for good
            cp $FF
            jr z, .x
            ld [eq_list + 2], a
            call .swap
.x:         ld a, [eq_mk]
            jp eq_menu
; A = a weapon item -> A = its skill (FF2's weapon entry byte 0)
.wtype:     push hl
            push de
            sub $30
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de                      ; 9 (item - $30)
            ld de, PR_WEAPON
            add hl, de
            ld a, PROP_BANK
            call far_byte
            pop de
            pop hl
            ret
; HL = the slot in member eq_mk's record 1
.rp:        ld a, [eq_mk]
            call rec_k
            ld a, [eq_slot]
            add a, l
            ld l, a
            ret nc
            inc h
            ret
; the slot's item <-> bag slot eq_list + 2
.swap:      call .rp
            push hl
            ld a, [eq_list + 2]
            ld hl, save_page + $60
            add a, l
            ld l, a
            jr nc, .s1
            inc h
.s1:        pop de
            ld a, [de]
            ld b, [hl]
            ld [hl], a
            ld a, b
            ld [de], a
            ret
; -> A = the member's score for the slot: Attack (right hand) or Defense + Evasion % (capped 255)
.score:     ld a, [eq_mk]
            call eq_menu
            ld a, [eq_mk]
            call rec_k
            ld a, [eq_slot]
            cp $1C
            jr nz, .ar
            ld de, $18
            add hl, de
            ld a, [hl]
            ret
.ar:        ld de, $29
            add hl, de
            ld a, [hl+]
            inc hl
            add a, [hl]
            ret nc
            ld a, 255
            ret
