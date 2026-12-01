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

; ---- buy (0E/8F3F): the bag full -> $08; the list; A: the price taken, the item first in the bag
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
            ld b, [hl]                      ; the item
            push bc
            call price
            call gil_take
            pop bc
            jr nc, .paid
            ld c, $07                       ; "not enough money"
            jp sys_msg
.paid:      ld hl, save_page + $7F          ; the bag down one to its first empty slot, the item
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
            ld c, $09                       ; "Thank you very much."
            jp sys_msg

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
            ld a, [tk_k]                    ; A on an item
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

