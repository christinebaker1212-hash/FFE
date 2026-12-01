; FF2 native engine: the Bestiary and the Arena (FF1's extras with FF2's monsters; bank BEST_BANK,
; its data from the user's ROM at $4000: best.py). Every battle marks its monsters as met (the save's
; native part, BST_SEEN: 16 bytes, one bit each). The Bestiary lists the 128 monsters (met ones by
; name), A shows a met one's page: FF2's values for it (HP, MP, hits x attack, accuracy, defense,
; evasion and magic defense as FF2 keeps them, resisted / weak / absorbed elements, types). The Arena:
; the same list, A fights the first formation holding that monster with the party as it is; nothing
; of the fight is kept (the save page as it was, a defeat no game over).

BST_SEEN   = ext_page + $80
BST_STATS  = $4000
BST_ARENA  = $4800
BST_NAMES  = $4880
BST_ROWS   = 12

section wram, $CDE0
bst_k:      ds 1            ; the monster under the hand (kept)
bst_mode:   ds 1            ; 0 Bestiary, 1 Arena
ar_on:      ds 1            ; an Arena fight: no game over
bst_n:      ds 1
bst_row:    ds 1

section bank BEST_BANK, $5800
; A = 0 the Bestiary, 1 the Arena
bst_run:    ld [bst_mode], a
            ld a, 1
            ld [menu_snd], a
.dr:        call bst_list
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [bst_k]
            ld c, a
            bit 7, b
            jr z, .nd
            inc a
            and $7F
.nd:        bit 6, b
            jr z, .nu
            dec a
            and $7F
.nu:        bit 4, b
            jr z, .nr
            add a, BST_ROWS
            cp 128
            jr c, .nr
            ld a, 127
.nr:        bit 5, b
            jr z, .nl
            sub BST_ROWS
            jr nc, .nl
            xor a
.nl:        cp c
            jr z, .l
            ld [bst_k], a
            ld b, a                         ; (same page: only the hand)
            ld a, c
            call bst_pg
            ld c, a
            ld a, b
            call bst_pg
            cp c
            jr nz, .np
            call bst_hand
            jr .l
.np:        ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            jr .dr
.a:         ld a, [bst_k]
            call bst_seen
            jr nz, .ok
            call snd_err
            jr .l
.ok:        ld a, [bst_mode]
            and a
            jr nz, .f
            call bst_page
.w:         call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr z, .w
            jr .dr
.f:         call bst_fight
            jr .dr

; A = monster -> A = its page's first monster
bst_pg:     push bc
            ld b, 0
.l:         cp BST_ROWS
            jr c, .x
            sub BST_ROWS
            inc b
            jr .l
.x:         ld a, b
            add a, a                        ; x 12
            add a, b
            add a, a
            add a, a
            pop bc
            ret

; A = monster: NZ when met (keeps BC, DE, HL)
bst_seen:   push hl
            push bc
            ld c, a
            srl a
            srl a
            srl a
            ld hl, BST_SEEN
            add a, l
            ld l, a
            jr nc, .h
            inc h
.h:         ld a, c
            and 7
            call bit_mask
            and [hl]
            pop bc
            pop hl
            ret

; HL = a text in this bank -> copied to bs_line; HL = bs_line
bst_cp:     ld de, bs_line
.c:         ld a, [hl+]
            ld [de], a
            inc de
            and a
            jr nz, .c
            ld hl, bs_line
            ret
; HL = a text in this bank, B, C, A = style
bst_tx:     push af
            push bc
            call bst_cp
            pop bc
            pop af
            FAR UI_BANK, tx
            ret

; the list: title and count, twelve monsters a page (numbers right), the hand
bst_list:   FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 3
            FAR UI_BANK, win
            ld bc, 0 * 256 + 3
            ld de, 20 * 256 + 15
            FAR UI_BANK, win
            ld hl, bst_w0
            ld a, [bst_mode]
            and a
            jr z, .t
            ld hl, bst_w1
.t:         ld bc, 8 * 256 + 1
            ld a, S_GOLD
            call bst_tx
            ld hl, BST_SEEN                 ; met: n / 128
            ld c, 16
            ld b, 0
.cn:        ld a, [hl+]
.cb:        and a
            jr z, .cx
            srl a
            jr nc, .cb
            inc b
            jr .cb
.cx:        dec c
            jr nz, .cn
            ld l, b
            ld h, 0
            ld bc, 124 * 256 + 1
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_num
            ld hl, bst_of
            ld bc, 126 * 256 + 1
            ld a, S_DIM
            call bst_tx
            ld a, [bst_k]
            call bst_pg
            ld [bst_n], a
            ld a, 4
            ld [bst_row], a
.r:         ld a, [bst_n]
            cp 128
            jr nc, .rx
            call bst_seen
            ld hl, bst_unk
            jr z, .u
            ld a, [bst_n]                   ; the name
            add a, a
            ld l, a
            ld h, 0
            ld de, BST_NAMES
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
.u:         ld a, [bst_row]
            ld c, a
            ld b, 32
            ld a, S_WHITE
            call bst_tx
            ld a, [bst_n]                   ; its number
            inc a
            ld l, a
            ld h, 0
            ld a, [bst_row]
            ld c, a
            ld b, 151
            ld a, S_DIM | S_COND | S_RIGHT
            FAR UI_BANK, tx_num
            ld hl, bst_n
            inc [hl]
            ld hl, bst_row
            inc [hl]
            ld a, [hl]
            cp 4 + BST_ROWS
            jr c, .r
.rx:        FAR UI_BANK, scr_show
            ; fall through
bst_hand:   ld a, [bst_k]
            call bst_pg
            ld b, a
            ld a, [bst_k]
            sub b
            add a, 4
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 15
            FAR UI_BANK, hand_at
            ret

; a met monster's page (bst_k)
bst_page:   ld b, $FF
            FAR UI_BANK, hand_at
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 18
            FAR UI_BANK, win
            ld a, [bst_k]                   ; the name
            add a, a
            ld l, a
            ld h, 0
            ld de, BST_NAMES
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            ld bc, 8 * 256 + 1
            ld a, S_GOLD
            call bst_tx
            ld hl, bst_lab                  ; the labels: row, x, text
.lb:        ld a, [hl+]
            and a
            jr z, .lx
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, S_DIM
            push hl
            call bst_tx
            pop hl
.sk:        ld a, [hl+]
            and a
            jr nz, .sk
            jr .lb
.lx:        ld hl, bst_val                  ; the values: row, x (right), record offset, 2 bytes?
.vl:        ld a, [hl+]
            and a
            jr z, .vx
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, [hl+]
            ld e, a
            ld a, [hl+]
            push hl
            push bc
            ld d, a
            call bst_rec
            ld a, l
            add a, e
            ld l, a
            ld a, [hl+]
            ld e, a
            ld a, d
            and a
            ld d, 0
            jr z, .one
            ld d, [hl]
.one:       ld h, d
            ld l, e
            pop bc
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_num
            pop hl
            jr .vl
.vx:        ld a, 11                        ; elements and types, from row 11
            ld [bst_row], a
            call bst_rec                    ; resisted, weak, absorbed: the elements' words
            ld de, 12
            add hl, de
            push hl
            ld a, [hl]
            ld hl, bst_res
            call bst_bits
            pop hl
            inc hl
            push hl
            ld a, [hl]
            ld hl, bst_weak
            call bst_bits
            pop hl
            inc hl
            push hl
            ld a, [hl]
            ld hl, bst_abs
            call bst_bits
            pop hl
            inc hl
            ld a, [hl]
            ld hl, bst_typ
            call bst_bits
            FAR UI_BANK, scr_show
            ld b, $FF
            FAR UI_BANK, hand_at
            ret
; HL = bst_k's record
bst_rec:    ld a, [bst_k]
            swap a
            ld l, a
            and $0F
            add a, high(BST_STATS)
            ld h, a
            ld a, l
            and $F0
            ld l, a
            ret
; A = bits, HL = the label then its eight words (bit 7 first): the label, then the words of the
; bits set, three a line (condensed) from x 56
bst_bits:   and a
            ret z
            ld e, a
            ld a, [bst_row]
            cp 17
            ret nc
            ld c, a
            ld b, 8
            ld a, S_DIM
            push de
            push hl
            call bst_tx
            pop hl
            pop de
.sk:        ld a, [hl+]                     ; past the label
            and a
            jr nz, .sk
            ld d, 0                         ; D = words on this line
            ld bc, bs_line + 24             ; (the line built at bs_line + 24)
            ld a, 8
.bit:       push af
            sla e
            jr nc, .nx
            ld a, d                         ; a word: a space before all but the first
            and a
            jr z, .w
            ld a, $FF
            ld [bc], a
            inc bc
.w:         push hl
.wc:        ld a, [hl+]
            and a
            jr z, .we
            ld [bc], a
            inc bc
            jr .wc
.we:        pop hl
            inc d
            ld a, d
            cp 3
            call z, .flush
.nx:        ld a, [hl+]                     ; past this word
            and a
            jr nz, .nx
            pop af
            dec a
            jr nz, .bit
            ld a, d
            and a
            ret z
.flush:     xor a
            ld [bc], a
            push hl
            push de
            ld hl, bs_line + 24
            ld a, [bst_row]
            ld c, a
            ld b, 56
            ld a, S_WHITE | S_COND
            FAR UI_BANK, tx
            ld hl, bst_row
            inc [hl]
            pop de
            pop hl
            ld d, 0
            ld bc, bs_line + 24
            ret

; the Arena: the first formation with this monster, the party as it is; afterwards the save page
; as it was (cartridge RAM $B500 holds it meanwhile), the menus' look back
bst_fight:  ld a, [bst_k]
            ld hl, BST_ARENA
            add a, l
            ld l, a
            ld a, [hl]
            cp $FF
            jp z, snd_err
            push af
            FAR UI_BANK, sram_on
            ld hl, save_page
            ld de, $B500
            ld bc, $300
            call memcpy
            FAR UI_BANK, sram_off
            FAR UI_BANK, fade_out
            ld a, 1
            ld [ar_on], a
            pop af
            FAR BTL_BANK, battle_go
            xor a
            ld [ar_on], a
            FAR UI_BANK, sram_on
            ld hl, $B500
            ld de, save_page
            ld bc, $300
            call memcpy
            FAR UI_BANK, sram_off
            FAR UI_BANK, ui_restore
            ld a, 1
            ld [menu_snd], a
            ret

bst_w0:     db @"Bestiary", 0
bst_w1:     db @"Arena", 0
bst_of:     db @"/128", 0
bst_unk:    db @"- - - - -", 0
bst_lab:    db 3, 8, @"HP", 0
            db 3, 84, @"MP", 0
            db 5, 8, @"Attack", 0
            db 5, 96, @"x", 0
            db 6, 8, @"Accuracy", 0
            db 6, 130, @"%", 0
            db 7, 8, @"Defense", 0
            db 8, 8, @"Evasion", 0
            db 8, 96, @"x", 0
            db 8, 130, @"%", 0
            db 9, 8, @"M.Def", 0
            db 9, 96, @"x", 0
            db 9, 130, @"%", 0
            db 0
bst_val:    db 3, 72, 0, 1                  ; row, x (right), offset, 2 bytes?
            db 3, 144, 2, 1
            db 5, 92, 4, 0
            db 5, 128, 6, 0
            db 6, 128, 5, 0
            db 7, 128, 7, 0
            db 8, 92, 8, 0
            db 8, 128, 9, 0
            db 9, 92, 10, 0
            db 9, 128, 11, 0
            db 0
bst_res:    db @"Resist", 0
            db @"Ice", 0, @"Body", 0, @"Poison", 0, @"Death", 0, @"Bolt", 0, @"Mind", 0, @"Fire", 0, @"Matter", 0
bst_weak:   db @"Weak", 0
            db @"Ice", 0, @"Body", 0, @"Poison", 0, @"Death", 0, @"Bolt", 0, @"Mind", 0, @"Fire", 0, @"Matter", 0
bst_abs:    db @"Absorb", 0
            db @"Ice", 0, @"Body", 0, @"Poison", 0, @"Death", 0, @"Bolt", 0, @"Mind", 0, @"Fire", 0, @"Matter", 0
bst_typ:    db @"Type", 0
            db @"Undead", 0, @"Werebeast", 0, @"Dragon", 0, @"Mage", 0, @"Giant", 0, @"Earth", 0, @"Aquatic", 0, @"Magic beast", 0
