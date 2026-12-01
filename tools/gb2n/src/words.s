; FF2 native engine: Words (bank 1). Our own code: the learned keywords ($6080-$608F, ids $F0-$FF,
; 0 = none) in FF2's order, the newest first (FF2's 'learn keyword', 0E/9597, puts a word in front).
; The hand moves by row and column (kept), B back. (Who taught a word and where comes with the field: the
; keyword memory is filled when a word is learned.)

section wram, $D6C8
wd_n:       ds 1            ; words learned

section bank 1, $7900
words_run:  ld hl, save_page + $80          ; count (FF2 keeps them packed from the front)
            ld b, 0
.c:         ld a, [hl+]
            and a
            jr z, .cn
            inc b
            ld a, b
            cp 16
            jr c, .c
.cn:        ld a, b
            ld [wd_n], a
            ld a, [wd_k]
            cp b
            jr c, .k
            xor a
            ld [wd_k], a
.k:         call wd_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            ld a, [wd_n]
            and a
            jr z, .l
            ld c, a
            ld a, [wd_k]                    ; down / up: a row (2 words), left / right: a column
            bit 7, b
            jr z, .nd
            add a, 2
.nd:        bit 6, b
            jr z, .nu
            sub 2
.nu:        bit 4, b
            jr z, .nr
            inc a
.nr:        bit 5, b
            jr z, .nl
            dec a
.nl:        bit 7, a
            jr nz, .l                       ; (off the list: stays)
            cp c
            jr nc, .l
            ld hl, wd_k
            cp [hl]
            jr z, .l                        ; (no move)
            ld [hl], a
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call wd_draw
            jr .l

; the mock-up's Words: the list in two columns with the count, the chosen word below
wd_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 11
            call win
            ld b, 0
            ld c, 11
            ld d, 20
            ld e, 7
            call win
            ld hl, wd_ttl
            ld b, 8
            ld c, 1
            ld a, S_GOLD
            call tx
            ld a, [wd_n]                    ; 'n / 16'
            ld l, a
            ld h, 0
            call gl_clear
            call gl_num
            ld a, $FF
            call gl_add
            ld a, T_SLASH
            call gl_add
            ld a, $FF
            call gl_add
            ld hl, 16
            call gl_num
            ld b, 150
            ld c, 1
            ld a, S_DIM | S_COND | S_RIGHT
            call tx_glv
            ld a, [wd_n]
            and a
            jr nz, .w
            ld hl, wd_none
            ld b, 18
            ld c, 2
            ld a, S_DIM
            call tx
            call scr_show
            ld b, $FF
            jp hand_at
.w:         xor a                           ; word k: column k & 1 (x 12 / 81), row 2 + k / 2
.r:         push af
            ld e, a
            ld d, 0
            ld hl, save_page + $80
            add hl, de
            ld a, [hl]
            push af
            ld a, e
            call wd_xy
            pop af
            ld d, S_WHITE | S_COND
            call tx_name
            pop af
            inc a
            ld hl, wd_n
            cp [hl]
            jr nz, .r
            ld a, [wd_k]                    ; the chosen word, gold, below
            ld e, a
            ld d, 0
            ld hl, save_page + $80
            add hl, de
            ld a, [hl]
            ld b, 8
            ld c, 12
            ld d, S_GOLD
            call tx_name
            call wd_mem
            call scr_show
            ; fall through
wd_hand:    ld a, [wd_k]
            call wd_xy
            ld a, b
            sub 17
            ld b, a
            ld a, c
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            jp hand_at
; A = word -> B = x, C = row
wd_xy:      ld b, 12
            bit 0, a
            jr z, .x
            ld b, 81
.x:         srl a
            add a, 2
            ld c, a
            ret

wd_ttl:     db @"Words", 0
wd_none:    db @"No words yet", 0

; the chosen word's memory (dlg.s kw_learn: ext_page KW_MEM + 2 (id - $F0) = who, where): 'Told by' the
; person's name (kwmem.py; people $60 and up: a townsperson), 'Where' the place of the map
wd_mem:     ld a, [wd_k]
            ld e, a
            ld d, 0
            ld hl, save_page + $80
            add hl, de
            ld a, [hl]
            sub $F0
            add a, a
            ld e, a
            ld hl, ext_page + KW_MEM
            add hl, de
            ld a, [hl+]
            ld c, [hl]
            ld b, a
            or c
            ret z                           ; (learned before the memory: nothing)
            push bc
            ld a, b
            cp $60
            ld a, KM_TOWN
            jr nc, .tw
            ld l, b
            ld h, 0
            ld de, KM_BASE
            add hl, de
            ld a, TALK_BANK
            call far_byte
.tw:        and a
            jr z, .nw
            ld de, KM_NAMES - 32
            call wd_str
            ld hl, wd_by
            ld c, 14
            call wd_line
.nw:        pop bc
            ld l, c
            ld h, 0
            ld de, KM_BASE + 96
            add hl, de
            ld a, TALK_BANK
            call far_byte
            and a
            ret z
            ld de, KM_PLACES - 32
            call wd_str
            ld hl, wd_at
            ld c, 15
            ; fall through
; a label (HL, dim) and str_buf (white) on row C
wd_line:    push bc
            ld b, 8
            ld a, S_DIM | S_COND
            call tx
            pop bc
            ld hl, str_buf
            ld b, 56
            ld a, S_WHITE
            jp tx
; entry A (1-based) of the 32-byte strings at DE + 32 -> str_buf (24)
wd_str:     ld l, a
            ld h, 0
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, hl
            add hl, de
            ld de, str_buf
            ld bc, 24
            ld a, TALK_BANK
            jp far_copy
wd_by:      db @"Told by", 0
wd_at:      db @"Where", 0
