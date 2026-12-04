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
bst_cn:     ds 1            ; the Bestiary's code: presses matched so far

section bank BEST_BANK, $5800
; A = 0 the Bestiary, 1 the Arena
bst_run:    ld [bst_mode], a
            ld a, 1
            ld [menu_snd], a
.dr:        call bst_list
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            and a
            call nz, bst_code
            jr nc, .nc
            ld a, 2                         ; (completed: drawn again in place)
            ld [scr_quiet], a
            jr .dr
.nc:        bit 1, b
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
            call sp_run
            jr .dr
.f:         call bst_fight
            jr .dr

; ---- the Bestiary's code (owner): Up Up Up Down Down Down Left Left Left Right Right Right on its
; list completes it: every monster some battle holds marked as met (as bst_all counts them). B = the
; press (kept, the hand still moves); carry: completed now
bst_code:   ld a, [bst_mode]
            and a
            ret nz                          ; (the Arena: no)
            ld a, [bst_cn]
            ld e, a
            ld d, 0
            ld hl, bst_cseq
            add hl, de
            ld a, [hl]
            cp b
            jr z, .ok
            xor a                           ; (wrong: from the start; this press may begin it)
            ld [bst_cn], a
            ld a, [bst_cseq]
            cp b
            jr z, .s1
            and a                           ; (NC: cp leaves carry for a press above Up: Down)
            ret
.s1:        ld a, 1
            ld [bst_cn], a
            and a
            ret
.ok:        ld a, e
            inc a
            ld [bst_cn], a
            cp 12
            ccf
            ret nc
            xor a
            ld [bst_cn], a
            push bc
            ld c, 0
.m:         ld hl, BST_ARENA
            ld a, c
            call tb_a
            cp $FF
            jr z, .n
            ld a, c                         ; met: its bit set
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
            or [hl]
            ld [hl], a
.n:         inc c
            bit 7, c
            jr z, .m
            ld a, SFX_OK
            call sfx_play
            pop bc
            scf
            ret
bst_cseq:   db PAD_UP, PAD_UP, PAD_UP, PAD_DOWN, PAD_DOWN, PAD_DOWN
            db PAD_LEFT, PAD_LEFT, PAD_LEFT, PAD_RIGHT, PAD_RIGHT, PAD_RIGHT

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
            call sp_ctr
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
            db @"Undead", 0, @"Werebeast", 0, @"Dragon", 0, @"Mage", 0, @"Giant", 0, @"Heavy", 0, @"Aquatic", 0, @"Aerial", 0

; ==== Extras (the menu from the main menu; src/extras.s keeps its RAM), the Sound Test, Codes, Rewards
BST_RUSH   = $57C0          ; (best.py: the Boss Rush's battles, $FF ends)
GOLD_R     = 14             ; the gold windows' colour (RGB, 0-31)
GOLD_G     = 10
GOLD_B     = 1

section bank BEST_BANK, $6000
ex_main:    ld a, 1
            ld [menu_snd], a
            call ex_list
            call ex_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [ex_n]
            ld c, a
            ld a, [ex_k]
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
.nu:        ld [ex_k], a
            call ex_hand
            jr .l
.a:         ld a, [ex_k]
            call ex_idk
            and a
            jr nz, .n0
            call snt_run
            jr .k
.n0:        cp 3
            jr nc, .n3
            dec a                           ; Bestiary (0), Arena (1: a file's party first)
            jr z, .b
            call ex_pty
            jr c, ex_main
            ld a, 1
.b:         call bst_run
            jr .k
.n3:        jr nz, .n4
            call cd_run
            jr .k
.n4:        call rw_run
.k:         call ex_keep
            jr ex_main

; ---- Extras from the title (its only door, docs/gb-title-screen.md "Extras"): no file is loaded, so
; Extras shows the cartridge's own record (GX, cartridge RAM bank 0 $BE00): every monster met in any
; file or the suspend point, the codes, the gold windows and the Boss Rush's best time. A file loads
; it (gx_apply: rec_mend, New Game); saving, suspending and the Konami Code write back (gx_save).
; Layout: 'X' '2', met (16), CF_CODE, rewards (bit 1 gold windows), the best time (3), a 16-bit sum of
; the 23 bytes before. RAM enabled only around each access (Lot Check).
GX         = $BE00

; the title's Extras: the cartridge's record as the native part, no party
ex_open:    call gx_sync
            call gx_view
            FAR UI_BANK, cf_apply
            jp ex_main
; after each of Extras' screens: whatever changed into the record, then the record shown again
ex_keep:    call gx_save
            call gx_view
            FAR UI_BANK, cf_apply
            ret
; a file's party for the Arena / Boss Rush / the Ribbon (the title's file list): carry when none chosen
ex_pty:     FAR TITLE_BANK, t_pick
            ret c
            FAR UI_BANK, cf_apply           ; (the file in its own colours)
            and a
            ret

; every file in use and the suspend point into the record (the title: SV_SUMMARY scanned); a record
; not there yet starts from them (their codes, gold windows, the first best time)
gx_sync:    FAR UI_BANK, sus_check
            ld a, 0
            rla
            push af
            FAR UI_BANK, sram_on
            ld c, 0
            call gx_ok
            jr z, .f
            call gx_zero
            inc c
.f:         ld e, 0
.fl:        ld a, e
            rrca
            rrca
            ld l, a
            ld h, high(SV_SUMMARY)
            ld a, [hl]
            cp 1
            jr nz, .nx
            ld a, e
            add a, a
            add a, a
            add a, $A3
            ld h, a
            push de
            call gx_src
            pop de
.nx:        inc e
            ld a, e
            cp 4
            jr nz, .fl
            pop af
            and a
            jr z, .s
            ld h, high($B300)               ; (the suspend point's native part: save.s SUS + $300)
            call gx_src
.s:         call gx_seal
            FAR UI_BANK, sram_off
            ret
; H = a source's native part ($xx00, RAM on), C = 1 when the record starts from the sources
gx_src:     ld l, $80
            push bc
            call gx_or
            pop bc
            ld a, c
            and a
            ret z
            ld l, low(CF_CODE)
            ld a, [hl+]
            ld b, a
            ld a, [GX + 18]
            or b
            ld [GX + 18], a
            ld a, [hl+]
            and 2
            ld b, a
            ld a, [GX + 19]
            or b
            ld [GX + 19], a
            ld a, [GX + 20]
            ld b, a
            ld a, [GX + 21]
            or b
            ld b, a
            ld a, [GX + 22]
            or b
            ret nz
            ld a, [hl+]
            ld [GX + 20], a
            ld a, [hl+]
            ld [GX + 21], a
            ld a, [hl]
            ld [GX + 22], a
            ret
; the record as the native part (save page and native part cleared first: no party, default Config)
gx_view:    ld hl, save_page
            ld bc, $400
            xor a
            call memset
            FAR UI_BANK, sram_on
            call gx_ok
            jr nz, .x
            ld hl, GX + 2
            ld de, BST_SEEN
            ld bc, 16
            call memcpy
            ld a, [GX + 18]
            ld [CF_CODE], a
            ld a, [GX + 19]
            and 2
            ld [CF_RWD], a
            ld hl, GX + 20
            ld de, CF_RUSH
            ld bc, 3
            call memcpy
.x:         FAR UI_BANK, sram_off
            ret
; the native part into the record: its monsters added, its codes, gold windows and best time kept
gx_save:    FAR UI_BANK, sram_on
            call gx_ok
            call nz, gx_zero
            ld hl, BST_SEEN
            call gx_or
            ld a, [CF_CODE]
            ld [GX + 18], a
            ld a, [CF_RWD]
            and 2
            ld [GX + 19], a
            ld hl, CF_RUSH
            ld de, GX + 20
            ld bc, 3
            call memcpy
            call gx_seal
            FAR UI_BANK, sram_off
            ret
; a file just loaded (or a new game): the record's monsters added, its codes, gold windows, best time
gx_apply:   FAR UI_BANK, sram_on
            call gx_ok
            jr nz, .x
            ld hl, GX + 2
            ld de, BST_SEEN
            ld b, 16
.o:         ld a, [de]
            or [hl]
            ld [de], a
            inc hl
            inc de
            dec b
            jr nz, .o
            ld a, [GX + 18]
            ld [CF_CODE], a
            ld a, [GX + 19]
            and 2
            ld b, a
            ld a, [CF_RWD]
            and 1
            or b
            ld [CF_RWD], a
            ld hl, GX + 20
            ld de, CF_RUSH
            ld bc, 3
            call memcpy
.x:         FAR UI_BANK, sram_off
            ret
; HL = 16 bytes of monsters met: added into the record's
gx_or:      ld de, GX + 2
            ld b, 16
.l:         ld a, [de]
            or [hl]
            ld [de], a
            inc hl
            inc de
            dec b
            jr nz, .l
            ret
; Z when the record is whole (RAM on)
gx_ok:      ld a, [GX]
            cp $58
            ret nz
            ld a, [GX + 1]
            cp $32
            ret nz
            push bc
            call gx_sum
            pop bc
            ld a, [GX + 23]
            cp e
            ret nz
            ld a, [GX + 24]
            cp d
            ret
; DE = the sum of the record's first 23 bytes
gx_sum:     ld hl, GX
            ld de, 0
            ld b, 23
.l:         ld a, [hl+]
            add a, e
            ld e, a
            jr nc, .n
            inc d
.n:         dec b
            jr nz, .l
            ret
gx_seal:    ld a, $58
            ld [GX], a
            ld a, $32
            ld [GX + 1], a
            call gx_sum
            ld a, e
            ld [GX + 23], a
            ld a, d
            ld [GX + 24], a
            ret
gx_zero:    ld hl, GX
            ld b, 25
            xor a
.l:         ld [hl+], a
            dec b
            jr nz, .l
            ret

; the items shown: the three, Codes once the code is found, Rewards once every monster is met
ex_list:    ld hl, ex_ids
            xor a
            ld [hl+], a
            inc a
            ld [hl+], a
            inc a
            ld [hl+], a
            ld c, 3
            ld a, [CF_CODE]
            bit 7, a
            jr z, .c
            ld [hl], 3
            inc hl
            inc c
.c:         call bst_all
            jr nz, .r
            ld [hl], 4
            inc c
.r:         ld a, c
            ld [ex_n], a
            ld a, [ex_k]
            cp c
            ret c
            xor a
            ld [ex_k], a
            ret

; A = k -> A = ex_ids[k]
ex_idk:     ld hl, ex_ids
; HL = a table, A = an index -> A = the byte
tb_a:       add a, l
            ld l, a
            jr nc, .n
            inc h
.n:         ld a, [hl]
            ret

; HL = texts one after another, A = n -> HL = the n-th (keeps C, DE)
ex_nth:     and a
            ret z
            ld b, a
.l:         ld a, [hl+]
            and a
            jr nz, .l
            dec b
            jr nz, .l
            ret

; Z when every monster that some battle holds has been met
bst_all:    push hl
            push bc
            ld c, 0
.l:         ld hl, BST_ARENA
            ld a, c
            call tb_a
            cp $FF
            jr z, .n
            ld a, c
            call bst_seen
            jr z, .no
.n:         inc c
            bit 7, c
            jr z, .l
            xor a
            jr .x
.no:        or 1
.x:         pop bc
            pop hl
            ret

; B = row of the windows' split, E = the lower window's rows: the two windows and the title (HL)
ex_frame:   push hl
            push de
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 4
            FAR UI_BANK, win
            pop de
            ld bc, 0 * 256 + 4
            ld d, 20
            FAR UI_BANK, win
            pop hl
            ld bc, 8 * 256 + 1
            ld a, S_GOLD
            jp bst_tx

ex_draw:    ld hl, ex_ttl
            ld e, 14
            call ex_frame
            ld d, 5                         ; names (rows 5 + 2 k), notes right
            ld e, 0
.i:         push de
            ld a, e
            call ex_idk
            push af
            ld hl, ex_names
            call ex_nth
            ld b, 20
            ld c, d
            ld a, S_WHITE
            call bst_tx
            pop af
            pop de
            push de
            ld hl, ex_notes
            call ex_nth
            ld b, 150
            ld c, d
            ld a, S_DIM | S_COND | S_RIGHT
            call bst_tx
            pop de
            inc d
            inc d
            inc e
            ld a, [ex_n]
            cp e
            jr nz, .i
            FAR UI_BANK, scr_show
            ; fall through
ex_hand:    ld a, [ex_k]
ex_handr:   add a, a                        ; (A = a row from 0: rows 5 + 2 n)
            add a, 5
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 2
            FAR UI_BANK, hand_at
            ret

; ---- the Sound Test: left / right (up / down) a song, A plays it, B back. The code: eight songs
; played in a row (FF2's release, 1988-12-17: 1 9 8 8 1 2 1 7) opens Codes.
snt_run:    xor a
            ld [ex_msg], a
.dr:        call snt_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, b
            and PAD_LEFT | PAD_RIGHT | PAD_UP | PAD_DOWN
            jr z, .l
            ld a, [ex_song]
            bit 4, b
            jr nz, .up
            bit 7, b
            jr nz, .up
            dec a
            cp $FF
            jr nz, .s
            ld a, EX_SONGS - 1
            jr .s
.up:        inc a
            cp EX_SONGS
            jr c, .s
            xor a
.s:         ld [ex_song], a
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            jr .dr
.a:         ld a, [ex_song]                 ; FF2's pending song: bit 6 + the song
            or $40
            ld [MZ + $E0], a
            ld hl, ex_hist                  ; the number shown (1-31) into the code's history
            ld b, 7
.sh:        inc hl
            ld a, [hl-]
            ld [hl+], a
            dec b
            jr nz, .sh
            ld a, [ex_song]
            inc a
            ld [hl], a
            ld a, [CF_CODE]
            bit 7, a
            jr nz, .l
            ld hl, ex_hist
            ld de, cd_seq
            ld b, 8
.cp:        ld a, [de]
            cp [hl]
            jr nz, .l
            inc hl
            inc de
            dec b
            jr nz, .cp
            ld a, [CF_CODE]                 ; found: Codes opens in Extras (and LCD colours in Config,
            or $C0                          ;   FF1's Sound Test code carries the Konami Code's mark)
            ld [CF_CODE], a
            ld a, 1
            ld [ex_msg], a
            ld a, SFX_OK
            call sfx_play
            ld a, 2
            ld [scr_quiet], a
            jr .dr

snt_draw:   ld hl, ex_names
            ld e, 8
            call ex_frame
            ld hl, ex_song_w
            ld bc, 20 * 256 + 6
            ld a, S_WHITE
            call bst_tx
            FAR UI_BANK, gl_clear           ; 'n / 31'
            ld a, [ex_song]
            inc a
            ld l, a
            ld h, 0
            FAR UI_BANK, gl_num
            ld a, $FF
            FAR UI_BANK, gl_add
            ld a, T_SLASH
            FAR UI_BANK, gl_add
            ld a, $FF
            FAR UI_BANK, gl_add
            ld hl, EX_SONGS
            FAR UI_BANK, gl_num
            ld bc, 150 * 256 + 6
            ld a, S_WHITE | S_COND | S_RIGHT
            FAR UI_BANK, tx_glv
            ld hl, ex_hint
            ld a, [ex_msg]
            and a
            jr z, .h
            ld hl, ex_found
.h:         ld bc, 20 * 256 + 9
            ld a, S_DIM | S_COND
            call bst_tx
            FAR UI_BANK, scr_show
            ld bc, 2 * 256 + 6 * 8 - 4
            FAR UI_BANK, hand_at
            ret

; ---- Codes: Gil x1 / x2 / x4 / x8, Growth x1 / x2 / x4 (a skill's or spell's experience per battle),
; Encounters On / Off. Up / down a row, left / right or A change it, B back. (FF2 has no experience
; points: its rewards are gil and growth, so the multipliers go there.)
cd_run:     xor a
            ld [ex_r], a
.dr:        call cd_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            ld a, [ex_r]
            bit 7, b
            jr z, .nd
            inc a
            cp 3
            jr c, .mv
            xor a
            jr .mv
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .mv
            ld a, 2
.mv:        ld [ex_r], a
            call ex_handr
            jr .l
.nu:        ld c, 1
            ld a, b
            and PAD_A | PAD_RIGHT
            jr nz, .ch
            bit 5, b
            jr z, .l
            ld c, $FF
.ch:        ld a, [ex_r]
            ld hl, cd_n
            call tb_a
            ld d, a
            ld a, [ex_r]
            push bc
            push de
            call cd_get
            pop de
            pop bc
            add a, c
            cp $FF
            jr nz, .c1
            ld a, d
            dec a
.c1:        cp d
            jr c, .c2
            xor a
.c2:        ld c, a
            ld a, [ex_r]
            call cd_put
            ld a, SFX_MOVE
            call sfx_play
            ld a, 2
            ld [scr_quiet], a
            jr .dr

; A = row -> A = its value (keeps DE)
cd_get:     ld hl, cd_sh
            call tb_a
            ld b, a
            ld a, [CF_CODE]
            inc b
.s:         dec b
            jr z, .x
            rrca
            jr .s
.x:         and 3
            ret
; A = row, C = its new value
cd_put:     ld hl, cd_sh
            call tb_a
            ld b, a
            ld a, 3
            ld e, c
            inc b
.s:         dec b
            jr z, .x
            add a, a
            sla e
            jr .s
.x:         cpl
            ld d, a
            ld a, [CF_CODE]
            and d
            or e
            ld [CF_CODE], a
            ret

cd_draw:    ld hl, ex_codes
            ld e, 14
            call ex_frame
            ld d, 0
.r:         push de
            ld a, d
            ld hl, cd_lbl
            call ex_nth
            ld a, d
            add a, a
            add a, 5
            ld c, a
            ld b, 20
            ld a, S_WHITE
            call bst_tx
            pop de
            push de
            ld a, d
            call cd_get
            ld e, a
            ld a, d
            ld hl, cd_vb
            call tb_a
            add a, e
            ld hl, cd_vals
            call ex_nth
            ld a, d
            add a, a
            add a, 5
            ld c, a
            ld b, 150
            ld a, S_WHITE | S_RIGHT
            call bst_tx
            pop de
            inc d
            ld a, d
            cp 3
            jr nz, .r
            ld hl, cd_hint
            ld bc, 20 * 256 + 13
            ld a, S_DIM | S_COND
            call bst_tx
            FAR UI_BANK, scr_show
            ld a, [ex_r]
            jp ex_handr

; ---- Rewards (every monster met): the Boss Rush (FF2's bosses one after another, the party as it is,
; nothing of it kept but the best time), gold windows (the Color), a Ribbon once.
rw_run:     ld hl, rw_ids
            xor a
            ld [hl+], a
            ld c, 2
            ldh a, [is_cgb]
            and a
            jr z, .d
            ld [hl], 1
            inc hl
            inc c
.d:         ld [hl], 2
            ld a, c
            ld [rw_n], a
            xor a
            ld [ex_r], a
.dr:        call rw_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            ld a, [rw_n]
            ld c, a
            ld a, [ex_r]
            bit 7, b
            jr z, .nd
            inc a
            cp c
            jr c, .mv
            xor a
            jr .mv
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .mv
            ld a, c
            dec a
.mv:        ld [ex_r], a
            call ex_handr
            jr .l
.nu:        bit 0, b
            jr z, .l
            ld a, [ex_r]
            ld hl, rw_ids
            call tb_a
            and a
            jr nz, .n0
            call ex_pty                     ; (a file's party)
            jr c, .dr
            call rush_go
            call ex_keep
            jr .dr
.n0:        dec a
            jr nz, .n1
            ld hl, CF_RWD                   ; gold windows on / off (cf_rgb; a colour chosen in Config
            ld a, [hl]                      ;   ends them)
            xor 2
            ld [hl], a
            call gx_save
            FAR UI_BANK, cf_apply
            ld a, SFX_OK
            call sfx_play
            ld a, 2
            ld [scr_quiet], a
            jr .dr
.n1:        call ex_pty                     ; the Ribbon, once a file, into its bag (the file saved)
            jr c, .dr
            ld a, [CF_RWD]
            bit 0, a
            jr nz, .no
            ld hl, save_page + $60
            ld b, 32
.f:         ld a, [hl]
            and a
            jr z, .put
            inc hl
            dec b
            jr nz, .f
.no:        call snd_err
            jr .rb
.put:       ld [hl], GIFT_ITEM
            ld hl, CF_RWD
            set 0, [hl]
            ld a, [t_k]
            FAR UI_BANK, sv_write
            ld a, SFX_OK
            call sfx_play
.rb:        call ex_keep
            jr .dr

; Z when the windows are gold
rw_isg:     ld a, [CF_RWD]
            cpl
            and 2
            ret

rw_draw:    ld hl, rw_ttl
            ld e, 14
            call ex_frame
            ld hl, rw_all
            ld bc, 150 * 256 + 1
            ld a, S_DIM | S_COND | S_RIGHT
            call bst_tx
            ld d, 0
.r:         push de
            ld hl, rw_ids
            ld a, d
            call tb_a
            ld e, a
            ld hl, rw_lbl
            call ex_nth
            ld a, d
            add a, a
            add a, 5
            ld c, a
            ld b, 20
            ld a, S_WHITE
            push de
            call bst_tx
            pop de
            ld a, d
            add a, a
            add a, 5
            ld c, a
            ld a, e
            and a
            jr nz, .v1
            call rush_best                  ; the best time, or none
            jr .nx
.v1:        dec a
            jr nz, .v2
            push bc
            call rw_isg
            pop bc
            ld hl, rw_on
            jr z, .vt
            ld hl, rw_off
            jr .vt
.v2:        ld hl, rw_take
            ld a, [CF_RWD]
            bit 0, a
            jr z, .vt
            ld hl, rw_got
.vt:        ld b, 150
            ld a, S_WHITE | S_RIGHT
            call bst_tx
.nx:        pop de
            inc d
            ld a, [rw_n]
            cp d
            jr nz, .r
            ld hl, rw_hint
            ld bc, 20 * 256 + 13
            ld a, S_DIM | S_COND
            call bst_tx
            FAR UI_BANK, scr_show
            ld a, [ex_r]
            jp ex_handr

; C = text row: the best time right at x 150, or '- -' when there is none
rush_best:  ld hl, CF_RUSH
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr nz, .t
            ld hl, rw_none
            ld b, 150
            ld a, S_DIM | S_RIGHT
            jp bst_tx
.t:         push bc
            ld hl, CF_RUSH
            call rush_text
            pop bc
            ld b, 150
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_glv
            ret

; HL = a time in frames (24 bits) -> 'h:mm:ss' in the line buffer (gl_)
rush_text:  ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld c, [hl]
            ld h, d
            ld l, e
            ld d, 60
            call div24                      ; seconds
            ld d, 60
            call div24                      ; minutes, A = seconds
            push af
            ld d, 60
            call div24                      ; hours, A = minutes
            push af
            FAR UI_BANK, gl_clear
            FAR UI_BANK, gl_num
            pop af
            call rush_2d
            pop af
rush_2d:    push af
            ld a, $CA                       ; (':')
            FAR UI_BANK, gl_add
            pop af
            ld b, 0
.t:         cp 10
            jr c, .u
            sub 10
            inc b
            jr .t
.u:         push af
            ld a, b
            add a, T_DIGIT0
            FAR UI_BANK, gl_add
            pop af
            add a, T_DIGIT0
            FAR UI_BANK, gl_add
            ret

; CHL = a 24-bit value, D = the divisor -> CHL = the quotient, A = the remainder
div24:      xor a
            ld b, 24
.l:         add hl, hl
            rl c
            rla
            jr c, .s
            cp d
            jr c, .n
.s:         sub d
            inc l
.n:         dec b
            jr nz, .l
            ret

; the Boss Rush: each boss battle in turn (BST_RUSH) with the party as it is, the time over all of them;
; a defeat ends it. Afterwards the save page as it was (cartridge RAM $B500 meanwhile), the best kept.
rush_go:    FAR UI_BANK, sram_on
            ld hl, save_page
            ld de, $B500
            ld bc, $300
            call memcpy
            FAR UI_BANK, sram_off
            xor a
            ld [ex_t], a
            ld [ex_t + 1], a
            ld [ex_t + 2], a
            ld [ex_i], a
            ld [ex_msg], a
.b:         ld a, [ex_i]
            ld hl, BST_RUSH
            call tb_a
            cp $FF
            jr z, .won
            push af
            FAR UI_BANK, fade_out
            ld a, 1
            ld [ar_on], a
            ld a, [frames]
            ld [ex_f], a
            ld a, [frames + 1]
            ld [ex_f + 1], a
            pop af
            FAR BTL_BANK, battle_go
            ld b, a
            xor a
            ld [ar_on], a
            ld a, [frames]
            ld hl, ex_f
            sub [hl]
            ld e, a
            ld a, [frames + 1]
            inc hl
            sbc a, [hl]
            ld d, a
            ld hl, ex_t
            ld a, [hl]
            add a, e
            ld [hl+], a
            ld a, [hl]
            adc a, d
            ld [hl+], a
            ld a, [hl]
            adc a, 0
            ld [hl], a
            ld a, b
            cp 1
            jr nz, .end
            ld hl, ex_i
            inc [hl]
            jr .b
.won:       ld a, 1                         ; cleared: a record when there is none or this is faster
            ld [ex_msg], a
            ld hl, CF_RUSH
            ld a, [hl+]
            or [hl]
            inc hl
            or [hl]
            jr z, .rec
            ld hl, CF_RUSH
            ld de, ex_t
            ld a, [de]
            sub [hl]
            inc de
            inc hl
            ld a, [de]
            sbc a, [hl]
            inc de
            inc hl
            ld a, [de]
            sbc a, [hl]
            jr nc, .end
.rec:       ld hl, ex_t
            ld de, CF_RUSH
            ld bc, 3
            call memcpy
            ld a, 2
            ld [ex_msg], a
.end:       FAR UI_BANK, sram_on
            ld hl, $B500
            ld de, save_page
            ld bc, $300
            call memcpy
            FAR UI_BANK, sram_off
            FAR UI_BANK, ui_restore
            ld a, 1
            ld [menu_snd], a
            ld hl, rw_lbl                   ; the outcome: cleared / defeated, the time, a record
            ld e, 8
            call ex_frame
            ld a, [ex_msg]
            ld hl, rush_out
            call ex_nth
            ld bc, 20 * 256 + 6
            ld a, S_WHITE
            call bst_tx
            ld a, [ex_msg]
            and a
            jr z, .sh
            ld hl, ex_t
            call rush_text
            ld bc, 150 * 256 + 6
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_glv
            ld a, [ex_msg]
            cp 2
            jr nz, .sh
            ld hl, rush_rec
            ld bc, 20 * 256 + 9
            ld a, S_GOLD
            call bst_tx
.sh:        FAR UI_BANK, scr_show
            ld b, $FF
            FAR UI_BANK, hand_at
.w:         call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr z, .w
            ld a, 2
            ld [scr_quiet], a
            ret

ex_ttl:     db @"Extras", 0
ex_names:   db @"Sound Test", 0, @"Bestiary", 0, @"Arena", 0, @"Codes", 0, @"Rewards", 0
ex_notes:   db @"31 songs", 0, @"monsters met", 0, @"fight one met", 0, @"secret", 0, @"all met", 0
ex_song_w:  db @"Song", 0
ex_hint:    db @"Control Pad: song", 1, @"A Button: play", 0
ex_found:   db @"A secret opened in Extras!", 0
cd_seq:     db 1, 9, 8, 8, 1, 2, 1, 7
ex_codes:   db @"Codes", 0
cd_lbl:     db @"Gil", 0, @"Growth", 0, @"Encounters", 0
cd_sh:      db 0, 2, 4
cd_n:       db 4, 3, 2
cd_vb:      db 0, 4, 7
cd_vals:    db @"x1", 0, @"x2", 0, @"x4", 0, @"x8", 0, @"x1", 0, @"x2", 0, @"x4", 0, @"On", 0, @"Off", 0
cd_hint:    db @"Left / Right: change", 0
rw_ttl:     db @"Rewards", 0
rw_all:     db @"Bestiary complete", 0
rw_lbl:     db @"Boss Rush", 0, @"Gold windows", 0, @"Ribbon", 0
rw_on:      db @"On", 0
rw_off:     db @"Off", 0
rw_take:    db @"Take it", 0
rw_got:     db @"Taken", 0
rw_none:    db @"- -", 0
rw_hint:    db @"The Boss Rush keeps nothing", 1, @"but its best time.", 0
rush_out:   db @"Defeated", 0, @"Cleared!", 0, @"Cleared!", 0
rush_rec:   db @"A new record!", 0

; ==== the data and Strategy pages (strategy.py; owner, 2026-12-02, FF3's rules): page 1 is the values page
; above, then the entry's pages (index STR_BANK $4000 + 3 m: bank, address; an entry: its page count, per
; page segments row, x, style, codes, 0, a 0 row ending it). Left / Right / A turn the pages (A on the last
; one goes back), B back; the counter "n / m" beside the name.
section wram, $D4F9
sp_pg:      ds 1            ; the page shown (0: the values page)
sp_n:       ds 1            ; pages
sp_b:       ds 1            ; the entry's bank, its pointer
sp_p:       ds 2

section bank BEST_BANK, $6C00
sp_run:     xor a
            ld [sp_pg], a
            inc a
            ld [sp_n], a
            ld a, [bst_k]                   ; the entry: its bank, address, page count ($4000 + 3 m)
            ld l, a
            ld h, 0
            ld d, h
            ld e, l
            add hl, hl
            add hl, de
            ld de, $4000
            add hl, de
            ld a, STR_BANK
            call far_byte
            and a
            jr z, .dr
            ld [sp_b], a
            inc hl
            ld a, STR_BANK
            call far_byte
            ld [sp_p], a
            inc hl
            ld a, STR_BANK
            call far_byte
            ld [sp_p + 1], a
            call sp_byte
            inc a
            ld [sp_n], a
.dr:        ld a, [sp_pg]
            and a
            jr nz, .dp
            call bst_page
            jr .w
.dp:        call sp_draw
.w:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            ld a, [sp_n]
            cp 2
            jr c, .one
            bit 5, b
            jr nz, .prev
            ld a, b
            and PAD_A | PAD_RIGHT
            jr z, .w
            ld a, [sp_pg]
            inc a
            ld hl, sp_n
            cp [hl]
            jr c, .set
            bit 0, b                        ; (A on the last page: back; Right: stays)
            ret nz
            jr .w
.prev:      ld a, [sp_pg]
            and a
            jr z, .w
            dec a
.set:       ld [sp_pg], a
            ld a, SFX_MOVE                  ; (the menus' fade between pages: a whole new page)
            call sfx_play
            jr .dr
.one:       bit 0, b
            ret nz
            jr .w

; the entry's byte at sp_p (bank sp_b) -> A
sp_byte:    push hl
            ld a, [sp_p]
            ld l, a
            ld a, [sp_p + 1]
            ld h, a
            ld a, [sp_b]
            call far_byte
            pop hl
            ret

; page sp_pg (1 up): the window, the name and the counter, the page's segments
sp_draw:    ld b, $FF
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
            call sp_ctr
            ld a, [sp_p]                    ; the page's start: past the count and the pages before
            ld l, a
            ld a, [sp_p + 1]
            ld h, a
            inc hl
            ld a, [sp_pg]
            ld c, a
.pg:        dec c
            jr z, .seg
.sk:        ld a, [sp_b]                    ; a page skipped: segments to its 0 row
            call far_byte
            inc hl
            and a
            jr z, .pg
            inc hl
            inc hl
.sk2:       ld a, [sp_b]
            call far_byte
            inc hl
            and a
            jr nz, .sk2
            jr .sk
.seg:       ld a, [heap_p + 1]              ; (the texts' heap past 200 bytes: the rest of the page in
            cp high(heap)                   ;   $D800-$D8FF, the field's tile properties, which every
            jr nz, .hp                      ;   return to the map loads again; strategy.py HEAP)
            ld a, [heap_p]
            cp low(heap + 200)
            jr c, .hp
            xor a
            ld [heap_p], a
            ld a, $D8
            ld [heap_p + 1], a
.hp:        ld a, [sp_b]                    ; row (0: the page's end), x, style, codes -> bs_line
            call far_byte
            and a
            jr z, .x
            inc hl
            ld c, a
            ld a, [sp_b]
            call far_byte
            inc hl
            ld b, a
            ld a, [sp_b]
            call far_byte
            inc hl
            push af
            push bc
            ld de, bs_line
.cp:        ld a, [sp_b]
            call far_byte
            inc hl
            ld [de], a
            inc de
            and a
            jr nz, .cp
            pop bc
            pop af
            push hl
            ld hl, bs_line
            FAR UI_BANK, tx
            pop hl
            jr .seg
.x:         FAR UI_BANK, scr_show
            ld b, $FF
            FAR UI_BANK, hand_at
            ret

; the counter "n/m" right of the name (entries of more than one page)
sp_ctr:     ld a, [sp_n]
            cp 2
            ret c
            FAR UI_BANK, gl_clear
            ld a, [sp_pg]
            inc a
            ld l, a
            ld h, 0
            FAR UI_BANK, gl_num
            ld a, T_SLASH
            FAR UI_BANK, gl_add
            ld a, [sp_n]
            ld l, a
            ld h, 0
            FAR UI_BANK, gl_num
            ld bc, 151 * 256 + 1
            ld a, S_DIM | S_RIGHT
            FAR UI_BANK, tx_glv
            ret
