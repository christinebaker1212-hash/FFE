; FF2 native engine: shops, the inn, the statue, the ferries (bank 1). Our own code from what FF2's
; 0E/8ED0 and the routines it calls do: FF2's shop lists (0E/8380: four items and price indices),
; prices (0E/8000), gil rules (0E/9081 take, 0F/EFCF give), the inn's cost (HP lacking / 4 + MP
; lacking, 0E/8D13). The mock-up design: the keeper's words in the bottom window, the choice window
; over the map, the lists in the bottom window with the party's gil.

section wram, $D4C0
sh_id:      ds 1            ; the shop (FF2's $A0 & $1F)
sh_list:    ds 16           ; its data (FF2's $7B00)
sh_k:       ds 1            ; the entry under the hand
sh_amt:     ds 2            ; an amount (FF2's $61 / $62)
section wram, $D4AC          ; (the comparison and Equip it now: FF1's shop preview, FF2's values)
sh_item:    ds 1            ; the item compared
sh_mk:      ds 1            ; the member under the hand
sh_slt:     ds 1            ; its record slot (record 1 + $19-$1D)
sh_old:     ds 1            ; the slot's item before (0 none)
sh_old2:    ds 1            ;   and the left hand's (a bow)
sh_cv:      ds 4            ; first value now, with it, second value now, with it
sh_q:       ds 1            ; how many (consumables)
sh_qm:      ds 1            ;   at most (free bag slots, the gil)
sh_tot:     ds 3            ;   their price

section bank SHOP_BANK, $4000      ; (its own bank: bank 1 was full; bank 1's routines by FAR)
shop_go:    xor a
            ld [t_ev], a
            ld a, [t_npc]
; ---- A = the keeper (FF2's people $C0-$DF)
shop_run:   cp $E0
            ret nc                          ; ($E0 on: nothing, 0E/8ED0)
            cp $DC
            jr c, shop_items
            jr nz, .n1
            jp ferry_ship
.n1:        cp $DD
            jp z, ferry_air
            cp $DE
            jp z, inn_run
            jp statue_run

shop_items: and $1F
            call sh_load
            ld c, $05                       ; "Welcome. How may I help you?"
            call sys_msg
.ch:        ld hl, sh_words
            ld b, 3
            xor a
            FAR UI_BANK, ov_menu
            and a
            jr z, .buy
            dec a
            jr nz, .end
            call sh_sell
            jr .ch
.buy:       call sh_buy
            jr .ch
.end:       FAR UI_BANK, ov_hide
            ld c, $10                       ; "Please come again!"
            jp sys_msg

; the shop's 16 bytes (0E/8E9B: the table at 0E/8380 + 8 id) -> sh_list
sh_load:    add a, a
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, FD_SHOP
            add hl, de
            ld de, sh_list
            ld bc, 16
            ld a, FD_BANK
            jp far_copy

; ---- buy (0E/8F3F): the bag full -> $08; the list; A: the party with it, OK to buy? (consumables: how
; many), the price taken, the item first in the bag; Equip it / Learn it now?, "Thank you", the list again
sh_buy:     ld hl, save_page + $60
            ld b, 32
.f:         ld a, [hl+]
            and a
            jr z, .room
            dec b
            jr nz, .f
            ld c, $08
            jp sys_msg
.room:      xor a
            ld [sh_k], a
.draw:      call sh_bdraw
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            bit 2, a                        ; SELECT: the item's description
            jr nz, .cmp
            ld b, a
            ld a, [sh_k]
            bit 6, b
            jr z, .nu
            dec a
            and 3
.nu:        bit 7, b
            jr z, .nd
            inc a
            and 3
.nd:        ld hl, sh_k
            cp [hl]
            jr z, .l
            ld [hl], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            call sh_bhand
            jr .l
.b:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ret
.cmp:       call sh_kitem                   ; SELECT: the item's description
            call sh_desc
            jp z, .l
            jp .draw
.a:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ld a, [sh_k]
            add a, a
            ld e, a
            ld d, 0
            ld hl, sh_list + 1
            add hl, de
            ld a, [hl-]                     ; the price index
            ld c, a
            ld b, [hl]                      ; the item
            ld a, b
            ld [sh_item], a
            ld a, 1
            ld [sh_q], a
            ld a, b                         ; consumables: how many (FF1's rule; FF2's bag holds one
            cp $31                          ;   per slot, so free slots and the gil set the most)
            jr nc, .one
            push bc
            ld a, c
            call sh_qty
            pop bc
            and a
            jp z, .draw
            jr .pay
.one:       push bc                         ; (the bag full since: FF2's message)
            call sh_free
            pop bc
            jr nc, .ok1
            ld c, $08
            call sys_msg
            jp .draw
.ok1:       push bc                         ; the party with it (books: who can learn it), OK to buy?
            ld a, [sh_item]
            cp $98
            jr c, .oe
            ld a, 2
            call sh_bdraw2
            jr .oq
.oe:        ld a, 2
            call sh_cdraw
.oq:        ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            pop bc
            and a
            jp nz, .draw
.pay:       push bc
            ld a, c
            call price
            call gil_take
            pop bc
            jr nc, .paid
            ld c, $07                       ; "not enough money"
            call sys_msg
            jp .draw
.paid:      push bc
            call .put1
            pop bc
            ld hl, sh_q
            dec [hl]
            jr nz, .pay
            ld a, b
            ld [sh_item], a
            cp $98                          ; spell books: Learn it now?
            jr c, .ne
            call sh_learn
            jr .ty
.ne:        call sh_eqok                    ; weapons and armour: Equip it now? (FF1's rule)
            call nc, sh_offer
.ty:        ld c, $09                       ; "Thank you very much. Anything else?", then the list
            call sys_msg
            jp .draw
.put1:      ld hl, save_page + $7F          ; the bag down one to its first empty slot, the item
            ld de, save_page + $60          ;   first (0E/90C4)
            push bc
.fe:        ld a, [de]
            and a
            jr z, .sh
            inc de
            jr .fe
.sh:        ld a, e
            cp low(save_page + $60)
            jr z, .put
            dec de
            ld a, [de]
            inc de
            ld [de], a
            dec de
            jr .sh
.put:       pop bc
            ld a, b
            ld [save_page + $60], a
            ret

; the buy list: four items, their prices right, the party's gil below
sh_bdraw:   FAR UI_BANK, dlg_begin
            ld b, 0
.e:         push bc
            ld a, b
            add a, a
            ld e, a
            ld d, 0
            ld hl, sh_list
            add hl, de
            ld a, [hl+]
            push hl
            push af
            ld a, b
            add a, DLG_TOP
            ld c, a
            ld b, 12
            pop af
            ld d, S_WHITE | S_COND
            FAR UI_BANK, tx_name
            pop hl
            ld a, [hl]
            call price
            ld hl, sh_amt
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop bc
            push bc
            ld a, b
            add a, DLG_TOP
            ld c, a
            ld b, 150
            ld a, S_WHITE | S_COND | S_RIGHT
            FAR UI_BANK, tx_num
            pop bc
            inc b
            ld a, b
            cp 4
            jr nz, .e
            call sh_gil
            FAR UI_BANK, dlg_render
            ; fall through
sh_bhand:   ld a, [sh_k]
            add a, DLG_TOP
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 12 - 17
            FAR UI_BANK, dhand
            ret
; the party's gil on the window's last row: "Gil" and the amount
sh_gil:     ld hl, s_gil
            ld b, 100
            ld c, DLG_TOP + 4
            ld a, S_DIM | S_COND
            FAR UI_BANK, tx
            ld hl, save_page + $1C
            ld b, 150
            ld c, DLG_TOP + 4
            ld a, S_GOLD | S_COND | S_RIGHT
            FAR UI_BANK, tx_num24
            ret

; ---- sell (0E/8F98): the bag's list; key items refused; the price asked, Yes / No
sh_sell:    ld c, $0A                       ; "What will you sell me?"
            call sys_msg
            ld a, 1
            call tk_lfill
            ld a, [tk_n]
            and a
            ret z
            xor a
            ld [tk_k], a
            ld [tk_top], a
.draw:      FAR UI_BANK, tk_ldraw
.l:         call tk_lmove
            jr c, .l
            and a
            jr z, .b
            cp 2
            jr nz, .ia
            ld a, [tk_k]                    ; SELECT: the item's description
            ld e, a
            ld d, 0
            ld hl, tk_list
            add hl, de
            ld a, [hl]
            call sh_desc
            jr z, .l
            jr .draw
.ia:        ld a, [tk_k]                    ; A on an item
            ld e, a
            ld d, 0
            ld hl, tk_list
            add hl, de
            ld a, [hl]
            cp $10
            jr nc, .ok
            ld c, $0B                       ; "I can't take that."
            call sys_msg
            jr .draw
.ok:        call price                      ; (the item's own entry: 0E/9044)
            ld a, [sh_amt]
            ld [t_gil], a
            ld a, [sh_amt + 1]
            ld [t_gil + 1], a
            ld c, $0C                       ; "I'll buy it for x Gil. Is that all right?"
            call sys_msg
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            jr nz, .draw
            ld a, [sh_amt]                  ; gil + the price (0F/EFCF), the slot emptied
            ld c, a
            ld a, [sh_amt + 1]
            ld b, a
            call gil_give
            ld a, [tk_k]
            ld e, a
            ld d, 0
            ld hl, tk_slots
            add hl, de
            ld a, [hl]
            add a, $60
            ld l, a
            ld h, high(save_page)
            ld [hl], 0
            ld c, $09
            call sys_msg
            jr sh_sell
.b:         FAR UI_BANK, dhand_off
            ld c, $09
            jp sys_msg

; ---- the inn (0E/8D83): the cost, Yes / No, the gil, everyone fit healed, the inn's event
inn_run:    call inn_cost
            ld a, [sh_amt]
            ld [t_gil], a
            ld a, [sh_amt + 1]
            ld [t_gil + 1], a
            ld c, $0D
            call sys_msg
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            jr nz, .no
            ld a, [sh_amt]
            ld c, a
            ld a, [sh_amt + 1]
            ld b, a
            call gil_take2
            jr nc, .stay
            ld c, $0E                       ; "not enough money"
            call sys_msg
.no:        ld c, $10
            jp sys_msg
.stay:      ld c, $0F                       ; "Good night, sweet dreams..."
            call sys_msg
            ld a, [gr_next]                 ; the night: the screen fades to black, a pause, back
            push af                         ;   (the window's gradient off meanwhile: it is not
            xor a                           ;   faded by the palettes)
            ld [gr_next], a
            call wait_vbl
            call wait_vbl
            call fld_fadeout
            ld b, 40
.nt:        push bc
            call wait_vbl
            pop bc
            dec b
            jr nz, .nt
            ld a, 3                         ; (fld_fadein's steps; its sprite redraw needs the
.ni:        push af                         ;   field's bank, and nothing moves here)
            ld [fade_lv], a
            call pal_upd
            call wait_vbl
            call wait_vbl
            pop af
            dec a
            cp $FF
            jr nz, .ni
            pop af
            ld [gr_next], a
            ld hl, save_page + $100         ; HP and MP to their maximum (0E/8DD2): the fit
            ld b, 4                         ;   members in a used slot
.h:         push hl
            inc hl
            ld a, [hl]
            and $C0
            jr nz, .nh
            ld a, l
            add a, $34                      ; ($6235 + 64 m: the slot)
            ld e, a
            ld d, h
            inc d
            ld a, [de]
            bit 7, a
            jr nz, .nh
            ld a, l                         ; (HL = +1): +$0A, +$0B -> +$08, +$09
            add a, 9
            ld l, a
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            dec hl
            dec hl
            ld [hl-], a
            ld [hl], c
            ld a, l                         ; +$0E, +$0F -> +$0C, +$0D
            add a, 6
            ld l, a
            ld a, [hl+]
            ld c, a
            ld a, [hl]
            dec hl
            dec hl
            ld [hl-], a
            ld [hl], c
.nh:        pop hl
            ld a, l
            add a, $40
            ld l, a
            dec b
            jr nz, .h
            ld a, [save_page + $2BB]        ; the inn's event ($62BB)
            ld [t_ev], a
            ret

; inn cost (0E/8D13) -> sh_amt: the members' HP lacking / 4, plus their MP lacking (alive, not stone)
inn_cost:   ld hl, 0
            ld c, 0                         ; (HP, then MP)
            call .sum
            srl h
            rr l
            srl h
            rr l
            ld c, 4
            call .sum
            ld a, l
            ld [sh_amt], a
            ld a, h
            ld [sh_amt + 1], a
            ret
.sum:       ld de, save_page + $100
            ld b, 4
.m:         push bc
            push de
            ld a, e                         ; slot used? ($6235 + 64 m)
            add a, $35
            ld c, a
            ld b, d
            inc b
            ld a, [bc]
            bit 7, a
            jr nz, .nx
            inc de
            ld a, [de]
            dec de
            and $C0
            jr nz, .nx
            pop de
            pop bc
            push bc
            push de
            ld a, e
            add a, 8
            add a, c                        ; (+8 HP / +$0C MP)
            ld e, a
            ld a, [de]                      ; maximum - current
            ld b, a
            inc de
            ld a, [de]
            push af
            inc de
            ld a, [de]
            sub b
            ld b, a
            inc de
            pop af
            ld c, a
            ld a, [de]
            sbc a, c
            ld c, a                         ; CB = the lack
            ld a, l
            add a, b
            ld l, a
            ld a, h
            adc a, c
            ld h, a
.nx:        pop de
            pop bc
            ld a, e
            add a, $40
            ld e, a
            dec b
            jr nz, .m
            ret

; ---- the statue (0E/8CB2): the dead come back with 1 HP, its event; else "Nothing happened."
statue_run: ld a, [save_page + $1C1]
            ld b, a
            ld a, [save_page + $2F5]
            bit 7, a
            jr z, .g
            ld b, 0
.g:         ld a, b
            ld hl, save_page + $101
            or [hl]
            ld hl, save_page + $141
            or [hl]
            ld hl, save_page + $181
            or [hl]
            bit 7, a
            jr nz, .rev
            ld c, $44
            jp sys_msg
.rev:       ld hl, save_page + $100
            ld b, 4
.r:         push hl
            ld a, l
            add a, $35
            ld l, a
            inc h
            ld a, [hl]
            dec h
            pop hl
            push hl
            bit 7, a
            jr nz, .nr
            inc hl
            bit 7, [hl]
            jr z, .nr
            res 7, [hl]
            ld a, l
            add a, 7
            ld l, a
            ld [hl], 1
.nr:        pop hl
            ld a, l
            add a, $40
            ld l, a
            dec b
            jr nz, .r
            ld c, $48
            call sys_msg
            ld a, [save_page + $2BA]
            ld [t_ev], a
            ret

; ---- the ship ferry (0E/8E00): its fare (the ferry's data), Yes / No, the ticket ($600C | 2)
ferry_ship: ld a, [save_page + $0C]
            and 1
            add a, $11
            ld c, a
            call sys_msg
            ld a, $1E
            call sh_load
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            jr nz, .no
            ld a, [sh_list]
            ld c, a
            ld a, [sh_list + 1]
            ld b, a
            call gil_take2
            ld c, $19
            jr c, .say
            ld hl, save_page + $0C
            set 1, [hl]
            ld c, $13
.say:       jp sys_msg
.no:        ret

; ---- Cid's airship ferry (0E/8C27): four places and fares (the ferry's data), the airship waits
ferry_air:  ld c, $14
            call sys_msg
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            ret nz
            ld a, $1C
            call sh_load
            ld c, $15                       ; "Where are you headed?" (with the places and fares)
            call sys_msg
            ld hl, fa_words
            ld b, 4
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            cp $FF
            ret z
            add a, a
            add a, a
            ld e, a
            ld d, 0
            ld hl, sh_list
            add hl, de
            push hl
            inc hl
            inc hl
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            call gil_take2
            pop hl
            jr nc, .ok
            ld c, $19
            jp sys_msg
.ok:        ld a, [hl+]                     ; the destination, the airship to Poft's field
            ld [save_page + $2FC], a
            ld a, [hl]
            ld [save_page + $2FD], a
            ld hl, save_page + $04
            set 1, [hl]
            ld a, [save_page + $23C]
            ld [save_page + $05], a
            ld a, [save_page + $23D]
            ld [save_page + $06], a
            ld c, $16
            jp sys_msg

; ---- helpers
; system message C, the window left up
sys_msg:    xor a
            FAR UI_BANK, dlg_msg
            ret
; A = price index -> sh_amt (0E/8000 + 2 A)
price:      ld l, a
            ld h, 0
            add hl, hl
            ld de, FD_PRICE
            add hl, de
            ld a, FD_BANK
            call far_byte
            ld [sh_amt], a
            inc hl
            ld a, FD_BANK
            call far_byte
            ld [sh_amt + 1], a
            ret
; sh_amt gil taken (0E/9081); carry: not enough
gil_take:   ld a, [sh_amt]
            ld c, a
            ld a, [sh_amt + 1]
            ld b, a
gil_take2:  ld hl, save_page + $1C          ; BC
            ld a, [hl+]
            sub c
            ld e, a
            ld a, [hl+]
            sbc a, b
            ld d, a
            ld a, [hl]
            sbc a, 0
            ret c
            ld [hl-], a
            ld [hl], d
            dec hl
            ld [hl], e
            and a
            ret
; BC gil given, at most 9 999 999 (0F/EFCF)
gil_give:   ld hl, save_page + $1C
            ld a, [hl]
            add a, c
            ld [hl+], a
            ld a, [hl]
            adc a, b
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            cp $98
            ret c
            ld a, $98
            ld [hl-], a
            ld a, $96
            ld [hl-], a
            ld [hl], $7F
            ret
; the item list (tk_list / tk_slots) filled: A = 0 keywords, 1 items
tk_lfill:   ld [tk_mode], a
            ld hl, save_page + $80
            ld b, 16
            and a
            jr z, .k
            ld hl, save_page + $60
            ld b, 32
.k:         ld c, 0
            ld de, tk_list
            xor a
            ld [tk_n], a
.f:         ld a, [hl+]
            and a
            jr z, .fn
            ld [de], a
            push de
            ld a, e
            add a, 32
            ld e, a
            ld a, c
            ld [de], a
            pop de
            inc de
            ld a, [tk_n]
            inc a
            ld [tk_n], a
.fn:        inc c
            dec b
            jr nz, .f
            ret
; one frame of a list: the hand moved (carry: nothing chosen yet), A = 1 on A, 0 on B
tk_lmove:   call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            bit 2, a
            jr nz, .s
            ld b, a
            ld a, [tk_k]
            bit 6, b
            jr z, .nu
            sub 2
.nu:        bit 7, b
            jr z, .nd
            add a, 2
.nd:        bit 5, b
            jr z, .nlf
            dec a
.nlf:       bit 4, b
            jr z, .nr
            inc a
.nr:        bit 7, a
            jr nz, .c
            ld hl, tk_n
            cp [hl]
            jr nc, .c
            ld hl, tk_k
            cp [hl]
            jr z, .c
            ld [hl], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            ld a, [tk_top]
            ld b, a
            ld a, [tk_k]
            sub b
            jr c, .pg
            cp 2 * TK_ROWS
            jr c, .hd
.pg:        ld a, [tk_k]
            and $FE
            cp 2 * TK_ROWS
            jr c, .p0
            sub 2 * TK_ROWS - 2
.p0:        ld [tk_top], a
            FAR UI_BANK, tk_ldraw
            scf
            ret
.hd:        FAR UI_BANK, tk_lhand
.c:         scf
            ret
.a:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ld a, 1
            and a
            ret
.b:         ld a, SFX_OK
            ld [sfx_req], a
            xor a
            ret
.s:         ld a, 2                         ; (SELECT: A = 2, NC)
            and a
            ret

; SELECT on item A in a shop: its description in the dialogue window until A, B or SELECT, then
; NZ (the list to be drawn again); Z: it has none (the error sound)
sh_desc:    FAR UI_BANK, desc_get
            and a
            jr nz, .y
            call snd_err
            xor a
            ret
.y:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            FAR UI_BANK, dlg_begin
            ld hl, msg_buf
            ld bc, 12 * 256 + DLG_TOP
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx
            FAR UI_BANK, dlg_render
.w:         call wait_frame
            ld a, [pad_new]
            and $07
            jr z, .w
            ld a, SFX_OK
            ld [sfx_req], a
            ld a, 1
            and a
            ret


; ---- FF1's shop preview with FF2's values (docs/ff2-native.md): weapons show Attack (record 1 +$18),
; armour and shields Defense (+$29) and Evasion % (+$2B; weight lowers it); each member's value now and
; with the item, worked out by FF2's own eq_update with the item put in its slot for a moment

; sh_k's item -> sh_item (A)
sh_kitem:   ld a, [sh_k]
            add a, a
            ld e, a
            ld d, 0
            ld hl, sh_list
            add hl, de
            ld a, [hl]
            ld [sh_item], a
            ret
; A = item: carry unless worn (hands $31-$6F, head, body, arms $70-$97)
sh_eqok:    cp $31
            ret c
            cp $98
            ccf
            ret
; A = item -> A = its record 1 slot: shields ($31-$39) the left hand, weapons the right hand, then head
; $70-$79, body $7A-$8D, arms $8E-$97 (FF2's ranges, equip.s)
sh_slot:    cp $3A
            ld b, $1D
            jr c, .x
            cp $70
            ld b, $1C
            jr c, .x
            cp $7A
            ld b, $19
            jr c, .x
            cp $8E
            ld b, $1A
            jr c, .x
            ld b, $1B
.x:         ld a, b
            ret
; A = member: sh_cv = its values now and with sh_item (the record as it was after)
sh_vals:    ld [sh_mk], a
            FAR UI_BANK, eq_menu
            call sh_read
            ld [sh_cv], a
            ld a, c
            ld [sh_cv + 2], a
            call sh_put                     ; with the item
            ld a, [sh_mk]
            FAR UI_BANK, eq_menu
            call sh_read
            ld [sh_cv + 1], a
            ld a, c
            ld [sh_cv + 3], a
            call sh_unput
            ld a, [sh_mk]
            FAR UI_BANK, eq_menu
            ret
; -> HL = member sh_mk's record 1
sh_rec:     ld a, [sh_mk]
            rrca
            rrca
            ld l, a
            ld h, high(save_page + $100)
            ret
; -> A = the first value (Attack, or Defense), C = the second (Evasion %; weapons: 0)
sh_read:    call sh_rec
            ld a, [sh_item]
            cp $3A
            jr c, .ar
            cp $70
            jr nc, .ar
            ld a, l
            add a, $18
            ld l, a
            ld a, [hl]
            ld c, 0
            ret
.ar:        ld a, l
            add a, $2B
            ld l, a
            ld c, [hl]
            ld a, l
            sub 2
            ld l, a
            ld a, [hl]
            ret
; sh_item put in its slot (a bow: the left hand emptied too); the old items kept
sh_put:     ld a, [sh_item]
            call sh_slot
            ld [sh_slt], a
            call sh_rec
            ld a, [sh_slt]
            add a, l
            ld l, a
            ld a, [hl]
            ld [sh_old], a
            ld a, [sh_item]
            ld [hl], a
            call sh_rec
            ld a, l
            add a, $1D
            ld l, a
            ld a, [hl]
            ld [sh_old2], a
            ld a, [sh_item]
            cp $68                          ; (a bow: the other hand empty, FF2's rule)
            ret c
            cp $70
            ret nc
            ld [hl], 0
            ret
sh_unput:   call sh_rec
            ld a, l
            add a, $1D
            ld l, a
            ld a, [sh_old2]
            ld [hl], a
            call sh_rec
            ld a, [sh_slt]
            add a, l
            ld l, a
            ld a, [sh_old]
            ld [hl], a
            ret

; the comparison in the dialogue window (A = 0: the item's name on the first row, 1: Equip it now?,
; 2: OK to buy?)
sh_cdraw:   push af
            FAR UI_BANK, dlg_begin
            pop af
            cp 2
            jr z, .ob
            and a
            jr z, .nm
            ld hl, s_eqnow
.oq:        ld bc, 12 * 256 + DLG_TOP
            ld a, S_GOLD | S_COND
            call sh_tx
            jr .lb
.ob:        ld hl, s_okbuy
            jr .oq
.nm:        ld a, [sh_item]
            ld bc, 12 * 256 + DLG_TOP
            ld d, S_GOLD | S_COND
            FAR UI_BANK, tx_name
.lb:        ld a, [sh_item]                 ; the values' names
            cp $3A
            jr c, .la
            cp $70
            jr nc, .la
            ld hl, s_atk
            ld bc, 126 * 256 + DLG_TOP
            jr .lw
.la:        ld hl, s_def
            ld bc, 92 * 256 + DLG_TOP
            ld a, S_DIM | S_COND | S_RIGHT
            call sh_tx
            ld hl, s_eva
            ld bc, 146 * 256 + DLG_TOP
.lw:        ld a, S_DIM | S_COND | S_RIGHT
            call sh_tx
            xor a
.m:         push af
            FAR UI_BANK, mem_here
            jr nz, .nx
            pop af
            push af
            call sh_vals
            call sh_rec                     ; the name
            inc hl
            inc hl
            pop af
            push af
            add a, DLG_TOP + 1
            ld c, a
            ld b, 12
            ld e, 6
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx_n
            pop af
            push af
            add a, DLG_TOP + 1
            ld c, a
            ld a, [sh_item]
            cp $3A
            jr c, .va
            cp $70
            jr nc, .va
            ld b, 96                        ; Attack now > with it
            ld hl, sh_cv
            call sh_pair
            jr .nx
.va:        ld b, 70                        ; Defense, Evasion %
            ld hl, sh_cv
            push bc
            call sh_pair
            pop bc
            ld b, 124
            ld hl, sh_cv + 2
            call sh_pair
.nx:        pop af
            inc a
            cp 4
            jr nz, .m
            FAR UI_BANK, dlg_render
            ret
; HL = now, with it; B = now's right edge, C = row: "now > new", new in green when better, grey when
; worse (the accent's green, the window's grey: FF1's colours as far as FF2's window palette has them)
sh_pair:    push bc
            push hl
            ld a, [hl]
            ld l, a
            ld h, 0
            ld a, S_WHITE | S_COND | S_RIGHT
            FAR UI_BANK, tx_num
            pop hl
            pop bc
            push hl
            push bc
            ld a, b
            add a, 2
            ld b, a
            ld hl, s_arrow
            ld a, S_DIM | S_COND
            call sh_tx
            pop bc
            pop hl
            ld a, [hl+]
            ld d, a
            ld a, [hl]
            ld l, a
            ld h, 0
            cp d
            ld a, S_ACC | S_COND | S_RIGHT
            jr z, .eq
            jr nc, .w
            ld a, S_DIM | S_COND | S_RIGHT
            jr .w
.eq:        ld a, S_WHITE | S_COND | S_RIGHT
.w:         push af
            ld a, b
            add a, 26
            ld b, a
            pop af
            FAR UI_BANK, tx_num
            ret
; HL = a text in this bank: copied to dl_line (bank 1's tx reads only its own bank or RAM), drawn
; as tx (A style, B, C)
sh_tx:      push af
            push bc
            ld de, dl_line
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            pop bc
            pop af
            ld hl, dl_line
            FAR UI_BANK, tx
            ret

; ---- Equip it now? (FF1's rule; FF2's slots and hands): the comparison with the question, Yes / No,
; a member (the hand on its row), the bought item (bag slot 0) swapped into its slot (a bow: the left
; hand's item to a free bag slot first); a replaced item offered back at FF2's selling price
sh_offer:   ld a, 1
            call sh_cdraw
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            ret nz
            xor a                           ; the member: a present one first
.f:         ld [sh_mk], a
            FAR UI_BANK, mem_here
            jr z, .h
            ld a, [sh_mk]
            inc a
            cp 4
            jr nz, .f
            ret
.h:         call .hand
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, b
            and $C0
            jr z, .l
            ld c, 4                         ; up / down: the next present member
            ld a, [sh_mk]
.mv:        bit 7, b
            jr z, .up
            inc a
            jr .w
.up:        dec a
.w:         and 3
            push af
            push bc
            FAR UI_BANK, mem_here
            pop bc
            jr z, .ok
            pop af
            dec c
            jr nz, .mv
            jr .l
.ok:        pop af
            ld [sh_mk], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            call .hand
            jr .l
.b:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ret
.a:         FAR UI_BANK, dhand_off
            ld a, [sh_item]                 ; a bow and a left hand in use: a free bag slot for it
            cp $68
            jr c, .eq
            cp $70
            jr nc, .eq
            call sh_rec
            ld a, l
            add a, $1D
            ld l, a
            ld a, [hl]
            and a
            jr z, .eq
            call sh_free
            jr nc, .eq
            call snd_err
            jr .h
.eq:        ld a, SFX_OK
            ld [sfx_req], a
            call sh_put                     ; the item in; the bag slot gets the old one
            ld a, [sh_old]
            ld [save_page + $60], a
            ld a, [sh_old2]                 ; (a bow: the left hand's item to a free slot)
            and a
            jr z, .up2
            ld a, [sh_item]
            cp $68
            jr c, .up2
            cp $70
            jr nc, .up2
            call sh_free
            ld a, [sh_old2]
            ld [hl], a
.up2:       ld a, [sh_mk]
            FAR UI_BANK, eq_menu
            ld a, [sh_old]                  ; the old one: sold back?
            and a
            ret z
            cp $30
            ret z
            ld [sh_item], a
            call price
            ld a, [sh_amt]
            ld [t_gil], a
            ld a, [sh_amt + 1]
            ld [t_gil + 1], a
            FAR UI_BANK, dlg_begin
            ld hl, s_sold
            ld bc, 12 * 256 + DLG_TOP
            ld a, S_WHITE | S_COND
            call sh_tx
            ld a, [sh_item]
            ld bc, 12 * 256 + DLG_TOP + 1
            ld d, S_WHITE | S_COND
            FAR UI_BANK, tx_name
            ld hl, sh_amt
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, 150 * 256 + DLG_TOP + 1
            ld a, S_GOLD | S_COND | S_RIGHT
            FAR UI_BANK, tx_num
            call sh_gil
            FAR UI_BANK, dlg_render
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            ret nz
            ld a, [sh_amt]                  ; gil + the price, the slot emptied (FF2's selling)
            ld c, a
            ld a, [sh_amt + 1]
            ld b, a
            call gil_give
            xor a
            ld [save_page + $60], a
            ret
.hand:      ld a, [sh_mk]                   ; on the member's row
            add a, DLG_TOP + 1
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 12 - 17
            FAR UI_BANK, dhand
            ret
; -> HL = a free bag slot, NC; carry: the bag is full
sh_free:    ld hl, save_page + $60
            ld b, 32
.f:         ld a, [hl]
            and a
            ret z
            inc hl
            dec b
            jr nz, .f
            scf
            ret

s_eqnow:    db @"Equip it now?", 0
s_okbuy:    db @"OK to buy?", 0
s_sold:     db @"Sell me the old one?", 0
s_atk:      db @"Attack", 0
s_def:      db @"Def", 0
s_eva:      db @"Eva", 0
s_arrow:    db ARROW, 0

; ---- how many of item B at price index A (consumables): up / down 1, right / left 10, at most the
; free bag slots and what the gil pays for; A buys (A = how many), B: 0. None affordable: 1 (FF2's
; "not enough money" follows)
sh_qty:     ld [sh_tot], a                  ; (the price index, for a moment)
            ld a, b
            ld [sh_item], a
            ld a, [sh_tot]
            call price
            ld hl, save_page + $60          ; free slots
            ld bc, 32
.f:         ld a, [hl+]
            and a
            jr nz, .fn
            inc b
.fn:        dec c
            jr nz, .f
            ld a, b
            ld [sh_qm], a
            xor a                           ; the most the gil pays for
            ld [sh_tot], a
            ld [sh_tot + 1], a
            ld [sh_tot + 2], a
            ld c, 0
.g:         ld a, c
            ld hl, sh_qm
            cp [hl]
            jr nc, .gx
            call .add
            ld hl, save_page + $1E          ; total > gil?
            ld a, [sh_tot + 2]
            cp [hl]
            jr c, .gok
            jr nz, .gx
            dec hl
            ld a, [sh_tot + 1]
            cp [hl]
            jr c, .gok
            jr nz, .gx
            dec hl
            ld a, [sh_tot]
            cp [hl]
            jr z, .gok
            jr nc, .gx
.gok:       inc c
            jr .g
.gx:        ld a, c
            ld [sh_qm], a
            and a
            ld a, 1
            ret z
            ld [sh_q], a
.draw:      call .total
            FAR UI_BANK, dlg_begin
            ld a, [sh_item]
            ld bc, 12 * 256 + DLG_TOP
            ld d, S_WHITE | S_COND
            FAR UI_BANK, tx_name
            ld hl, s_howm
            ld bc, 80 * 256 + DLG_TOP + 1
            ld a, S_DIM | S_COND
            call sh_tx
            ld a, [sh_q]
            ld l, a
            ld h, 0
            ld bc, 150 * 256 + DLG_TOP + 1
            ld a, S_WHITE | S_COND | S_RIGHT
            FAR UI_BANK, tx_num
            ld hl, s_total
            ld bc, 80 * 256 + DLG_TOP + 2
            ld a, S_DIM | S_COND
            call sh_tx
            ld hl, sh_tot
            ld bc, 150 * 256 + DLG_TOP + 2
            ld a, S_WHITE | S_COND | S_RIGHT
            FAR UI_BANK, tx_num24
            call sh_gil
            FAR UI_BANK, dlg_render
.l:         call wait_frame
            ld a, [pad_new]
            bit 0, a
            jr nz, .a
            bit 1, a
            jr nz, .b
            ld b, a
            ld a, [sh_q]
            ld c, 1
            bit 6, b                        ; up / down: 1
            jr nz, .inc
            bit 7, b
            jr nz, .dec
            ld c, 10
            bit 4, b                        ; right / left: 10
            jr nz, .inc
            bit 5, b
            jr nz, .dec
            jr .l
.inc:       add a, c
            ld hl, sh_qm
            cp [hl]
            jr c, .set
            ld a, [hl]
            jr .set
.dec:       sub c
            jr z, .one
            jr nc, .set
.one:       ld a, 1
.set:       ld hl, sh_q
            cp [hl]
            jr z, .l
            ld [hl], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            jp .draw
.a:         ld a, SFX_OK
            ld [sfx_req], a
            ld a, [sh_q]
            ret
.b:         ld a, SFX_OK
            ld [sfx_req], a
            xor a
            ret
; sh_tot = sh_q x the price (sh_amt)
.total:     xor a
            ld [sh_tot], a
            ld [sh_tot + 1], a
            ld [sh_tot + 2], a
            ld a, [sh_q]
            ld c, a
.t:         call .add
            dec c
            jr nz, .t
            ret
.add:       ld hl, sh_tot                   ; sh_tot += sh_amt
            ld a, [sh_amt]
            add a, [hl]
            ld [hl+], a
            ld a, [sh_amt + 1]
            adc a, [hl]
            ld [hl+], a
            ld a, 0
            adc a, [hl]
            ld [hl], a
            ret

s_howm:     db @"How many", 0
s_total:    db @"Total", 0

; ---- spell books (FF1's magic-shop status with FF2's learning rules, items.s .book): per member OK,
; Known (the spell among its 16), Full (no free slot) or Can't (dead, stone, toad, forgot: FF2 refuses
; to teach then); SELECT on the list, and after buying: Learn it now? (a member: the book used up)

; member sh_mk, book sh_item -> A = 0 OK, 1 Known, 2 Full, 3 Can't; HL = its free slot when OK
sh_bk:      call sh_rec
            inc hl
            ld a, [hl-]
            and $F0
            ld a, 3
            ret nz
            ld a, l
            add a, $30
            ld l, a
            push hl
            ld a, [sh_item]
            sub $98 - $C0
            ld c, a
            ld b, 16
.kn:        ld a, [hl+]
            cp c
            jr z, .known
            dec b
            jr nz, .kn
            pop hl
            ld b, 16
.fr:        ld a, [hl]
            and a
            ret z                           ; (A = 0: OK, HL = the slot)
            inc hl
            dec b
            jr nz, .fr
            ld a, 2
            ret
.known:     pop hl
            ld a, 1
            ret
; the book's page in the dialogue window (A = 0: its name first, 1: Learn it now?, 2: OK to buy?)
sh_bdraw2:  push af
            FAR UI_BANK, dlg_begin
            pop af
            cp 2
            jr z, .ob
            and a
            jr z, .nm
            ld hl, s_learn
.oq:        ld bc, 12 * 256 + DLG_TOP
            ld a, S_GOLD | S_COND
            call sh_tx
            jr .ms
.ob:        ld hl, s_okbuy
            jr .oq
.nm:        ld a, [sh_item]
            ld bc, 12 * 256 + DLG_TOP
            ld d, S_GOLD | S_COND
            FAR UI_BANK, tx_name
.ms:        xor a
.m:         push af
            FAR UI_BANK, mem_here
            jr nz, .nx
            pop af
            push af
            ld [sh_mk], a
            call sh_rec
            inc hl
            inc hl
            pop af
            push af
            add a, DLG_TOP + 1
            ld c, a
            ld b, 12
            ld e, 6
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx_n
            call sh_bk
            ld e, a
            ld hl, s_bst
.w:         ld a, e
            and a
            jr z, .got
.sk:        ld a, [hl+]
            and a
            jr nz, .sk
            dec e
            jr .w
.got:       call sh_bk                      ; (the colour: OK green, the rest grey)
            and a
            ld d, S_ACC | S_COND | S_RIGHT
            jr z, .st
            ld d, S_DIM | S_COND | S_RIGHT
.st:        call sh_bkw
            pop af
            push af
            add a, DLG_TOP + 1
            ld c, a
            ld b, 150
            ld a, d
            call sh_tx
.nx:        pop af
            inc a
            cp 4
            jr nz, .m
            FAR UI_BANK, dlg_render
            ret
; after buying a book: Learn it now? Yes / No, a member; OK: the spell into its first free slot
; and the book (bag slot 0) used up; else the error sound
sh_learn:   ld a, 1
            call sh_bdraw2
            ld hl, yn_words
            ld b, 2
            xor a
            FAR UI_BANK, ov_menu
            push af
            FAR UI_BANK, ov_hide
            pop af
            and a
            ret nz
            xor a
.f:         ld [sh_mk], a
            FAR UI_BANK, mem_here
            jr z, .h
            ld a, [sh_mk]
            inc a
            cp 4
            jr nz, .f
            ret
.h:         call sh_offer.hand
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            and $C0
            jr z, .l
            ld c, 4
            ld a, [sh_mk]
.mv:        bit 7, b
            jr z, .up
            inc a
            jr .w
.up:        dec a
.w:         and 3
            push af
            push bc
            FAR UI_BANK, mem_here
            pop bc
            jr z, .ok
            pop af
            dec c
            jr nz, .mv
            jr .l
.ok:        pop af
            ld [sh_mk], a
            ld a, SFX_MOVE
            ld [sfx_req], a
            call sh_offer.hand
            jr .l
.b:         ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ret
.a:         call sh_bk
            and a
            jr z, .go
            call snd_err
            jr .l
.go:        ld a, [sh_item]
            sub $98 - $C0
            ld [hl], a
            xor a
            ld [save_page + $60], a
            ld a, SFX_OK
            ld [sfx_req], a
            FAR UI_BANK, dhand_off
            ld a, 1                         ; (the page again: Known now)
            call sh_bdraw2
            ld c, 40
.wt:        call wait_frame
            dec c
            jr nz, .wt
            ret

; the status word again -> HL (D kept)
sh_bkw:     push de
            call sh_bk
            ld e, a
            ld hl, s_bst
.w:         ld a, e
            and a
            jr z, .x
.sk:        ld a, [hl+]
            and a
            jr nz, .sk
            dec e
            jr .w
.x:         pop de
            ret

s_learn:    db @"Learn it now?", 0
s_bst:      db @"OK", 0, @"Known", 0, @"Full", 0, @"Can't", 0
