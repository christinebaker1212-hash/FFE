; ---- shp.s (bank CODE13, on the UI copy): shops (FF3 3D/AF1F, rebuilt for the owner's polish pass,
; 2026-11-28). Message (0,0,20,4): FF3's words, two lines. The choices (0,4,20,3): Buy / Sell / Exit,
; the hand before each; the Gil at the right. The goods (0,7,20,11): the shop's name, then its goods
; (icon, name, the price of one; empty slots dropped) or, selling, the bag (8 rows of 32, scrolling;
; name, count). Buying and selling: How many? in a window over the list (sp_qty: any number, up /
; down 1, left / right 10; buying, the total as FF3's bundles of 10 and 4 would cost; selling, from 1
; to the count carried at FF3's half price).
; FF3's rules and prices (shop.s shx_*: FF3's discounts, sell at half price, the refused items).
SP_ROW     = 9                  ; the list's first row
SP_LP      = 70                 ; pool: 0-39 the message, 40-59 the choices and Gil, 60-69 the name,
SP_LR      = 14                 ;   70 + 14 k the list's row k

shp_open:   call u_openb                    ; (the field fades while the shop is drawn: ui.s)
            xor a
            ld [sp_kind], a
            ld a, 5
            ld [sp_crow], a
            ld a, 40
            ld [sp_cpool], a
            xor a
            ld [sh_ev], a
            ld [sh_q], a
            ld [sh_lc], a
            ld a, CODE1
            ld hl, shx_prices
            call far_call
            ld a, 0                         ; Welcome! What is your business?
            ld [sp_msg], a
            xor a
            ld [sh_mode], a
            ld [sp_ch], a
            call sp_scr
            xor a
            ld [sp_set], a                  ; (Buy / Sell / Exit and the goods drawn before the fade-in:
            call sp_cdraw                   ;   drawn after it, they appeared once it was done)
            call sp_list
            call u_flush
            call u_fadein
            jr .hd                          ; (the view as drawn above: the hand at once)
.main:      xor a                           ; Buy / Sell / Exit
            ld [sp_set], a
            ld [sh_mode], a
            call sp_cdraw
            call sp_list
.hd:        call sp_chand                   ; (the hand with the words: one V-Blank)
            call u_flush
            call sp_choose
            jr c, .close
            and a
            jr z, .buy
            dec a
            jr z, .sell
.close:     jp u_close                      ; (its fade-out in the background, the hand and all with
                                            ;   the view: ui.s u_closeb)
; buy (owner, 2026-11-29: any number): the goods at their prices for one (B01A), then How many?
; for the one chosen (sp_qty)
.buy:       ld a, 1                         ; What shall it be?
            ld [sp_msg], a
            call sp_mdraw
            xor a
            ld [sh_q], a
            ld a, CODE1
            ld hl, shx_prices
            call far_call
            call sp_list
            call sp_desc                    ; (a spell: its description in the message window)
            call sp_lhand
            call u_flush
.bl:        call sp_park
            ld a, [sh_lc]
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .bb
            bit 0, a
            jr nz, .ba
            bit 2, a
            jr nz, .bsel
            ld c, $FF                       ; (up: -1, down: +1; empty slots passed over)
            bit 6, a
            jr nz, .bt
            ld c, 1
            bit 7, a
            jr z, .bl
.bt:        ld a, [sh_lc]
.bn:        add a, c
            cp 8
            jr nc, .bl                      ; (past either end: stays)
            ld b, a
            add a, low(EV_TRIG + 1)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            and a
            ld a, b
            jr z, .bn
.bs:        ld [sh_lc], a
            call sp_mv
            call sp_desc
            call u_flush
            jr .bl
.bsel:      ld a, [sh_lc]                   ; Select: the item's description (idsc.s; a spell: a buzz,
            add a, low(EV_TRIG + 1)         ;   its words are in the message window already)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            call sp_idesc
            jp .bl
.bb:        call sp_ok
            jr .back
.ba:        call sp_ok
            call sp_pvok                    ; (weapons / armour: the party preview first)
            jr c, .bl
            call sp_qty
            jr .bl
.back:      xor a
            ld [sp_msg], a
            call sp_mdraw
            jp .main
; sell (owner, 2026-11-29: How many? for selling too): the bag (B13D), then How many? for the item
; chosen (sp_qty; FF3's 1 / All step dropped: All is the most)
.sell:      xor a
            ld [sh_cur], a
            ld [sh_top], a
            ld [sh_q], a
            ld a, 4                         ; What will you sell?
            ld [sp_msg], a
            call sp_mdraw
            ld a, 1
            ld [sh_mode], a
            call sp_list
            call sp_lhand
            call u_flush
.sl:        call sp_park
            ld a, [sh_cur]
            ld b, a
            ld a, [sh_top]
            ld c, a
            ld a, b
            sub c
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .sb
            bit 0, a
            jr nz, .sa
            bit 2, a
            jr nz, .ssel
            ld b, a
            ld a, [sh_cur]
            bit 6, b
            jr z, .sd
            and a
            jr z, .sl
            dec a
            ld [sh_cur], a
            call sp_mv
            ld b, a
            ld a, [sh_top]
            cp b
            jr c, .sl
            jr z, .sl
            ld a, b
            ld [sh_top], a
            call sp_list
            call u_flush
            jr .sl
.sd:        bit 7, b
            jr z, .sl
            cp 31
            jr z, .sl
            inc a
            ld [sh_cur], a
            call sp_mv
            ld b, a
            ld a, [sh_top]
            add a, 7
            cp b
            jr nc, .sl
            ld a, b
            sub 7
            ld [sh_top], a
            call sp_list
            call u_flush
            jr .sl
.ssel:      ld a, [sh_cur]                  ; Select: the item's description (an empty slot: a buzz)
            add a, low(GS + $C0)
            ld l, a
            ld h, high(GS + $C0)
            ld a, [hl]
            call sp_idesc
            jp .sl
.sb:        call sp_ok
            jp .back
.sa:        ld a, CODE1                     ; (refused, empty: the error sound)
            ld hl, shx_sval
            call far_call
            ld a, [u_eres]
            and a
            jr z, .sv
            ld a, $86
            ld [S49], a
            jp .sl
.sv:        call sp_ok
            call sp_qty
            jp .sl

; ---- the fat chocobo (3D/B383, rebuilt): Deposit / Withdraw / Exit; Deposit: the bag, A puts a
; slot in his storage; Withdraw: the stored items, A takes one back (FF3's rules: shop.s ch_give /
; ch_take; his messages $51-$58)
choc13:     call u_openb
            ld a, 1
            ld [sp_kind], a
            xor a
            ld [sh_ev], a
            ld a, 5
            ld [sp_crow], a
            ld a, 40
            ld [sp_cpool], a
            ld a, 8                         ; Yooo, need somethiiing?
            ld [sp_msg], a
            xor a
            ld [sp_ch], a
            ld [sh_mode], a
            call sp_scr
            ld a, 4
            ld [sp_set], a
            call sp_cdraw
            ld a, 2                         ; (the list empty first)
            ld [sh_mode], a
            call sp_list
            call u_flush
            call u_fadein
.top:       ld a, 4
            ld [sp_set], a
            call sp_cdraw
            call u_flush
            call sp_choose
            jr c, .x
            cp 2
            jr z, .x
            and a
            jr nz, .take
            ld a, 9                         ; Whatcha gonna give meee?
            ld [sp_msg], a
            ld a, 1
            jr .list
.take:      ld a, CODE1
            ld hl, ch_build
            call far_call
            ld a, 10                        ; Whaddaya want, ya saaay?
            ld [sp_msg], a
            ld a, 3
.list:      ld [sh_mode], a
            xor a
            ld [sh_cur], a
            ld [sh_top], a
            call sp_mdraw
            call sp_list
            call u_flush
.l:         call sp_park
            ld a, [sh_cur]
            ld b, a
            ld a, [sh_top]
            ld c, a
            ld a, b
            sub c
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .lb
            bit 0, a
            jr nz, .la
            ld b, a
            ld a, [sh_cur]
            bit 6, b
            jr z, .ld
            and a
            jr z, .l
            dec a
            ld [sh_cur], a
            call sp_mv
            ld b, a
            ld a, [sh_top]
            cp b
            jr c, .l
            jr z, .l
            ld a, b
            ld [sh_top], a
            call sp_list
            call u_flush
            jr .l
.ld:        bit 7, b
            jr z, .l
            ld c, a                         ; (the last: the bag 31, the storage its count - 1)
            ld b, 31
            ld a, [sh_mode]
            cp 3
            jr nz, .lm
            ld a, [ch_n]
            and a
            jr z, .l
            dec a
            ld b, a
.lm:        ld a, c
            cp b
            jr nc, .l
            inc a
            ld [sh_cur], a
            call sp_mv
            ld b, a
            ld a, [sh_top]
            add a, 7
            cp b
            jr nc, .l
            ld a, b
            sub 7
            ld [sh_top], a
            call sp_list
            call u_flush
            jp .l
.lb:        call sp_ok
            call sp_poff
            ld a, 8
            ld [sp_msg], a
            call sp_mdraw
            ld a, 2
            ld [sh_mode], a
            call sp_list
            jp .top
.la:        ld a, [sh_msg]                  ; (FF3's outcome: its message)
            ld [sp_t], a
            ld a, [sh_mode]
            cp 1
            ld hl, ch_give
            jr z, .do
            ld hl, ch_take
.do:        ld a, CODE1
            call far_call
            ld a, [sh_mode]                 ; (withdrawn: the storage's list again)
            cp 3
            jr nz, .m
            ld a, CODE1
            ld hl, ch_build
            call far_call
.m:         ld a, [sh_msg]                  ; (refused - an empty slot: the error sound only, no
            ld hl, sp_t                     ;   message left over from before)
            cp [hl]
            jr z, .mn
            call sp_msgid
            call sp_mdraw
.mn:        call sp_list
            call u_flush
            jp .l
.x:         call sp_ok
            jp u_close                      ; (as .close above: the hand and the pictures fade too)

; ---- the inn (3C/8E8D, rebuilt): the innkeeper's words with the cost (0,0,20,8), the party's
; pictures and HP (0,8,20,6), Yes / No and the Gil (0,14,20,4); Yes: FF3's stay (shop.s shx_istay:
; the gil, HP to max, its event after), Thank you very much... or You don't have enough money.
inn13:      ld a, CODE1
            ld hl, shx_icost
            call far_call
            call u_openb
            ld a, 15
            ld [sp_crow], a
            ld a, 70
            ld [sp_cpool], a
            call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1408
            call u_box
            ld bc, $0008
            ld de, $1406
            call u_box
            ld bc, $000E
            ld de, $1404
            call u_box
            call in_speech
            call in_party
            ld a, 3
            ld [sp_set], a
            xor a
            ld [sp_ch], a
            call sp_cdraw
            call in_gil
            call u_flush
            call u_fadein
            call sp_choose
            jr c, .x
            and a
            jr nz, .x
            ld a, CODE1
            ld hl, shx_istay
            call far_call
            ld a, [u_eres]
            and a
            ld hl, IN_THX
            jr z, .t
            ld a, 7
            ld hl, SP_MSG
.t:         push af
            call sp_str
            call in_clear
            ld bc, $0102
.ln:        push bc
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            cp 1
            jr nz, .w
            inc c
            jr .ln
.w:         pop af
            and a
            jr nz, .s
            ld a, $A3                       ; (rested: the HP shown full)
            ld [S49], a
            call in_party
            call in_gil
.s:         call u_flush
            call u_hoff
            call sp_poff
.k:         call wait_vbl
            call u_keys
            ld a, [m_new]
            and 3
            jr z, .k
.x:         ld a, $85
            ld [S49], a
            jp u_close                      ; (as .close above: the hand and the pictures fade too)
in_clear:   ld bc, $0101                    ; (the speech's rows; pool 0)
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld b, 1
            inc c
            ld a, c
            cp 7
            jr nz, .cl
            xor a
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
in_speech:  call in_clear
            xor a
.l:         ld [sp_n], a
            ld b, a
            ld a, [IN_NK + 1]
            cp b
            jr z, .num
            ld a, [sp_n]
            ld hl, IN_L
            call sp_str
            ld a, [sp_n]
            inc a
            ld c, a
            ld b, 1
            call u_text
            jr .n
.num:       ld a, [sp_n]                    ; the cost's line: before, the number, after - one
            inc a                           ;   string ($DB80, WRAM 2: cfg.s CF_BUF, Config not
            ld c, a                         ;   open): three u_text calls each began on a cell,
            ld b, 1                         ;   "cost  40 Gil" with a gap of up to 7 pixels
            push bc
            ld a, [sh_val]
            ld e, a
            ld a, [sh_val + 1]
            ld d, a
            ld a, [sh_val + 2]
            ld c, a
            call sp_n24
            push hl
            ld de, $DB80
            ld hl, IN_PRE
            call bx_cp
            pop hl
            call bx_cp
            ld hl, IN_SUF
            call bx_cp
            xor a
            ld [de], a
            pop bc
            ld hl, $DB80
            call u_text
.n:         ld a, [sp_n]
            inc a
            ld b, a
            ld a, [IN_NK]
            cp b
            ld a, b
            jr nz, .l
            ret
; the members: picture (cells 1 + 5 m, rows 9-11), HP below (row 12; pool 100 + 12 m)
in_party:   xor a
.m:         ld [u_k], a
            ld b, a
            add a, a
            add a, a
            add a, b
            inc a
            ld [sp_t], a
            add a, a
            add a, a
            add a, a
            ld b, a
            ld c, 9 * 8
            call u_pic
            ld a, [sp_t]
            ld b, a
            ld c, 12
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, [sp_t]
            add a, 5
            cp b
            jr nz, .cl
            ld a, [u_k]
            ld b, a
            add a, a
            add a, b
            add a, a
            add a, a
            add a, 100
            ld [u_pool], a
            ld a, [u_k]
            rrca
            rrca
            add a, $0C
            ld l, a
            ld h, high(GS + $100)
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            ld c, a
            ld b, [hl]
            push bc
            call u_ntoa
            ld de, sp_nb
.c1:        ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c1
            dec de
            ld a, $C7
            ld [de], a
            inc de
            pop bc
            push de
            ld d, b
            ld e, c
            call u_ntoa
            pop de
.c2:        ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c2
            ld a, [sp_t]
            ld b, a
            ld c, 12
            ld hl, sp_nb
            call u_text
            ld a, [u_k]
            inc a
            cp 4
            jr nz, .m
            ld a, 1
            ld [uf_req], a
            ret
in_gil:     ld bc, $0C0F                    ; Gil at the right of the choices' row (pool 52-59)
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld a, 80
            ld [u_pool], a
            ld a, [GS + $1C]
            ld e, a
            ld a, [GS + $1D]
            ld d, a
            ld a, [GS + $1E]
            ld c, a
            call sp_n24
            ld a, UP_WHITE
            ld [u_pal], a
            ld bc, $130F
            call u_textr
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $0C0F
            ld hl, U_GIL
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret

; FF3's message id A (shop.s's sh_msg) -> sp_msg (SP_MSG's order: $26, $27, $28, $29, $2A, $2B, $2C,
; $6C)
sp_msgid:   ld hl, SP_MIDS
            ld b, a
            ld c, 0
.f:         ld a, b
            cp [hl]
            jr z, .x
            inc hl
            inc c
            ld a, c
            cp 16
            jr nz, .f
            ld c, 2
.x:         ld a, c
            ld [sp_msg], a
            ret
SP_MIDS:    db $26, $27, $28, $29, $2A, $2B, $2C, $6C, $51, $52, $53, $54, $55, $56, $57, $58

; Select on item A in a list (owner, 2026-12-03: "Pressing Select on an item (even in shops!)"): its
; description (idsc.s id_page, CODE15), then the shop as it was (the message, the choices, the list and
; its hands); nothing (0) or no description: a buzz, nothing redrawn
sp_idesc:   and a
            jr z, .bz
            ld [id_item], a
            ld a, CODE15
            ld hl, id_page
            call far_call
            ld a, [u_eres]
            and a
            ret z
            call sp_scr
            ld a, [sh_mode]
            and a
            call z, sp_desc                 ; (buying: a spell's words, else the message)
            call sp_cdraw
            call sp_list
            call sp_lhand
            call u_flush
            jp u_fadein
.bz:        ld a, $86
            ld [S49], a
            ret

sp_ok:      ld a, $85
            ld [S49], a
            ret
sp_mv:      push af
            ld a, $98
            ld [S49], a
            pop af
            ret

; ---- How many? (owner, 2026-11-29: buy and sell any number; up / down 1, left / right 10): a window
; over the list (1,9,18,6): the item, how many the party carries, How many? with arrows either side
; of the number, the total. Buying (sh_mode 0): the total as FF3's bundles of 10 and 4 would come to
; (sq_cost), red when the gil will not cover it; A buys (FF3's checks and messages: shx_buyn).
; Selling (sh_mode 1, bag slot sh_cur, item sh_id): 1 to the count carried, the total FF3's sale
; price (the price x the count / 2, as its 1 / All: sp_sval); A sells (sp_sell). B: neither.
SPQ_N      = $DB80                           ; (WRAM 2: the number's string)
sp_qty:     ld a, $FF
            ld [sq_nw], a
            ld a, 1
            ld [sh_n], a
            call sp_qcost
            ld a, [sh_cap]                  ; (no room for even one: FF3's message at once)
            and a
            jr z, .buy
            call u_ofreeze                  ; (the hand shown until the box is)
            call u_hoff
            ld bc, $0109
            ld de, $1206
            ld a, [e_ids + 24]              ; (the party preview below: the box over the message
            and a                           ;   and the choices instead)
            jr z, .bx
            ld bc, $0000
            ld de, $1407
.bx:        call u_boxtop                   ; (its own gradient while it shows)
            ld [sq_nw], a
            call sp_qlab
            call sp_qval
            call u_flush
.l:         call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .no
            bit 0, a
            jr nz, .buy
            ld c, 1
            bit 6, a
            jr nz, .ch
            ld c, $FF
            bit 7, a
            jr nz, .ch
            ld c, 10
            bit 4, a
            jr nz, .ch
            ld c, $F6                       ; (-10)
            bit 5, a
            jr z, .l
.ch:        ld a, [sh_cap]                  ; B = the most: 99 or the room left
            cp 99
            jr c, .cm
            ld a, 99
.cm:        ld b, a
            ld a, [sh_n]
            add a, c
            bit 7, a                        ; (below 1: 1; above the most: the most)
            jr nz, .lo
            and a
            jr z, .lo
            cp b
            jr c, .s
            jr z, .s
            ld a, b
            jr .s
.lo:        ld a, 1
.s:         ld hl, sh_n
            cp [hl]
            jr z, .l
            ld [hl], a
            call sp_mv
            call sp_qcost
            call sp_qval
            call u_flush
            jr .l
.buy:       call sq_unbox
            ld a, [sh_mode]
            and a
            jr nz, .sell
            ld a, CODE1
            ld hl, shx_buyn
            call far_call
            ld a, [u_eres]                  ; (FF3's outcome: its message)
            cp $28
            ld a, 1
            jr z, .bt
            xor a
.bt:        ld [e_ids + 25], a              ; (bought: the preview's Equip it now? next)
            call sp_top
            ld a, [u_eres]
            call sp_msgid
            call sp_mdraw
            call sp_gil
            jr .cl
.no:        call sp_ok
            call sq_unbox
            call sp_top
.cl:        ld a, [e_ids + 24]
            and a
            jp nz, u_flush                  ; (the preview: its caller goes on)
            call sp_list                    ; (the list again where the window was)
            call sp_lhand
            jp u_flush
.sell:      call sp_ok
            call sp_sell
            ld a, 4                         ; What will you sell? (as FF3 after a sale)
            ld [sp_msg], a
            call sp_mdraw
            call sp_gil
            jr .cl
; How many?'s box gone: the gradient's windows as before it (none when the box was never drawn)
sq_unbox:   ld a, [sq_nw]
            cp $FF
            ret z
            call u_boxend
            ld a, $FF
            ld [sq_nw], a
            ret
; ---- weapons / armour (FF1's [14], FF3's slots and job rules: shop.s shx_pv / shx_eqp): A on one
; turns the goods window into the party preview - the item and Attack or Defense on row 9, each member
; on rows 11-14 with the value now and with it (green better, red worse) or Can't use - with How many?
; over the message and choices; once bought, Equip it now? (a member who can use it), then Would you
; like me to buy the old one from you? (FF3's half price). Carry: done here; no carry: not equipment.
sp_pvok:    ld a, [sh_lc]
            add a, low(EV_TRIG + 1)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            ld [e_ids + 27], a
            ld a, CODE1
            ld hl, shx_pv
            call far_call
            ld a, [u_eres]
            and a
            ret z
            call u_ofreeze
            call u_hoff
            call sp_poff                    ; (the parked hand too: the box goes over it)
            call sp_pvdraw
            ld a, 1
            ld [e_ids + 24], a
            xor a
            ld [e_ids + 25], a
            call sp_qty
            ld a, [e_ids + 25]
            and a
            call nz, sp_eqnow
            xor a
            ld [e_ids + 24], a
            call sp_list
            call sp_lhand
            call u_flush
            scf
            ret
; the preview (pools 140-183, 98-119: clear of How many?'s)
sp_pvdraw:  ld a, 2                         ; (the list's rows cleared: mode 2 draws none)
            ld [sh_mode], a
            call sp_list
            xor a
            ld [sh_mode], a
            ld a, 140
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [e_ids + 27]
            call u_iname
            ld bc, $0109
            call u_text
            ld a, 152
            ld [u_pool], a
            ld a, UP_LABEL
            ld [u_pal], a
            ld hl, SP_ATK
            ld a, [e_ids + 20]
            cp 3
            jr z, .nl                       ; (a spell: no value, a word a member)
            dec a
            jr z, .lb
            ld hl, SP_DEF
.lb:        ld bc, $1309
            call u_textr
.nl:
            xor a
.m:         ld [sh_k], a
            ld e, a                         ; its pool: 98, 109, 158, 171
            ld d, 0
            ld hl, .pools
            add hl, de
            ld a, [hl]
            ld [u_pool], a
            ld a, [sh_k]                    ; the name ($6106 + $40 m: 6 codes)
            rrca
            rrca
            add a, 6
            ld l, a
            ld h, high(GS + $100)
            ld de, SPQ_N
            ld b, 6
.n:         ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .n
            xor a
            ld [de], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld hl, SPQ_N
            ld a, [sh_k]
            add a, 11
            ld c, a
            ld b, 3
            call u_text
            ld a, [sh_k]                    ; its entry: e_ids + 5 k
            ld b, a
            add a, a
            add a, a
            add a, b
            add a, low(e_ids)
            ld l, a
            ld h, high(e_ids)
            ld a, [e_ids + 20]
            cp 3
            jr z, .spl
            ld a, [hl+]
            and a
            jr nz, .can
            ld a, UP_GREY
            ld [u_pal], a
            ld hl, SP_CANT
            jr .put
.spl:       ld a, [hl]                      ; 1 OK (green), 2 Can't cast, 3 Known (grey), 4 Full (red)
            dec a
            ld e, a
            ld d, 0
            ld hl, .sw
            add hl, de
            add hl, de
            add hl, de
            ld a, [hl+]
            ld [u_pal], a
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            jr .put
.can:       ld e, [hl]                      ; now, with
            inc hl
            ld d, [hl]
            inc hl
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            push hl
            push de
            ld a, l                         ; (green better, red worse)
            sub e
            ld a, h
            sbc d
            ld a, UP_RED
            jr c, .c
            ld a, l
            cp e
            jr nz, .g
            ld a, h
            cp d
            ld a, UP_WHITE
            jr z, .c
.g:         ld a, UP_GREEN
.c:         ld [u_pal], a
            pop de
            call u_ntoa
            ld de, SPQ_N
            call .cp
            ld a, $FF
            ld [de], a
            inc de
            ld a, $C9
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
            pop hl
            push de
            ld d, h
            ld e, l
            call u_ntoa
            pop de
            call .cp
            xor a
            ld [de], a
            ld hl, SPQ_N
.put:       ld a, [sh_k]
            add a, 11
            ld c, a
            ld b, $13
            call u_textr
            ld a, [sh_k]
            inc a
            cp 4
            jp nz, .m
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
.cp:        ld a, [hl+]
            and a
            ret z
            ld [de], a
            inc de
            jr .cp
.pools:     db 98, 109, 158, 171
.sw:        db UP_GREEN
            dw SP_OK
            db UP_WHITE
            dw SP_NOCST
            db UP_GREY
            dw SP_KNOWN
            db UP_RED
            dw SP_FULL
; Equip it now? (FF1's [14]) for a member who can use what was just bought
sp_eqnow:   ld hl, e_ids                    ; (anyone? equipment 1; a spell 1 or 2)
            ld b, 4
.any:       ld a, [hl]
            dec a
            cp 2
            jr c, .q
            ld de, 5
            add hl, de
            dec b
            jr nz, .any
            ret
.q:         ld a, [e_ids + 20]              ; Equip it now? / Teach it now?
            cp 3
            ld a, 16
            jr nz, .qm
            ld a, 20
.qm:        call sp_yn                      ; (No / B: Anything else? and Buy / Sell / Exit again, as
            jp c, .x                        ;   after equipping - Equip it now? and Yes / No stayed)
            jp nz, .x
            ld hl, e_ids                    ; the hand on the first who can
            xor a
.f:         ld [e_ids + 26], a
            ld a, [hl]
            dec a
            cp 2
            jr c, .w
            ld de, 5
            add hl, de
            ld a, [e_ids + 26]
            inc a
            jr .f
.w:         call sp_park
            ld a, [e_ids + 26]
            add a, 11
            ld c, a
            ld b, 3
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld c, 1
            bit 7, a
            jr nz, .mv
            ld c, $FF
            bit 6, a
            jr z, .w
.mv:        ld a, [e_ids + 26]              ; (the next who can, that way)
.mn:        add a, c
            cp 4
            jr nc, .w
            ld b, a
            add a, a
            add a, a
            add a, b
            add a, low(e_ids)
            ld l, a
            ld h, high(e_ids)
            ld a, [hl]
            dec a
            cp 2
            ld a, b
            jr nc, .mn
            ld [e_ids + 26], a
            call sp_mv
            jr .w
.b:         call sp_ok
            call u_hoff
            jr .q
.a:         call sp_ok
            call u_hoff
            ld a, [e_ids + 26]
            ld [m_i], a
            ld a, [e_ids + 20]
            cp 3
            jr nz, .eq
            ld a, CODE1                     ; (a spell: learned - FF3's sound - and the preview again)
            ld hl, shx_teach
            call far_call
            ld a, $A3
            ld [S49], a
            ld a, CODE1
            ld hl, shx_pv
            call far_call
            call sp_pvdraw
            jr .x
.eq:        ld a, CODE1
            ld hl, shx_eqp
            call far_call
            ld a, [u_eres]
            and a
            jr z, .ok
            inc a                           ; ($FF: the bag full; 1: not with the other hand)
            ld a, 19
            jr z, .er
            ld a, 18
.er:        ld [sp_msg], a
            ld a, SFX_ERR
            ld [S49], a
            call sp_mdraw
            call u_flush
            jp .w
.ok:        ld a, CODE1                     ; (the preview again: worn now)
            ld hl, shx_pv
            call far_call
            call sp_pvdraw
            ld a, [e_ids + 21]              ; the old one: buy it back? (not when it would fetch
            and a                           ;   nothing)
            jr z, .x
            ld [sh_id], a
            ld a, [e_ids + 23]
            ld [sh_cur], a
            ld a, [e_ids + 22]
            ld [sh_n], a
            call sp_sval
            ld a, [sh_val]
            ld b, a
            ld a, [sh_val + 1]
            or b
            ld b, a
            ld a, [sh_val + 2]
            or b
            jr z, .x
            ld a, 17
            call sp_yn
            jr c, .x
            jr nz, .x
            call sp_sell
            call sp_gil
.x:         ld a, 2                         ; Thank you so much! Anything else? (bought), and Buy /
            ld [sp_msg], a                  ;   Sell / Exit again
            call sp_mdraw
            xor a
            ld [sp_set], a
            ld [sp_ch], a
            jp sp_cdraw
; the spell under the hand (magic shops): its description (spelldesc3.py, MPD_BANK) in the message
; window at once (FF1's [47]); anything else: the message as it is
sp_desc:    ld a, [sh_lc]
            add a, low(EV_TRIG + 1)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            cp $C8
            jp c, sp_mdraw
            sub $C8
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $6000
            add hl, de
            ld de, U_FBUF
            ld bc, 64
            ld a, MPD_BANK
            call rd_copy
            ld bc, $0101
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld b, 1
            inc c
            ld a, c
            cp 3
            jr nz, .cl
            xor a
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld hl, U_FBUF
            ld bc, $0101
            call u_text
            ld bc, $0102
            call u_text
            ld a, 1
            ld [uf_req], a
            ret
; message A and Yes / No (Yes first): Z Yes, carry B
sp_yn:      ld [sp_msg], a
            call sp_mdraw
            ld a, 3
            ld [sp_set], a
            xor a
            ld [sp_ch], a
            call sp_cdraw
            call sp_chand
            call u_flush
            jp sp_choose
; the box was at the top (the preview): the message and choices windows again
sp_top:     ld a, [e_ids + 24]
            and a
            ret z
            ld bc, $0000
            ld de, $1404
            call u_box
            ld bc, $0004
            ld de, $1403
            call u_box
            call sp_mdraw
            jp sp_cdraw
sp_qcost:   ld a, [sh_mode]
            and a
            jp z, sq_cost
; selling: sh_own = sh_cap = the slot's count; sh_val = the price of sh_id x sh_n / 2
sp_sval:    ld a, [sh_cur]
            add a, low(GS + $E0)
            ld l, a
            ld h, high(GS + $E0)
            ld a, [hl]
            ld [sh_own], a
            ld [sh_cap], a
            ld a, [sh_id]
            call sq_price
            ld a, [sh_n]
            call sq_mul
            srl c
            rr d
            rr e
            ld a, e
            ld [sh_val], a
            ld a, d
            ld [sh_val + 1], a
            ld a, c
            ld [sh_val + 2], a
            ret
; the sale: sh_n of slot sh_cur gone (the slot emptied at 0), sh_val added to the gil (capped)
sp_sell:    ld a, [sh_cur]
            add a, low(GS + $E0)
            ld l, a
            ld h, high(GS + $E0)
            ld a, [sh_n]
            ld b, a
            ld a, [hl]
            sub b
            ld [hl], a
            jr nz, .g
            ld a, l
            sub $20
            ld l, a
            ld [hl], 0
.g:         ld a, [sh_val]
            ld e, a
            ld a, [sh_val + 1]
            ld d, a
            ld a, [sh_val + 2]
            ld c, a
            jp gil_add
; sh_val = the cost of sh_n of goods sh_lc, as FF3's bundles would come to: tens at the price of 10,
; then fours at the price of 4, then ones; sh_own = the count carried, sh_cap = how many more fit
; (99 in a slot; 0 with no slot free)
sq_cost:   ld a, [sh_lc]
            add a, low(EV_TRIG + 1)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            ld [sh_id], a
            xor a
            ld [sh_val], a
            ld [sh_val + 1], a
            ld [sh_val + 2], a
            ld a, [sh_n]                    ; tens, the rest
            ld b, 0
.t:         cp 10
            jr c, .t1
            sub 10
            inc b
            jr .t
.t1:        ld c, a
            push bc
            ld a, b
            ld b, 2
            call .add                       ; B = bundle, A = how many
            pop bc
            ld a, c
            srl a
            srl a                           ; fours
            push bc
            ld b, 1
            call .add
            pop bc
            ld a, c
            and 3                           ; ones
            ld b, 0
            call .add
            ld a, [sh_id]                   ; carried / room
            call sq_find
            ld a, 0
            jr c, .nf
            ld a, [hl]
            and a
            ld a, 0
            jr z, .em
            ld a, l
            add a, $20
            ld l, a
            ld a, [hl]
.em:        ld [sh_own], a
            ld b, a
            ld a, 99
            sub b
            jr nc, .cp
            xor a
.cp:        ld [sh_cap], a
            ret
.nf:        ld [sh_own], a
            ld [sh_cap], a
            ret
.add:       and a                           ; sh_x += A x the price of bundle B
            ret z
            ld [sh_tn], a
            ld a, b
            ld [sh_t0], a
            ld a, [sh_id]
            call sq_pq
            ld a, [sh_tn]
            call sq_mul
            ld a, [sh_val]                  ; (sh_pq uses sh_x: the sum in sh_val)
            add a, e
            ld [sh_val], a
            ld a, [sh_val + 1]
            adc a, d
            ld [sh_val + 1], a
            ld a, [sh_val + 2]
            adc a, c
            ld [sh_val + 2], a
            ret
; (copies of shop.s's sh_price / sh_pq / sh_mul / sh_find: bank CODE1 is full)
sq_price:   ld l, a                         ; item A -> CDE (10/9E00 + 2 id)
            ld h, 0
            add hl, hl
            ld de, $4200
            add hl, de
            ld a, GAME_BANK
            call rd_byte
            ld e, a
            ld a, GAME_BANK
            call rd_byte
            ld d, a
            ld c, 0
            ret
sq_pq:      call sq_price                   ; item A's price for bundle sh_t0 (as sh_pq)
            ld a, [sh_t0]
            and a
            ret z
            cp 1
            ld b, 4
            ld a, 26
            jr z, .x
            ld b, 10
            ld a, 51
.x:         ld [sh_f], a
            ld a, b
            call sq_mul
            ld a, e
            ld [sh_x], a
            ld a, d
            ld [sh_x + 1], a
            ld a, c
            ld [sh_x + 2], a
            ld a, [sh_f]
            call sq_mul
            ld a, [sh_x]
            sub d
            ld e, a
            ld a, [sh_x + 1]
            sbc c
            ld d, a
            ld a, [sh_x + 2]
            sbc 0
            ld c, a
            ret
sq_mul:     push hl                         ; CDE * A -> CDE (24 bits)
            ld b, a
            ld hl, 0
            xor a
            ld [sh_hi], a
.l:         srl b
            jr nc, .s
            ld a, l
            add a, e
            ld l, a
            ld a, h
            adc a, d
            ld h, a
            ld a, [sh_hi]
            adc a, c
            ld [sh_hi], a
.s:         sla e
            rl d
            rl c
            ld a, b
            and a
            jr nz, .l
            ld e, l
            ld d, h
            ld a, [sh_hi]
            ld c, a
            pop hl
            ret
sq_find:    ld b, a                         ; the item's bag slot, else a free one (carry: none)
            ld hl, GS + $C0
.f:         ld a, [hl]
            cp b
            ret z
            inc l
            ld a, l
            cp low(GS + $E0)
            jr nz, .f
            ld hl, GS + $C0
.e:         ld a, [hl]
            and a
            ret z
            inc l
            ld a, l
            cp low(GS + $E0)
            jr nz, .e
            scf
            ret

; the window's words: the item (icon, name), Owned and its count, How many?, Total (pool 70-119:
; the goods' rows under the window)
sp_qlab:    ld a, 70
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [sh_id]                   ; (set by sq_cost / shx_sval)
            call u_iname
            call sp_qr                      ; (rows 10-13, or 1-4 with the box at the top)
            ld b, 3
            call u_text
            ld a, UP_LABEL
            ld [u_pal], a
            call sp_qr
            inc c
            ld b, 3
            ld hl, SP_OWN
            call u_text
            call sp_qr
            inc c
            inc c
            ld b, 3
            ld hl, SP_HOW
            call u_text
            call sp_qr
            inc c
            inc c
            inc c
            ld b, 3
            ld hl, SP_TOT
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [sh_own]
            ld e, a
            ld d, 0
            call u_ntoa
            call sp_qr
            inc c
            ld b, $11
            jp u_textr
; C = the How many? box's first text row (10; 1 at the top)
sp_qr:      ld c, 10
            ld a, [e_ids + 24]
            and a
            ret z
            ld c, 1
            ret
; the number (yellow, arrows either side) and the total (pool 120-139)
sp_qval:    call sp_qr                      ; (cells 10-16 of its rows 3-4 cleared)
            inc c
            inc c
            call .row
            inc c
            call .row
            jr .go
.row:       ld b, 10
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 17
            jr nz, .cl
            ret
.go:
            ld a, 120
            ld [u_pool], a
            ld a, [sh_n]
            ld e, a
            ld d, 0
            call u_ntoa                     ; < number > in SPQ_N
            ld de, SPQ_N
            ld a, $D4
            ld [de], a
            inc de
            ld a, $FF
            ld [de], a
            inc de
.cp:        ld a, [hl+]
            and a
            jr z, .ce
            ld [de], a
            inc de
            jr .cp
.ce:        ld a, $FF
            ld [de], a
            inc de
            ld a, $C9
            ld [de], a
            inc de
            xor a
            ld [de], a
            ld a, UP_YELLOW
            ld [u_pal], a
            ld hl, SPQ_N
            call sp_qr
            inc c
            inc c
            ld b, $11
            call u_textr
            ld a, 130
            ld [u_pool], a
            ld a, [sh_mode]                 ; (buying: red when the gil will not cover it)
            and a
            call z, sp_afford
            ld a, UP_WHITE
            jr nc, .w
            ld a, UP_RED
.w:         ld [u_pal], a
            ld a, [sh_val]
            ld e, a
            ld a, [sh_val + 1]
            ld d, a
            ld a, [sh_val + 2]
            ld c, a
            call sp_n24
            call sp_qr
            inc c
            inc c
            inc c
            ld b, $11
            call u_textr
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
; carry if the gil < sh_val (as shop.s sh_gilok)
sp_afford:  ld hl, GS + $1E
            ld a, [sh_val + 2]
            ld b, a
            ld a, [hl-]
            cp b
            ret nz
            ld a, [sh_val + 1]
            ld b, a
            ld a, [hl-]
            cp b
            ret nz
            ld a, [sh_val]
            ld b, a
            ld a, [hl]
            cp b
            ret

; ---- the screen
sp_scr:     call oam_hide
            call u_cls
            ld bc, $0000
            ld de, $1404
            call u_box
            ld bc, $0004
            ld de, $1403
            call u_box
            ld bc, $0007
            ld de, $140B
            call u_box
            call sp_mdraw
            call sp_gil
            ld a, [sp_kind]                 ; (the fat chocobo: no name)
            and a
            ret nz
            ld a, 60                        ; the shop's name (types 7-10)
            ld [u_pool], a
            ld a, UP_LABEL
            ld [u_pal], a
            ld a, [EV_TRIG]
            sub 7
            and 3
            ld hl, SP_TITLE
            call sp_str
            ld bc, $0108
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
; HL = string A of the table HL (this bank)
sp_str:     add a, a
            ld e, a
            ld d, 0
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ret
; the message sp_msg (two lines; $2B with the value sh_val between its parts)
sp_mdraw:   ld bc, $0101
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld b, 1
            inc c
            ld a, c
            cp 3
            jr nz, .cl
            xor a
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [sp_msg]
            cp 5
            jr z, .val
            ld hl, SP_MSG
            call sp_str
            ld bc, $0101
.ln:        push bc
            call u_text
            pop bc
            dec hl
            ld a, [hl+]
            cp 1
            jr nz, .x
            inc c
            jr .ln
.x:         ld a, 1
            ld [uf_req], a
            ret
.val:       ld bc, $0101                    ; That will come to / n Gil.
            ld hl, SP_V1
            call u_text
            ld a, [sh_val]
            ld e, a
            ld a, [sh_val + 1]
            ld d, a
            ld a, [sh_val + 2]
            ld c, a
            call sp_n24                     ; (the number and " Gil." as one string: two calls
            ld de, $DB80                    ;   left a gap - as in_speech)
            call bx_cp
            ld hl, SP_V2
            call bx_cp
            xor a
            ld [de], a
            ld bc, $0102
            ld hl, $DB80
            call u_text
            jr .x
; CDE -> HL = its digits (sp_nb)
sp_n24:     ld hl, sp_nb + 7
            ld [hl], 0
.d:         push hl
            ld b, 24
            xor a
.l:         sla e
            rl d
            rl c
            rla
            cp 10
            jr c, .n
            sub 10
            inc e
.n:         dec b
            jr nz, .l
            pop hl
            dec hl
            add a, $80
            ld [hl], a
            ld a, c
            or d
            or e
            jr nz, .d
            ret
; the Gil (row 5, at the right; pool 52-59)
sp_gil:     ld bc, $0C08
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld a, 52
            ld [u_pool], a
            ld a, [GS + $1C]
            ld e, a
            ld a, [GS + $1D]
            ld d, a
            ld a, [GS + $1E]
            ld c, a
            call sp_n24
            ld a, UP_WHITE
            ld [u_pal], a
            ld bc, $1308
            call u_textr
            ld a, UP_LABEL
            ld [u_pal], a
            ld bc, $0C08
            ld hl, U_GIL
            call u_text
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, 1
            ld [uf_req], a
            ret
; the choices of set sp_set (0 Buy / Sell / Exit, 1 1 / 4 / 10, 2 1 / All) on row 5 at cells 3,
; 8, 13 (pool 40-51)
sp_cdraw:   ld a, [sp_crow]
            ld c, a
            ld b, 1
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld a, [sp_cpool]
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [sp_set]
            ld hl, SP_SETS
            call sp_str                     ; (count, then the words)
            ld a, [hl+]
            ld [sp_n], a
            ld de, sp_cols                  ; (the words' cells)
            ld b, 3
.cc:        ld a, [hl+]
            ld [de], a
            inc de
            dec b
            jr nz, .cc
            xor a
            ld [sp_t], a
.w:         ld a, [sp_t]
            add a, low(sp_cols)
            ld e, a
            ld d, high(sp_cols)
            ld a, [de]
            ld b, a
            ld a, [sp_crow]
            ld c, a
            call u_text
            ld a, [sp_t]
            inc a
            ld [sp_t], a
            ld b, a
            ld a, [sp_n]
            cp b
            jr nz, .w
            ld a, 1
            ld [uf_req], a
            ret
; the hand over the choices (left / right; A: carry clear, A = the choice; B: carry)
sp_choose:  ld a, [sp_set]
            ld hl, SP_SETS
            call sp_str
            ld a, [hl]
            ld [sp_n], a
.l:         call sp_chc
            ld b, a
            ld a, [sp_crow]
            ld c, a
            call u_hand
            call wait_vbl
            call u_keys
            ld a, [m_new]
            bit 1, a
            jr nz, .b
            bit 0, a
            jr nz, .a
            ld b, a
            ld a, [sp_ch]
            bit 5, b
            jr z, .r
            and a
            jr z, .l
            dec a
            jr .s
.r:         bit 4, b
            jr z, .l
            inc a
            ld c, a
            ld a, [sp_n]
            cp c
            jr z, .l
            ld a, c
.s:         ld [sp_ch], a
            call sp_mv
            jr .l
.b:         call sp_ok
            scf
            ret
.a:         call sp_ok
            ld a, [sp_ch]
            and a
            ret
; the hands as the list's loop (.bl / .sl) puts them, set before the canvas goes (one V-Blank for
; both: the sprites go with the canvas, uflush.s); the shown ones held till then
sp_lhand:   call u_ofreeze
            call sp_park
            ld a, [sh_mode]
            and a
            jr nz, .s
            ld a, [sh_lc]
            jr .h
.s:         ld a, [sh_top]
            ld b, a
            ld a, [sh_cur]
            sub b
.h:         add a, SP_ROW
            ld c, a
            ld b, 3
            jp u_hand
; the hand at the choice (as sp_choose puts it), the parked one off
sp_chand:   call u_ofreeze
            call sp_poff
            call sp_chc
            ld b, a
            ld a, [sp_crow]
            ld c, a
            jp u_hand
; the parked hand at the choice (OAM 24-27) while the list is chosen from
sp_park:    call sp_chc
            add a, a
            add a, a
            add a, a
            ld b, a
            ld a, [sp_crow]
            add a, a
            add a, a
            add a, a
            ld c, a
            ld hl, oam_buf + 4 * 24
            jp u_handh
; the cell of choice sp_ch -> A
sp_chc:     ld a, [sp_ch]
            add a, low(sp_cols)
            ld l, a
            ld h, high(sp_cols)
            ld a, [hl]
            ret
sp_poff:    ld hl, oam_buf + 4 * 24
            ld b, 4
            xor a
.o:         ld [hl+], a
            inc hl
            inc hl
            inc hl
            dec b
            jr nz, .o
            ret

; the list: the goods (sh_mode 0) or the bag from sh_top (1), rows 9-16
sp_list:    xor a
.r:         ld [sh_k], a
            call sp_row
            ld a, [sh_k]
            inc a
            cp 8
            jr nz, .r
            ld a, 1
            ld [uf_req], a
            ret
sp_row:     ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 1
.cl:        push bc
            ld a, U_FILL
            call u_cell
            pop bc
            inc b
            ld a, b
            cp 19
            jr nz, .cl
            ld a, [sh_k]                    ; its tiles: 70 + 14 k
            ld b, a
            add a, a
            add a, a
            add a, a
            sub b
            add a, a
            add a, SP_LP
            ld [u_pool], a
            ld a, UP_WHITE
            ld [u_pal], a
            ld a, [sh_mode]
            cp 2
            ret z                           ; (2: none)
            cp 3
            jr z, .sto
            and a
            jr nz, .inv
            ld a, [sh_k]
            add a, low(EV_TRIG + 1)
            ld l, a
            ld h, high(EV_TRIG + 1)
            ld a, [hl]
            and a
            ret z
            call u_iname
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_text
            ld a, [sh_k]                    ; its price (sh_pr + 3 k)
            ld b, a
            add a, a
            add a, b
            add a, low(sh_pr)
            ld l, a
            ld h, high(sh_pr)
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld c, [hl]
            call sp_n24
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 19
            jp u_textr
.sto:       ld a, [sh_top]                  ; (the fat chocobo's storage: ch_list, $6300 + id)
            ld b, a
            ld a, [sh_k]
            add a, b
            ld l, a
            ld h, high(ch_list)
            ld a, [hl]
            and a
            ret z
            push af
            call u_iname
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_text
            pop af
            ld l, a
            ld h, high(GS + $300)
            ld e, [hl]
            ld d, 0
            call u_ntoa
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 19
            jp u_textr
.inv:       ld a, [sh_top]
            ld b, a
            ld a, [sh_k]
            add a, b
            add a, low(GS + $C0)
            ld l, a
            ld h, high(GS + $C0)
            ld a, [hl]
            and a
            ret z
            push hl
            call u_iname
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 3
            call u_text
            pop hl
            ld a, l
            add a, $20
            ld l, a
            ld e, [hl]
            ld d, 0
            call u_ntoa
            ld a, [sh_k]
            add a, SP_ROW
            ld c, a
            ld b, 19
            jp u_textr

section wram, $DFB0                         ; (WRAM 2: shared with the file screen's bytes)
sp_msg:     ds 1
sq_nw:      ds 1                            ; (How many?'s box: the gradient's windows before it; $FF none)
sp_set:     ds 1
sp_ch:      ds 1
sp_n:       ds 1
sp_nb:      ds 16
sp_crow:    ds 1
sp_t:       ds 1
sp_cpool:   ds 1
sp_kind:    ds 1
sp_cols:    ds 3
