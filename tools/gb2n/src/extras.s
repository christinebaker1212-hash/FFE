; FF2 native engine: Extras (bank 1). Our own code, the approved mock-up's Extras with FF1's extras:
; the Sound Test (FF2's 31 songs from the user's ROM through the native driver, src/snd.s), the
; Bestiary and the Arena (with the battle), the window colour's gradient and cursor memory (the same
; settings as Config). Up / down choose, A, B back.

EX_SONGS   = 31
EX_ITEMS   = 5

section wram, $D6E0
ex_song:    ds 1            ; the song under the hand (kept)
ex_k:       ds 1            ; the item under the hand (kept)

section bank 1, $7E80
extras_run: call ex_draw
.l:         call wait_frame
            ld a, [pad_new]
            ld b, a
            bit 1, b
            ret nz
            bit 0, b
            jr nz, .a
            ld a, [ex_k]
            bit 7, b
            jr z, .nd
            inc a
            cp EX_ITEMS
            jr c, .nd
            xor a
.nd:        bit 6, b
            jr z, .nu
            dec a
            cp $FF
            jr nz, .nu
            ld a, EX_ITEMS - 1
.nu:        ld [ex_k], a
            call ex_hand
            jr .l
.a:         ld a, [ex_k]
            and a
            jr nz, .n0
            call snt_run                     ; Sound Test
            jr extras_run
.n0:        cp 3
            jr nc, .cf
            dec a                           ; Bestiary (0), Arena (1)
            call fcall
            db BEST_BANK
            dw bst_run
            jr extras_run
.cf:
            ld hl, CF_FLAGS                 ; gradient / cursor memory
            ld b, $02
            jr z, .t
            ld b, $01
.t:         ld a, [hl]
            xor b
            ld [hl], a
            call cf_apply
            ld a, 2                         ; (in place, the hand kept)
            ld [scr_quiet], a
            call ex_draw
            jr .l
.no:        call snd_err
            jr .l

ex_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 4
            call win
            ld b, 0
            ld c, 4
            ld d, 20
            ld e, 14
            call win
            ld hl, ex_ttl
            ld b, 8
            ld c, 1
            ld a, S_GOLD
            call tx
            ld hl, ex_items                 ; names (rows 5 + 2 k; not yet open: grey)
            ld c, 5
            ld e, 0
.i:         ld b, 20
            ld a, S_WHITE
            push de
            push bc
            call tx
            pop bc
            pop de
            inc c
            inc c
            inc e
            ld a, e
            cp EX_ITEMS
            jr nz, .i
            ld hl, ex_n0                    ; notes, right
            ld b, 150
            ld c, 5
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld b, 150
            ld c, 7
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld b, 150
            ld c, 9
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld hl, ex_grad
            ld a, [CF_FLAGS]
            bit 1, a
            jr z, .g
            ld hl, ex_flat
.g:         ld b, 150
            ld c, 11
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            ld hl, cf_on
            ld a, [CF_FLAGS]
            bit 0, a
            jr z, .c
            ld hl, cf_off
.c:         ld b, 150
            ld c, 13
            ld a, S_DIM | S_COND | S_RIGHT
            call tx
            call scr_show
            ; fall through
ex_hand:    ld a, [ex_k]
            add a, a
            add a, 5
            add a, a
            add a, a
            add a, a
            sub 4
            ld c, a
            ld b, 2
            jp hand_at

; ---- the Sound Test: left / right (up / down) a song, A plays it, B back
snt_run:     call snt_draw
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
            call snt_draw
            jr .l
.a:         ld a, [ex_song]                 ; FF2's pending song: bit 6 + the song
            or $40
            ld [MZ + $E0], a
            jr .l

snt_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 4
            call win
            ld b, 0
            ld c, 4
            ld d, 20
            ld e, 8
            call win
            ld hl, ex_items
            ld b, 8
            ld c, 1
            ld a, S_GOLD
            call tx
            ld hl, ex_song_w
            ld b, 20
            ld c, 6
            ld a, S_WHITE
            call tx
            ld a, [ex_song]                 ; 'n / 31'
            inc a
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
            ld hl, EX_SONGS
            call gl_num
            ld b, 150
            ld c, 6
            ld a, S_WHITE | S_COND | S_RIGHT
            call tx_glv
            ld hl, ex_hint
            ld b, 20
            ld c, 9
            ld a, S_DIM | S_COND
            call tx
            call scr_show
            ld b, 2
            ld c, 6 * 8 - 4
            jp hand_at

ex_ttl:     db @"Extras", 0
ex_items:   db @"Sound Test", 0, @"Bestiary", 0, @"Arena", 0, @"Window colour", 0, @"Cursor memory", 0
ex_n0:      db @"31 songs", 0, @"monsters met", 0, @"fight one met", 0
ex_grad:    db @"gradient", 0
ex_flat:    db @"flat", 0
ex_song_w:  db @"Song", 0
ex_hint:    db @"Control Pad: song", 1, @"A Button: play", 0
