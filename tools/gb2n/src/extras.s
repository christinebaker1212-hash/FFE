; FF2 native engine: Extras (bank 1). Our own code, FF1's extras with FF2's data. The Sound Test:
; FF2's 31 songs from the user's ROM through the native driver (src/snd.s); left / right a song,
; A plays it, B back. (The Bestiary and the Arena come with the battle.)

EX_SONGS   = 31

section wram, $D6E0
ex_song:    ds 1            ; the song under the hand (kept)

section bank 1, $7E80
extras_run: call ex_draw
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
            call ex_draw
            jr .l
.a:         ld a, [ex_song]                 ; FF2's pending song: bit 6 + the song
            or $40
            ld [MZ + $E0], a
            jr .l

ex_draw:    call scr_new
            ld b, 0
            ld c, 0
            ld d, 20
            ld e, 7
            call win
            ld hl, ex_ttl
            ld b, 1
            ld c, 1
            call put_str
            ld hl, ex_song_w
            ld b, 3
            ld c, 3
            call put_str
            ld a, [ex_song]                 ; 'nn/31'
            inc a
            ld l, a
            ld h, 0
            call gl_clear
            call gl_num
            ld a, T_SLASH
            call gl_add
            ld hl, EX_SONGS
            call gl_num
            ld b, 18
            ld c, 3
            call gl_draw
            ld hl, ex_hint
            ld b, 1
            ld c, 5
            call put_str
            call scr_show
            ld b, 4
            ld c, 3 * 8 - 3
            jp hand_at

ex_ttl:     db @"Sound Test", 0
ex_song_w:  db @"Song", 0
ex_hint:    db @"Control Pad: song", 0
