; FF2 native engine: Words (bank 1). Our own code: the learned keywords ($6080-$608F, ids $F0-$FF,
; 0 = none) in FF2's order, the newest first (FF2's 'learn keyword', 0E/9597, puts a word in front).
; Up / down move the hand (kept), B back. (Who taught a word and where comes with the field: the
; keyword memory is filled when a word is learned.)

section wram, $D6C8
wd_k:       ds 1            ; word under the hand (kept)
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
            ld a, [wd_k]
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
.nu:        ld [wd_k], a
            call wd_hand
            jr .l

wd_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 18
            call win
            ld a, [wd_n]
            and a
            jr nz, .w
            ld hl, wd_none
            ld b, 3
            ld c, 1
            call put_str
            call scr_show
            ld b, $FF
            jp hand_at
.w:         ld hl, save_page + $80
            ld c, 1
.r:         ld a, [hl+]
            push hl
            push bc
            ld b, 3
            call put_name
            pop bc
            pop hl
            inc c
            ld a, [wd_n]
            inc a
            cp c
            jr nz, .r
            call scr_show
            ; fall through
wd_hand:    ld a, [wd_k]
            inc a
            add a, a
            add a, a
            add a, a
            sub 3
            ld c, a
            ld b, 4
            jp hand_at

wd_none:    db @"No words yet", 0
