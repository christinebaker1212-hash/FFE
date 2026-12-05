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
BST_ROWS   = 13
CM_EXT     = ext_page + $90
SNT_N      = 28             ; the Sound Test's songs
GX         = $BE00          ; the cartridge's record (Extras from the title)
GX_CM      = GX + $20
CM_LEN     = 26
BST_PIC    = $4000          ; (in BPIC_BANK: the pictures' index)
BST_LAST   = $57F0          ; (best.py: the final battle's monster, the Boss Rush's door)
CF_SUM     = ex_t           ; the printer's packet sum (2), its answers, the band being sent
CF_AL      = ex_t + 2
CF_ST      = ex_f
CF_SEEN    = ex_f + 1
CF_BAND    = ex_i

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
            call be_run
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
            ld c, 0
.l:         sub BST_ROWS
            jr c, .x
            ld b, a
            ld a, c
            add a, BST_ROWS
            ld c, a
            ld a, b
            jr .l
.x:         ld a, c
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

; the list (FF1's): title and count, thirteen monsters a page, the hand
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
            ld a, S_WHITE
            call bst_tx
            ld hl, BST_SEEN                 ; met: n/128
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
            ld a, S_WHITE
            call bst_tx
            ld a, [bst_k]
            call bst_pg
            ld [bst_n], a
            ld a, 4
            ld [bst_row], a
.r:         ld a, [bst_n]                   ; FF1's rows: a met one's name; else its number and dashes
            cp 128
            jr nc, .rx
            call bst_seen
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
            ld a, [bst_row]
            ld c, a
            ld b, 24
            ld a, S_WHITE
            call bst_tx
            jr .nx
.u:         FAR UI_BANK, gl_clear           ; '001'
            ld a, [bst_n]
            inc a
            ld b, 0
.h:         cp 100
            jr c, .hd
            sub 100
            inc b
            jr .h
.hd:        ld c, a
            ld a, b
            add a, T_DIGIT0
            FAR UI_BANK, gl_add
            ld a, c
            ld b, 0
.t2:        cp 10
            jr c, .td
            sub 10
            inc b
            jr .t2
.td:        ld c, a
            ld a, b
            add a, T_DIGIT0
            FAR UI_BANK, gl_add
            ld a, c
            add a, T_DIGIT0
            FAR UI_BANK, gl_add
            ld a, [bst_row]
            ld c, a
            ld b, 24
            ld a, S_WHITE
            FAR UI_BANK, tx_glv
            ld hl, bst_unk
            ld a, [bst_row]
            ld c, a
            ld b, 56
            ld a, S_WHITE
            call bst_tx
.nx:        ld hl, bst_n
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
            ld b, 6
            FAR UI_BANK, hand_at
            ret

; a met monster's page (bst_k)
bst_page:   ld b, $FF
            FAR UI_BANK, hand_at
            FAR UI_BANK, scr_new
            call be_wins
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
            ld a, S_WHITE
            call bst_tx
            ld hl, bst_lab                  ; the labels: row, x, text
.lb:        ld a, [hl+]
            and a
            jr z, .lx
            ld c, a
            ld a, [hl+]
            ld b, a
            ld a, S_WHITE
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
.vx:        ld a, 12                        ; elements and types, from row 12
            ld [bst_row], a
            ld a, 56
            ld [bst_wx], a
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
            ld a, S_WHITE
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
            ld a, [bst_wx]
            ld b, a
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
            ld [ex_msg], a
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
            ld a, [ex_msg]                  ; FF1's outcome window (0, 6, 20, 5), its line on row 8
            dec a
            ld hl, ar_out
            call ex_nth
            push hl
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 6
            ld de, 20 * 256 + 5
            FAR UI_BANK, win
            pop hl
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call bst_tx
; shown, the hand off; A or B
ex_wab:     FAR UI_BANK, scr_show
            ld b, $FF
            FAR UI_BANK, hand_at
.w:         call wait_frame
            ld a, [pad_new]
            and PAD_A | PAD_B
            jr z, .w
            ld a, 2
            ld [scr_quiet], a
            ret
ar_out:     db @"Victory!", 0, @"Escaped.", 0
ar_lost:    db @"The party fell.", 0

bst_w0:     db @"Bestiary", 0
bst_w1:     db @"Arena", 0
bst_of:     db @"/128", 0
bst_unk:    db @"-  -  -  -  -", 0
bst_lab:    db 4, 8, @"HP", 0
            db 4, 84, @"MP", 0
            db 6, 8, @"Attack", 0
            db 6, 96, @"x", 0
            db 7, 8, @"Accuracy", 0
            db 7, 130, @"%", 0
            db 8, 8, @"Defense", 0
            db 9, 8, @"Evasion", 0
            db 9, 96, @"x", 0
            db 9, 130, @"%", 0
            db 10, 8, @"M.Def", 0
            db 10, 96, @"x", 0
            db 10, 130, @"%", 0
            db 0
bst_val:    db 4, 72, 0, 1                  ; row, x (right), offset, 2 bytes?
            db 4, 144, 2, 1
            db 6, 92, 4, 0
            db 6, 128, 6, 0
            db 7, 128, 5, 0
            db 8, 128, 7, 0
            db 9, 92, 8, 0
            db 9, 128, 9, 0
            db 10, 92, 10, 0
            db 10, 128, 11, 0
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
.a:         ld a, [ex_k]                    ; FF1's list: Sound Test, Bestiary, Certificate, Arena,
            call ex_idk                     ;   Boss Rush
            and a
            jr nz, .n0
            call snt_run
            jr .k
.n0:        dec a
            jr nz, .n1
            call bst_run                    ; (A = 0: the Bestiary)
            jr .k
.n1:        dec a
            jr nz, .n2
            call ce_run
            jr .k
.n2:        dec a
            jr nz, .n3
            call ex_pty                     ; the Arena: a file's party, then the list
            jr c, ex_main
            ld a, 1
            call bst_run
            jr .k
.n3:        call ex_pty                     ; the Boss Rush: a file's party
            jr c, ex_main
            call rush_go
.k:         call ex_keep
            jr ex_main

; ---- Extras from the title (its only door, docs/gb-title-screen.md "Extras"): no file is loaded, so
; Extras shows the cartridge's own record (GX, cartridge RAM bank 0 $BE00): every monster met in any
; file or the suspend point, the codes, the gold windows and the Boss Rush's best time. A file loads
; it (gx_apply: rec_mend, New Game); saving, suspending and the Konami Code write back (gx_save).
; Layout: 'X' '2', met (16), CF_CODE, rewards (bit 1 gold windows), the best time (3), a 16-bit sum of
; the 23 bytes before. RAM enabled only around each access (Lot Check).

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
gx_src:     ld l, $90                       ; (its Certificate's record)
            call cm_into
            ld l, $80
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
            ld hl, GX_CM                    ; the Certificate's record
            call cm_chk
            jr nz, .x
            ld de, CM_EXT
            ld bc, CM_LEN + 3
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
            ld hl, CM_EXT
            call cm_into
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

; the items shown (FF1's rules): Sound Test, Bestiary; the Certificate once its record is there (every monster met); the
; Arena once a file is in use and a monster met; the Boss Rush once a file is in use and the Emperor met
ex_list:    ld hl, ex_ids
            xor a
            ld [hl+], a
            inc a
            ld [hl+], a
            ld c, 2
            push hl
            ld hl, CM_EXT                   ; (the Certificate: its record)
            call cm_chk
            pop hl
            jr nz, .a
            ld [hl], 2
            inc hl
            inc c
.a:         call ex_files
            jr z, .r
            push hl
            ld hl, BST_SEEN                 ; any monster met
            ld b, 16
            xor a
.s:         or [hl]
            inc hl
            dec b
            jr nz, .s
            pop hl
            and a
            jr z, .r
            ld [hl], 3
            inc hl
            inc c
            ld a, [BST_LAST]                ; the Emperor (the final battle's monster: best.py)
            call bst_seen
            jr z, .r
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
; NZ when a save file is in use (SV_SUMMARY: the title read them)
ex_files:   push hl
            push bc
            ld hl, SV_SUMMARY
            ld b, 4
.f:         ld a, [hl]
            cp 1
            jr z, .y
            ld a, l
            add a, 64
            ld l, a
            dec b
            jr nz, .f
            xor a
            jr .x
.y:         or 1
.x:         pop bc
            pop hl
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

; FF1's Extras screens: the header window (0, 0, 20, 3) with its title (HL) in white at (1, 1), the
; list window (0, 3, 20, 15) under it
ex_frame:   push hl
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 3
            FAR UI_BANK, win
            ld bc, 0 * 256 + 3
            ld de, 20 * 256 + 15
            FAR UI_BANK, win
            pop hl
            ld bc, 8 * 256 + 1
            ld a, S_WHITE
            jp bst_tx

ex_draw:    ld hl, ex_ttl
            call ex_frame
            ld d, 5                         ; the labels at column 4, rows 5 + 2 k
            ld e, 0
.i:         push de
            ld a, e
            call ex_idk
            ld hl, ex_names
            call ex_nth
            ld b, 32
            ld c, d
            ld a, S_WHITE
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
ex_handr:   add a, a                        ; (A = a row from 0: rows 5 + 2 n; the label at x 32)
            add a, 5
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 14
            FAR UI_BANK, hand_at
            ret

; ---- the Sound Test (FF1's): left / right a song, A plays it ("Now playing" under its name), B back.
; FF2's songs by our names, where FF2 plays them (snt_ids: the same song once). The code: eight songs
; played in a row (FF2's release, 1988-12-17: 1 9 8 8 1 2 1 7, the numbers shown) opens Codes in
; Config's Game page: a sound only, as FF1's.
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
            and PAD_LEFT | PAD_RIGHT
            jr z, .l
            ld a, [ex_song]
            bit 4, b
            jr nz, .up
            dec a
            cp $FF
            jr nz, .s
            ld a, SNT_N - 1
            jr .s
.up:        inc a
            cp SNT_N
            jr c, .s
            xor a
.s:         ld [ex_song], a
            xor a
            ld [ex_msg], a
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            jr .dr
.a:         ld a, [ex_song]                 ; FF2's pending song: bit 6 + the song
            ld hl, snt_ids
            call tb_a
            or $40
            ld [MZ + $E0], a
            ld a, 1
            ld [ex_msg], a
            ld hl, ex_hist                  ; the number shown (1-28) into the code's history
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
            jr nz, .dq
            ld hl, ex_hist
            ld de, cd_seq
            ld b, 8
.cp:        ld a, [de]
            cp [hl]
            jr nz, .dq
            inc hl
            inc de
            dec b
            jr nz, .cp
            ld a, [CF_CODE]                 ; found: Codes in Config (and LCD colours, FF1's Sound Test
            or $C0                          ;   code carries the Konami Code's mark)
            ld [CF_CODE], a
            ld a, SFX_OK
            call sfx_play
.dq:        ld a, 2
            ld [scr_quiet], a
            jr .dr

snt_draw:   ld hl, ex_names
            call ex_frame
            ld hl, ex_song_w                ; "Song" at (2, 5), the number from column 10
            ld bc, 16 * 256 + 5
            ld a, S_WHITE
            call bst_tx
            ld a, [ex_song]
            inc a
            ld l, a
            ld h, 0
            ld bc, 95 * 256 + 5
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_num
            ld hl, snt_of
            ld bc, 104 * 256 + 5
            ld a, S_WHITE
            call bst_tx
            ld a, [ex_song]                 ; its name at (2, 7)
            ld hl, snt_nm
            call ex_nth
            ld bc, 16 * 256 + 7
            ld a, S_WHITE
            call bst_tx
            ld a, [ex_msg]                  ; "Now playing" at (2, 8)
            and a
            jr z, .h
            ld hl, snt_now
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call bst_tx
.h:         ld c, 10                        ; the hints at rows 10, 12, 14
.hl:        push bc
            ld a, c
            sub 10
            srl a
            ld hl, ex_hint
            call ex_nth
            pop bc
            push bc
            ld b, 16
            ld a, S_WHITE
            call bst_tx
            pop bc
            inc c
            inc c
            ld a, c
            cp 16
            jr c, .hl
            FAR UI_BANK, scr_show
            ld bc, 0 * 256 + 5 * 8 - 4      ; (the hand before "Song")
            FAR UI_BANK, hand_at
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
            ld a, [ex_msg]                  ; cleared: FF1's window (0, 4, 20, 9); lost: the Arena's
            and a
            jr nz, .cl
            FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 6
            ld de, 20 * 256 + 5
            FAR UI_BANK, win
            ld hl, ar_lost
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call bst_tx
            jp ex_wab
.cl:        FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 4
            ld de, 20 * 256 + 9
            FAR UI_BANK, win
            ld hl, rush_done
            ld bc, 8 * 256 + 6
            ld a, S_WHITE
            call bst_tx
            ld hl, rush_tm
            ld bc, 16 * 256 + 8
            ld a, S_WHITE
            call bst_tx
            ld hl, ex_t
            call rush_text
            ld bc, 64 * 256 + 8
            ld a, S_WHITE
            FAR UI_BANK, tx_glv
            ld hl, rush_bt
            ld bc, 16 * 256 + 10
            ld a, S_WHITE
            call bst_tx
            ld hl, CF_RUSH
            call rush_text
            ld bc, 64 * 256 + 10
            ld a, S_WHITE
            FAR UI_BANK, tx_glv
            ld a, [ex_msg]
            cp 2
            jp nz, ex_wab
            ld hl, rush_rec
            ld bc, 16 * 256 + 11
            ld a, S_WHITE
            call bst_tx
            jp ex_wab

ex_ttl:     db @"Extras", 0
ex_names:   db @"Sound Test", 0, @"Bestiary", 0, @"Certificate", 0, @"Arena", 0, @"Boss Rush", 0
ex_song_w:  db @"Song", 0
snt_of:     db @"/ 28", 0
snt_now:    db @"Now playing", 0
ex_hint:    db @"Control Pad: song", 0, @"A Button: play", 0, @"B Button: back", 0
cd_seq:     db 1, 9, 8, 8, 1, 2, 1, 7
rush_done:  db @"Boss Rush cleared!", 0
rush_tm:    db @"Time", 0
rush_bt:    db @"Best", 0
rush_rec:   db @"A new record!", 0
snt_ids:    db 1, 2, 3, 4, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26
            db 27, 28, 29, 30
snt_nm:     db @"Prologue", 0, @"Revival", 0, @"Chocobo", 0, @"Main Theme", 0, @"Key Item", 0
            db @"Treasure", 0, @"New Word", 0, @"Danger", 0, @"Pandaemonium", 0, @"Ancient Castle", 0
            db @"Mysidian Tower", 0, @"Imperial Army", 0, @"Dungeon", 0, @"Town", 0, @"Rebel Army", 0
            db @"Battle", 0, @"Boss Battle", 0, @"Final Battle", 0, @"Victory", 0, @"Dead Music", 0
            db @"Lamia Queen", 0, @"Awakening", 0, @"Imperial Attack", 0, @"Escape!", 0
            db @"Celebration", 0, @"The Emperor's Return", 0, @"Finale", 0, @"Minwu's Sacrifice", 0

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
            call be_wins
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
            ld a, S_WHITE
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
            ld a, S_WHITE | S_RIGHT
            FAR UI_BANK, tx_glv
            ret

; ==== FF1's Certificate (owner, 2026-12-05: Extras as FF1's): the party who met all 128 monsters, the play
; time then; in FF1's ornate gold frame (CF_RWD bit 2 while it shows: gw_on); SELECT the Gold windows on /
; off for the whole cartridge; A prints it on the Game Boy Printer. The record (a file's native part
; CM_EXT, 29 bytes: 'C' 'M', the four names (FF2's letter codes, 6 each, $FF none), hours, minutes, a check:
; the 26 bytes after the mark xor'ed from $5A) is made by the battle that completes a file's Bestiary
; (cm_new) and kept in the cartridge's record (GX + $20: gx_src / gx_save; gx_view shows it).

section bank BEST_BANK, $7000
; ---- FF1's Collector's Ring, FF2's way (owner, 2026-12-05: Extras as FF1's): Altair's greeter (person
; GREET_NPC, words that never change) gives a file whose Bestiary is whole (its Certificate record) the
; Ribbon (GIFT_ITEM) once (CF_RWD bit 0, kept in the file); a full bag: FF2's own "belongings full".
; A = 1 with t_tab / t_res set (fld.s fld_talk shows it), else 0 (his words)
rb_talk:    ld hl, CM_EXT
            call cm_chk
            jr nz, .no
            ld a, [CF_RWD]
            bit 0, a
            jr nz, .no
            xor a
            ld [t_tab], a
            ld [t_ev], a
            ld [t_btl], a
            ld a, GIFT_ITEM
            ld [t_item], a
            call item_add
            ld a, 3                         ; (no room)
            jr c, .say
            ld hl, CF_RWD
            set 0, [hl]
            ld a, $47                       ; (the key item's jingle)
            ld [MZ + $E0], a
            ld a, GIFT_MSG
.say:       ld [t_res], a
            ld a, 1
            ret
.no:        xor a
            ret

; HL = a record: Z when whole (keeps HL, BC)
cm_chk:     push hl
            push bc
            ld a, [hl+]
            cp $43
            jr nz, .x
            ld a, [hl+]
            cp $4D
            jr nz, .x
            ld b, CM_LEN
            ld c, $5A
.c:         ld a, [hl+]
            xor c
            ld c, a
            dec b
            jr nz, .c
            ld a, [hl]
            cp c
.x:         pop bc
            pop hl
            ret
; HL = a record: its check written
cm_seal:    ld [hl], $43
            inc hl
            ld [hl], $4D
            inc hl
            ld b, CM_LEN
            ld c, $5A
.c:         ld a, [hl+]
            xor c
            ld c, a
            dec b
            jr nz, .c
            ld [hl], c
            ret
; after a battle's monsters are marked: the file's record made if its Bestiary is now whole (once)
cm_new:     ld hl, CM_EXT
            call cm_chk
            ret z
            call bst_all
            ret nz
            ld hl, CM_EXT + 2               ; the names (an absent member: blanks)
            ld de, save_page + $102
            ld b, 4
.n:         push bc
            push de
            ld a, e                         ; (present: $6235 + 64 k bit 7 clear)
            add a, $33
            ld e, a
            inc d
            ld a, [de]
            dec d
            pop de
            push de
            ld c, 6
            bit 7, a
            jr nz, .b
.c:         ld a, [de]
            ld [hl+], a
            inc de
            dec c
            jr nz, .c
            jr .nx
.b:         ld a, $FF
.bl:        ld [hl+], a
            dec c
            jr nz, .bl
.nx:        pop de
            ld a, e
            add a, 64
            ld e, a
            pop bc
            dec b
            jr nz, .n
            ld a, [PT_H]
            ld [hl+], a
            ld a, [PT_M]
            ld [hl], a
            ld hl, CM_EXT
            jp cm_seal

; HL = a source's record (cartridge RAM on): into the cartridge's when that has none (keeps BC, DE)
cm_into:    call cm_chk
            ret nz
            push hl
            ld hl, GX_CM
            call cm_chk
            pop hl
            ret z
            push de
            push bc
            ld de, GX_CM
            ld bc, CM_LEN + 3
            call memcpy
            pop bc
            pop de
            ret

ce_run:     ld hl, CF_RWD                   ; (the frame gold while it shows)
            set 2, [hl]
            FAR UI_BANK, cf_apply
.dr:        call ce_draw
.l:         call wait_frame
            ld a, [pad_new]
            bit 1, a
            jr nz, .x
            bit 2, a
            jr nz, .sel
            bit 0, a
            jr z, .l
            call ce_print
            jr .l
.sel:       ld hl, CF_RWD                   ; the Gold windows, kept in the cartridge's record
            ld a, [hl]
            xor 2
            ld [hl], a
            call gx_save
            ld a, SFX_MOVE
            call sfx_play
            ld a, 2
            ld [scr_quiet], a
            jr .dr
.x:         ld hl, CF_RWD
            res 2, [hl]
            FAR UI_BANK, cf_apply
            ret

ce_draw:    call ce_base
            ld hl, ce_h1                    ; the hints
            ld bc, 16 * 256 + 15
            ld a, S_WHITE
            call bst_tx
            ld hl, ce_h2
            ld bc, 16 * 256 + 16
            ld a, S_WHITE
            call bst_tx
            FAR UI_BANK, scr_show
            ld b, $FF
            FAR UI_BANK, hand_at
            ret
; the certificate but its rows 15-16
ce_base:    FAR UI_BANK, scr_new
            ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 18
            FAR UI_BANK, win
            ld hl, ce_txt                   ; the fixed lines: x, row, style, text
.t:         ld a, [hl+]
            cp $FF
            jr z, .nm
            ld b, a
            ld a, [hl+]
            ld c, a
            ld a, [hl+]
            push hl
            call bst_tx
            pop hl
.sk:        ld a, [hl+]
            and a
            jr nz, .sk
            jr .t
.nm:        ld hl, CM_EXT + 2               ; the names at (3, 7) (11, 7) (3, 8) (11, 8)
            ld bc, 24 * 256 + 7
            call ce_name
            ld bc, 88 * 256 + 7
            call ce_name
            ld bc, 24 * 256 + 8
            call ce_name
            ld bc, 88 * 256 + 8
            call ce_name
            FAR UI_BANK, gl_clear           ; the play time h:mm from column 12
            ld a, [CM_EXT + 26]
            ld l, a
            ld h, 0
            FAR UI_BANK, gl_num
            ld a, [CM_EXT + 27]             ; (':' and two digits)
            call rush_2d
            ld bc, 96 * 256 + 12
            ld a, S_WHITE
            FAR UI_BANK, tx_glv
            ld hl, ce_off                   ; the Gold windows' state at column 15
            ld a, [CF_RWD]
            and 2
            jr z, .g
            ld hl, ce_on
.g:         ld bc, 120 * 256 + 14
            ld a, S_WHITE
            jp bst_tx
; HL = a name (6 letters), B, C: drawn; HL past it
ce_name:    push hl
            ld e, 6
            ld a, S_WHITE
            FAR UI_BANK, tx_n
            pop hl
            ld de, 6
            add hl, de
            ret
ce_txt:     db 80, 1, S_WHITE | S_CTR, @"Certificate", 0
            db 80, 2, S_WHITE | S_CTR, @"of the Bestiary", 0
            db 80, 4, S_WHITE | S_CTR, @"This certifies the", 0
            db 80, 5, S_WHITE | S_CTR, @"rebels of the Wild Rose", 0
            db 80, 10, S_WHITE | S_CTR, @"met all 128 of the", 0
            db 80, 11, S_WHITE | S_CTR, @"world's monsters.", 0
            db 16, 12, S_WHITE, @"Play time", 0
            db 16, 14, S_WHITE, @"Gold windows", 0
            db $FF
ce_h1:      db @"(SELECT Button)", 0
ce_h2:      db @"A Button: Print", 0
ce_on:      db @"On", 0
ce_off:     db @"Off", 0
ce_msgs:    db @"Printing...", 0, 0
            db @"Printed.", 0, 0
            db @"Game Boy Printer", 0, @"not connected.", 0
            db @"Game Boy Printer", 0, @"error. Check it.", 0

; ---- printing: rows 15-16 tell how it goes; the hints again after a button or 3 seconds
ce_print:   xor a
            call ce_msg
            call gp_run                     ; A: 0 printed, 1 no printer, 2 an error
            inc a
            call ce_msg
            ld b, 180
.w:         push bc
            call wait_frame
            pop bc
            ld a, [pad_new]
            and $0F
            jr nz, .r
            dec b
            jr nz, .w
.r:         ld a, 2
            ld [scr_quiet], a
            jp ce_draw
; A = a message (0 printing, 1 printed, 2 no printer, 3 an error): its two lines over the hints
ce_msg:     add a, a
            ld hl, ce_msgs
            call ex_nth
            push hl
            call ce_base
            pop hl
            push hl
            ld bc, 16 * 256 + 15
            ld a, S_WHITE
            call bst_tx
            pop hl
.s:         ld a, [hl+]
            and a
            jr nz, .s
            ld bc, 16 * 256 + 16
            ld a, S_WHITE
            call bst_tx
            ld a, 2
            ld [scr_quiet], a
            FAR UI_BANK, scr_show
            ld b, 4                         ; (shown before the printer takes the CPU)
.w:         push bc
            call wait_frame
            pop bc
            dec b
            jr nz, .w
            ret

; ---- the Game Boy Printer (FF1's: the link port, its protocol: $88 $33, command, 0, length, data, sum, then
; two bytes back: alive $81, the status). The picture: the screen's cells as they are in VRAM (rows 14-16
; inside the frame blank: the hints), printed with palette $C8 (FF2's indices: 0 shadow and 2 inside white, 1
; grey dark grey, 3 letters and lines black); 9 bands of 2 rows. On the Color the link clock at single speed
; (8192 Hz, as the printer expects): the speed switched for the print (gp_spd). A: 0 printed, 1 no printer, 2
; an error
gp_run:     call gp_spd
            call gp_init
            jr nz, .np
            ld b, 4
            call gp_wait
            xor a
            ld [CF_BAND], a
.bd:        call gp_data
            jr nz, .np
            ld hl, CF_BAND
            inc [hl]
            ld a, [hl]
            cp 9
            jr c, .bd
            ld c, 4                         ; the end of the data: an empty data packet
            ld de, 0
            call gp_head
            call gp_tail
            jr nz, .np
            ld c, 2                         ; print: 1 sheet, margins 1 / 3, palette, exposure
            ld de, 4
            call gp_head
            ld a, 1
            call gp_ts
            ld a, $13
            call gp_ts
            ld a, $C8
            call gp_ts
            ld a, $40
            call gp_ts
            call gp_tail
            jr nz, .np
            xor a
            ld [CF_SEEN], a
            ld de, 1800                     ; (30 seconds at most)
.po:        push de
            ld b, 15
            call gp_wait
            ld c, $0F                       ; the status
            ld de, 0
            call gp_head
            call gp_tail
            pop de
            jr nz, .np
            ld a, [CF_ST]
            and $E0                         ; (paper jam, temperature, battery)
            jr nz, .er
            ld a, [CF_ST]
            and $02                         ; (printing)
            jr z, .ni
            ld [CF_SEEN], a
            jr .nx
.ni:        ld a, [CF_SEEN]
            and a
            jr nz, .ok
            ld a, e                         ; (never seen printing within 5 seconds: done)
            cp low(1800 - 300)
            jr nz, .nx
            ld a, d
            cp high(1800 - 300)
            jr z, .ok
.nx:        ld a, e
            sub 15
            ld e, a
            jr nc, .po1
            dec d
.po1:       bit 7, d
            jr z, .po
.ok:        xor a
            jr .x
.np:        ld a, 1
            jr .x
.er:        ld a, 2
.x:         push af
            call gp_spd
            pop af
            ret
; B frames
gp_wait:    push bc
            call wait_vbl
            pop bc
            dec b
            jr nz, gp_wait
            ret
; init: NZ if no printer answers
gp_init:    ld c, 1
            ld de, 0
            call gp_head
            jp gp_tail
; band CF_BAND (rows 2 n, 2 n + 1): 640 bytes; NZ if no printer
gp_data:    ld c, 4
            ld de, 640
            call gp_head
            ld a, [CF_BAND]
            add a, a
            ld c, a                         ; C = the row
            call .row
            inc c
            call .row
            jp gp_tail
.row:       ld b, 0
.cl:        push bc
            ld a, c                         ; (rows 14-16 inside the frame: blank)
            cp 14
            jr c, .k
            cp 17
            jr nc, .k
            ld a, b
            and a
            jr z, .k
            cp 19
            jr z, .k
            ld b, 8
.bl:        xor a
            call gp_ts
            ld a, $FF
            call gp_ts
            dec b
            jr nz, .bl
            jr .nc
.k:         ld l, c                         ; the cell in the map shown
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, l
            add a, b
            ld l, a
            ldh a, [rLCDC]
            ld d, $98
            bit 3, a
            jr z, .m
            ld d, $9C
.m:         ld a, h
            add a, d
            ld h, a
            push hl
            ld d, 0
            call vr_rd                      ; the tile
            pop hl
            ld e, a
            ld d, 1                         ; (its attributes: bit 3 the bank)
            call vr_rd
            ld d, 0
            bit 3, a
            jr z, .b0
            inc d
.b0:        ld l, e                         ; its data ($8800 addressing unless LCDC bit 4)
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ldh a, [rLCDC]
            bit 4, a
            ld a, $80
            jr nz, .ad
            bit 7, e
            jr nz, .ad
            ld a, $90
.ad:        add a, h
            ld h, a
            ld b, 16
.sb:        call vr_rd
            inc hl
            push hl
            call gp_ts
            pop hl
            dec b
            jr nz, .sb
.nc:        pop bc
            inc b
            ld a, b
            cp 20
            jr c, .cl
            ret
; HL = a VRAM address, D = its bank (the Color) -> A = the byte (outside mode 3, interrupts held)
vr_rd:      di
            ldh a, [is_cgb]
            and a
            jr z, .w
            ld a, d
            ldh [rVBK], a
.w:         ldh a, [rSTAT]
            and 2
            jr nz, .w
            ld a, [hl]
            push af
            ldh a, [is_cgb]
            and a
            jr z, .x
            xor a
            ldh [rVBK], a
.x:         pop af
            reti
; a packet's head: command C, length DE (the sum from the command on)
gp_head:    ld a, $88
            call gp_tx
            ld a, $33
            call gp_tx
            xor a
            ld [CF_SUM], a
            ld [CF_SUM + 1], a
            ld a, c
            call gp_ts
            xor a
            call gp_ts
            ld a, e
            call gp_ts
            ld a, d
            jp gp_ts
; its tail: the sum, then alive and the status; NZ if not alive
gp_tail:    ld a, [CF_SUM]
            call gp_tx
            ld a, [CF_SUM + 1]
            call gp_tx
            xor a
            call gp_tx
            ld [CF_AL], a
            xor a
            call gp_tx
            ld [CF_ST], a
            ld a, [CF_AL]
            cp $81
            ret
; a byte counted in the sum (keeps BC, DE)
gp_ts:      push af
            push hl
            ld hl, CF_SUM
            add a, [hl]
            ld [hl+], a
            jr nc, .n
            inc [hl]
.n:         pop hl
            pop af
; a byte out, the printer's byte back (internal clock; a second at most: no printer reads $FF)
gp_tx:      ldh [rSB], a
            ld a, $81
            ldh [$FF02], a
            push bc
            ld bc, 0
.w:         ldh a, [$FF02]
            rlca
            jr nc, .d
            dec bc
            ld a, b
            or c
            jr nz, .w
.d:         pop bc
            ldh a, [rSB]
            ret
; the Color's speed switched (single <-> double): the link clock 8192 Hz for the printer; the music's
; timer reload as at boot for the new speed
gp_spd:     ldh a, [is_cgb]
            and a
            ret z
            call wait_vbl
            di
            ldh a, [rIE]
            push af
            xor a
            ldh [rIE], a
            ld a, $30
            ldh [rP1], a
            ld a, 1
            ldh [rKEY1], a
            stop
            nop
            ldh a, [rKEY1]
            bit 7, a
            ld a, 188
            ld b, 40
            jr z, .t
            ld a, 120
            ld b, 79
.t:         ld [tm_base], a
            ldh [rTMA], a
            ld a, b
            ld [tm_frac], a
            pop af
            ldh [rIE], a
            reti

; ==== FF1's entry page (owner, 2026-12-05: the Bestiary as FF1's): the monster's picture as its Arena battle
; shows it (best.py pictures: BPIC_BANK, its index at $4000 + 4 m), FF2's values beside it, its weak and
; resisted elements below. A small monster (8 x 8 tiles at most): picture in cells 0-7 of rows 3-10 on the
; black, the name in a header window, the values in window (8, 3, 12, 8), the elements in (0, 11, 20, 7). A
; large one: the picture over rows 0-11, one window (0, 12, 20, 6) with the name, HP and attack, the elements.
; Left / Right the next monster met, A its pages (sp_run), B the list. The picture's tiles take the screen
; tiles below $E0 (vw_cap keeps the texts under them), its cells and the Color's palettes 4 / 5 go in from
; scr_show's hook (bp_hook) before the map is sent; the renderer's checks of those tiles are voided.
section wram, $D7FB
bp_b:       ds 1            ; the picture's bank, its entry
bp_p:       ds 2
bp_w:       ds 1            ; its size (tiles)
bp_h:       ds 1
section wram, $D4FE
bst_wx:     ds 1            ; bst_bits: the words' x
bp_n:       ds 1            ; the picture's tiles

section bank BEST_BANK, $7600
be_run:     call be_draw
.w:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr z, .na
            ld a, SFX_OK
            call sfx_play
            call sp_run
            jr be_run
.na:        ld a, b
            and PAD_LEFT | PAD_RIGHT
            jr z, .w
            ld a, [bst_k]                   ; the next met monster that way (wrapping)
            ld c, a
.nx:        bit 4, b
            jr z, .lf
            inc a
            jr .m
.lf:        dec a
.m:         and $7F
            cp c
            jr z, .w                        ; (the only one met)
            ld d, a
            call bst_seen
            ld a, d
            jr z, .nx
            ld [bst_k], a
            ld a, SFX_MOVE
            call sfx_play
            jr be_run

; the entry page of bst_k
be_draw:    ld b, $FF
            FAR UI_BANK, hand_at
            call bp_load
            FAR UI_BANK, scr_new
            call bp_big
            jr nc, .sm
            ld bc, 0 * 256 + 12             ; a large one: one window under the picture
            ld de, 20 * 256 + 6
            FAR UI_BANK, win
            ld c, 13
            call be_name
            ld hl, be_hp
            ld bc, 8 * 256 + 14
            ld a, S_WHITE
            call bst_tx
            ld hl, be_atk
            ld bc, 80 * 256 + 14
            ld a, S_WHITE
            call bst_tx
            ld bc, 64 * 256 + 14            ; HP, attack
            ld e, 0
            ld d, 1
            call be_val
            ld bc, 151 * 256 + 14
            ld e, 6
            ld d, 0
            call be_val
            ld a, 15
            jr .el
.sm:        ld bc, 0 * 256 + 0              ; a small one: the header, the values, the elements
            ld de, 20 * 256 + 3
            FAR UI_BANK, win
            ld bc, 8 * 256 + 3
            ld de, 12 * 256 + 8
            FAR UI_BANK, win
            ld bc, 0 * 256 + 11
            ld de, 20 * 256 + 7
            FAR UI_BANK, win
            ld c, 1
            call be_name
            ld hl, be_lab                   ; HP, MP, Attack, Defense, Evade, M.Def
            ld c, 4
.lb:        ld b, 72
            ld a, S_WHITE
            push bc
            push hl
            call bst_tx
            pop hl
            pop bc
.sk:        ld a, [hl+]
            and a
            jr nz, .sk
            inc c
            ld a, c
            cp 10
            jr c, .lb
            ld hl, be_vals                  ; record offset, 2 bytes?, '%' after it?
            ld c, 4
.vl:        ld a, [hl+]
            ld e, a
            ld a, [hl+]
            ld d, a
            ld a, [hl+]
            push hl
            push af
            ld b, 144
            push bc
            call be_val
            pop bc
            pop af
            and a
            jr z, .np
            ld hl, be_pc
            ld b, 145
            ld a, S_WHITE
            push bc
            call bst_tx
            pop bc
.np:        pop hl
            inc c
            ld a, c
            cp 10
            jr c, .vl
            ld a, 12
.el:        ld [bst_row], a                 ; weak, resisted, absorbed
            ld a, 64
            ld [bst_wx], a
            call bst_rec
            ld de, 13
            add hl, de
            push hl
            ld a, [hl]
            ld hl, bst_weak
            call bst_bita
            pop hl
            dec hl
            push hl
            ld a, [hl]
            ld hl, bst_res
            call bst_bita
            pop hl
            inc hl
            inc hl
            ld a, [hl]
            ld hl, bst_abs
            call bst_bits
            ld a, [bp_n]                    ; the picture: tiles below $E0, from the hook
            ld b, a
            ld a, T_PRIV
            sub b
            ld [vw_cap], a
            ld a, BEST_BANK
            ld [scr_hkb], a
            ld a, low(bp_hook)
            ld [scr_hk], a
            ld a, high(bp_hook)
            ld [scr_hk + 1], a
            FAR UI_BANK, scr_show
            xor a
            ld [vw_cap], a
            ld b, $FF
            FAR UI_BANK, hand_at
            ret
; as bst_bits, the line always shown (FF1's): no bits 'None', all 'All'
bst_bita:   and a
            jr z, .w
            cp $FF
            jp nz, bst_bits
.w:         push af
            ld a, [bst_row]
            ld c, a
            ld b, 8
            ld a, S_WHITE
            call bst_tx
            pop af
            ld hl, be_none
            and a
            jr z, .t
            ld hl, be_all
.t:         ld a, [bst_row]
            ld c, a
            ld a, [bst_wx]
            ld b, a
            ld a, S_WHITE
            call bst_tx
            ld hl, bst_row
            inc [hl]
            ret
be_none:    db @"None", 0
be_all:     db @"All", 0
; the name at x 8, row C
be_name:    push bc
            ld a, [bst_k]
            add a, a
            ld l, a
            ld h, 0
            ld de, BST_NAMES
            add hl, de
            ld a, [hl+]
            ld h, [hl]
            ld l, a
            pop bc
            ld b, 8
            ld a, S_WHITE
            jp bst_tx
; the record's value at offset E (D: two bytes) right-aligned at B, row C
be_val:     push bc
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
            ret
; FF1's details pages: the header (0, 0, 20, 3), the body (0, 3, 20, 15)
be_wins:    ld bc, 0 * 256 + 0
            ld de, 20 * 256 + 3
            FAR UI_BANK, win
            ld bc, 0 * 256 + 3
            ld de, 20 * 256 + 15
            FAR UI_BANK, win
            ret
be_hp:      db @"HP", 0
be_atk:     db @"Attack", 0
be_pc:      db @"%", 0
be_lab:     db @"HP", 0, @"MP", 0, @"Attack", 0, @"Defense", 0, @"Evade", 0, @"M.Def", 0
be_vals:    db 0, 1, 0,  2, 1, 0,  6, 0, 0,  7, 0, 0,  9, 0, 1,  11, 0, 1

; ---- the picture: bp_b / bp_p / bp_w / bp_h / bp_n for bst_k
bp_load:    ld a, [bst_k]
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            ld de, BST_PIC
            add hl, de
            ld a, BPIC_BANK
            call far_byte
            add a, BPIC_BANK
            ld [bp_b], a
            inc hl
            ld a, BPIC_BANK
            call far_byte
            ld e, a
            inc hl
            ld a, BPIC_BANK
            call far_byte
            ld d, a
            ld h, d
            ld l, e
            ld a, l
            ld [bp_p], a
            ld a, h
            ld [bp_p + 1], a
            ld a, [bp_b]
            ld b, a
            call far_byte
            ld [bp_w], a
            inc hl
            ld a, b
            call far_byte
            ld [bp_h], a
            inc hl
            ld a, b
            call far_byte
            ld [bp_n], a
            ret
; carry: a large picture (wider or higher than 8 tiles)
bp_big:     ld a, [bp_w]
            cp 9
            ccf
            ret c
            ld a, [bp_h]
            cp 9
            ccf
            ret

; scr_show's hook: the picture's tiles to VRAM, its cells into smap / sattr, the Color's palettes
bp_hook:    ld a, [bp_p]                    ; HL = the palettes
            ld l, a
            ld a, [bp_p + 1]
            ld h, a
            inc hl
            inc hl
            inc hl
            ldh a, [is_cgb]
            and a
            jr z, .nc
            push hl
            ld de, pal_buf + 4 * 8
            ld bc, 16
            ld a, [bp_b]
            call far_copy
            ld a, [pal_buf]                 ; (its backdrop: the menus' outside colour)
            ld [pal_buf + 4 * 8], a
            ld [pal_buf + 5 * 8], a
            ld a, [pal_buf + 1]
            ld [pal_buf + 4 * 8 + 1], a
            ld [pal_buf + 5 * 8 + 1], a
            pop hl
.nc:        ld de, 16                       ; past them: the map
            add hl, de
            push hl                         ; (the map kept)
            ld a, [bp_w]                    ; past it: the tiles (the plain Game Boy's past the Color's)
            ld c, a
            ld a, [bp_h]
            ld b, a
            ld d, 0
            ld e, c
.wh:        add hl, de
            dec b
            jr nz, .wh
            ldh a, [is_cgb]
            and a
            jr nz, .cg
            ld a, [bp_n]
            ld e, a
            ld d, 0
            ld b, 16
.n16:       add hl, de
            dec b
            jr nz, .n16
.cg:        ld a, [bp_n]                    ; the tiles $E0 - n .. $DF
            ld b, a
            ld a, T_PRIV
            sub b
            ld c, a
.t:         push bc
            push hl
            ld de, bs_line
            ld bc, 16
            ld a, [bp_b]
            call far_copy
            pop hl
            pop bc
            push bc
            push hl
            ld a, c                         ; the tile's address ($8800 mode)
            ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld de, $8000
            bit 7, c
            jr nz, .hi
            ld de, $9000
.hi:        add hl, de
            ld d, h
            ld e, l
            ld hl, bs_line
            ld bc, 16
            call vram_copy
            pop hl
            pop bc
            push hl                         ; (its checks void: the renderer sends it again later)
            ld l, c
            ld h, 0
            ld de, tsum3
            add hl, de
            ld [hl], 0
            ld l, c
            ld h, 0
            add hl, hl
            ld de, tsum
            add hl, de
            xor a
            ld [hl+], a
            ld [hl], a
            pop hl
            ld de, 16
            add hl, de
            inc c
            dec b
            jr nz, .t
            ld hl, vw_gen                   ; (the menus' row signatures void)
            inc [hl]
            jr nz, .g
            inc [hl]
.g:         call bp_big                     ; the cells: centred in cells 0-7 of rows 3-10, or rows 0-11
            ld a, [bp_w]
            ld b, a
            ld a, [bp_h]
            ld c, a
            jr c, .lg
            ld a, 8
            sub b
            srl a
            ld d, a                         ; D = x0
            ld a, 8
            sub c
            srl a
            add a, 3
            ld e, a                         ; E = y0
            jr .xy
.lg:        ld a, 20
            sub b
            srl a
            ld d, a
            ld a, 12
            sub c
            srl a
            ld e, a
.xy:        ld l, e                         ; HL = smap + 32 y0 + x0
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            ld a, d
            add a, l
            ld l, a
            ld de, smap
            add hl, de
            ld d, h
            ld e, l
            pop hl                          ; HL = the map
            ld a, [bp_h]
            ld c, a
.r:         push de
            ld a, [bp_w]
            ld b, a
.c:         ld a, [bp_b]
            call far_byte
            inc hl
            push af
            and $7F
            push hl
            ld hl, bp_n
            ld l, [hl]
            ld h, a
            ld a, T_PRIV
            sub l
            add a, h
            ld [de], a                      ; the tile
            pop hl
            pop af
            rlca
            and 1
            add a, 4
            push hl
            ld hl, sattr - smap
            add hl, de
            ld [hl], a                      ; palette 4 / 5, VRAM bank 0
            pop hl
            inc de
            dec b
            jr nz, .c
            pop de
            push hl
            ld hl, 32
            add hl, de
            ld d, h
            ld e, l
            pop hl
            dec c
            jr nz, .r
            ret
